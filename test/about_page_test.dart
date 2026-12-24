import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/about_page.dart';
import 'package:qada_tracker/localization.dart';
import 'package:qada_tracker/model.dart';
import 'package:qada_tracker/ui/app_theme.dart';
import 'theme_ui_test.dart' show capture;
import 'themes_test.dart' show close, mintFonts, open, openTab, seed;

void main() {
  setUpAll(() async {
    await mintFonts();
    addFontLicenses();
  });
  // Cached license texts belong to the clock of the test that loaded them.
  setUp(rootBundle.clear);

  test('every line of the About page has a Malay version', () {
    for (final (title, paragraphs) in AboutPage.sections) {
      for (final text in [title, ...paragraphs]) {
        expect(malay[text], isNotNull, reason: text);
      }
    }
  });

  for (final (name, style, theme, language, size, scale) in [
    ('en', AppStyle.mintGrid, AppTheme.light, AppLanguage.en, 390, 1.0),
    ('ms', AppStyle.mintGrid, AppTheme.light, AppLanguage.ms, 390, 1.0),
    ('ring', AppStyle.ring, AppTheme.dark, AppLanguage.en, 390, 1.0),
    ('original', AppStyle.original, AppTheme.light, AppLanguage.en, 390, 1.0),
    ('large', AppStyle.mintGrid, AppTheme.dark, AppLanguage.ms, 320, 2.0),
  ]) {
    testWidgets('About opens from Settings: $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final db = await open(
        tester,
        seed(
          style,
          theme: theme,
        ).copy(color: AppColor.mint, language: language),
        size: Size(size.toDouble(), size == 390 ? 844 : 640),
      );
      final ms = language == AppLanguage.ms;
      await openTab(tester, ms ? 'Tetapan' : 'Settings');
      final row = find.text(ms ? 'Perihal' : 'About');
      await tester.scrollUntilVisible(
        row,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await capture(tester, 'about-row-$name');
      await tester.tap(row);
      await tester.pumpAndSettle();
      await capture(tester, 'about-top-$name');
      final licenses = find.byKey(const ValueKey('open-licenses'));
      final page = find.descendant(
        of: find.byKey(const ValueKey('about-page')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(licenses, 250, scrollable: page.first);
      await tester.pumpAndSettle();
      await capture(tester, 'about-end-$name');
      await tester.tap(licenses);
      await tester.pump();
      // License texts are read from real files, outside the fake clock.
      for (var i = 0; i < 50 && find.text('Nunito').evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('Host Grotesk'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'about-licenses-$name');
      await close(tester, db);
    });
  }
}
