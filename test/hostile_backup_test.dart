import 'dart:convert';
import 'dart:math';
import 'package:drift/native.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/backup.dart';
import 'package:qada_tracker/controller.dart';
import 'package:qada_tracker/database.dart';
import 'package:qada_tracker/main.dart';
import 'package:qada_tracker/model.dart';
import 'support/prayer_times.dart';

class FakeBackupFiles implements BackupFiles {
  String contents = '';
  @override
  Future<String?> read() async => contents;
  @override
  Future<bool> write(String filename, String contents) async => true;
}

class FakePicker extends FilePicker {
  FakePicker(this.size, this.content);
  final int size;
  final Stream<List<int>> content;
  bool? loadedWhole;
  int cleared = 0;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
    bool cancelUploadOnWindowBlur = true,
  }) async {
    loadedWhole = withData;
    return FilePickerResult([
      PlatformFile(name: 'backup.json', size: size, readStream: content),
    ]);
  }

  @override
  Future<bool?> clearTemporaryFiles() async {
    cleared++;
    return true;
  }
}

final now = DateTime(2026, 12, 26, 21);

Map<String, dynamic> backup() =>
    jsonDecode(Journal(startDate: DateTime(2026, 12, 20)).export())
        as Map<String, dynamic>;

/// The largest file a restore accepts: every day since 1900 and every limit.
String heaviestBackup() {
  final root = backup()..['startDate'] = '1900-01-01';
  root['trackingPauses'] = [
    for (var i = 0; i < Journal.maxBackupPauses; i++)
      {
        'id': '$i',
        'from': '2200-01-01',
        'through': '2200-01-01',
        'fromPrayer': 0,
        'throughPrayer': 4,
      },
  ];
  final records = root['records'] as Map<String, dynamic>;
  final replacements = root['replacements'] as List;
  for (var day = DateTime(1900); day.isBefore(now); day = nextDay(day)) {
    records[dateKey(day)] = {'subuh': 'missed'};
    replacements.add({
      'id': dateKey(day),
      'prayer': 'subuh',
      'quantity': 1,
      'completedAt': '2026-12-26T10:00:00',
      'missedDate': dateKey(day),
    });
  }
  return jsonEncode(root);
}

