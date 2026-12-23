import 'support/prayer_actions.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/controller.dart';
import 'package:qada_tracker/database.dart';
import 'package:qada_tracker/main.dart';
import 'package:qada_tracker/model.dart';
import 'package:qada_tracker/ui/glass.dart';
import 'support/prayer_times.dart';
import 'theme_ui_test.dart' show fonts, capture, captureKey;
import 'walkthrough_test.dart' show phone;

void main() {
  setUpAll(fonts);
  final now = DateTime(2026, 11, 14, 12);
  final yesterday = DateTime(2026, 11, 13);
  for (final mode in [AppTheme.light, AppTheme.dark]) {
    testWidgets(
      '${mode.name} cards distinguish performed, missed, and past unrecorded and follow corrections',
      (tester) async {
        phone(tester);
        final db = JournalDatabase(NativeDatabase.memory());
        final original = Journal(startDate: yesterday, theme: mode)
            .setStatuses(now, {
              Prayer.subuh: PrayerStatus.performed,
              Prayer.zohor: PrayerStatus.missed,
              Prayer.maghrib: PrayerStatus.missed,
            }, now)
            .completeMiss(now, Prayer.maghrib, now, 'qada-maghrib')
            .setStatuses(yesterday, {
              Prayer.subuh: PrayerStatus.performed,
              Prayer.zohor: PrayerStatus.missed,
            }, now);
        await db.save(original);
        Finder card(DateTime day, Prayer p) =>
            find.byKey(ValueKey('prayer-card-${dateKey(day)}-${p.name}'));
        GlassCard appearance(DateTime day, Prayer p) =>
            tester.widget<GlassCard>(card(day, p));
        void expectAccent(Prayer prayer, String label, Finder button) {
          final cardFinder = card(now, prayer);
          final panel = appearance(now, prayer);
          final accent = panel.leadingBorderColor;
          expect(panel.solid, isTrue);
          expect(accent, isNotNull);
          expect(
            tester
                .widget<Icon>(
                  find.descendant(of: cardFinder, matching: find.byType(Icon)),
                )
                .color,
            accent,
          );
          expect(
            tester
                .widget<Text>(
                  find.descendant(of: cardFinder, matching: find.text(label)),
                )
                .style!
                .color,
            accent,
          );
          expect(
            tester
                .widget<OutlinedButton>(button)
                .style!
                .backgroundColor!
                .resolve({}),
            accent,
          );
        }

        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                databaseProvider.overrideWith((ref) async => db),
                clockProvider.overrideWithValue(() => now),
                fakePrayerTimes,
              ],
              child: RepaintBoundary(key: captureKey, child: const QadaApp()),
            ),
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(card(now, Prayer.subuh));
          await tester.pumpAndSettle();
          final done = appearance(now, Prayer.subuh);
          final dark = mode == AppTheme.dark;
          expect(done.color, Color(dark ? 0xff153d2e : 0xffddf7e8));
          expect(
            done.leadingBorderColor,
            Color(dark ? 0xff88e5b0 : 0xff11633d),
          );
          expectAccent(Prayer.subuh, 'Performed', doneButton(Prayer.subuh));
          expectAccent(
            Prayer.maghrib,
            'Qada completed',
            doneButton(Prayer.maghrib),
          );
          expectAccent(
            Prayer.zohor,
            'Missed · added to qada',
            missedButton(Prayer.zohor),
          );
          final title = tester.widget<Text>(
            find
                .descendant(
                  of: card(now, Prayer.subuh),
                  matching: find.byType(Text),
                )
                .first,
          );
          expect(title.style!.color!.a, 1);
          expect(
            appearance(now, Prayer.zohor).color,
            Color(dark ? 0xff402629 : 0xfffdeae8),
          );
          final neutral = appearance(now, Prayer.asar).leadingBorderColor;
          expect(neutral, isNot(done.leadingBorderColor));
          await capture(tester, 'prayer-status-today-${mode.name}');
          final checkbox = find.descendant(
            of: card(now, Prayer.subuh),
            matching: prayerActions(),
          );
          await tester.tap(checkbox);
          await tester.pumpAndSettle();
          expect(appearance(now, Prayer.subuh).leadingBorderColor, neutral);
          expect(
            (await db.load(now)).status(now, Prayer.subuh),
            PrayerStatus.unrecorded,
          );
          await tester.tap(checkbox);
          await tester.pumpAndSettle();
          expect(
            appearance(now, Prayer.subuh).leadingBorderColor,
            done.leadingBorderColor,
          );
          await tester.tap(find.byTooltip(RegExp('^History')).last);
          await tester.pumpAndSettle();
          final date = find.byKey(const ValueKey('history-date-2026-11-13'));
          await tester.scrollUntilVisible(
            date,
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(date);
          await tester.pumpAndSettle();
          await tester.tap(date);
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            card(yesterday, Prayer.asar),
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(card(yesterday, Prayer.subuh));
          await tester.pumpAndSettle();
          expect(
            appearance(yesterday, Prayer.subuh).leadingBorderColor,
            done.leadingBorderColor,
          );
          final red = appearance(yesterday, Prayer.zohor).leadingBorderColor;
          final amber = appearance(yesterday, Prayer.asar).leadingBorderColor;
          expect(amber, isNot(red));
          expect(
            find.descendant(
              of: card(yesterday, Prayer.asar),
              matching: find.text('Unrecorded · needs review'),
            ),
            findsOneWidget,
          );
          expect((await db.load(now)).outstanding, 2);
          await capture(tester, 'prayer-status-history-${mode.name}');
          await tester.ensureVisible(missedButton(Prayer.asar));
          await tester.pumpAndSettle();
          await tester.tap(missedButton(Prayer.asar));
          await tester.pumpAndSettle();
          expect(appearance(yesterday, Prayer.asar).leadingBorderColor, red);
          final missed = find.descendant(
            of: card(yesterday, Prayer.asar),
            matching: find.text('Missed · added to qada'),
          );
          expect(
            tester.widget<Text>(missed).style!.fontWeight,
            FontWeight.w800,
          );
          expect((await db.load(now)).outstanding, 3);
          await tester.tap(missedButton(Prayer.asar));
          await tester.pumpAndSettle();
          expect(appearance(yesterday, Prayer.asar).leadingBorderColor, amber);
          expect((await db.load(now)).outstanding, 2);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await db.close();
        }
      },
    );
  }
}
