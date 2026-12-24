import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/controller.dart';
import 'package:qada_tracker/database.dart';
import 'package:qada_tracker/main.dart';
import 'package:qada_tracker/model.dart';
import 'package:qada_tracker/ui/appearance.dart';
import 'package:qada_tracker/ui/navigation_bar.dart';
import 'package:qada_tracker/ui/prayer_ring.dart';
import 'support/prayer_times.dart';
import 'theme_ui_test.dart' show capture, captureKey, fonts;

// 5 PM in Malaysia: Subuh, Zohor, and Asar have started; Maghrib and Isyak have not.
final now = DateTime.utc(2026, 11, 14, 9);
const mintStyles = [AppStyle.mintGrid, AppStyle.grid, AppStyle.ring];

Future<void> mintFonts() async {
  await fonts();
  for (final (family, file) in [
    ('Host Grotesk', 'HostGrotesk'),
    ('Red Hat Display', 'RedHatDisplay'),
  ]) {
    final loader = FontLoader(family);
    for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
      loader.addFont(rootBundle.load('assets/fonts/$file-$weight.ttf'));
    }
    await loader.load();
  }
}

/// Subuh was missed on [subuh] consecutive days before today.
Journal seed(
  AppStyle style, {
  AppTheme theme = AppTheme.light,
  int subuh = 4,
  AppLanguage language = AppLanguage.en,
}) {
  final days = {
    for (var i = 1; i < 26; i++)
      dateKey(DateTime(now.year, now.month, now.day - i)): {
        for (final p in Prayer.values)
          p: p == Prayer.subuh && i <= subuh || p == Prayer.asar && i % 9 == 0
              ? PrayerStatus.missed
              : PrayerStatus.performed,
      },
  };
  return Journal(
    startDate: DateTime(2026, 10, 20),
    theme: theme,
    style: style,
    language: language,
    records: {
      ...days,
      dateKey(now): {
        Prayer.subuh: PrayerStatus.performed,
        Prayer.zohor: PrayerStatus.performed,
      },
    },
  );
}

Future<JournalDatabase> open(
  WidgetTester tester,
  Journal journal, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = JournalDatabase(NativeDatabase.memory());
  await db.save(journal);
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
  return db;
}

Future<void> close(WidgetTester tester, JournalDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await db.close();
}

Future<void> openTab(WidgetTester tester, String tab) async {
  await tester.tap(find.byTooltip(RegExp('^$tab')));
  await tester.pumpAndSettle();
}

Future<void> openAppearance(WidgetTester tester) async {
  await tester.tap(find.text('Appearance'));
  await tester.pumpAndSettle();
}

Finder mark(Prayer p, {bool done = true, DateTime? day}) => find.byKey(
  ValueKey('${done ? 'done' : 'missed'}-${dateKey(day ?? now)}-${p.name}'),
);

/// Centre of a prayer's segment on Ring's Today screen.
Offset segment(WidgetTester tester, Prayer p) {
  final rect = tester.getRect(
    find.byWidgetPredicate((w) => w is PrayerRing && w.onTap != null),
  );
  final turn = Offset.fromDirection(
    (p.index * 72 + 36 - 90) * 3.141592653589793 / 180,
    rect.width * .4,
  );
  return rect.center + turn;
}