void main() {
  test('pauses and pending counts match a plain search', () {
    final random = Random(3);
    for (var round = 0; round < 60; round++) {
      final start = DateTime(2026, 11, 1 + random.nextInt(20));
      DateTime near() => DateTime(2026, 10, 20 + random.nextInt(75));
      final pauses = <TrackingPause>[
        for (var i = 0; i < random.nextInt(6); i++)
          () {
            final from = near();
            return TrackingPause(
              id: '$i',
              from: from,
              through: i == 0 && random.nextBool()
                  ? null
                  : from.add(Duration(days: 1 + random.nextInt(9), hours: 2)),
              fromPrayer: random.nextInt(5),
              throughPrayer: random.nextInt(5),
            );
          }(),
      ];
      final records = {
        for (var i = 0; i < 25; i++)
          dateKey(near()): {
            for (final p in Prayer.values)
              if (random.nextBool()) p: PrayerStatus.values[random.nextInt(4)],
          },
      };
      final linked = <String>{};
      final journal = Journal(
        startDate: start,
        records: records,
        trackingPauses: pauses,
        replacements: [
          for (final row in records.entries)
            for (final mark in row.value.entries)
              if (mark.value == PrayerStatus.missed &&
                  random.nextBool() &&
                  linked.add('${row.key}/${mark.key.name}'))
                QadaEntry(
                  id: '${row.key}/${mark.key.name}',
                  prayer: mark.key,
                  quantity: 1,
                  completedAt: DateTime(2027, 3),
                  missedDate: parseDay(row.key),
                ),
        ],
      );
      for (var day = DateTime(2026, 10); day.year < 2027; day = nextDay(day)) {
        for (final p in Prayer.values) {
          expect(
            journal.status(day, p),
            records[dateKey(day)]?[p] ??
                (pauses.any((pause) => pause.contains(day, p))
                    ? PrayerStatus.exempt
                    : PrayerStatus.unrecorded),
          );
          expect(
            journal.replacementFor(day, p) != null,
            linked.contains('${dateKey(day)}/${p.name}'),
          );
        }
      }
      final expected = {
        for (final day in journal.days(now))
          if (day.isBefore(dayOnly(now)))
            day: Prayer.values
                .where(
                  (p) =>
                      journal.status(day, p) == PrayerStatus.missed &&
                      !linked.contains('${dateKey(day)}/${p.name}'),
                )
                .length,
      }..removeWhere((_, count) => count == 0);
      expect(journal.pendingPrayerCounts(now), expected);
      expect(
        journal.pendingPrayerCounts(now).keys.toList(),
        expected.keys.toList(),
      );
    }
  });

  test('a backup beyond the limits is refused', () {
    final root = backup();
    root['trackingPauses'] = [
      for (var i = 0; i <= Journal.maxBackupPauses; i++)
        {'id': '$i', 'from': '2026-01-01', 'through': '2026-01-02'},
    ];
    final source = jsonEncode(root);
    expect(
      () => Journal.decodeBackup(source),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('more entries'),
        ),
      ),
    );
    // A journal that is already saved must still open.
    expect(
      Journal.decode(source).trackingPauses,
      hasLength(Journal.maxBackupPauses + 1),
    );
  });

  test('a journal with UTC times opens in every time zone', () {
    final root = backup();
    root['records'] = {
      '1900-01-01': {'subuh': 'missed'},
      '2026-12-20': {'subuh': 'missed'},
    };
    root['replacements'] = [
      // Already 20 December in Malaysia, still 19 December in UTC.
      {
        'id': 'a',
        'prayer': 'subuh',
        'quantity': 1,
        'completedAt': '2026-12-19T17:00:00.000Z',
        'missedDate': '2026-12-20',
      },
      {
        'id': 'b',
        'prayer': 'subuh',
        'quantity': 1,
        'completedAt': '1900-01-01T00:00:00.000Z',
        'missedDate': '1900-01-01',
      },
    ];
    expect(Journal.decode(jsonEncode(root)).replacements, hasLength(2));
    (root['replacements'] as List).first['completedAt'] =
        '2026-12-19T09:00:00.000Z';
    expect(() => Journal.decode(jsonEncode(root)), throwsFormatException);
  });

  group('choosing a file', () {
    late FilePicker original;
    var known = false;
    setUp(() {
      try {
        original = FilePicker.platform;
        known = true;
      } catch (_) {}
    });
    tearDown(() {
      if (known) FilePicker.platform = original;
    });

    test('reads in parts and deletes the picked copy', () async {
      final picker = FakePicker(
        4,
        Stream.fromIterable([
          [0x7b, 0x22],
          [0xc3],
          [0xa9, 0x22],
        ]),
      );
      FilePicker.platform = picker;
      expect(await DocumentBackupFiles().read(), '{"é"');
      expect(picker.loadedWhole, isFalse);
      expect(picker.cleared, 1);
    });

    test('refuses a large file without reading it', () async {
      final picker = FakePicker(
        maxBackupBytes + 1,
        Stream.fromFuture(Future.error(StateError('was read'))),
      );
      FilePicker.platform = picker;
      await expectLater(DocumentBackupFiles().read(), throwsFormatException);
      expect(picker.cleared, 1);
    });

    test('stops when a file is larger than it claims', () async {
      var parts = 0;
      Stream<List<int>> endless() async* {
        while (true) {
          parts++;
          yield List.filled(1024 * 1024, 32);
        }
      }

      await expectLater(readBackup(10, endless()), throwsFormatException);
      expect(parts, 11);
    });

    test('text that is not UTF-8 gets the same message', () async {
      await expectLater(
        readBackup(2, Stream.value([0xff, 0xfe])),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            startsWith('Choose a readable backup'),
          ),
        ),
      );
    });
  });

  Future<void> open(
    WidgetTester tester,
    JournalDatabase db,
    BackupFiles files,
  ) async {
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
  }

  testWidgets('a rejected file gets a plain message and changes nothing', (
    tester,
  ) async {
    final db = JournalDatabase(NativeDatabase.memory());
    final files = FakeBackupFiles();
    await db.save(Journal(startDate: DateTime(2026, 12, 20)));
    final before = await db.rawJournal();
    await open(tester, db, files);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Restore backup'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    for (final contents in ['<script>', '{"version":3}', '[]']) {
      files.contents = contents;
      await tester.ensureVisible(find.text('Restore backup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore backup'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Exception'), findsNothing);
      expect(
        find.text(
          contents == '[]'
              ? 'Unsupported backup version.'
              : 'This file is not a valid Qada Tracker backup. Your records were not changed.',
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
    expect(await db.rawJournal(), before);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  for (final style in AppStyle.values) {
    testWidgets('the heaviest accepted backup keeps ${style.name} usable', (
      tester,
    ) async {
      final db = JournalDatabase(NativeDatabase.memory());
      await db.restore(
        Journal.decodeBackup(heaviestBackup()).copy(style: style),
        now,
      );
      final slowest = <String, int>{};
      Future<void> timed(String name, Future<void> Function() step) async {
        final watch = Stopwatch()..start();
        await step();
        slowest[name] = watch.elapsedMilliseconds;
      }

      await timed('open', () => open(tester, db, FakeBackupFiles()));
      for (final tab in ['Qada', 'History', 'Settings', 'Today']) {
        await timed(tab, () async {
          await tester.tap(find.byTooltip(tab).first);
          await tester.pumpAndSettle();
        });
      }
      debugPrint('${style.name}: $slowest ms');
      expect(tester.takeException(), isNull);
      // Before the fix this took minutes. The limit is generous for slow CI.
      expect(slowest.values.reduce(max), lessThan(30000));
      await tester.pumpWidget(const SizedBox());
      await db.close();
    });
  }
}
