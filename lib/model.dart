import 'dart:convert';
import 'dart:math' as math;
import 'prayer_times_models.dart';

enum Prayer { subuh, zohor, asar, maghrib, isyak }

enum PrayerStatus { unrecorded, performed, missed, exempt }

enum AppLanguage { en, ms }

enum AppTheme { system, light, dark }

/// Screen design, chosen separately from light or dark mode.
enum AppStyle { mintGrid, grid, ring, original }

/// Colour combination, used by every [AppStyle] in light and dark mode.
enum AppColor { mint, snow, sky, blue, teal, lime, navy, plum, sand }

extension PrayerLabel on Prayer {
  String get label =>
      const ['Subuh', 'Zohor', 'Asar', 'Maghrib', 'Isyak'][index];
}

String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
DateTime dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);
DateTime get earliestJournalDay => DateTime(1900);
DateTime nextDay(DateTime date) =>
    DateTime(date.year, date.month, date.day + 1);
DateTime parseDay(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null ||
      !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ||
      dateKey(parsed) != value) {
    throw const FormatException('Invalid calendar date.');
  }
  return dayOnly(parsed);
}

class QadaEntry {
  const QadaEntry({
    required this.id,
    required this.prayer,
    required this.quantity,
    required this.completedAt,
    this.missedDate,
    this.older = false,
  });
  final String id;
  final Prayer prayer;
  final int quantity;
  final DateTime completedAt;
  final DateTime? missedDate;

  /// Made up from the older qada count, so it can never belong to a dated miss.
  /// Earlier versions of the app read it as a replacement without a date.
  final bool older;
  Map<String, dynamic> toJson() => {
    'id': id,
    'prayer': prayer.name,
    'quantity': quantity,
    'completedAt': completedAt.toIso8601String(),
    if (missedDate != null) 'missedDate': dateKey(missedDate!),
    if (older) 'older': true,
  };
}

/// Explicit calendar-date boundaries, with optional partial first/last days.
/// A null end is an ongoing pause; it does not materialize future records.
class TrackingPause {
  TrackingPause({
    required this.id,
    required DateTime from,
    DateTime? through,
    this.fromPrayer = 0,
    this.throughPrayer = 4,
  }) : from = dayOnly(from),
       through = through == null ? null : dayOnly(through);
  final String id;
  final DateTime from;
  final DateTime? through;
  final int fromPrayer, throughPrayer;
  bool contains(DateTime day, Prayer prayer) {
    final key = dateKey(day),
        first = dateKey(from),
        last = through == null ? null : dateKey(through!);
    return key.compareTo(first) >= 0 &&
        (last == null || key.compareTo(last) <= 0) &&
        (key != first || prayer.index >= fromPrayer) &&
        (key != last || prayer.index <= throughPrayer);
  }

  TrackingPause checked() {
    if (id.isEmpty ||
        id.length > 100 ||
        from.isBefore(earliestJournalDay) ||
        from.year > 2200 ||
        fromPrayer < 0 ||
        fromPrayer > 4 ||
        throughPrayer < 0 ||
        throughPrayer > 4 ||
        (through != null &&
            (through!.isBefore(from) ||
                through!.year > 2200 ||
                (through == from && throughPrayer < fromPrayer)))) {
      throw const FormatException('Invalid exempt date range.');
    }
    return this;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'from': dateKey(from),
    'through': through == null ? null : dateKey(through!),
    'fromPrayer': fromPrayer,
    'throughPrayer': throughPrayer,
  };
  static TrackingPause fromJson(Map<String, dynamic> value) => TrackingPause(
    id: value['id'] as String,
    from: parseDay(value['from'] as String),
    through: value['through'] == null
        ? null
        : parseDay(value['through'] as String),
    fromPrayer: (value['fromPrayer'] ?? 0) as int,
    throughPrayer: (value['throughPrayer'] ?? 4) as int,
  ).checked();
}

