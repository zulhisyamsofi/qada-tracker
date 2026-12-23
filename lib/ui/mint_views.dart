import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../localization.dart';
import '../model.dart';
import 'app_theme.dart';
import 'color_combinations.dart';
import 'glass.dart';
import 'prayer_ring.dart';
import 'review_indicators.dart';

/// One prayer on one day, ready to draw in any of the mint themes.
class PrayerItem {
  const PrayerItem({
    required this.prayer,
    required this.day,
    required this.status,
    required this.replaced,
    required this.onDone,
    required this.onMissed,
    this.time,
    this.early = false,
  });
  final Prayer prayer;
  final DateTime day;
  final PrayerStatus status;
  final bool replaced;
  final bool early;

  /// Today's start time. Null on past dates.
  final String? time;

  /// Null while a change to this prayer is being saved.
  final VoidCallback? onDone, onMissed;
  bool get performed => status == PrayerStatus.performed || replaced;
  bool get missed => status == PrayerStatus.missed && !replaced;
  bool get exempt => status == PrayerStatus.exempt;
  bool get open => status == PrayerStatus.unrecorded;
  String get stateLabel => replaced
      ? 'Qada completed'
      : switch (status) {
          PrayerStatus.performed => 'Performed',
          PrayerStatus.missed => 'Missed',
          PrayerStatus.exempt => 'Exempt',
          PrayerStatus.unrecorded => early ? 'Not yet' : 'Unrecorded',
        };
}

Color prayerColor(MintPalette mint, PrayerStatus status, bool replaced) =>
    status == PrayerStatus.performed || replaced
    ? mint.fill
    : switch (status) {
        PrayerStatus.missed => mint.missed,
        PrayerStatus.exempt => mint.line,
        _ => mint.soft,
      };

/// Done or Missed. Icon buttons sit under a column label; text buttons do not.
class _MarkButton extends StatelessWidget {
  const _MarkButton(
    this.item, {
    required this.done,
    required this.radius,
    this.text = false,
    this.quiet = false,
  });
  final PrayerItem item;
  final bool done, text, quiet;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    final selected = done ? item.performed : item.missed;
    final foreground = !selected
        ? mint.ink
        : done
        ? mint.onFill
        : mint.onMissed;
    final background = selected
        ? (done ? mint.fill : mint.missed)
        : quiet
        ? mint.background
        : Colors.transparent;
    final label = done ? 'Done' : 'Missed';
    final contrast = MediaQuery.highContrastOf(context);
    return Semantics(
      selected: selected,
      label: tr(context, '${item.prayer.label}: $label'),
      child: OutlinedButton(
        key: ValueKey(
          '${done ? 'done' : 'missed'}-${dateKey(item.day)}-${item.prayer.name}',
        ),
        onPressed: done ? item.onDone : item.onMissed,
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          disabledForegroundColor: foreground,
          backgroundColor: background,
          disabledBackgroundColor: background,
          side: quiet && !contrast
              ? BorderSide.none
              : BorderSide(color: selected ? background : mint.ink, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
        child: text
            ? FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(tr(context, label), maxLines: 1),
              )
            : Icon(
                done ? Icons.check_rounded : Icons.close_rounded,
                size: 28,
                color: selected || !quiet
                    ? foreground
                    : mint.ink.withValues(alpha: contrast ? 1 : .6),
              ),
      ),
    );
  }
}

