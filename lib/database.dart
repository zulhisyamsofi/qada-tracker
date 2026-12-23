import 'dart:convert';
import 'prayer_times_models.dart';
import 'package:drift/drift.dart';
import 'storage/open_native.dart'
    if (dart.library.js_interop) 'storage/open_web.dart'
    as storage;
import 'model.dart';

typedef SafetyCopy = ({DateTime savedAt, Journal journal});

// One versioned journal document is committed atomically. The domain model
// validates the entire document before any write, including backup restores.
class JournalDatabase extends GeneratedDatabase {
  JournalDatabase(super.executor);
  static Future<JournalDatabase> open({bool demo = false}) async {
    return JournalDatabase(await storage.openExecutor(demo: demo));
  }

  @override
  int get schemaVersion => 3;
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => const [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    // A select, because Android refuses to run a row-returning PRAGMA otherwise.
    beforeOpen: (_) => customSelect('PRAGMA busy_timeout = 3000').get(),
    onCreate: (_) async {
      await customStatement(
        'CREATE TABLE journal (id INTEGER PRIMARY KEY CHECK (id = 1), document TEXT NOT NULL)',
      );
      await _createCalendar();
      await _createSafetyCopy();
    },
    onUpgrade: (_, from, to) async {
      if (from < 2) await _createCalendar();
      if (from < 3) await _createSafetyCopy();
    },
  );
  Future<void> _createCalendar() => customStatement(
    'CREATE TABLE prayer_calendar (id INTEGER PRIMARY KEY CHECK (id = 1), document TEXT NOT NULL)',
  );

  /// The journal replaced by the latest restore, so that it can be undone.
  Future<void> _createSafetyCopy() => customStatement(
    'CREATE TABLE journal_safety_copy (id INTEGER PRIMARY KEY CHECK (id = 1), saved_at TEXT NOT NULL, document TEXT NOT NULL)',
  );

  Future<PrayerCalendar?> loadCalendar() async {
    final row = await customSelect(
      'SELECT document FROM prayer_calendar WHERE id = 1',
    ).getSingleOrNull();
    if (row == null) return null;
    return _decodeCalendar(row.read<String>('document'));
  }

  PrayerCalendar? _decodeCalendar(String? document) {
    if (document == null) return null;
    try {
      return PrayerCalendar.fromJson(
        jsonDecode(document) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> saveCalendar(PrayerCalendar calendar, DateTime now) =>
      transaction(() async {
        final current = await load(now);
        if (current.prayerTimes.place.key != calendar.sourceKey) return false;
        await customStatement(
          'INSERT OR REPLACE INTO prayer_calendar(id, document) VALUES (1, ?)',
          [jsonEncode(calendar.toJson())],
        );
        return true;
      });

  Future<Journal> load(DateTime now) async {
    final row = await customSelect(
      'SELECT document FROM journal WHERE id = 1',
    ).getSingleOrNull();
    if (row != null) return Journal.decode(row.read<String>('document'));
    final initial = Journal(
      startDate: dayOnly(now),
      walkthroughSeen: false,
      style: AppStyle.mintGrid,
    );
    // Another connection (the home widget) may initialize/read concurrently.
    await customStatement(
      'INSERT OR IGNORE INTO journal(id, document) VALUES(1, ?)',
      [initial.encode()],
    );
    return load(now);
  }

  /// Rebase each mutation on disk and compare-and-swap the complete document.
  /// Android widgets use a separate SQLite connection, so a cached UI snapshot
  /// must never overwrite a more recent tap. No read transaction is held while
  /// waiting for the native writer; a conflict retries the domain operation.
  Future<Journal> change(
    DateTime now,
    Journal Function(Journal) update, {
    void Function(Journal before, Journal after, PrayerCalendar? calendar)?
    validate,
  }) async {
    await load(now);
    for (var attempt = 0; attempt < 20; attempt++) {
      final row = await customSelect(
        'SELECT document, (SELECT document FROM prayer_calendar WHERE id = 1) AS calendar_document FROM journal WHERE id = 1',
      ).getSingle();
      final previous = row.read<String>('document');
      final calendarDocument = row.readNullable<String>('calendar_document');
      final current = Journal.decode(previous);
      final next = update(current).checked();
      validate?.call(current, next, _decodeCalendar(calendarDocument));
      final changed = await customUpdate(
        'UPDATE journal SET document = ? WHERE id = 1 AND document = ? AND (SELECT document FROM prayer_calendar WHERE id = 1) IS ?',
        variables: [
          Variable(next.encode()),
          Variable(previous),
          Variable<String>(calendarDocument),
        ],
      );
      if (changed == 1) return next;
    }
    throw StateError('Your journal changed. Please try again.');
  }

  /// The stored text, also when it cannot be read as a journal.
  Future<String?> rawJournal() async => (await customSelect(
    'SELECT document FROM journal WHERE id = 1',
  ).getSingleOrNull())?.read<String>('document');

  /// Replaces the journal without reading it first, so that a backup can also
  /// rescue an unreadable one. The replaced journal becomes the safety copy.
  Future<Journal> restore(
    Journal journal,
    DateTime now,
  ) => transaction(() async {
    final next = journal.checked();
    final previous = await rawJournal();
    if (previous != null && _worthKeeping(previous)) {
      await customStatement(
        'INSERT OR REPLACE INTO journal_safety_copy(id, saved_at, document) VALUES (1, ?, ?)',
        [now.toIso8601String(), previous],
      );
    }
    await customStatement(
      'INSERT OR REPLACE INTO journal(id, document) VALUES (1, ?)',
      [next.encode()],
    );
    return next;
  });

  // Restoring into a new installation must not replace a useful safety copy
  // with an empty journal.
  static bool _worthKeeping(String document) {
    try {
      final journal = Journal.decode(document);
      return journal.records.isNotEmpty ||
          journal.replacements.isNotEmpty ||
          journal.trackingPauses.isNotEmpty ||
          journal.starting.values.any((count) => count > 0);
    } on FormatException {
      return true;
    }
  }

  /// Null when nothing was replaced, or when the replaced journal is unreadable.
  Future<SafetyCopy?> safetyCopy() async {
    final row = await customSelect(
      'SELECT saved_at, document FROM journal_safety_copy WHERE id = 1',
    ).getSingleOrNull();
    if (row == null) return null;
    try {
      return (
        savedAt: DateTime.parse(row.read<String>('saved_at')),
        journal: Journal.decode(row.read<String>('document')),
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> save(Journal journal) => transaction(() async {
    await customStatement(
      'INSERT INTO journal(id, document) VALUES(1, ?) ON CONFLICT(id) DO UPDATE SET document = excluded.document',
      [journal.encode()],
    );
  });
}
