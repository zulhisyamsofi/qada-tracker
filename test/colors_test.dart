import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/model.dart';
import 'package:qada_tracker/ui/app_theme.dart';
import 'package:qada_tracker/ui/color_combinations.dart';
import 'package:qada_tracker/ui/navigation_bar.dart';
import 'theme_ui_test.dart' show capture;
import 'themes_test.dart'
    show close, mark, mintFonts, now, open, openAppearance, openTab, seed;

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
}

void main() {
  setUpAll(mintFonts);

  test('journals keep their colors and older ones open in mint', () {
    final journal = Journal(startDate: now, color: AppColor.plum);
    expect(Journal.decode(journal.export()).color, AppColor.plum);
    final older = journal.toJson()..remove('color');
    expect(Journal.decode(jsonEncode(older)).color, AppColor.mint);
    final unknown = journal.toJson()..['color'] = 'invisible';
    expect(() => Journal.decode(jsonEncode(unknown)), throwsFormatException);
  });

  for (final color in AppColor.values) {
    for (final brightness in Brightness.values) {
      test('${color.name} is readable in ${brightness.name} mode', () {
        final p = MintPalette(AppStyle.mintGrid, brightness, color: color);
        for (final (name, text, back) in [
          ('ink', p.ink, p.background),
          ('ink on cards', p.ink, p.soft),
          ('muted', p.muted, p.background),
          ('muted on cards', p.muted, p.soft),
          ('done button', p.onFill, p.fill),
          ('missed button', p.onMissed, p.missed),
          ('missed text', p.missed, p.background),
          ('missed text on cards', p.missed, p.soft),
        ]) {
          expect(contrast(text, back), greaterThan(4.5), reason: name);
        }
        // A filled Done mark must stand out from an empty one.
        expect(contrast(p.fill, p.soft), greaterThan(3));
        expect(contrast(p.fill, p.background), greaterThan(3));
      });
    }
  }

  test('Original keeps its contrast in every combination', () {
    const greens = [Color(0xff166b51), Color(0xffa4ebd0), Color(0xff173a30)];
    for (final color in AppColor.values) {
      for (final brightness in Brightness.values) {
        final tint = Tint(color, brightness);
        for (final green in greens) {
          for (final moved in [tint.accent(green), tint.surface(green)]) {
            expect(
              moved.computeLuminance(),
              closeTo(green.computeLuminance(), .01),
            );
          }
        }
      }
    }
  });

  test('the home-screen widget uses the same colors', () {
    String hex(Color c) =>
        c.toARGB32().toRadixString(16).substring(2).toUpperCase();
    final kotlin = File(
      'android/app/src/main/kotlin/com/personal/qada_tracker/PrayerHomeWidget.kt',
    ).readAsStringSync();
    for (final MapEntry(key: color, value: set) in combinations.entries) {
      for (final (mode, c) in [('light', set.light), ('dark', set.dark)]) {
        for (final (part, value) in [
          ('panel', c.background),
          ('box', c.soft),
          ('done', c.fill),
        ]) {
          expect(
            File(
              'android/app/src/main/res/drawable/widget_${color.name}_${part}_$mode.xml',
            ).readAsStringSync(),
            contains('#${hex(value)}'),
          );
        }
        final start = kotlin.indexOf(
          'R.drawable.widget_${color.name}_panel_$mode',
        );
        final look = kotlin.substring(start, start + 420);
        for (final value in [c.ink, c.muted, c.onFill]) {
          expect(look, contains('#${hex(value)}'));
        }
      }
    }
  });

  for (final color in AppColor.values.skip(1)) {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets('${color.name} covers every screen in ${theme.name}', (
        tester,
      ) async {
        for (final style in AppStyle.values) {
          final db = await open(
            tester,
            seed(style, theme: theme, subuh: 6).copy(color: color),
          );
          for (final tab in ['Today', 'Qada', 'History', 'Settings']) {
            if (tab != 'Today') await openTab(tester, tab);
            expect(tester.takeException(), isNull);
            await capture(
              tester,
              'color-${color.name}-${theme.name}-${style.name}-$tab',
            );
          }
          await close(tester, db);
        }
      });
    }
  }

  for (final (name, style, theme, color, language, size, scale) in [
    ('mint', AppStyle.mintGrid, AppTheme.light, AppColor.mint, 'en', 390, 1.0),
    ('grid', AppStyle.grid, AppTheme.light, AppColor.snow, 'en', 390, 1.0),
    ('ring', AppStyle.ring, AppTheme.dark, AppColor.plum, 'en', 390, 1.0),
    (
      'original',
      AppStyle.original,
      AppTheme.light,
      AppColor.sky,
      'en',
      390,
      1.0,
    ),
    ('small', AppStyle.mintGrid, AppTheme.dark, AppColor.blue, 'ms', 320, 1.0),
    ('large', AppStyle.mintGrid, AppTheme.light, AppColor.sky, 'ms', 320, 2.0),
  ]) {
    testWidgets('Appearance fits: $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final db = await open(
        tester,
        seed(
          style,
          theme: theme,
        ).copy(color: color, language: AppLanguage.values.byName(language)),
        size: Size(size.toDouble(), size == 390 ? 844 : 640),
      );
      await openTab(tester, language == 'ms' ? 'Tetapan' : 'Settings');
      final row = find.text(language == 'ms' ? 'Penampilan' : 'Appearance');
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await capture(tester, 'appearance-$name');
      for (final value in AppColor.values) {
        await tester.ensureVisible(
          find.byKey(ValueKey('app-color-${value.name}')),
        );
      }
      expect(tester.takeException(), isNull);
      await close(tester, db);
    });
  }

  testWidgets('Settings changes the colors without touching records', (
    tester,
  ) async {
    final db = await open(tester, seed(AppStyle.mintGrid));
    final before = await db.load(now);
    await openTab(tester, 'Settings');
    expect(find.text('Mint grid · Mint and forest'), findsOneWidget);
    await openAppearance(tester);
    final choice = find.byKey(const ValueKey('app-color-navy'));
    await tester.ensureVisible(choice);
    await tester.pumpAndSettle();
    await tester.tap(choice);
    await tester.pumpAndSettle();
    final after = await db.load(now);
    expect(after.color, AppColor.navy);
    expect(after.copy(color: AppColor.mint).toJson(), before.toJson());
    expect(
      MintPalette.of(tester.element(choice))!.background,
      combinations[AppColor.navy]!.light.background,
    );
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(find.text('Mint grid · Navy and pink'), findsOneWidget);
    await openTab(tester, 'Today');
    await tester.tap(mark(Prayer.asar));
    await tester.pumpAndSettle();
    expect((await db.load(now)).color, AppColor.navy);
    await close(tester, db);
  });

  for (final style in AppStyle.values) {
    testWidgets('${style.name} shows an icon on every tab', (tester) async {
      final db = await open(tester, seed(style));
      for (final (i, icon) in AppNavigationBar.icons.indexed) {
        final open = i == 0;
        expect(
          find.byIcon(open ? AppNavigationBar.selectedIcons[i] : icon),
          findsWidgets,
        );
      }
      await close(tester, db);
    });
  }
}
