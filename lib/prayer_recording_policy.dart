import 'package:intl/intl.dart';

import 'model.dart';
import 'prayer_time_format.dart';
import 'prayer_times_models.dart';

/// A dated journal uses the phone's calendar day. Timetable entries use that
/// same date key, and their absolute instants are compared with the clock.
///
/// The timetable can only reject a mark it proves is too early. When it is
/// missing (service down, offline, new place), the user's own word is accepted.
abstract final class PrayerRecordingPolicy {
  static PrayerTime? timeFor(
    PrayerCalendar? calendar,
    String sourceKey,
    DateTime day,
    Prayer prayer,
  ) {
    if (calendar == null || calendar.sourceKey != sourceKey) return null;
    final entries = calendar.entries.where((e) => e.date == dateKey(day));
    if (entries.length != 5 ||
        entries.map((e) => e.prayer).toSet().length != 5) {
      return null;
    }
    return entries.where((e) => e.prayer == prayer.name).firstOrNull;
  }

  static void validate(
    Journal before,
    Journal after,
    PrayerCalendar? calendar,
    DateTime now,
  ) {
    for (final prayer in Prayer.values) {
      final newLinkedCompletion =
          after.replacementFor(now, prayer) != null &&
          before.replacementFor(now, prayer) == null;
      final newPerformed =
          after.status(now, prayer) == PrayerStatus.performed &&
          before.status(now, prayer) != PrayerStatus.performed;
      if (!newLinkedCompletion && !newPerformed) continue;
      final time = timeFor(calendar, after.prayerTimes.place.key, now, prayer);
      if (time != null && now.isBefore(time.at)) {
        throw StateError(
          '${prayer.label} starts at ${formatPrayerTime(time.time)} (${calendar!.timezone}). '
          'You can mark it performed then.',
        );
      }
    }

    final linkedBefore = _linkedPrayers(before);
    final linkedAfter = _linkedPrayers(after);
    for (final row in after.records.entries) {
      for (final mark in row.value.entries) {
        final prayer = mark.key;
        final slot = (row.key, prayer);
        if (mark.value != PrayerStatus.missed || linkedAfter.contains(slot)) {
          continue;
        }
        if (before.records[row.key]?[prayer] != PrayerStatus.missed ||
            linkedBefore.contains(slot)) {
          _validateMissed(after, calendar, now, parseDay(row.key), prayer);
        }
      }
    }
  }

  static Set<(String, Prayer)> _linkedPrayers(Journal journal) => {
    for (final entry in journal.replacements)
      if (entry.missedDate != null) (dateKey(entry.missedDate!), entry.prayer),
  };

  static void _validateMissed(
    Journal journal,
    PrayerCalendar? calendar,
    DateTime now,
    DateTime day,
    Prayer prayer,
  ) {
    final overnight = prayer == Prayer.isyak;
    final cutoffDay = overnight ? nextDay(day) : day;
    final nextPrayer = overnight
        ? Prayer.subuh
        : Prayer.values[prayer.index + 1];
    final place = journal.prayerTimes.place;
    final next = timeFor(calendar, place.key, cutoffDay, nextPrayer);
    final isSubuh = prayer == Prayer.subuh;
    final sunrise = isSubuh
        ? timeFor(calendar, place.key, day, prayer)?.sunriseAt
        : null;
    // An older timetable can still confirm that Subuh has ended once Zohor begins.
    if (isSubuh && sunrise == null && next != null && !now.isBefore(next.at)) {
      return;
    }
    final cutoff = isSubuh ? sunrise : next?.at;
    if (cutoff == null) {
      // Isyak lasts past midnight, so today's cannot be missed yet.
      if (cutoffDay.isAfter(dayOnly(now))) {
        throw StateError(
          'The ${prayer.label} prayer window is still open. '
          'You can mark it missed once ${nextPrayer.label} starts tomorrow.',
        );
      }
      // The prayer's own start may be known even when its end is not.
      final start = timeFor(calendar, place.key, day, prayer);
      if (start != null && now.isBefore(start.at)) {
        throw StateError(
          '${prayer.label} starts at ${formatPrayerTime(start.time)} (${calendar!.timezone}). '
          'You cannot mark it missed yet.',
        );
      }
      return;
    }
    if (now.isBefore(cutoff)) {
      if (isSubuh) {
        final time = formatPrayerTime(
          DateFormat('HH:mm', 'en').format(calendar!.localNow(cutoff)),
        );
        throw StateError(
          'The Subuh prayer window is still open. Sunrise (Syuruk) is at $time (${calendar.timezone}).',
        );
      }
      throw StateError(
        'The ${prayer.label} prayer window is still open. '
        '${nextPrayer.label} starts at ${formatPrayerTime(next!.time)} (${calendar!.timezone}).',
      );
    }
  }
}