void main() {
  setUpAll(mintFonts);

  test('style survives backups; older journals open in Mint grid', () {
    final journal = seed(AppStyle.ring);
    expect(Journal.decode(journal.export()).style, AppStyle.ring);
    final older = journal.toJson()..remove('style');
    expect(Journal.decode(jsonEncode(older)).style, AppStyle.mintGrid);
    expect(
      () => Journal.decode(jsonEncode({...older, 'style': 'neon'})),
      throwsFormatException,
    );
  });

  testWidgets('a new database starts in Mint grid', (tester) async {
    final db = JournalDatabase(NativeDatabase.memory());
    expect((await db.load(now)).style, AppStyle.mintGrid);
    await db.close();
  });

  for (final style in AppStyle.values) {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets('${style.name} ${theme.name} draws every screen', (
        tester,
      ) async {
        final db = await open(tester, seed(style, theme: theme, subuh: 20));
        for (final tab in ['Today', 'Qada', 'History', 'Settings']) {
          await openTab(tester, tab);
          expect(tester.takeException(), isNull, reason: tab);
          await capture(
            tester,
            'style-${style.name}-${theme.name}-${tab.toLowerCase()}',
          );
        }
        expect(find.byType(AppNavigationBar), findsOneWidget);
        await close(tester, db);
      });
    }
  }

  for (final style in mintStyles) {
    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(320, 640), 2.0),
      (const Size(844, 390), 1.3),
    ]) {
      testWidgets('${style.name} fits ${size.width}x${size.height} at $scale', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(highContrast: scale == 2);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final db = await open(
          tester,
          seed(style, subuh: 20, language: AppLanguage.ms),
          size: size,
        );
        for (final tab in ['Hari Ini', 'Qada', 'Sejarah', 'Tetapan']) {
          await openTab(tester, tab);
          expect(tester.takeException(), isNull, reason: tab);
          await capture(
            tester,
            'fit-${style.name}-${size.width.toInt()}-$scale-$tab',
          );
        }
        await close(tester, db);
      });
    }

    testWidgets('${style.name} shows all five prayers without scrolling', (
      tester,
    ) async {
      final db = await open(tester, seed(style));
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(const ValueKey('today-prayers')),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      expect(position.maxScrollExtent, 0);
      await close(tester, db);
    });

    testWidgets('${style.name} makes up a dated prayer from Qada', (
      tester,
    ) async {
      final db = await open(tester, seed(style, subuh: 20));
      await openTab(tester, 'Qada');
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('qada-total'))).data,
        '22',
      );
      final rows = find.byWidgetPredicate(
        (w) => w.key.toString().contains('miss-2026'),
      );
      final collapsed = tester.widgetList(rows).length;
      expect(collapsed, lessThan(6));
      final day = DateTime(2026, 11, 13);
      await tester.tap(find.byKey(ValueKey('made-up-${dateKey(day)}-subuh')));
      await tester.pumpAndSettle();
      var journal = await db.load(now);
      expect(journal.replacementFor(day, Prayer.subuh), isNotNull);
      expect(journal.balance(Prayer.subuh), 19);
      await tester.tap(find.text('Undo').last);
      await tester.pumpAndSettle();
      journal = await db.load(now);
      expect(journal.balance(Prayer.subuh), 20);
      final showAll = find.byKey(const ValueKey('qada-show-all'));
      await tester.ensureVisible(showAll);
      await tester.pumpAndSettle();
      await tester.tap(showAll);
      await tester.pumpAndSettle();
      expect(find.text('Show fewer', skipOffstage: false), findsOneWidget);
      expect(
        tester
            .widgetList(
              find.byWidgetPredicate(
                (w) => w.key.toString().contains('miss-2026'),
                skipOffstage: false,
              ),
            )
            .length,
        20,
      );
      await close(tester, db);
    });

    testWidgets('${style.name} edits a past day from History', (tester) async {
      final db = await open(tester, seed(style));
      await openTab(tester, 'History');
      final day = DateTime(2026, 11, 5);
      await tester.tap(find.byKey(const ValueKey('history-date-2026-11-05')));
      await tester.pumpAndSettle();
      final missed = mark(Prayer.isyak, done: false, day: day);
      await tester.ensureVisible(missed);
      await tester.pumpAndSettle();
      await tester.tap(missed);
      await tester.pumpAndSettle();
      expect(
        (await db.load(now)).status(day, Prayer.isyak),
        PrayerStatus.missed,
      );
      await close(tester, db);
    });
  }

  for (final style in [AppStyle.mintGrid, AppStyle.grid]) {
    testWidgets('${style.name} marks and clears with one tap each', (
      tester,
    ) async {
      final db = await open(tester, seed(style));
      await tester.tap(mark(Prayer.asar));
      await tester.pumpAndSettle();
      expect(
        (await db.load(now)).status(now, Prayer.asar),
        PrayerStatus.performed,
      );
      await tester.tap(mark(Prayer.asar));
      await tester.pumpAndSettle();
      expect(
        (await db.load(now)).status(now, Prayer.asar),
        PrayerStatus.unrecorded,
      );
      // Maghrib has not started, so nothing is saved.
      await tester.tap(mark(Prayer.maghrib));
      await tester.pumpAndSettle();
      expect(
        (await db.load(now)).status(now, Prayer.maghrib),
        PrayerStatus.unrecorded,
      );
      await close(tester, db);
    });
  }

  testWidgets('ring marks an open prayer and only selects a recorded one', (
    tester,
  ) async {
    final db = await open(tester, seed(AppStyle.ring));
    await tester.tapAt(segment(tester, Prayer.asar));
    await tester.pumpAndSettle();
    expect(
      (await db.load(now)).status(now, Prayer.asar),
      PrayerStatus.performed,
    );
    await tester.tapAt(segment(tester, Prayer.subuh));
    await tester.pumpAndSettle();
    expect(
      (await db.load(now)).status(now, Prayer.subuh),
      PrayerStatus.performed,
    );
    expect(mark(Prayer.subuh), findsOneWidget);
    await tester.tap(mark(Prayer.subuh, done: false));
    await tester.pumpAndSettle();
    expect((await db.load(now)).status(now, Prayer.subuh), PrayerStatus.missed);
    await close(tester, db);
  });

  testWidgets('ring segments are reachable by screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    final db = await open(tester, seed(AppStyle.ring));
    expect(find.semantics.byLabel(RegExp('^Subuh, .*Performed')), findsOne);
    tester.semantics.tap(find.semantics.byLabel(RegExp('^Asar, .*Unrecorded')));
    await tester.pumpAndSettle();
    expect(
      (await db.load(now)).status(now, Prayer.asar),
      PrayerStatus.performed,
    );
    await close(tester, db);
    handle.dispose();
  });

  testWidgets('exempt days and undated older balances stay clear', (
    tester,
  ) async {
    for (final style in mintStyles) {
      final db = await open(
        tester,
        Journal(
          startDate: DateTime(2026, 11, 1),
          style: style,
          theme: AppTheme.light,
          starting: {
            for (final p in Prayer.values) p: p == Prayer.zohor ? 300 : 0,
          },
          trackingPauses: [TrackingPause(id: 'p', from: now)],
        ),
      );
      expect(find.text('5 prayers exempt today'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'exempt-${style.name}');
      await openTab(tester, 'Qada');
      expect(find.text('Before 1 November 2026'), findsOneWidget);
      expect(find.text('Edit older qada'), findsOneWidget);
      // There are no replacements without a date to explain.
      expect(find.text('Earlier records'), findsNothing);
      expect(tester.takeException(), isNull);
      await capture(tester, 'older-${style.name}');
      await close(tester, db);
    }
  });

  testWidgets('Settings switches between all four themes and saves', (
    tester,
  ) async {
    final db = await open(tester, seed(AppStyle.mintGrid));
    await openTab(tester, 'Settings');
    await openAppearance(tester);
    for (final style in [
      AppStyle.original,
      AppStyle.ring,
      AppStyle.grid,
      AppStyle.mintGrid,
    ]) {
      final option = find.byKey(ValueKey('app-style-${style.name}'));
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect((await db.load(now)).style, style);
      expect(find.byType(AppearancePicker), findsOneWidget);
    }
    // Changing the theme leaves the records alone.
    expect((await db.load(now)).export(), seed(AppStyle.mintGrid).export());
    await close(tester, db);
  });
}
