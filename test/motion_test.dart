import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/model.dart';
import 'package:qada_tracker/ui/navigation_bar.dart';
import 'themes_test.dart'
    show close, mark, mintFonts, now, open, openTab, seed, segment;

/// Today with one prayer left, and prayers that have all started.
Journal nearlyDone(AppStyle style) {
  final journal = seed(style);
  return journal.copy(
    walkthroughSeen: true,
    records: {
      ...journal.records,
      dateKey(now): {
        for (final p in Prayer.values)
          if (p != Prayer.asar) p: PrayerStatus.performed,
      },
    },
  );
}

int arrivals(WidgetTester t) =>
    t.widget<AppNavigationBar>(find.byType(AppNavigationBar)).qadaArrivals;

/// Saving takes a few frames, so the effect does not start on the first one.
Future<void> pumpUntil(WidgetTester t, Finder finder) async {
  for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
  expect(finder, findsOneWidget);
}

void main() {
  setUpAll(mintFonts);

  for (final style in AppStyle.values) {
    testWidgets('${style.name}: a missed prayer sends its +1 to Qada', (
      t,
    ) async {
      final db = await open(t, seed(style).copy(walkthroughSeen: true));
      // Asar can't be missed yet at 5 PM, but Zohor can.
      if (style == AppStyle.ring) {
        await t.tapAt(segment(t, Prayer.zohor));
        await t.pumpAndSettle();
      }
      await t.tap(mark(Prayer.zohor, done: false));
      await pumpUntil(t, find.text('+1'));
      expect(arrivals(t), 0);
      await t.pumpAndSettle();
      expect(find.text('+1'), findsNothing);
      expect(arrivals(t), 1);
      expect(t.takeException(), isNull);
      expect(
        (await db.load(now)).status(now, Prayer.zohor),
        PrayerStatus.missed,
      );
      await close(t, db);
    });

    testWidgets('${style.name}: nothing moves when animations are removed', (
      t,
    ) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final db = await open(t, nearlyDone(style));
      if (style == AppStyle.ring) {
        await t.tapAt(segment(t, Prayer.zohor));
        await t.pumpAndSettle();
      }
      await t.tap(mark(Prayer.zohor, done: false));
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 16));
        expect(find.text('+1'), findsNothing);
      }
      await t.pumpAndSettle();
      expect(arrivals(t), 0);
      await openTab(t, 'Qada');
      expect(find.text('−1'), findsNothing);
      expect(t.takeException(), isNull);
      await close(t, db);
    });

    testWidgets('${style.name}: marking and leaving mid-animation is safe', (
      t,
    ) async {
      final db = await open(t, nearlyDone(style));
      await t.tap(mark(Prayer.asar));
      await t.pump();
      await t.pump(const Duration(milliseconds: 120));
      for (final tab in ['Qada', 'History', 'Settings', 'Today']) {
        await t.tap(find.byTooltip(RegExp('^$tab')));
        await t.pump();
        await t.pump(const Duration(milliseconds: 90));
        expect(t.takeException(), isNull, reason: tab);
      }
      await t.pumpAndSettle();
      expect(
        (await db.load(now)).status(now, Prayer.asar),
        PrayerStatus.performed,
      );
      await close(t, db);
    });
  }

  testWidgets('ring: the +1 leaves its segment as the next prayer opens', (
    t,
  ) async {
    final journal = nearlyDone(
      AppStyle.ring,
    ).setStatuses(now, {Prayer.zohor: PrayerStatus.unrecorded}, now);
    final db = await open(t, journal);
    await t.tap(mark(Prayer.zohor, done: false));
    await pumpUntil(t, find.text('+1'));
    expect(mark(Prayer.asar), findsOneWidget);
    await t.pumpAndSettle();
    expect(arrivals(t), 1);
    await close(t, db);
  });

  testWidgets('the saved theme shows at once, and later choices fade', (
    t,
  ) async {
    final db = await open(t, nearlyDone(AppStyle.original));
    Duration fade() =>
        t.widget<MaterialApp>(find.byType(MaterialApp)).themeAnimationDuration;
    expect(fade(), Duration.zero);
    await t.tap(find.byTooltip('Switch to dark mode'));
    await t.pumpAndSettle();
    expect(fade(), const Duration(milliseconds: 300));
    await close(t, db);
  });

  for (final style in [AppStyle.mintGrid, AppStyle.grid]) {
    testWidgets('${style.name}: Today rows keep their place when marked', (
      t,
    ) async {
      final db = await open(t, seed(style).copy(walkthroughSeen: true));
      List<Offset> centers() => [
        for (final p in Prayer.values) t.getCenter(mark(p)),
      ];
      final before = centers();
      await t.tap(mark(Prayer.asar));
      for (var frame = 0; frame < 40; frame++) {
        await t.pump(const Duration(milliseconds: 16));
        for (final (i, center) in centers().indexed) {
          expect((center - before[i]).distance, lessThan(.1));
        }
      }
      await t.pumpAndSettle();
      await close(t, db);
    });
  }

  for (final style in [AppStyle.mintGrid, AppStyle.ring]) {
    testWidgets('${style.name}: a made-up date leaves, and Undo returns it', (
      t,
    ) async {
      final db = await open(t, seed(style).copy(walkthroughSeen: true));
      await openTab(t, 'Qada');
      final row = find.byKey(const ValueKey('miss-2026-11-13-subuh'));
      final total = find.byKey(const ValueKey('qada-total'));
      final before = int.parse(t.widget<Text>(total).data!);
      final height = t.getSize(row).height;
      await t.tap(find.byKey(const ValueKey('made-up-2026-11-13-subuh')));
      await pumpUntil(t, find.text('−1'));
      expect(row, findsOneWidget);
      await t.pumpAndSettle();
      expect(row, findsNothing);
      expect(t.widget<Text>(total).data, '${before - 1}');
      await t.tap(find.text('Undo').last);
      await t.pumpAndSettle();
      expect(t.getSize(row).height, height);
      expect(t.widget<Text>(total).data, '$before');
      await close(t, db);
    });
  }
}
