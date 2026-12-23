import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/controller.dart';
import 'package:qada_tracker/database.dart';
import 'package:qada_tracker/main.dart';
import 'package:qada_tracker/model.dart';
import 'package:qada_tracker/prayer_times_controller.dart';
import 'package:qada_tracker/reminders.dart';
import 'prayer_times_controller_test.dart' show FakeTimesApi;

final captureKey = GlobalKey();
final now = DateTime(2026, 11, 13, 12);
Future<void> fonts() async {
  final loader = FontLoader('Nunito');
  for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
    loader.addFont(rootBundle.load('assets/fonts/Nunito-$weight.ttf'));
  }
  await loader.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

Future<void> capture(WidgetTester tester, String name) async {
  if (Platform.environment['QADA_CAPTURE_UI'] != '1') return;
  await tester.runAsync(() async {
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/visual-qa/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Widget app(JournalDatabase db, FakeTimesApi api) => ProviderScope(
  overrides: [
    databaseProvider.overrideWith((ref) async => db),
    clockProvider.overrideWithValue(() => now),
    prayerTimesApiProvider.overrideWithValue(api),
    reminderServiceProvider.overrideWithValue(_PreviewReminders()),
  ],
  child: RepaintBoundary(key: captureKey, child: const QadaApp()),
);
Journal seed(AppTheme theme) =>
    Journal(startDate: dayOnly(now), theme: theme).setStatuses(now, {
      Prayer.subuh: PrayerStatus.performed,
      Prayer.zohor: PrayerStatus.performed,
    }, now);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(fonts);
  testWidgets(
    'dark-mode controls persist without redundant Appearance; existing system mode is preserved',
    (tester) async {
      final db = JournalDatabase(NativeDatabase.memory());
      final api = FakeTimesApi();
      await db.save(seed(AppTheme.light));
      await tester.pumpWidget(app(db, api));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Switch to dark mode'));
      await tester.pumpAndSettle();
      expect((await db.load(now)).theme, AppTheme.dark);
      expect(
        Theme.of(
          tester.element(find.text('2 of 5 prayers recorded today')),
        ).brightness,
        Brightness.dark,
      );
      expect(
        (await db.load(now)).status(now, Prayer.subuh),
        PrayerStatus.performed,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(db, api));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Switch to light mode'), findsOneWidget);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.widgetWithText(SwitchListTile, 'Dark mode'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SwitchListTile, 'Dark mode'));
      await tester.pumpAndSettle();
      expect((await db.load(now)).theme, AppTheme.light);
      expect(find.byType(DropdownButtonFormField<AppTheme>), findsNothing);
      expect(find.text('Appearance'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await db.save(seed(AppTheme.system));
      await tester.pumpWidget(app(db, api));
      await tester.pumpAndSettle();
      expect((await db.load(now)).theme, AppTheme.system);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Dark mode'))).brightness,
        Brightness.dark,
      );
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      await tester.pumpWidget(const SizedBox());
      api.client.close();
      await db.close();
    },
  );
  for (final mode in [AppTheme.light, AppTheme.dark]) {
    testWidgets('glass screens render and interact in ${mode.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final oldShadows = debugDisableShadows;
      debugDisableShadows = false;
      final db = JournalDatabase(NativeDatabase.memory());
      final api = FakeTimesApi();
      await db.save(seed(mode));
      await tester.pumpWidget(app(db, api));
      await tester.pumpAndSettle();
      await capture(tester, 'today-${mode.name}');
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Prayer times & location'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Prayer times & location'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prayer times & location'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await capture(tester, 'prayer-settings-${mode.name}');
      Navigator.of(
        tester.element(find.text('Prayer times & location').last),
      ).pop();
      await tester.pumpAndSettle();
      for (final tab in ['History', 'Qada']) {
        await tester.tap(find.byTooltip(RegExp('^$tab')).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Qada Tracker'), findsNothing);
        await capture(tester, '${tab.toLowerCase()}-${mode.name}');
        if (tab == 'History') {
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('history-date-2026-11-12')),
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey('history-date-2026-11-12')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('history-date-2026-11-12')),
          );
          await tester.pumpAndSettle();
          await capture(tester, 'history-backfill-${mode.name}');
        }
      }
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Qada Tracker'), findsNothing);
      await capture(tester, 'settings-${mode.name}');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      debugDisableShadows = oldShadows;
      api.client.close();
      await db.close();
    });
  }
  testWidgets('narrow layout, large text and high contrast stay usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(
          highContrast: true,
          disableAnimations: true,
        );
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final db = JournalDatabase(NativeDatabase.memory());
    final api = FakeTimesApi();
    await db.save(seed(AppTheme.dark));
    await tester.pumpWidget(app(db, api));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Switch to light mode'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await capture(tester, 'accessibility-320');
    for (final tab in ['History', 'Qada']) {
      await tester.tap(find.byTooltip(RegExp('^$tab')).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await capture(tester, '${tab.toLowerCase()}-accessibility-320');
    }
    await tester.pumpWidget(const SizedBox());
    api.client.close();
    await db.close();
  });
}

class _PreviewReminders extends ReminderService {
  _PreviewReminders() : super(supported: true);
  @override
  Future<void> sync(bool enabled) async {}
  @override
  Future<void> syncPrayerTimes() async {}
  @override
  Future<ReminderAccess> access() async => const ReminderAccess(
    notifications: true,
    appNotifications: true,
    prayerTimesNotifications: true,
    exactAlarms: false,
  );
}