class _ColumnLabels extends StatelessWidget {
  const _ColumnLabels({required this.width, required this.gap, this.end = 0});
  final double width, gap, end;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: EdgeInsetsDirectional.only(end: end),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final (i, label) in const ['Done', 'Missed'].indexed) ...[
            if (i > 0) SizedBox(width: gap),
            SizedBox(
              width: width,
              height: 24,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tr(context, label),
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _NameAndTime extends StatelessWidget {
  const _NameAndTime(this.item, {required this.size, required this.spacing});
  final PrayerItem item;
  final double size, spacing;
  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    final quiet = item.early && item.open;
    final note = item.open || item.status == PrayerStatus.performed
        ? null
        : tr(context, item.stateLabel);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.prayer.label,
              style: TextStyle(
                fontSize: size,
                height: 1.1,
                fontWeight: quiet && mint.cards
                    ? FontWeight.w600
                    : FontWeight.w800,
                letterSpacing: size * -spacing,
                color: quiet && mint.cards ? mint.muted : mint.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              [item.time ?? '--:--', ?note].join(' · '),
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: item.missed ? FontWeight.w700 : FontWeight.w400,
                color: item.missed ? mint.missed : mint.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Today for Mint grid, Grid, and Ring. Fills the screen and scrolls only when
/// the screen is short.
class MintToday extends StatefulWidget {
  const MintToday({
    required this.items,
    required this.outstanding,
    required this.onOpenQada,
    required this.onRefresh,
    required this.scroll,
    required this.targetKey,
    this.notices = const [],
    super.key,
  });
  final List<PrayerItem> items;
  final int outstanding;
  final VoidCallback onOpenQada;
  final Future<void> Function() onRefresh;
  final ScrollController scroll;

  /// Highlighted by the walkthrough.
  final Key targetKey;
  final List<Widget> notices;
  @override
  State<MintToday> createState() => _MintTodayState();
}

class _MintTodayState extends State<MintToday> {
  int? selected;
  @override
  void didUpdateWidget(MintToday oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.first.day != widget.items.first.day) selected = null;
  }

  int get current {
    if (selected != null) return selected!;
    final open = widget.items.indexWhere((item) => item.open);
    return open < 0 ? widget.items.length - 1 : open;
  }

  void tapRing(int index) {
    setState(() => selected = index);
    // One tap records an open prayer. A recorded one is only selected, so a
    // stray tap cannot clear it.
    final item = widget.items[index];
    if (item.open) item.onDone?.call();
  }

  List<Widget> mintGrid(MintPalette mint, double height) {
    final row = math.max(72.0, (height - 24 - 60 - 40) / 5);
    return [
      const _ColumnLabels(width: 66, gap: 8, end: 9),
      for (final item in widget.items)
        Container(
          key: item.prayer == Prayer.subuh ? widget.targetKey : null,
          height: row,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: mint.soft,
            borderRadius: BorderRadius.circular(22),
            border: MediaQuery.highContrastOf(context)
                ? Border.all(color: mint.line)
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(width: 9),
              Expanded(child: _NameAndTime(item, size: 37, spacing: .045)),
              const SizedBox(width: 8),
              for (final done in [true, false]) ...[
                if (!done) const SizedBox(width: 8),
                SizedBox(
                  width: 66,
                  child: _MarkButton(item, done: done, radius: 15, quiet: true),
                ),
              ],
            ],
          ),
        ),
      OutlinedButton(
        key: const ValueKey('today-open-qada'),
        onPressed: widget.onOpenQada,
        style: OutlinedButton.styleFrom(
          foregroundColor: mint.ink,
          backgroundColor: Colors.transparent,
          minimumSize: const Size(48, 52),
          side: BorderSide(color: mint.line, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr(
                  context,
                  widget.outstanding == 0
                      ? 'Nothing left to make up.'
                      : widget.outstanding == 1
                      ? '1 prayer to make up'
                      : '${widget.outstanding} prayers to make up',
                ),
                style: const TextStyle(fontSize: 15),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 24),
          ],
        ),
      ),
    ];
  }

  List<Widget> grid(MintPalette mint, double height) {
    final row = ((height - 24 - 232 - 28) / 5).clamp(62.0, 78.0);
    final ring = (height - 24 - 28 - row * 5).clamp(160.0, 240.0);
    final required = widget.items.where((item) => !item.exempt).toList();
    final count = required.where((item) => item.performed).length;
    final next = widget.items.where((item) => item.open).firstOrNull;
    return [
      Center(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Semantics(
            label: tr(
              context,
              '$count of ${required.length} required prayers performed',
            ),
            child: ExcludeSemantics(
              child: PrayerRing(
                size: ring,
                radius: 166,
                stroke: 56,
                segments: [
                  for (final item in widget.items)
                    RingSegment(
                      color: prayerColor(mint, item.status, item.replaced),
                    ),
                ],
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      required.isEmpty
                          ? tr(context, 'Exempt')
                          : '$count/${required.length}',
                      style: const TextStyle(
                        fontSize: 42,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.6,
                      ),
                    ),
                    if (required.isNotEmpty)
                      Text(
                        tr(
                          context,
                          next == null
                              ? 'All recorded'
                              : '${next.prayer.label} is next',
                        ),
                        style: const TextStyle(fontSize: 14),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      const _ColumnLabels(width: 62, gap: 8),
      for (final item in widget.items)
        Container(
          key: item.prayer == Prayer.subuh ? widget.targetKey : null,
          height: row,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: mint.line)),
          ),
          child: Row(
            children: [
              Expanded(child: _NameAndTime(item, size: 22, spacing: .02)),
              const SizedBox(width: 8),
              for (final done in [true, false]) ...[
                if (!done) const SizedBox(width: 8),
                SizedBox(
                  width: 62,
                  height: 48,
                  child: _MarkButton(item, done: done, radius: 24),
                ),
              ],
            ],
          ),
        ),
    ];
  }

  List<Widget> ring(MintPalette mint, double height, double width) {
    final item = widget.items[current];
    final size = math.min(width, math.max(260.0, height - 128));
    final spare = math.max(0.0, height - 128 - size) / 2;
    return [
      SizedBox(height: spare),
      Center(
        child: PrayerRing(
          key: widget.targetKey,
          size: size,
          onTap: tapRing,
          segments: [
            for (final (i, item) in widget.items.indexed)
              RingSegment(
                color: prayerColor(mint, item.status, item.replaced),
                outlined: i == current,
                label: item.prayer.label,
                detail: item.time ?? '--:--',
                textColor: item.performed
                    ? mint.onFill
                    : item.missed
                    ? mint.onMissed
                    : mint.ink,
                semanticLabel:
                    '${item.prayer.label}, ${item.time ?? '--:--'}, ${tr(context, item.stateLabel)}',
              ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.prayer.label,
                style: const TextStyle(
                  fontSize: 44,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.7,
                ),
              ),
              Text(
                tr(context, item.stateLabel),
                style: const TextStyle(fontSize: 17),
              ),
            ],
          ),
        ),
      ),
      SizedBox(height: spare + 12),
      Text(
        tr(context, 'Tap a prayer on the ring to mark it done.'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 15, color: mint.muted),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          for (final done in [true, false]) ...[
            if (!done) const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 54,
                child: _MarkButton(item, done: done, radius: 27, text: true),
              ),
            ),
          ],
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    final side = mint.cards ? 14.0 : 20.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height =
            constraints.maxHeight - 16 - (widget.notices.isEmpty ? 0 : 48);
        final width = constraints.maxWidth - side * 2;
        return RefreshIndicator(
          onRefresh: widget.onRefresh,
          child: SingleChildScrollView(
            key: const ValueKey('today-prayers'),
            controller: widget.scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(side, 0, side, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...widget.notices,
                ...switch (mint.style) {
                  AppStyle.grid => grid(mint, height),
                  AppStyle.ring => ring(mint, height, width),
                  _ => mintGrid(mint, height),
                },
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Outstanding prayers: a total, one tile per prayer, then full-width dates.
class MintQada extends StatefulWidget {
  const MintQada({
    required this.balances,
    required this.missedDates,
    required this.madeUp,
    required this.hasUnlinked,
    required this.onMadeUp,
    super.key,
  });
  final Map<Prayer, int> balances;

  /// Newest first, excluding dates that already have a linked replacement.
  final Map<Prayer, List<DateTime>> missedDates;
  final Map<Prayer, int> madeUp;
  final Set<Prayer> hasUnlinked;

  /// Null while a change is being saved.
  final VoidCallback? Function(DateTime day, Prayer prayer) onMadeUp;
  @override
  State<MintQada> createState() => _MintQadaState();
}

class _MintQadaState extends State<MintQada> {
  Prayer? chosen;
  bool showAll = false;
  Prayer get prayer =>
      chosen ??
      Prayer.values.firstWhere(
        (p) => widget.balances[p]! > 0,
        orElse: () => Prayer.subuh,
      );

  Widget total(MintPalette mint, int outstanding, int madeUp) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: mint.fill,
      borderRadius: BorderRadius.circular(26),
    ),
    child: Row(
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$outstanding',
              key: const ValueKey('qada-total'),
              style: TextStyle(
                fontSize: 92,
                height: 1,
                fontWeight: FontWeight.w800,
                letterSpacing: -6,
                color: mint.onFill,
              ),
            ),
          ),
        ),
        const SizedBox(width: 22),
        Expanded(
          child: Text(
            '${tr(context, 'to make up')}\n${tr(context, '$madeUp made up')}',
            style: TextStyle(fontSize: 17, height: 1.4, color: mint.onFill),
          ),
        ),
      ],
    ),
  );

  Widget ring(MintPalette mint, int outstanding, int madeUp) {
    final count = outstanding + madeUp;
    // Individual slices stop being readable past about sixty.
    final merged = count > 60;
    final segments = <RingSegment>[
      if (merged) ...[
        if (madeUp > 0)
          RingSegment(color: mint.fill, weight: madeUp.toDouble()),
        for (final p in Prayer.values)
          if (widget.balances[p]! > 0)
            RingSegment(
              color: mint.soft,
              weight: widget.balances[p]!.toDouble(),
              outlined: p == prayer,
            ),
      ] else ...[
        for (var i = 0; i < madeUp; i++) RingSegment(color: mint.fill),
        for (final p in Prayer.values)
          for (var i = 0; i < widget.balances[p]!; i++)
            RingSegment(color: mint.soft, outlined: p == prayer),
      ],
      if (count == 0) RingSegment(color: mint.soft),
    ];
    return LayoutBuilder(
      builder: (context, constraints) => Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 12),
          child: PrayerRing(
            size: math.min(282, constraints.maxWidth - 24),
            radius: 168,
            stroke: 42,
            gap: 3,
            segments: segments,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$outstanding',
                  key: const ValueKey('qada-total'),
                  style: const TextStyle(
                    fontSize: 88,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -4,
                  ),
                ),
                Text(
                  '${tr(context, 'to make up')}\n${tr(context, '$madeUp made up')}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, height: 1.35),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget tile(MintPalette mint, Prayer p) {
    final selected = p == prayer;
    final dark = selected && mint.cards;
    final color = dark ? mint.onFill : mint.ink;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: '${p.label}, ${widget.balances[p]}',
        excludeSemantics: true,
        onTap: () => choose(p),
        child: Material(
          color: dark
              ? mint.fill
              : selected || mint.cards
              ? mint.soft
              : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: MediaQuery.highContrastOf(context)
                ? BorderSide(color: mint.line)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('qada-balance-${p.name}'),
            onTap: () => choose(p),
            child: SizedBox(
              height: 66,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${widget.balances[p]}',
                        style: TextStyle(
                          fontSize: 26,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                      Text(
                        p.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void choose(Prayer p) => setState(() {
    chosen = p;
    showAll = false;
  });

  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    final outstanding = widget.balances.values.fold(0, (a, b) => a + b);
    final madeUp = widget.madeUp.values.fold(0, (a, b) => a + b);
    final dates = widget.missedDates[prayer]!;
    final limit = mint.cards ? 6 : 4;
    final shown = showAll || dates.length <= limit
        ? dates
        : dates.take(limit - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        mint.cards
            ? total(mint, outstanding, madeUp)
            : ring(mint, outstanding, madeUp),
        Row(
          children: [
            for (final p in Prayer.values) ...[
              if (p.index > 0) const SizedBox(width: 6),
              tile(mint, p),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (widget.hasUnlinked.contains(prayer) && dates.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 10),
            child: Text(
              tr(
                context,
                'Earlier unlinked replacements may already cover some dates. Link an existing replacement when recording Done.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (dates.isEmpty)
          MintRow(
            child: Text(
              tr(
                context,
                widget.balances[prayer] == 0
                    ? 'Nothing left to make up.'
                    : 'No dated missed prayers for this prayer.',
              ),
            ),
          ),
        for (final day in shown)
          MintRow(
            key: ValueKey('miss-${dateKey(day)}-${prayer.name}'),
            child: _DateAndAction(
              date: Text(
                DateFormat(
                  day.year == dates.first.year ? 'EEEE d MMMM' : 'd MMMM y',
                  Localizations.localeOf(context).languageCode,
                ).format(day),
                style: const TextStyle(fontSize: 15.5),
              ),
              action: OutlinedButton(
                key: ValueKey('made-up-${dateKey(day)}-${prayer.name}'),
                onPressed: widget.onMadeUp(day, prayer),
                style: OutlinedButton.styleFrom(
                  foregroundColor: mint.ink,
                  backgroundColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: Text(tr(context, 'Made up')),
              ),
            ),
          ),
        if (dates.length > limit)
          TextButton(
            key: const ValueKey('qada-show-all'),
            onPressed: () => setState(() => showAll = !showAll),
            style: TextButton.styleFrom(
              foregroundColor: mint.ink,
              side: mint.cards
                  ? BorderSide(color: mint.line, width: 1.5)
                  : BorderSide.none,
            ),
            child: Text(
              tr(context, showAll ? 'Show fewer' : 'Show all ${dates.length}'),
            ),
          ),
      ],
    );
  }
}

/// Side by side, or stacked when enlarged text leaves the date no room.
class _DateAndAction extends StatelessWidget {
  const _DateAndAction({required this.date, required this.action});
  final Widget date, action;
  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > 1.5
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [date, const SizedBox(height: 6), action],
        )
      : Row(
          children: [
            Expanded(child: date),
            const SizedBox(width: 8),
            action,
          ],
        );
}

/// A full-width row: a rounded card in Mint grid, a ruled line elsewhere.
class MintRow extends StatelessWidget {
  const MintRow({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    return Container(
      constraints: const BoxConstraints(minHeight: 62),
      margin: EdgeInsets.only(bottom: mint.cards ? 6 : 0),
      padding: mint.cards
          ? const EdgeInsetsDirectional.fromSTEB(16, 7, 9, 7)
          : const EdgeInsets.symmetric(vertical: 7),
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: mint.cards ? mint.soft : null,
        borderRadius: mint.cards ? BorderRadius.circular(18) : null,
        border: mint.cards
            ? (MediaQuery.highContrastOf(context)
                  ? Border.all(color: mint.line)
                  : null)
            : Border(top: BorderSide(color: mint.line)),
      ),
      child: child,
    );
  }
}

/// One prayer under History's calendar.
class MintDayRow extends StatelessWidget {
  const MintDayRow(this.item, {super.key});
  final PrayerItem item;
  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    final radius = mint.cards ? 14.0 : 24.0;
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.prayer.label,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        Text(
          tr(context, item.stateLabel),
          style: TextStyle(
            fontSize: 14,
            fontWeight: item.missed ? FontWeight.w700 : FontWeight.w400,
            color: item.missed ? mint.missed : mint.muted,
          ),
        ),
      ],
    );
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final done in [true, false]) ...[
          if (!done) const SizedBox(width: 6),
          SizedBox(
            width: 76,
            height: 48,
            child: _MarkButton(item, done: done, radius: radius, text: true),
          ),
        ],
      ],
    );
    return MintRow(
      child: MediaQuery.textScalerOf(context).scale(14) > 20
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [name, const SizedBox(height: 8), buttons],
            )
          : Row(
              children: [
                Expanded(child: name),
                const SizedBox(width: 8),
                buttons,
              ],
            ),
    );
  }
}

/// One period of progress, without a score.
class MintProgress extends StatelessWidget {
  const MintProgress({
    required this.title,
    required this.performed,
    required this.required,
    required this.madeUp,
    required this.unrecorded,
    required this.fullDays,
    super.key,
  });
  final String title;
  final int performed, required, madeUp, unrecorded, fullDays;
  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 20, 6, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, title),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          Text(
            tr(context, '$fullDays fully completed days'),
            style: TextStyle(fontSize: 14, color: mint.muted),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (value, label) in [
                ('$performed/$required', 'performed'),
                ('$madeUp', 'made up'),
                ('$unrecorded', 'unrecorded'),
              ])
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.8,
                          ),
                        ),
                      ),
                      Text(
                        tr(context, label),
                        style: TextStyle(fontSize: 13.5, color: mint.muted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Flat tab bar for the mint themes, with the same icons as Original's bar.
class MintNavigationBar extends StatelessWidget {
  const MintNavigationBar({
    required this.selectedIndex,
    required this.onSelected,
    required this.destinationKeys,
    required this.pendingPrayerCount,
    super.key,
  });
  final int selectedIndex, pendingPrayerCount;
  final ValueChanged<int> onSelected;
  final List<GlobalKey> destinationKeys;
  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: Row(
        children: [
          for (final (i, label) in GlassNavigationBar.labels.indexed)
            Expanded(child: _destination(context, mint, i, label)),
        ],
      ),
    );
  }

  Widget _destination(
    BuildContext context,
    MintPalette mint,
    int index,
    String label,
  ) {
    final selected = index == selectedIndex;
    final filled = selected && mint.cards;
    final icon = Icon(
      selected
          ? GlassNavigationBar.selectedIcons[index]
          : GlassNavigationBar.icons[index],
      size: 23,
      color: selected ? mint.onFill : mint.ink,
    );
    final badge = index == 2 && pendingPrayerCount > 0;
    final description = tr(
      context,
      badge
          ? 'History, $pendingPrayerCount missed prayers awaiting qada'
          : label,
    );
    return Semantics(
      key: destinationKeys[index],
      button: true,
      selected: selected,
      label: description,
      onTap: () => onSelected(index),
      child: ExcludeSemantics(
        child: Tooltip(
          message: description,
          child: Material(
            color: filled ? mint.fill : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onSelected(index),
              child: SizedBox(
                height: 60,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 52,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        // Grid and Ring mark the open tab behind its icon.
                        color: selected && !mint.cards ? mint.fill : null,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: index == 2
                          ? Badge(
                              key: const ValueKey('history-review-badge'),
                              isLabelVisible: badge,
                              backgroundColor: reviewIndicatorColor(context),
                              textColor: reviewIndicatorTextColor(context),
                              label: Text(
                                '$pendingPrayerCount',
                                textScaler: MediaQuery.textScalerOf(
                                  context,
                                ).clamp(maxScaleFactor: 1.3),
                              ),
                              child: icon,
                            )
                          : icon,
                    ),
                    const SizedBox(height: 2),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          tr(context, label),
                          maxLines: 1,
                          // One size for all four, so they shrink together.
                          textScaler: MediaQuery.textScalerOf(
                            context,
                          ).clamp(maxScaleFactor: 1.15),
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.2,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: filled ? mint.onFill : mint.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Theme choice with a small preview of each design.
class StylePicker extends StatelessWidget {
  const StylePicker({required this.value, required this.onChanged, super.key});
  final AppStyle value;
  final ValueChanged<AppStyle> onChanged;
  static const labels = {
    AppStyle.mintGrid: 'Mint grid',
    AppStyle.grid: 'Grid',
    AppStyle.ring: 'Ring',
    AppStyle.original: 'Original',
  };
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    Widget option(AppStyle style) {
      final selected = style == value;
      return Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        label: tr(context, labels[style]!),
        excludeSemantics: true,
        onTap: () => onChanged(style),
        child: InkWell(
          key: ValueKey('app-style-${style.name}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(style),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    width: selected ? 3 : 1,
                    color: selected ? scheme.primary : scheme.outlineVariant,
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.all(selected ? 0 : 2),
                  child: StylePreview(
                    style == AppStyle.original
                        ? null
                        : MintPalette(
                            style,
                            brightness,
                            color: Tint.of(context).color,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    Icon(Icons.check_rounded, size: 18, color: scheme.primary),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      tr(context, labels[style]!),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: scheme.onSurface,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < AppStyle.values.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: option(AppStyle.values[i])),
                const SizedBox(width: 12),
                Expanded(child: option(AppStyle.values[i + 1])),
              ],
            ),
          ),
      ],
    );
  }
}

/// Colour choice: each row shows its background, card, and main colours.
class ColorPicker extends StatelessWidget {
  const ColorPicker({required this.value, required this.onChanged, super.key});
  final AppColor value;
  final ValueChanged<AppColor> onChanged;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        for (final MapEntry(key: color, value: set) in combinations.entries)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              button: true,
              selected: color == value,
              inMutuallyExclusiveGroup: true,
              label: tr(context, set.label),
              excludeSemantics: true,
              onTap: () => onChanged(color),
              child: InkWell(
                key: ValueKey('app-color-${color.name}'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => onChanged(color),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 50),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      width: color == value ? 2.5 : 1,
                      color: color == value
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      _Dots(dark ? set.dark : set.light),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr(context, set.label),
                          style: TextStyle(
                            fontSize: 14,
                            color: scheme.onSurface,
                            fontWeight: color == value
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      if (color == value)
                        Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: scheme.primary,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots(this.colors);
  final Combination colors;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 62,
    height: 26,
    child: Stack(
      children: [
        for (final (i, color) in [
          colors.background,
          colors.soft,
          colors.fill,
        ].indexed)
          PositionedDirectional(
            start: i * 18,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