class Journal {
  Journal({
    required this.startDate,
    Map<String, Map<Prayer, PrayerStatus>>? records,
    Map<Prayer, int>? starting,
    List<QadaEntry>? replacements,
    this.theme = AppTheme.system,
    // New databases and journals saved before themes existed use Mint grid;
    // see JournalDatabase.load and Journal.decode.
    this.style = AppStyle.original,
    this.color = AppColor.mint,
    this.language = AppLanguage.en,
    this.reminderEnabled = false,
    this.reminderMinutes = 23 * 60,
    List<TrackingPause>? trackingPauses,
    this.mutePrayerAlertsWhenExempt = true,
    // Legacy journals are treated as seen; new databases explicitly opt in.
    this.walkthroughSeen = true,
    this.prayerTimes = const PrayerTimeSettings(),
  }) : trackingPauses = List.unmodifiable(trackingPauses ?? []),
       records = Map.unmodifiable(
         (records ?? {}).map(
           (key, value) =>
               MapEntry(key, Map<Prayer, PrayerStatus>.unmodifiable(value)),
         ),
       ),
       starting = Map.unmodifiable(
         starting ?? {for (final p in Prayer.values) p: 0},
       ),
       replacements = List.unmodifiable(replacements ?? []);
  final DateTime startDate;
  final Map<String, Map<Prayer, PrayerStatus>> records;
  final Map<Prayer, int> starting;
  final List<QadaEntry> replacements;
  final AppTheme theme;
  final AppStyle style;
  final AppColor color;
  final AppLanguage language;
  final bool reminderEnabled;

  /// Minute of the phone's local calendar day for the daily check-in.
  final int reminderMinutes;
  final List<TrackingPause> trackingPauses;
  final bool mutePrayerAlertsWhenExempt;
  final bool walkthroughSeen;
  final PrayerTimeSettings prayerTimes;

  PrayerStatus status(DateTime day, Prayer p) =>
      records[dateKey(day)]?[p] ??
      (_paused(day, p) ? PrayerStatus.exempt : PrayerStatus.unrecorded);

  /// Prayers numbered from the first one of 1 January 1970, so that a pause is
  /// a plain range of numbers. UTC keeps every day the same length.
  static int _slot(DateTime day, int prayer) =>
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
          Duration.millisecondsPerDay *
          Prayer.values.length +
      prayer;

  /// Pauses as sorted ranges that never overlap. Screens ask about every
  /// prayer of every tracked day, so going through all pauses each time froze
  /// the app for a journal with many of them.
  late final List<({int first, int last})> _pausedSlots = () {
    final ranges = [
      for (final pause in trackingPauses)
        (
          first: _slot(pause.from, pause.fromPrayer),
          last: pause.through == null
              ? _slot(DateTime(9999), 0)
              : _slot(pause.through!, pause.throughPrayer),
        ),
    ]..sort((a, b) => a.first.compareTo(b.first));
    final merged = <({int first, int last})>[];
    for (final range in ranges) {
      if (merged.isNotEmpty && range.first <= merged.last.last) {
        final previous = merged.removeLast();
        merged.add((
          first: previous.first,
          last: math.max(previous.last, range.last),
        ));
      } else {
        merged.add(range);
      }
    }
    return merged;
  }();

