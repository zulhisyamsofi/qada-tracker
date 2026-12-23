import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/backup.dart';
import 'package:qada_tracker/backup_status.dart';
import 'package:qada_tracker/controller.dart';
import 'package:qada_tracker/database.dart';
import 'package:qada_tracker/main.dart';
import 'package:qada_tracker/model.dart';
import 'backup_widget_test.dart' show FakeBackupFiles;
import 'support/prayer_times.dart';
import 'themes_test.dart' show mintFonts;
import 'theme_ui_test.dart' show fonts, capture, captureKey;

final now = DateTime(2026, 11, 14, 23);

class MemoryStatusStore extends BackupStatusStore {
  MemoryStatusStore([this.value]);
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
  final reminder = find.byKey(const ValueKey('backup-reminder'));

  test('reminder timing', () {
    DateTime ago(int days) => DateTime(now.year, now.month, now.day - days);
    const never = BackupStatus();
    expect(never.due(Journal(startDate: ago(90)), now), isFalse);
    expect(never.due(journal(13), now), isFalse);
    expect(never.due(journal(14), now), isTrue);
    expect(BackupStatus(lastExport: ago(29)).due(journal(90), now), isFalse);
    expect(BackupStatus(lastExport: ago(30)).due(journal(90), now), isTrue);
    // A clock moved backwards must not ask for another export.
    expect(BackupStatus(lastExport: ago(-5)).due(journal(90), now), isFalse);
    expect(BackupStatus(remindAfter: ago(-1)).due(journal(90), now), isFalse);
    expect(BackupStatus(remindAfter: ago(0)).due(journal(90), now), isTrue);
  });

  test('damaged status is treated as never exported', () {
    for (final source in [null, '', '[]', '{"lastExport":4}', '{']) {
      expect(BackupStatus.decode(source).lastExport, isNull);
    }
    final saved = BackupStatus(lastExport: now, remindAfter: now);
    expect(BackupStatus.decode(saved.encode()).lastExport, now);
    expect(BackupStatus.decode(saved.encode()).remindAfter, now);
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
    MemoryStatusStore store,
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
          backupStatusStoreProvider.overrideWithValue(store),
        ],
        child: RepaintBoundary(key: captureKey, child: const QadaApp()),
      ),
    );
    await tester.pumpAndSettle();
    return db;
  }

  for (final style in AppStyle.values) {
    for (final language in AppLanguage.values) {
      testWidgets('reminder exports from Today: $style $language', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final store = MemoryStatusStore();
        final files = FakeBackupFiles();
        final db = await pump(
          tester,
          journal(20, style: style).copy(language: language),
          store,
          files,
        );
        expect(reminder, findsOneWidget);
        await capture(tester, 'backup-reminder-${style.name}-${language.name}');
        final export = find.descendant(
          of: reminder,
          matching: find.text(
            language == AppLanguage.ms ? 'Eksport' : 'Export',
          ),
        );
        await tester.ensureVisible(export);
        await tester.pumpAndSettle();
        await tester.tap(export);
        await tester.pumpAndSettle();
        expect(files.exported, isNotNull);
        expect(BackupStatus.decode(store.value).lastExport, now);
        expect(reminder, findsNothing);
        await tester.pumpWidget(const SizedBox());
        await db.close();
      });
    }
  }

  testWidgets('Today with the reminder at a common phone size', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await pump(
      tester,
      journal(20),
      MemoryStatusStore(),
      FakeBackupFiles(),
    );
    expect(reminder.hitTestable(), findsOneWidget);
    await capture(tester, 'backup-reminder-phone');
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('Later hides the reminder even if it cannot be saved', (
    tester,
  ) async {
    final store = MemoryStatusStore()..broken = true;
    final db = await pump(tester, journal(20), store, FakeBackupFiles());
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(reminder, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('Settings shows the last export and a restore stays quiet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryStatusStore(
      BackupStatus(lastExport: DateTime(2026, 11, 2)).encode(),
    );
    final files = FakeBackupFiles()..contents = journal(300).export();
    final db = await pump(tester, journal(20), store, files);
    expect(reminder, findsNothing);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Restore backup'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Last exported 2 Nov 2026'), findsOneWidget);
    await tester.ensureVisible(find.text('Restore backup'));
    await tester.pumpAndSettle();
    await capture(tester, 'backup-settings');
    await tester.tap(find.text('Restore backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace and restore'));
    await tester.pumpAndSettle();
    final status = BackupStatus.decode(store.value);
    expect(status.lastExport, DateTime(2026, 11, 2));
    expect(status.remindAfter, DateTime(2026, 11, 28));
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
