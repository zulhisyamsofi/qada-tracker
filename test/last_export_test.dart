import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/backup.dart';
import 'package:qada_tracker/last_export.dart';
import 'package:qada_tracker/controller.dart';
import 'package:qada_tracker/database.dart';
import 'package:qada_tracker/main.dart';
import 'package:qada_tracker/model.dart';
import 'backup_widget_test.dart' show FakeBackupFiles;
import 'support/prayer_times.dart';
import 'themes_test.dart' show mintFonts;
import 'theme_ui_test.dart' show fonts, capture, captureKey;

final now = DateTime(2026, 11, 14, 23);

class MemoryStore extends LastExportStore {
  MemoryStore([this.value]);
  String? value;
  bool broken = false;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String next) async {
    if (broken) throw const FileSystemException('full');
    value = next;
  }
}

Journal journal(int days, {AppStyle style = AppStyle.mintGrid}) {
  final start = DateTime(now.year, now.month, now.day - days);
  return Journal(
    startDate: start,
    style: style,
  ).setStatuses(start, {Prayer.subuh: PrayerStatus.performed}, now);
}

void main() {
  setUpAll(() async {
    await fonts();
    await mintFonts();
  });
  test('Android backs up the journal file and nothing else', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('android:allowBackup="true"'));
    final database = RegExp(r'File\(context\.filesDir, "([^"]+)"\)').firstMatch(
      File(
        'android/app/src/main/kotlin/com/personal/qada_tracker/JournalFile.kt',
      ).readAsStringSync(),
    )![1]!;
    for (final (file, sections) in [
      ('data_extraction_rules', 2),
      ('backup_rules', 1),
    ]) {
      expect(manifest, contains('@xml/$file'));
      final paths = RegExp(r'<include domain="file" path="([^"]+)"')
          .allMatches(
            File('android/app/src/main/res/xml/$file.xml').readAsStringSync(),
          )
          .map((m) => m[1]!)
          .toList();
      expect(paths.where((p) => p == database), hasLength(sections));
      expect(paths.every((p) => p.startsWith(database)), isTrue);
    }
  });

  Future<JournalDatabase> pump(
    WidgetTester tester,
    Journal initial,
    MemoryStore store,
    FakeBackupFiles files,
  ) async {
    final db = JournalDatabase(NativeDatabase.memory());
    await db.save(initial);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fakePrayerTimes,
          databaseProvider.overrideWith((ref) async => db),
          clockProvider.overrideWithValue(() => now),
          backupFilesProvider.overrideWithValue(files),
          lastExportStoreProvider.overrideWithValue(store),
        ],
        child: RepaintBoundary(key: captureKey, child: const QadaApp()),
      ),
    );
    await tester.pumpAndSettle();
    return db;
  }

  Future<void> showBackups(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Restore backup'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Restore backup'));
    await tester.pumpAndSettle();
  }

  testWidgets('Settings shows the last export; a restore keeps the date', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryStore(DateTime(2026, 9, 2).toIso8601String());
    final files = FakeBackupFiles()..contents = journal(300).export();
    final db = await pump(tester, journal(90), store, files);
    // Today stays free of backup prompts, however old the last export is.
    expect(find.textContaining('backup'), findsNothing);
    await showBackups(tester);
    expect(find.text('Last exported 2 Sep 2026'), findsOneWidget);
    await capture(tester, 'backup-settings');
    await tester.tap(find.text('Restore backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace and restore'));
    await tester.pumpAndSettle();
    expect(store.value, DateTime(2026, 9, 2).toIso8601String());
    await tester.tap(find.text('Export backup'));
    await tester.pumpAndSettle();
    expect(store.value, now.toIso8601String());
    expect(find.text('Last exported 14 Nov 2026'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('an unreadable or unsaved date never blocks an export', (
    tester,
  ) async {
    final store = MemoryStore('damaged')..broken = true;
    final files = FakeBackupFiles();
    final db = await pump(tester, journal(90), store, files);
    await showBackups(tester);
    expect(
      find.text('Save a copy of your journal and settings.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Export backup'));
    await tester.pumpAndSettle();
    expect(files.exported, isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
