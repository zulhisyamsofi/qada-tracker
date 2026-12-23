import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qada_tracker/controller.dart';
import 'package:qada_tracker/database.dart';
import 'package:qada_tracker/model.dart';
import 'package:qada_tracker/prayer_recording_policy.dart';
import 'package:qada_tracker/prayer_times_models.dart';
import 'package:timezone/timezone.dart' as tz;

PrayerCalendar sampleCalendar() => PrayerCalendar(
  sourceKey: malaysiaPlaces.first.key,
  timezone: 'UTC',
  fetchedAt: DateTime.utc(2026, 11, 13),
  entries: [
    for (final day in [12, 13, 14])
      for (final p in Prayer.values)
        PrayerTime(
          prayer: p.name,
          at: DateTime.utc(2026, 11, day, [5, 13, 16, 19, 20][p.index]),
          date: '2026-11-$day',
          time: '${[5, 13, 16, 19, 20][p.index].toString().padLeft(2, '0')}:00',
        ),
  ],
);

void main() {
  final day = DateTime(2026, 11, 13);
  final journal = Journal(startDate: DateTime(2026, 11, 12));
  final calendar = sampleCalendar();
  final performed = journal.setStatuses(day, {
    Prayer.asar: PrayerStatus.performed,
  }, day);
  test(
    'performed is blocked before start, allowed exactly at start and after',
    () {
      expect(
        () => PrayerRecordingPolicy.validate(
          journal,
          performed,
          calendar,
          DateTime.utc(2026, 11, 13, 15, 59, 59, 999),
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Asar starts at 4:00 PM'),
          ),
        ),
      );
      PrayerRecordingPolicy.validate(
        journal,
        performed,
        calendar,
        DateTime.utc(2026, 11, 13, 16),
      );
      PrayerRecordingPolicy.validate(
        journal,
        performed,
        calendar,
        DateTime.utc(2026, 11, 13, 16, 0, 1),
      );
    },
  );
  test('new misses are blocked until the next prayer, including after Done', () {
    final missed = journal.setStatuses(day, {
      Prayer.asar: PrayerStatus.missed,
    }, day);
    for (final original in [journal, performed]) {
      expect(
        () => PrayerRecordingPolicy.validate(
          original,
          missed,
          calendar,
          DateTime.utc(2026, 11, 13, 18, 59, 59, 999),
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'The Asar prayer window is still open. Maghrib starts at 7:00 PM (UTC).',
          ),
        ),
      );
      for (final now in [
        DateTime.utc(2026, 11, 13, 19),
        DateTime.utc(2026, 11, 13, 20),
      ]) {
        PrayerRecordingPolicy.validate(original, missed, calendar, now);
      }
    }
  });
  test(
    'existing misses can be kept or cleared without a timetable; reopening qada is guarded',
    () {
      final missed = journal.setStatuses(day, {
        Prayer.asar: PrayerStatus.missed,
      }, day);
      PrayerRecordingPolicy.validate(
        missed,
        missed.copy(theme: AppTheme.dark),
        null,
        day,
      );
      PrayerRecordingPolicy.validate(missed, journal, null, day);
      final completed = missed.completeMiss(day, Prayer.asar, day, 'linked');
      expect(
        () => PrayerRecordingPolicy.validate(
          completed,
          completed.undo('linked'),
          calendar,
          day,
        ),
        throwsStateError,
      );
      PrayerRecordingPolicy.validate(
        completed,
        completed.undo('linked'),
        calendar,
        DateTime.utc(2026, 11, 13, 19),
      );
      PrayerRecordingPolicy.validate(
        completed,
        completed.undo('linked').setStatuses(day, {
          Prayer.asar: PrayerStatus.unrecorded,
        }, day),
        null,
        day,
      );
    },
  );
  test(
    'missing, wrong-place and wrong-date timetables do not block a mark',
    () {
      final wrong = PrayerCalendar(
        sourceKey: malaysiaPlaces.last.key,
        timezone: 'UTC',
        fetchedAt: day,
        entries: calendar.entries,
      );
      final old = PrayerCalendar(
        sourceKey: calendar.sourceKey,
        timezone: 'UTC',
        fetchedAt: day,
        entries: calendar.entries.where((e) => e.date != dateKey(day)).toList(),
      );
      for (final saved in [null, wrong, old]) {
        for (final status in [PrayerStatus.performed, PrayerStatus.missed]) {
          PrayerRecordingPolicy.validate(
            journal,
            journal.setStatuses(day, {Prayer.asar: status}, day),
            saved,
            DateTime(2026, 11, 13, 17),
          );
        }
      }
    },
  );
  test('Isyak cannot be missed on its own day, even without a timetable', () {
    final evening = DateTime(2026, 11, 13, 23);
    final missed = journal.setStatuses(day, {
      Prayer.isyak: PrayerStatus.missed,
    }, evening);
    expect(
      () => PrayerRecordingPolicy.validate(journal, missed, null, evening),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          'The Isyak prayer window is still open. '
              'You can mark it missed once Subuh starts tomorrow.',
        ),
      ),
    );
    PrayerRecordingPolicy.validate(
      journal,
      missed,
      null,
      DateTime(2026, 11, 14, 7),
    );
  });
  test('a known start still blocks an early miss when sunrise is unknown', () {
    // sampleCalendar has no sunrise, like timetables saved by older versions.
    final missed = journal.setStatuses(day, {
      Prayer.subuh: PrayerStatus.missed,
    }, day);
    expect(
      () => PrayerRecordingPolicy.validate(
        journal,
        missed,
        calendar,
        DateTime.utc(2026, 11, 13, 4),
      ),
      throwsStateError,
    );
    PrayerRecordingPolicy.validate(
      journal,
      missed,
      calendar,
      DateTime.utc(2026, 11, 13, 8),
    );
  });
  test(
    'past records, clearing marks and existing confirmations remain editable',
    () {
      PrayerRecordingPolicy.validate(
        journal,
        journal.setStatuses(DateTime(2026, 11, 12), {
          Prayer.isyak: PrayerStatus.performed,
        }, day),
        null,
        day,
      );
      PrayerRecordingPolicy.validate(
        journal,
        journal.setStatuses(DateTime(2026, 11, 12), {
          Prayer.asar: PrayerStatus.missed,
        }, day),
        null,
        day,
      );
      PrayerRecordingPolicy.validate(
        performed,
        performed.copy(theme: AppTheme.dark),
        null,
        day,
      );
      PrayerRecordingPolicy.validate(
        performed,
        performed.setStatuses(day, {Prayer.asar: PrayerStatus.unrecorded}, day),
        null,
        day,
      );
    },
  );
  test(
    'journal date, rather than the timetable current date, selects the slot',
    () {
      final phoneNow = tz.TZDateTime(
        tz.getLocation('America/New_York'),
        2026,
        11,
        12,
        23,
        30,
      );
      expect(calendar.dateAt(phoneNow), '2026-11-13');
      final target = PrayerRecordingPolicy.timeFor(
        calendar,
        calendar.sourceKey,
        phoneNow,
        Prayer.isyak,
      )!;
      expect(target.date, '2026-11-12');
      PrayerRecordingPolicy.validate(
        journal,
        journal.setStatuses(dayOnly(phoneNow), {
          Prayer.isyak: PrayerStatus.performed,
        }, phoneNow),
        calendar,
        phoneNow,
      );
    },
  );
  test(
    'queued controller writes are atomic, recheck the clock, and respect cache source',
    () async {
      var now = DateTime.utc(2026, 11, 13, 15);
      final db = JournalDatabase(NativeDatabase.memory());
      await db.save(journal);
      await db.saveCalendar(calendar, now);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      final listener = container.listen(journalProvider, (_, _) {});
      try {
        await container.read(journalProvider.future);
        final c = container.read(journalProvider.notifier);
        await expectLater(
          c.statuses(day, {
            Prayer.subuh: PrayerStatus.performed,
            Prayer.asar: PrayerStatus.performed,
          }),
          throwsStateError,
        );
        expect(
          (await db.load(now)).status(day, Prayer.subuh),
          PrayerStatus.unrecorded,
        );
        await expectLater(
          c.statuses(day, {
            Prayer.subuh: PrayerStatus.missed,
            Prayer.asar: PrayerStatus.missed,
          }),
          throwsStateError,
        );
        expect(
          (await db.load(now)).status(day, Prayer.subuh),
          PrayerStatus.unrecorded,
        );
        expect((await db.load(now)).outstanding, 0);
        now = DateTime.utc(2026, 11, 13, 19);
        await c.statuses(day, {Prayer.asar: PrayerStatus.missed});
        expect((await db.load(now)).balance(Prayer.asar), 1);
        await c.statuses(day, {Prayer.asar: PrayerStatus.performed});
        await c.change(
          (j) => j.copy(
            prayerTimes: j.prayerTimes.copy(place: malaysiaPlaces.last),
          ),
        );
        // The new place has no saved times, so the old place's do not apply.
        await c.statuses(day, {Prayer.isyak: PrayerStatus.performed});
        await c.statuses(DateTime(2026, 11, 12), {
          Prayer.isyak: PrayerStatus.performed,
        });
        await db.customStatement('DELETE FROM prayer_calendar');
        await c.statuses(day, {Prayer.zohor: PrayerStatus.performed});
        expect(
          (await db.load(now)).status(day, Prayer.zohor),
          PrayerStatus.performed,
        );
        // Explicitly confirmed restore keeps historical confirmations intact.
        final restore = journal.setStatuses(day, {
          Prayer.isyak: PrayerStatus.performed,
        }, day);
        await c.restore(restore);
        expect(
          (await db.load(now)).status(day, Prayer.isyak),
          PrayerStatus.performed,
        );
      } finally {
        listener.close();
        container.dispose();
        await db.close();
      }
    },
  );

  for (final status in [PrayerStatus.performed, PrayerStatus.missed]) {
    test(
      'a concurrent calendar refresh revalidates ${status.name} against the new time',
      () async {
        final cutoffPrayer = status == PrayerStatus.performed
            ? Prayer.asar
            : Prayer.maghrib;
        final hour = status == PrayerStatus.performed ? 16 : 19;
        final now = DateTime.utc(2026, 11, 13, hour);
        final refreshedTime = '$hour:30';
        final db = JournalDatabase(NativeDatabase.memory());
        await db.save(journal);
        await db.saveCalendar(calendar, now);
        final refreshed = PrayerCalendar(
          sourceKey: calendar.sourceKey,
          timezone: 'UTC',
          fetchedAt: now,
          entries: calendar.entries
              .map(
                (e) => e.date == dateKey(day) && e.prayer == cutoffPrayer.name
                    ? PrayerTime(
                        prayer: e.prayer,
                        at: DateTime.utc(2026, 11, 13, hour, 30),
                        date: e.date,
                        time: refreshedTime,
                      )
                    : e,
              )
              .toList(),
        );
        final encoded = jsonEncode(refreshed.toJson()).replaceAll("'", "''");
        await db.customStatement(
          '''CREATE TRIGGER refresh_calendar BEFORE UPDATE ON journal
      WHEN json_extract((SELECT document FROM prayer_calendar WHERE id = 1), '\$.fetchedAt') = ${calendar.fetchedAt.millisecondsSinceEpoch}
      BEGIN UPDATE prayer_calendar SET document = '$encoded' WHERE id = 1; SELECT RAISE(IGNORE); END''',
        );
        try {
          await expectLater(
            db.change(
              now,
              (j) => j.setStatuses(day, {Prayer.asar: status}, now),
              validate: (before, after, saved) =>
                  PrayerRecordingPolicy.validate(before, after, saved, now),
            ),
            throwsStateError,
          );
          expect(
            (await db.load(now)).status(day, Prayer.asar),
            PrayerStatus.unrecorded,
          );
          expect(
            PrayerRecordingPolicy.timeFor(
              await db.loadCalendar(),
              calendar.sourceKey,
              day,
              cutoffPrayer,
            )!.time,
            refreshedTime,
          );
        } finally {
          await db.close();
        }
      },
    );
  }
}
