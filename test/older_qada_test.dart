import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/model.dart';
import 'themes_test.dart' show close, mintFonts, now, open, openTab, seed;
import 'theme_ui_test.dart' show capture;

Journal journal() => Journal(startDate: DateTime(2026, 10, 20));
Map<Prayer, int> all(int n) => {for (final p in Prayer.values) p: n};

Future<void> tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> choose(WidgetTester tester, String key, String option) async {
  await tapKey(tester, key);
  await tester.scrollUntilVisible(
    find.text(option).last,
    -100,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(mintFonts);

  group('counting from dates', () {
    int count(
      Journal j,
      DateTime from,
      DateTime to, {
      int exempt = 0,
      Prayer prayer = Prayer.subuh,
    }) => j.countBefore(from, to, exempt)[prayer]!;

    test('covers whole months and stops where tracking began', () {
      final j = journal();
      expect(count(j, DateTime(2026, 9), DateTime(2026, 9)), 30);
      expect(count(j, DateTime(2024), DateTime(2026, 10)), 1023);
      expect(count(j, DateTime(2024), DateTime(2030, 5)), 1023);
      expect(count(j, DateTime(2024, 2), DateTime(2024, 2)), 29);
      expect(count(j, DateTime(2026, 9), DateTime(2026, 8)), 0);
      expect(count(j, DateTime(2026, 11), DateTime(2026, 12)), 0);
    });

    test('leaves out exempt days each month without going negative', () {
      final j = journal();
      expect(count(j, DateTime(2026, 8), DateTime(2026, 9), exempt: 7), 47);
      final late = Journal(startDate: DateTime(2026, 10, 4));
      expect(count(late, DateTime(2026, 9), DateTime(2026, 10), exempt: 7), 23);
    });

    test('leaves out days that History or a pause already covers', () {
      final j = journal()
          .setStatuses(DateTime(2026, 9, 1), {
            Prayer.subuh: PrayerStatus.missed,
            Prayer.zohor: PrayerStatus.performed,
          }, now)
          .addPause(
            TrackingPause(
              id: 'p',
              from: DateTime(2026, 9, 10),
              through: DateTime(2026, 9, 14),
            ),
          );
      final month = DateTime(2026, 9);
      expect(count(j, month, month), 24);
      expect(count(j, month, month, prayer: Prayer.asar), 25);
      // The recorded five days are part of the seven, not on top of them.
      expect(count(j, month, month, exempt: 7, prayer: Prayer.asar), 23);
      expect(count(j, month, month, exempt: 3, prayer: Prayer.asar), 25);
    });
  });

  test('older qada counts down, shares one entry a day, and undoes singly', () {
    var j = journal().setOlderLeft(all(3));
    expect(j.outstanding, 15);
    j = j.makeUpOlder(Prayer.subuh, now, 'a');
    j = j.makeUpOlder(Prayer.subuh, now, 'b');
    expect(j.replacements.single.quantity, 2);
    expect(j.olderLeft(Prayer.subuh), 1);
    expect(j.balance(Prayer.subuh), 1);
    j = j.makeUpOlder(Prayer.subuh, now.add(const Duration(days: 1)), 'c');
    expect(j.replacements, hasLength(2));
    expect(() => j.makeUpOlder(Prayer.subuh, now, 'd'), throwsStateError);
    final restored = Journal.decode(j.export());
    expect(restored.toJson(), j.toJson());
    expect(restored.replacements.every((e) => e.older), isTrue);
    j = j.undoOlder(Prayer.subuh);
    expect(j.replacements.single.quantity, 2);
    j = j.undoOlder(Prayer.subuh);
    expect(j.replacements.single.quantity, 1);
    expect(j.olderLeft(Prayer.subuh), 2);
    expect(j.undoOlder(Prayer.zohor).toJson(), j.toJson());
  });

  test('editing sets what is left and keeps completed qada', () {
    var j = journal()
        .setOlderLeft(all(10))
        .makeUpOlder(Prayer.asar, now, 'a')
        .setOlderLeft({Prayer.asar: 4});
    expect(j.olderLeft(Prayer.asar), 4);
    expect(j.olderLeft(Prayer.subuh), 10);
    expect(j.replacements, hasLength(1));
    j = j.setOlderLeft({Prayer.asar: 0});
    expect(j.balance(Prayer.asar), 0);
    expect(j.undo('a').balance(Prayer.asar), 1);
  });

  test('older qada never settles or links to a dated miss', () {
    final day = DateTime(2026, 11, 13);
    var j = journal()
        .setStatuses(day, {Prayer.subuh: PrayerStatus.missed}, now)
        .setOlderLeft({Prayer.subuh: 1})
        .makeUpOlder(Prayer.subuh, now, 'a');
    expect(j.balance(Prayer.subuh), 1);
    expect(j.pendingPrayerCounts(now)[day], 1);
    expect(
      () => j.linkReplacement(day, Prayer.subuh, 'a', 'b'),
      throwsStateError,
    );
    j = j.completeMiss(day, Prayer.subuh, now, 'b');
    expect(j.balance(Prayer.subuh), 0);
    final broken = j.toJson();
    (broken['replacements'] as List).last['older'] = true;
    expect(() => Journal.decode(jsonEncode(broken)), throwsFormatException);
  });

  test('replacements from before dates were kept stay counted', () {
    final j = Journal(
      startDate: DateTime(2026, 10, 20),
      starting: all(2),
    ).complete(Prayer.subuh, 1, now, 'old');
    expect(j.olderLeft(Prayer.subuh), 1);
    // An undated replacement of a dated miss never turns into older debt.
    final covered = journal()
        .setStatuses(now, {Prayer.isyak: PrayerStatus.missed}, now)
        .complete(Prayer.isyak, 1, now, 'old');
    expect(covered.olderLeft(Prayer.isyak), 0);
    expect(covered.setOlderLeft(all(0)).balance(Prayer.isyak), 0);
  });

  for (final style in AppStyle.values) {
    testWidgets('${style.name}: enter from dates, make up, undo, and edit', (
      tester,
    ) async {
      final db = await open(tester, seed(style));
      await openTab(tester, 'Qada');
      expect(find.text('Add older qada'), findsOneWidget);
      await tapKey(tester, 'older-qada');
      await capture(tester, 'older-empty-${style.name}');
      expect(find.text('Choose a From month and year'), findsOneWidget);
      await choose(tester, 'older-from-month', 'January');
      await tapKey(tester, 'older-from-year');
      await tester.tap(find.text('2024').last);
      await tester.pumpAndSettle();
      expect(find.text('Fill in 1,023 for each prayer'), findsOneWidget);
      await tapKey(tester, 'fill-older-qada');
      await tester.enterText(
        find.byKey(const ValueKey('older-count-zohor')),
        '640',
      );
      await tester.pumpAndSettle();
      expect(find.text('Save 4,732 prayers'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'older-filled-${style.name}');
      await tapKey(tester, 'save-older-qada');
      expect((await db.load(now)).olderLeft(Prayer.zohor), 640);

      expect(find.text('Edit older qada'), findsOneWidget);
      expect(find.text('Before 20 October 2026'), findsOneWidget);
      expect(find.text('1,023 left'), findsWidgets);
      await capture(tester, 'older-after-${style.name}');
      await tapKey(tester, 'older-made-up-subuh');
      expect((await db.load(now)).olderLeft(Prayer.subuh), 1022);
      expect(find.text('1,022 left'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect((await db.load(now)).olderLeft(Prayer.subuh), 1023);

      // Making up a dated miss asks nothing about older qada.
      await tapKey(tester, 'older-made-up-subuh');
      if (style != AppStyle.original) {
        await tapKey(tester, 'made-up-2026-11-13-subuh');
        expect(find.text('Complete qada'), findsNothing);
        expect((await db.load(now)).balance(Prayer.subuh), 1025);
      }
      await tapKey(tester, 'older-qada');
      expect(find.text('1022'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('older-count-subuh')),
        '1',
      );
      await tester.pumpAndSettle();
      await tapKey(tester, 'save-older-qada');
      // Two quick taps on the last one take off one prayer, without an error.
      final last = find.byKey(const ValueKey('older-made-up-subuh'));
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      await tester.tap(last);
      await tester.tap(last);
      await tester.pumpAndSettle();
      final saved = await db.load(now);
      expect(saved.olderLeft(Prayer.subuh), 0);
      expect(saved.replacements.where((e) => e.older).single.quantity, 2);
      expect(find.text('Nothing left to make up.'), findsNothing);
      expect(tester.takeException(), isNull);
      await close(tester, db);
    });

    testWidgets('${style.name}: Malay, dark, and enlarged text fit', (
      tester,
    ) async {
      final db = await open(
        tester,
        seed(
          style,
          theme: AppTheme.dark,
          language: AppLanguage.ms,
        ).setOlderLeft(all(12345)),
        size: const Size(360, 740),
      );
      await openTab(tester, 'Qada');
      expect(find.text('Ubah qada terdahulu'), findsOneWidget);
      expect(find.text('Sebelum 20 Oktober 2026'), findsOneWidget);
      await capture(tester, 'older-ms-qada-${style.name}');
      await tapKey(tester, 'older-qada');
      expect(find.text('Berapa yang masih perlu diqada?'), findsOneWidget);
      await capture(tester, 'older-ms-form-${style.name}');
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await capture(tester, 'older-large-form-${style.name}');
      await tapKey(tester, 'save-older-qada');
      expect(tester.takeException(), isNull);
      await close(tester, db);
    });
  }
}