  bool _paused(DateTime day, Prayer p) {
    if (_pausedSlots.isEmpty) return false;
    final slot = _slot(day, p.index);
    var low = 0, high = _pausedSlots.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_pausedSlots[middle].last < slot) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low < _pausedSlots.length && _pausedSlots[low].first <= slot;
  }

  List<Prayer> requiredPrayers(DateTime day) => Prayer.values
      .where((p) => status(day, p) != PrayerStatus.exempt)
      .toList();
  bool fullyExempt(DateTime day) => requiredPrayers(day).isEmpty;
  bool fullyPerformed(DateTime day) {
    final required = requiredPrayers(day);
    return required.isNotEmpty &&
        required.every((p) => status(day, p) == PrayerStatus.performed);
  }

  int balance(Prayer p) =>
      (starting[p] ?? 0) +
      records.values.where((day) => day[p] == PrayerStatus.missed).length -
      replacements
          .where((e) => e.prayer == p)
          .fold(0, (sum, e) => sum + e.quantity);
  int get outstanding => Prayer.values.fold(0, (sum, p) => sum + balance(p));
  Journal copy({
    Map<String, Map<Prayer, PrayerStatus>>? records,
    Map<Prayer, int>? starting,
    List<QadaEntry>? replacements,
    AppTheme? theme,
    AppStyle? style,
    AppColor? color,
    AppLanguage? language,
    bool? reminderEnabled,
    int? reminderMinutes,
    List<TrackingPause>? trackingPauses,
    bool? mutePrayerAlertsWhenExempt,
    bool? walkthroughSeen,
    PrayerTimeSettings? prayerTimes,
  }) => Journal(
    startDate: startDate,
    records: records ?? this.records,
    starting: starting ?? this.starting,
    replacements: replacements ?? this.replacements,
    theme: theme ?? this.theme,
    style: style ?? this.style,
    color: color ?? this.color,
    language: language ?? this.language,
    reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    trackingPauses: trackingPauses ?? this.trackingPauses,
    mutePrayerAlertsWhenExempt:
        mutePrayerAlertsWhenExempt ?? this.mutePrayerAlertsWhenExempt,
    walkthroughSeen: walkthroughSeen ?? this.walkthroughSeen,
    prayerTimes: prayerTimes ?? this.prayerTimes,
  );

  late final Map<String, QadaEntry> _linked = {
    for (final e in replacements)
      if (e.missedDate != null) '${dateKey(e.missedDate!)}/${e.prayer.name}': e,
  };

  QadaEntry? replacementFor(DateTime day, Prayer prayer) =>
      _linked['${dateKey(day)}/${prayer.name}'];
  Journal completeMiss(DateTime day, Prayer prayer, DateTime now, String id) {
    if (status(day, prayer) != PrayerStatus.missed ||
        replacementFor(day, prayer) != null) {
      throw StateError('Choose a missed prayer that has not been replaced.');
    }
    if (dayOnly(day).isAfter(dayOnly(now))) {
      throw StateError('Choose a past or current date.');
    }
    final updated = complete(prayer, 1, now, id);
    return updated
        .copy(
          replacements: [
            for (final e in updated.replacements)
              if (e.id == id)
                QadaEntry(
                  id: id,
                  prayer: prayer,
                  quantity: 1,
                  completedAt: now,
                  missedDate: dayOnly(day),
                )
              else
                e,
          ],
        )
        .checked();
  }

  Journal linkReplacement(
    DateTime day,
    Prayer prayer,
    String entryId,
    String splitId,
  ) {
    if (status(day, prayer) != PrayerStatus.missed ||
        replacementFor(day, prayer) != null) {
      throw StateError('Choose a missed prayer that has not been replaced.');
    }
    final source = replacements.firstWhere((e) => e.id == entryId);
    if (source.prayer != prayer ||
        source.missedDate != null ||
        source.older ||
        dayOnly(source.completedAt.toLocal()).isBefore(dayOnly(day))) {
      throw StateError('This replacement cannot cover the selected prayer.');
    }
    if (replacements.any((e) => e.id == splitId)) {
      throw StateError('Duplicate replacement entry.');
    }
    return copy(
      replacements: [
        for (final e in replacements)
          if (e.id != source.id)
            e
          else ...[
            if (e.quantity > 1)
              QadaEntry(
                id: e.id,
                prayer: e.prayer,
                quantity: e.quantity - 1,
                completedAt: e.completedAt,
              ),
            QadaEntry(
              id: e.quantity == 1 ? e.id : splitId,
              prayer: prayer,
              quantity: 1,
              completedAt: e.completedAt,
              missedDate: dayOnly(day),
            ),
          ],
      ],
    ).checked();
  }

  Journal correctReplacedMiss(DateTime day, Prayer prayer, DateTime now) {
    final entry = replacementFor(day, prayer);
    if (entry == null) throw StateError('No linked replacement found.');
    return undo(
      entry.id,
    ).setStatuses(day, {prayer: PrayerStatus.performed}, now);
  }

  /// The latest calendar day a moment can fall on. A UTC time is a different
  /// day in different places, and a saved journal must open in all of them.
  static DateTime _latestDay(DateTime moment) =>
      dayOnly(moment.isUtc ? moment.add(const Duration(hours: 14)) : moment);

  Journal checked() {
    final linked = <String>{};
    for (final entry in replacements.where((e) => e.missedDate != null)) {
      final day = entry.missedDate!;
      if (entry.quantity != 1 ||
          entry.older ||
          !linked.add('${dateKey(day)}/${entry.prayer.name}') ||
          records[dateKey(day)]?[entry.prayer] != PrayerStatus.missed ||
          _latestDay(entry.completedAt).isBefore(dayOnly(day))) {
        throw const FormatException(
          'Invalid or duplicate linked qada replacement.',
        );
      }
    }

    final pauseIds = <String>{};
    var ongoing = 0;
    for (final pause in trackingPauses) {
      pause.checked();
      if (!pauseIds.add(pause.id) || (pause.through == null && ++ongoing > 1)) {
        throw const FormatException(
          'Duplicate or overlapping ongoing tracking pauses.',
        );
      }
    }
    if (prayerTimes.notificationMask < 0 || prayerTimes.notificationMask > 31) {
      throw const FormatException('Invalid prayer notification preferences.');
    }
    if (reminderMinutes < 0 || reminderMinutes >= 24 * 60) {
      throw StateError('Choose a valid daily reminder time.');
    }
    for (final p in Prayer.values) {
      if (balance(p) < 0) {
        throw StateError(
          'This change would make ${p.label} negative. Undo the corresponding qada replacement first.',
        );
      }
    }
    return this;
  }

  Journal addPause(TrackingPause pause) {
    pause.checked();
    final updated = {
      for (final e in records.entries)
        e.key: Map<Prayer, PrayerStatus>.of(e.value),
    };
    // Explicit confirmations survive. Clear only old unrecorded placeholders
    // so the selected interval can supply their exempt state.
    for (final e in updated.entries) {
      final day = parseDay(e.key);
      e.value.removeWhere(
        (p, s) => s == PrayerStatus.unrecorded && pause.contains(day, p),
      );
    }
    return copy(
      records: updated,
      trackingPauses: [...trackingPauses, pause],
    ).checked();
  }

  Journal removePause(String id) => copy(
    trackingPauses: trackingPauses.where((p) => p.id != id).toList(),
  ).checked();

  Journal resumePause(String id, DateTime now, int firstRequiredPrayer) {
    if (firstRequiredPrayer < 0 || firstRequiredPrayer > 5) {
      throw StateError('Choose the first prayer to track.');
    }
    final pause = trackingPauses.firstWhere((p) => p.id == id);
    if (pause.through != null) {
      throw StateError('This pause has already ended.');
    }
    final through = firstRequiredPrayer == 0
        ? DateTime(now.year, now.month, now.day - 1)
        : dayOnly(now);
    final lastPrayer = firstRequiredPrayer == 0 || firstRequiredPrayer == 5
        ? 4
        : firstRequiredPrayer - 1;
    if (through.isBefore(pause.from) ||
        (through == pause.from && lastPrayer < pause.fromPrayer)) {
      return removePause(id);
    }
    final ended = TrackingPause(
      id: id,
      from: pause.from,
      fromPrayer: pause.fromPrayer,
      through: through,
      throughPrayer: lastPrayer,
    );
    return copy(
      trackingPauses: [
        for (final p in trackingPauses)
          if (p.id == id) ended else p,
      ],
    ).checked();
  }

  Journal setStatuses(
    DateTime day,
    Map<Prayer, PrayerStatus> changes,
    DateTime now,
  ) {
    final target = dayOnly(day);
    if (target.isBefore(earliestJournalDay) || target.isAfter(dayOnly(now))) {
      throw StateError('Choose a date between 1 January 1900 and today.');
    }
    final updated = {
      for (final e in records.entries)
        e.key: Map<Prayer, PrayerStatus>.of(e.value),
    };
    updated[dateKey(day)] = {...?updated[dateKey(day)], ...changes};
    // Optional backfilled days leave the journal again when their last
    // confirmed record is cleared. Untouched gaps never become tracked days.
    if (target.isBefore(startDate) &&
        updated[dateKey(day)]!.values.every(
          (s) => s == PrayerStatus.unrecorded,
        )) {
      updated.remove(dateKey(day));
    }
    return copy(records: updated).checked();
  }

  Journal setStarting(Map<Prayer, int> values) {
    if (values.length != Prayer.values.length ||
        values.values.any((n) => n < 0 || n > 1000000000)) {
      throw StateError(
        'Enter a nonnegative whole count for each prayer (maximum 1 billion).',
      );
    }
    return copy(starting: values).checked();
  }

  /// Older qada still owed: the count from before tracking began, less every
  /// replacement that has no date of its own.
  int olderLeft(Prayer p) => math.max(
    0,
    (starting[p] ?? 0) -
        replacements
            .where((e) => e.prayer == p && e.missedDate == null)
            .fold(0, (sum, e) => sum + e.quantity),
  );

  /// Sets what is still owed now. Completed replacements stay, and a prayer
  /// whose number is unchanged keeps its exact balance.
  Journal setOlderLeft(Map<Prayer, int> left) => setStarting({
    for (final p in Prayer.values)
      p: (starting[p] ?? 0) + (left[p] ?? olderLeft(p)) - olderLeft(p),
  });

  /// Completions of one prayer on one day share an entry, because thousands may
  /// be made up over the years.
  Journal makeUpOlder(Prayer p, DateTime now, String id) {
    if (olderLeft(p) == 0) {
      throw StateError('Nothing left to make up.');
    }
    final same = replacements
        .where(
          (e) =>
              e.older &&
              e.prayer == p &&
              dateKey(e.completedAt.toLocal()) == dateKey(now.toLocal()),
        )
        .lastOrNull;
    if (same == null && replacements.any((e) => e.id == id)) {
      throw StateError('Duplicate replacement entry.');
    }
    return copy(
      replacements: [
        for (final e in replacements)
          if (e != same) e,
        QadaEntry(
          id: same?.id ?? id,
          prayer: p,
          quantity: (same?.quantity ?? 0) + 1,
          completedAt: now,
          older: true,
        ),
      ],
    ).checked();
  }

  /// Takes back the latest single completion of older qada.
  Journal undoOlder(Prayer p) {
    final last = replacements.where((e) => e.older && e.prayer == p).lastOrNull;
    if (last == null) return this;
    return copy(
      replacements: [
        for (final e in replacements)
          if (e != last)
            e
          else if (e.quantity > 1)
            QadaEntry(
              id: e.id,
              prayer: p,
              quantity: e.quantity - 1,
              completedAt: e.completedAt,
              older: true,
            ),
      ],
    ).checked();
  }

  /// How many of each prayer fall between two months, inclusive, and before
  /// tracking began. Prayers already recorded in History are left out, so
  /// nothing is owed twice. [exemptDays] a month are left out as well, counting
  /// recorded exemptions and pauses towards them.
  Map<Prayer, int> countBefore(
    DateTime fromMonth,
    DateTime toMonth,
    int exemptDays,
  ) {
    final totals = {for (final p in Prayer.values) p: 0};
    final end = DateTime(toMonth.year, toMonth.month + 1);
    var month = DateTime(fromMonth.year, fromMonth.month);
    while (month.isBefore(end) && month.isBefore(startDate)) {
      final next = DateTime(month.year, month.month + 1);
      final owed = List.filled(Prayer.values.length, 0);
      final exempt = List.filled(Prayer.values.length, 0);
      for (
        var day = month;
        day.isBefore(next) && day.isBefore(startDate);
        day = nextDay(day)
      ) {
        final row = records[dateKey(day)];
        for (final p in Prayer.values) {
          final recorded = row?[p] ?? PrayerStatus.unrecorded;
          if (recorded == PrayerStatus.exempt ||
              recorded == PrayerStatus.unrecorded && _paused(day, p)) {
            exempt[p.index]++;
          } else if (recorded == PrayerStatus.unrecorded) {
            owed[p.index]++;
          }
        }
      }
      for (final p in Prayer.values) {
        final more = math.max(0, exemptDays - exempt[p.index]);
        totals[p] = totals[p]! + math.max(0, owed[p.index] - more);
      }
      month = next;
    }
    return totals;
  }

  Journal complete(Prayer p, int quantity, DateTime now, String id) {
    if (quantity <= 0 || quantity > balance(p)) {
      throw StateError('Choose a quantity between 1 and ${balance(p)}.');
    }
    if (replacements.any((e) => e.id == id)) {
      throw StateError('Duplicate replacement entry.');
    }
    return copy(
      replacements: [
        ...replacements,
        QadaEntry(id: id, prayer: p, quantity: quantity, completedAt: now),
      ],
    ).checked();
  }

  Journal undo(String id) =>
      copy(replacements: replacements.where((e) => e.id != id).toList());
  Iterable<DateTime> days(DateTime now) sync* {
    final historical =
        records.entries
            .where(
              (e) =>
                  e.key.compareTo(dateKey(startDate)) < 0 &&
                  e.value.values.any((s) => s != PrayerStatus.unrecorded),
            )
            .map((e) => parseDay(e.key))
            .where((day) => !day.isAfter(dayOnly(now)))
            .toList()
          ..sort();
    yield* historical;
    for (var day = startDate; !day.isAfter(dayOnly(now)); day = nextDay(day)) {
      yield day;
    }
  }

  List<DateTime> unresolvedDays(DateTime now) => days(now)
      .where(
        (day) =>
            day.isBefore(dayOnly(now)) &&
            Prayer.values.any((p) => status(day, p) == PrayerStatus.unrecorded),
      )
      .toList()
      .reversed
      .toList();

  /// Confirmed past misses without dated qada completions.
  ///
  /// Goes through the records only: a miss is always recorded, and every
  /// screen asks for this, however long ago tracking began.
  Map<DateTime, int> pendingPrayerCounts(DateTime now) {
    final today = dateKey(now);
    final past = records.keys.where((day) => day.compareTo(today) < 0).toList()
      ..sort();
    return {
      for (final day in past)
        parseDay(day): records[day]!.entries
            .where(
              (e) =>
                  e.value == PrayerStatus.missed &&
                  !_linked.containsKey('$day/${e.key.name}'),
            )
            .length,
    }..removeWhere((day, count) => count == 0);
  }

  Map<String, dynamic> toJson() => {
    'version': 3,
    'startDate': dateKey(startDate),
    'theme': theme.name,
    'style': style.name,
    'color': color.name,
    'language': language.name,
    'reminderEnabled': reminderEnabled,
    'reminderMinutes': reminderMinutes,
    'trackingPauses': trackingPauses.map((p) => p.toJson()).toList(),
    'mutePrayerAlertsWhenExempt': mutePrayerAlertsWhenExempt,
    'walkthroughSeen': walkthroughSeen,
    'prayerTimes': prayerTimes.toJson(),
    'starting': {for (final p in Prayer.values) p.name: starting[p] ?? 0},
    'records': {
      for (final e in records.entries)
        e.key: {for (final r in e.value.entries) r.key.name: r.value.name},
    },
    'replacements': replacements.map((e) => e.toJson()).toList(),
  };

  /// Compact text for the database; [export] is the readable backup file.
  String encode() => jsonEncode(toJson());
  String export() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// More than anyone records in a lifetime. A file beyond this was made to
  /// slow the app down. Saved journals are not limited, so none gets locked out.
  static const maxBackupPauses = 2000, maxBackupReplacements = 50000;

  /// Reads a file chosen by the user. Its messages are shown as they are.
  static Journal decodeBackup(String source) {
    final Journal journal;
    try {
      journal = decode(source);
    } on FormatException catch (error) {
      if (error.message == _unsupportedVersion) rethrow;
      throw const FormatException(
        'This file is not a valid Qada Tracker backup. Your records were not changed.',
      );
    }
    if (journal.trackingPauses.length > maxBackupPauses ||
        journal.replacements.length > maxBackupReplacements) {
      throw const FormatException(
        'This backup has more entries than the app can open. Your records were not changed.',
      );
    }
    return journal;
  }

  static const _unsupportedVersion = 'Unsupported backup version.';

  /// Dates are never compared with the phone's clock. A wrong clock must not
  /// lock the user out of records that were saved with a later date.
  static Journal decode(String source) {
    try {
      final root = jsonDecode(source);
      if (root is! Map<String, dynamic> ||
          root['version'] is! int ||
          (root['version'] != 1 &&
              root['version'] != 2 &&
              root['version'] != 3)) {
        throw const FormatException(_unsupportedVersion);
      }
      final start = parseDay(root['startDate'] as String);
      if (root['version'] == 1 &&
          ((root['trackingPauses'] ?? []) as List).isNotEmpty) {
        throw const FormatException(
          'Tracking pauses require backup version 2.',
        );
      }
      if (start.isBefore(earliestJournalDay) || start.year > 2200) {
        throw const FormatException('Invalid tracking start date.');
      }
      final rawStarting = root['starting'] as Map<String, dynamic>;
      if (rawStarting.length != 5) {
        throw const FormatException('Missing starting balances.');
      }
      final starting = <Prayer, int>{};
      for (final p in Prayer.values) {
        final n = rawStarting[p.name];
        if (n is! int || n < 0 || n > 1000000000) {
          throw const FormatException('Invalid starting balance.');
        }
        starting[p] = n;
      }
      final records = <String, Map<Prayer, PrayerStatus>>{};
      for (final e in (root['records'] as Map<String, dynamic>).entries) {
        final day = parseDay(e.key);
        if (day.isBefore(earliestJournalDay) || day.year > 2200) {
          throw const FormatException('Record date outside supported period.');
        }
        final row = e.value as Map<String, dynamic>;
        if (root['version'] == 1 && row.values.contains('exempt')) {
          throw const FormatException(
            'Exempt records require backup version 2.',
          );
        }
        records[e.key] = {
          for (final r in row.entries)
            Prayer.values.byName(r.key): PrayerStatus.values.byName(
              r.value as String,
            ),
        };
      }
      final ids = <String>{};
      final replacements = <QadaEntry>[];
      for (final value in root['replacements'] as List) {
        final e = value as Map<String, dynamic>;
        final id = e['id'] as String;
        final n = e['quantity'];
        final timestamp = e['completedAt'] as String;
        if (timestamp.length < 19) {
          throw const FormatException('Invalid replacement timestamp.');
        }
        parseDay(timestamp.substring(0, 10));
        final time = DateTime.parse(timestamp);
        if (id.isEmpty ||
            !ids.add(id) ||
            n is! int ||
            n <= 0 ||
            n > 1000000000 ||
            time.year < earliestJournalDay.year ||
            time.year > 2200) {
          throw const FormatException('Invalid replacement entry.');
        }
        if (e['missedDate'] != null && root['version'] != 3) {
          throw const FormatException(
            'Linked replacements require backup version 3.',
          );
        }
        replacements.add(
          QadaEntry(
            id: id,
            prayer: Prayer.values.byName(e['prayer'] as String),
            quantity: n,
            completedAt: time,
            missedDate: e['missedDate'] == null
                ? null
                : parseDay(e['missedDate'] as String),
            older: (e['older'] ?? false) as bool,
          ),
        );
      }
      return Journal(
        startDate: start,
        records: records,
        starting: starting,
        replacements: replacements,
        theme: AppTheme.values.byName(root['theme'] as String),
        style: AppStyle.values.byName(
          (root['style'] ?? AppStyle.mintGrid.name) as String,
        ),
        color: AppColor.values.byName(
          (root['color'] ?? AppColor.mint.name) as String,
        ),
        language: AppLanguage.values.byName(
          (root['language'] ?? 'en') as String,
        ),
        reminderEnabled: (root['reminderEnabled'] ?? false) as bool,
        reminderMinutes: (root['reminderMinutes'] ?? 23 * 60) as int,
        trackingPauses: [
          for (final p in (root['trackingPauses'] ?? []) as List)
            TrackingPause.fromJson(p as Map<String, dynamic>),
        ],
        mutePrayerAlertsWhenExempt:
            (root['mutePrayerAlertsWhenExempt'] ?? true) as bool,
        walkthroughSeen: (root['walkthroughSeen'] ?? true) as bool,
        prayerTimes: root['prayerTimes'] == null
            ? const PrayerTimeSettings()
            : PrayerTimeSettings.fromJson(
                root['prayerTimes'] as Map<String, dynamic>,
              ),
      ).checked();
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'Invalid backup contents. No data was changed.',
      );
    }
  }
}
