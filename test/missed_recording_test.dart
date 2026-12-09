import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/controller.dart';
import 'package:qada_tracker/database.dart';
import 'package:qada_tracker/main.dart';
import 'package:qada_tracker/model.dart';
import 'package:qada_tracker/prayer_times_controller.dart';
import 'prayer_times_controller_test.dart' show FakeTimesApi;
import 'support/prayer_actions.dart';
import 'support/prayer_times.dart';
import 'theme_ui_test.dart' show fonts;
import 'ui_refinements_test.dart' show phone, tap;

void main() {
  setUpAll(fonts);
  for (final language in AppLanguage.values) {
    testWidgets(
      'Today keeps Missed tappable and saves it at the next prayer ${language.name}',
      (t) async {
        phone(t);
        final cutoff = DateTime.utc(2026, 11, 13, 8, 22);
        var now = cutoff.subtract(const Duration(milliseconds: 1));
        final day = dayOnly(now);
        final db = JournalDatabase(NativeDatabase.memory());
        final api = FakeTimesApi()..fail = true;
        final original = Journal(startDate: day, language: language);
        await db.save(original);
        await seedPrayerCalendar(db, now);
        try {
          await t.pumpWidget(
            ProviderScope(
              overrides: [
                databaseProvider.overrideWith((ref) async => db),
                clockProvider.overrideWithValue(() => now),
                prayerTimesApiProvider.overrideWithValue(api),
              ],
              child: const QadaApp(),
            ),
          );
          await t.pumpAndSettle();
          final missed = missedButton(Prayer.zohor, day);
          expect(t.widget<OutlinedButton>(missed).onPressed, isNotNull);
          await tap(t, missed);
          expect((await db.load(now)).toJson(), original.toJson());
          expect(actionSelected(t, missed), isFalse);
          expect(t.widget<OutlinedButton>(missed).onPressed, isNotNull);
          expect(find.byType(SnackBar), findsOneWidget);
          expect(
            find.textContaining(
              language == AppLanguage.en
                  ? 'The Zohor prayer window is still open. Asar starts at 4:22 PM'
                  : 'Waktu solat Zohor masih berlangsung. Waktu Asar bermula pada 4:22 PM',
            ),
            findsOneWidget,
          );
          await t.pump(const Duration(seconds: 5));
          await t.pumpAndSettle();
          expect(find.byType(SnackBar), findsNothing);
          // The write must read the fresh clock, even without a resume/reopen.
          now = cutoff;
          await tap(t, missed);
          expect(
            (await db.load(now)).status(day, Prayer.zohor),
            PrayerStatus.missed,
          );
          expect((await db.load(now)).balance(Prayer.zohor), 1);
          expect(actionSelected(t, missed), isTrue);
          // Clock corrections and loss of the cache must not prevent clearing a mark.
          now = DateTime.utc(2026, 11, 13, 2);
          await db.customStatement('DELETE FROM prayer_calendar');
          await tap(t, missed);
          expect(
            (await db.load(now)).status(day, Prayer.zohor),
            PrayerStatus.unrecorded,
          );
          expect((await db.load(now)).balance(Prayer.zohor), 0);
          expect(actionSelected(t, missed), isFalse);
          await tap(t, missed);
          expect(
            (await db.load(now)).status(day, Prayer.zohor),
            PrayerStatus.unrecorded,
          );
          expect(
            find.textContaining(
              language == AppLanguage.en
                  ? 'before marking Zohor missed'
                  : 'sebelum menandakan Zohor tertinggal',
            ),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
        } finally {
          await t.pumpWidget(const SizedBox());
          await db.close();
          api.client.close();
        }
      },
    );
  }

  testWidgets('Subuh can be marked Missed at Syuruk before Zohor', (t) async {
    phone(t);
    final day = DateTime(2026, 11, 13);
    final db = JournalDatabase(NativeDatabase.memory());
    final sunrise = DateTime.fromMillisecondsSinceEpoch(
      1794524220000,
      isUtc: true,
    );
    await db.save(Journal(startDate: day));
    await seedPrayerCalendar(db, day);
    final calendar = (await db.loadCalendar())!;
    var now = calendar.localNow(
      sunrise.subtract(const Duration(milliseconds: 1)),
    );
    try {
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWith((ref) async => db),
            clockProvider.overrideWithValue(() => now),
            fakePrayerTimes,
          ],
          child: const QadaApp(),
        ),
      );
      await t.pumpAndSettle();
      final missed = missedButton(Prayer.subuh, day);
      await tap(t, missed);
      expect(
        find.textContaining('Sunrise (Syuruk) is at 6:57 AM'),
        findsOneWidget,
      );
      expect(
        (await db.load(now)).status(day, Prayer.subuh),
        PrayerStatus.unrecorded,
      );
      expect((await db.load(now)).balance(Prayer.subuh), 0);
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();

      now = calendar.localNow(sunrise);
      await tap(t, missed);
      expect(
        (await db.load(now)).status(day, Prayer.subuh),
        PrayerStatus.missed,
      );
      expect((await db.load(now)).balance(Prayer.subuh), 1);
    } finally {
      await t.pumpWidget(const SizedBox());
      await db.close();
    }
  });

  testWidgets(
    'History keeps Isyak Missed tappable after midnight until Subuh',
    (t) async {
      phone(t);
      final day = DateTime(2026, 11, 13);
      final db = JournalDatabase(NativeDatabase.memory());
      final original = Journal(startDate: day);
      final cutoff = DateTime.utc(2026, 11, 13, 21, 48);
      final beforeCutoff = cutoff.subtract(const Duration(milliseconds: 1));
      await db.save(original);
      await seedPrayerCalendar(db, beforeCutoff);
      final calendar = (await db.loadCalendar())!;
      var now = calendar.localNow(beforeCutoff);
      expect(dateKey(now), '2026-11-14');
      try {
        await t.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWith((ref) async => db),
              clockProvider.overrideWithValue(() => now),
              fakePrayerTimes,
            ],
            child: const QadaApp(),
          ),
        );
        await t.pumpAndSettle();
        await tap(t, find.text('History').last);
        final missed = missedButton(Prayer.isyak, day);
        await t.scrollUntilVisible(
          missed,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(t.widget<OutlinedButton>(missed).onPressed, isNotNull);
        await tap(t, missed);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(
          find.textContaining(
            'The Isyak prayer window is still open. Subuh starts at 5:48 AM',
          ),
          findsOneWidget,
        );
        expect((await db.load(now)).toJson(), original.toJson());
        expect(actionSelected(t, missed), isFalse);
        expect(t.widget<OutlinedButton>(missed).onPressed, isNotNull);

        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        expect(find.byType(SnackBar), findsNothing);
        now = calendar.localNow(cutoff);
        await tap(t, missed);
        final saved = await db.load(now);
        expect(saved.status(day, Prayer.isyak), PrayerStatus.missed);
        expect(saved.balance(Prayer.isyak), 1);
        expect(actionSelected(t, missed), isTrue);
      } finally {
        await t.pumpWidget(const SizedBox());
        await db.close();
      }
    },
  );
}
