import 'package:drift/backends.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/backup.dart';
import 'package:qada_tracker/controller.dart';
import 'package:qada_tracker/database.dart';
import 'package:qada_tracker/main.dart';
import 'package:qada_tracker/model.dart';
import 'package:qada_tracker/storage/open_native.dart';
import 'package:sqlite3/sqlite3.dart';
import 'support/prayer_times.dart';

class FakeBackupFiles implements BackupFiles {
  String? contents, exported, filename;
  @override
  Future<String?> read() async => contents;
  @override
  Future<bool> write(String filename, String contents) async {
    this.filename = filename;
    exported = contents;
    return true;
  }
}

/// Stands in for JournalChannel.kt.
void answerJournalChannel(Database sqlite, List<String> methods) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(AndroidJournalDelegate.channel, (
    call,
  ) async {
    methods.add(call.method);
    if (call.method == 'open') return 1;
    if (call.method == 'close') return null;
    final sql = call.arguments['sql'] as String;
    final args = (call.arguments['args'] as List).cast<Object?>();
    if (call.method == 'select') {
      final result = sqlite.select(sql, args);
      return {'columns': result.columnNames, 'rows': result.rows};
    }
    sqlite.execute(sql, args);
    return switch (call.method) {
      'update' => sqlite.updatedRows,
      'insert' => sqlite.lastInsertRowId,
      _ => null,
    };
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(
      AndroidJournalDelegate.channel,
      null,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 23, 21);
  final yesterday = DateTime(2026, 12, 22, 23);
  Journal marked() => Journal(
    startDate: DateTime(2026, 12, 20),
  ).setStatuses(now, {Prayer.subuh: PrayerStatus.missed}, now);

  test('an earlier phone date still opens and changes the journal', () async {
    final db = JournalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.save(marked());
    expect((await db.load(yesterday)).toJson(), marked().toJson());
    await db.change(
      yesterday,
      (j) => j.setStatuses(yesterday, {
        Prayer.asar: PrayerStatus.performed,
      }, yesterday),
    );
    final stored = await db.load(yesterday);
    expect(stored.status(yesterday, Prayer.asar), PrayerStatus.performed);
    expect(stored.status(now, Prayer.subuh), PrayerStatus.missed);
  });

  test('qada recorded before the tracking start stays readable', () {
    // Tracking began while the phone's date was ahead.
    final journal = Journal(startDate: now)
        .setStatuses(yesterday, {Prayer.asar: PrayerStatus.missed}, yesterday)
        .completeMiss(yesterday, Prayer.asar, yesterday, 'one');
    expect(Journal.decode(journal.encode()).toJson(), journal.toJson());
  });

  test('restore keeps the replaced journal and can be undone', () async {
    final db = JournalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.load(now);
    await db.restore(marked(), now);
    // An untouched new installation is not worth a safety copy.
    expect(await db.safetyCopy(), isNull);
    final other = Journal(startDate: DateTime(2026, 12, 1));
    await db.restore(other, now);
    final copy = (await db.safetyCopy())!;
    expect(copy.journal.toJson(), marked().toJson());
    expect(copy.savedAt, now);
    await db.restore(copy.journal, now);
    expect((await db.load(now)).toJson(), marked().toJson());
  });

  test('a failed restore changes neither journal nor safety copy', () async {
    final db = JournalDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.save(marked());
    await db.customStatement(
      "CREATE TRIGGER reject BEFORE INSERT ON journal BEGIN SELECT RAISE(ABORT, 'full'); END",
    );
    await expectLater(
      db.restore(Journal(startDate: now), now),
      throwsA(anything),
    );
    expect((await db.load(now)).toJson(), marked().toJson());
    expect(await db.safetyCopy(), isNull);
  });

  test('the database runs through the Android channel', () async {
    final sqlite = sqlite3.openInMemory();
    addTearDown(sqlite.dispose);
    final methods = <String>[];
    answerJournalChannel(sqlite, methods);
    // Version 2 is what v1.38.2 left on phones.
    sqlite.execute(
      'CREATE TABLE journal (id INTEGER PRIMARY KEY CHECK (id = 1), document TEXT NOT NULL)',
    );
    sqlite.execute(
      'CREATE TABLE prayer_calendar (id INTEGER PRIMARY KEY CHECK (id = 1), document TEXT NOT NULL)',
    );
    sqlite.execute('INSERT INTO journal VALUES (1, ?)', [marked().export()]);
    sqlite.execute('PRAGMA user_version = 2');
    final db = JournalDatabase(await openExecutor() as DelegatedDatabase);
    expect((await db.load(now)).toJson(), marked().toJson());
    expect(sqlite.userVersion, 3);
    await db.change(
      now,
      (j) => j.setStatuses(now, {Prayer.asar: PrayerStatus.performed}, now),
    );
    await db.restore(Journal(startDate: now), now);
    expect(
      (await db.safetyCopy())!.journal.status(now, Prayer.asar),
      PrayerStatus.performed,
    );
    await db.close();
    expect(methods.last, 'close');
  });

  Future<(JournalDatabase, FakeBackupFiles)> pump(WidgetTester tester) async {
    final db = JournalDatabase(NativeDatabase.memory());
    await db.save(marked());
    final files = FakeBackupFiles();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fakePrayerTimes,
          databaseProvider.overrideWith((ref) async => db),
          clockProvider.overrideWithValue(() => now),
          backupFilesProvider.overrideWithValue(files),
        ],
        child: const QadaApp(),
      ),
    );
    await tester.pumpAndSettle();
    return (db, files);
  }

  testWidgets('an unreadable journal can be saved and replaced', (
    tester,
  ) async {
    final (db, files) = await pump(tester);
    await db.customStatement("UPDATE journal SET document = '{damaged'");
    final container = ProviderScope.containerOf(
      tester.element(find.byType(JournalHome)),
    );
    container.invalidate(journalProvider);
    // Riverpod retries a failed read before it reports the error.
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unable to open your journal'), findsOneWidget);
    await tester.tap(find.text('Save a copy'));
    await tester.pumpAndSettle();
    expect(files.exported, '{damaged');
    expect(files.filename, 'qada-recovery-2026-12-23.json');
    files.contents = marked().export();
    await tester.tap(find.text('Restore backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace and restore'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unable to open your journal'), findsNothing);
    expect((await db.load(now)).toJson(), marked().toJson());
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('Settings undoes the last restore', (tester) async {
    final (db, files) = await pump(tester);
    files.contents = Journal(startDate: DateTime(2026, 12, 1)).export();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    expect(find.text('Undo last restore'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Restore backup'),
      180,
      scrollable: scrollable,
    );
    await tester.ensureVisible(find.text('Restore backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Replace and restore'));
    await tester.pumpAndSettle();
    expect((await db.load(now)).records, isEmpty);
    await tester.ensureVisible(find.text('Undo last restore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo last restore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bring back'));
    await tester.pumpAndSettle();
    expect((await db.load(now)).toJson(), marked().toJson());
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
