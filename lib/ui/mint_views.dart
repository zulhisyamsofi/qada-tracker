import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../localization.dart';
import '../model.dart';
import '../older_qada.dart';
import 'app_theme.dart';
import 'motion.dart';
import 'prayer_ring.dart';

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
    this.qadaTarget,
    this.onQadaAdded,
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

  /// Where a missed prayer's "+1" flies to, and what happens on arrival.
  final GlobalKey? qadaTarget;
  final VoidCallback? onQadaAdded;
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
    this.flies = true,
  });
  final PrayerItem item;
  final bool done, text, quiet;

  /// Whether Missed sends its "+1" from this button.
  final bool flies;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    final selected = done ? item.performed : item.missed;
    return MarkMotion(
      // Another day or prayer is a different button, not a change to this one.
      key: ValueKey('${dateKey(item.day)}-${item.prayer.name}'),
      selected: selected,
      done: done,
      color: done ? mint.fill : mint.missed,
      onColor: done ? mint.onFill : mint.onMissed,
      target: flies ? item.qadaTarget : null,
      onArrive: item.onQadaAdded,
      builder: (context, fill) => _button(context, mint, selected, fill),
    );
  }

  Widget _button(
    BuildContext context,
    MintPalette mint,
    bool selected,
    double? fill,
  ) {
    final foreground = !selected
        ? mint.ink
        : done
        ? mint.onFill
        : mint.onMissed;
    final color = done ? mint.fill : mint.missed;
    final base = quiet ? mint.background : Colors.transparent;
    // While the color spreads or drains, the button beneath it stays plain.
    final background = selected && fill == null ? color : base;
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
          backgroundBuilder: fill == null ? null : fillLayer(color, fill),
          side: quiet && !contrast
              ? BorderSide.none
              : BorderSide(color: selected ? color : mint.ink, width: 1.4),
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
            : DrawnIcon(
                fill: selected ? fill : null,
                child: Icon(
                  done ? Icons.check_rounded : Icons.close_rounded,
                  size: 28,
                  color: selected || !quiet
                      ? foreground
                      : mint.ink.withValues(alpha: contrast ? 1 : .6),
                ),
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
    this.opening = false,
    super.key,
  });
  final List<PrayerItem> items;

  /// The app has just started, so the screen assembles itself once.
  final bool opening;
  final int outstanding;
  final VoidCallback onOpenQada;
  final Future<void> Function() onRefresh;
  final ScrollController scroll;

  /// Highlighted by the walkthrough.
  final GlobalKey targetKey;
  final List<Widget> notices;
  @override
  State<MintToday> createState() => _MintTodayState();
}

class _MintTodayState extends State<MintToday> {
  int? selected;

  /// Counts the times today's last prayer was performed.
  int completions = 0;
  static bool complete(List<PrayerItem> items) =>
      items.any((item) => item.performed) &&
      items.every((item) => item.performed || item.exempt);
  @override
  void didUpdateWidget(MintToday oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.first.day != widget.items.first.day) {
      selected = null;
    } else if (complete(widget.items) && !complete(oldWidget.items)) {
      completions++;
    }
    if (oldWidget.items.first.day == widget.items.first.day &&
        MintPalette.of(context)?.style == AppStyle.ring) {
      for (final (i, item) in widget.items.indexed) {
        if (item.missed && !oldWidget.items[i].missed) flyFromRing(i, item);
      }
    }
  }

  /// Ring moves on to the next open prayer as soon as one is recorded, so the
  /// "+1" leaves from the prayer's segment and not from the shared button.
  void flyFromRing(int index, PrayerItem item) {
    final target = item.qadaTarget;
    if (target == null || Motion.off(context)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ring = widget.targetKey.currentContext;
      final mint = mounted ? MintPalette.of(context) : null;
      if (ring == null || !ring.mounted || mint == null) return;
      final size = ring.size!;
      flyBadge(
        ring,
        at:
            size.center(Offset.zero) +
            Offset.fromDirection(
              ((index + .5) / widget.items.length - .25) * 2 * math.pi,
              size.width * .4,
            ),
        target: target,
        text: '+1',
        color: mint.missed,
        onColor: mint.onMissed,
        onArrive: item.onQadaAdded,
      );
    });
  }

  /// One of the five rows: it arrives in turn when the app opens, and joins a
  /// wave down the screen when the last prayer is performed.
  Widget row(int index, Widget child) => Enter(
    enabled: widget.opening,
    offset: const Offset(0, 26),
    delay: index * 55,
    duration: 360,
    child: Bump(
      trigger: completions,
      delay: 460 + index * 75,
      scale: .035,
      child: child,
    ),
  );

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
    final rowHeight = math.max(72.0, (height - 24 - 60 - 40) / 5);
    return [
      const _ColumnLabels(width: 66, gap: 8, end: 9),
      for (final item in widget.items)
        row(
          item.prayer.index,
          Container(
            key: item.prayer == Prayer.subuh ? widget.targetKey : null,
            height: rowHeight,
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
                    child: _MarkButton(
                      item,
                      done: done,
                      radius: 15,
                      quiet: true,
                    ),
                  ),
                ],
              ],
            ),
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
              child: RollingText(
                tr(
                  context,
                  widget.outstanding == 0
                      ? 'Nothing left to make up.'
                      : widget.outstanding == 1
                      ? '1 prayer to make up'
                      : '${formatCount(context, widget.outstanding)} prayers to make up',
                ),
                style: const TextStyle(fontSize: 15),
                alignment: AlignmentDirectional.centerStart,
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 24),
          ],
        ),
      ),
    ];
  }

  List<Widget> grid(MintPalette mint, double height) {
    final rowHeight = ((height - 24 - 232 - 28) / 5).clamp(62.0, 78.0);
    final ring = (height - 24 - 28 - rowHeight * 5).clamp(160.0, 240.0);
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
                drawIn: widget.opening,
                wave: completions,
                segments: [
                  for (final item in widget.items)
                    RingSegment(
                      color: prayerColor(mint, item.status, item.replaced),
                    ),
                ],
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RollingText(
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
                      RollingText(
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
        row(
          item.prayer.index,
          Container(
            key: item.prayer == Prayer.subuh ? widget.targetKey : null,
            height: rowHeight,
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
          drawIn: widget.opening,
          wave: completions,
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
              RollingText(
                item.prayer.label,
                style: const TextStyle(
                  fontSize: 44,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.7,
                ),
              ),
              RollingText(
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
                child: _MarkButton(
                  item,
                  done: done,
                  radius: 27,
                  text: true,
                  flies: false,
                ),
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
    required this.startDate,
    required this.olderLeft,
    required this.onOlderMadeUp,
    required this.onEditOlder,
    super.key,
  });
  final Map<Prayer, int> balances;

  /// Newest first, excluding dates that already have a linked replacement.
  final Map<Prayer, List<DateTime>> missedDates;
  final Map<Prayer, int> madeUp;
  final Set<Prayer> hasUnlinked;

  /// Null while a change is being saved.
  final VoidCallback? Function(DateTime day, Prayer prayer) onMadeUp;

  /// Prayers owed from before [startDate], which have no dates.
  final DateTime startDate;
  final Map<Prayer, int> olderLeft;
  final VoidCallback? Function(Prayer prayer) onOlderMadeUp;
  final VoidCallback onEditOlder;
  @override
  State<MintQada> createState() => _MintQadaState();
}

class _MintQadaState extends State<MintQada> {
  Prayer? chosen;
  bool showAll = false;
  final totalKey = GlobalKey();

  /// Which way the dates slide in after another prayer is chosen.
  double direction = 1;

  /// Rows that have just been made up, on their way out, and rows that came
  /// back through Undo.
  final leaving = <Prayer, Set<DateTime>>{};
  final returned = <Prayer, Set<DateTime>>{};
  int arrivals = 0;
  @override
  void didUpdateWidget(MintQada oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (Motion.off(context)) {
      leaving.clear();
      returned.clear();
      return;
    }
    for (final p in Prayer.values) {
      final before = oldWidget.missedDates[p]!.toSet();
      final after = widget.missedDates[p]!.toSet();
      final gone = leaving[p] ??= {};
      gone
        ..addAll(
          p == shownPrayer
              ? before.difference(after).intersection(listed)
              : const {},
        )
        ..removeAll(after);
      (returned[p] ??= {})
        ..removeAll(before)
        ..addAll(after.difference(before));
    }
  }

  /// Starts the "−1" on its way to the total, then records.
  void makeUp(BuildContext button, MintPalette mint, VoidCallback record) {
    flyBadge(
      button,
      target: totalKey,
      text: '−1',
      color: mint.ink,
      onColor: mint.background,
      onArrive: () {
        if (mounted) setState(() => arrivals++);
      },
    );
    record();
  }

  /// The prayer whose dates are listed. It stays put while its last date is
  /// still leaving.
  Prayer? shownPrayer;
  Set<DateTime> listed = const {};
  Prayer get prayer =>
      chosen ??
      ((leaving[shownPrayer]?.isNotEmpty ?? false) ? shownPrayer : null) ??
      Prayer.values.firstWhere(
        (p) => widget.balances[p]! > 0,
        orElse: () => Prayer.subuh,
      );

  Widget total(MintPalette mint, int outstanding, int madeUp) {
    final caption = TextStyle(fontSize: 17, height: 1.4, color: mint.onFill);
    return Container(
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
              child: Bump(
                key: totalKey,
                trigger: arrivals,
                child: RollingText(
                  formatCount(context, outstanding),
                  textKey: const ValueKey('qada-total'),
                  delay: flightTime - 120,
                  style: TextStyle(
                    fontSize: 92,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    // The comma in thousands needs more room.
                    letterSpacing: outstanding < 1000 ? -6 : -3.5,
                    color: mint.onFill,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 22),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, 'to make up'), style: caption),
                RollingText(
                  tr(context, '${formatCount(context, madeUp)} made up'),
                  delay: flightTime - 120,
                  alignment: AlignmentDirectional.centerStart,
                  style: caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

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
            drawIn: true,
            delay: flightTime - 120,
            segments: segments,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Bump(
                  key: totalKey,
                  trigger: arrivals,
                  child: RollingText(
                    formatCount(context, outstanding),
                    textKey: const ValueKey('qada-total'),
                    delay: flightTime - 120,
                    style: const TextStyle(
                      fontSize: 88,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -4,
                    ),
                  ),
                ),
                Text(
                  tr(context, 'to make up'),
                  style: const TextStyle(fontSize: 17, height: 1.35),
                ),
                RollingText(
                  tr(context, '${formatCount(context, madeUp)} made up'),
                  delay: flightTime - 120,
                  style: const TextStyle(fontSize: 17, height: 1.35),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The same for all five prayers, so thousands beside hundreds stay even.
  double get tileNumberSize {
    final most = widget.balances.values.reduce(math.max);
    return most < 1000
        ? 26
        : most < 10000
        ? 21
        : 17;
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
        child: Bump(
          trigger: selected,
          when: selected,
          scale: .06,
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
                        RollingText(
                          formatCount(context, widget.balances[p]!),
                          style: TextStyle(
                            fontSize: tileNumberSize,
                            height: 30 / tileNumberSize,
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
      ),
    );
  }

  /// Every older prayer in one row, however many there are.
  Widget older(MintPalette mint, Prayer p) {
    final left = widget.olderLeft[p]!;
    final record = widget.onOlderMadeUp(p);
    return MintRow(
      key: ValueKey('older-${p.name}'),
      child: _DateAndAction(
        date: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              olderTitle(context, widget.startDate),
              style: const TextStyle(fontSize: 15.5),
            ),
            // Without dated misses, the prayer's own number already says it.
            if (left != widget.balances[p])
              RollingText(
                tr(context, '${formatCount(context, left)} left'),
                delay: flightTime - 120,
                alignment: AlignmentDirectional.centerStart,
                style: TextStyle(fontSize: 14, color: mint.muted),
              ),
          ],
        ),
        action: Builder(
          builder: (button) => OutlinedButton(
            key: ValueKey('older-made-up-${p.name}'),
            onPressed: record == null
                ? null
                : () => makeUp(button, mint, record),
            style: madeUpStyle(mint),
            child: Text(tr(context, 'Made up')),
          ),
        ),
      ),
    );
  }

  ButtonStyle madeUpStyle(MintPalette mint) => OutlinedButton.styleFrom(
    foregroundColor: mint.ink,
    backgroundColor: Colors.transparent,
    padding: const EdgeInsets.symmetric(horizontal: 14),
  );

  void choose(Prayer p) => setState(() {
    direction = p.index < prayer.index ? -1 : 1;
    chosen = p;
    showAll = false;
  });

  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context)!;
    final outstanding = widget.balances.values.fold(0, (a, b) => a + b);
    final madeUp = widget.madeUp.values.fold(0, (a, b) => a + b);
    final prayer = shownPrayer = this.prayer;
    final dates = widget.missedDates[prayer]!;
    final limit = mint.cards ? 6 : 4;
    final kept = showAll || dates.length <= limit
        ? dates
        : dates.take(limit - 1);
    final gone = leaving[prayer] ?? const <DateTime>{};
    final back = returned[prayer] ?? const <DateTime>{};
    final shown = [...kept, ...gone]..sort((a, b) => b.compareTo(a));
    listed = shown.toSet();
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
        KeyedSubtree(
          key: ValueKey(prayer),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.olderLeft[prayer]! > 0)
                older(mint, prayer)
              else if (dates.isEmpty && gone.isEmpty)
                MintRow(child: Text(tr(context, 'Nothing left to make up.'))),
              for (final (i, day) in shown.indexed)
                Enter(
                  key: ValueKey(day),
                  enabled: !back.contains(day),
                  offset: Offset(28 * direction, 0),
                  delay: math.min(i, 8) * 35,
                  child: CollapsingRow(
                    leaving: gone.contains(day),
                    grow: back.contains(day),
                    onGone: () => setState(() => gone.remove(day)),
                    child: MintRow(
                      key: ValueKey('miss-${dateKey(day)}-${prayer.name}'),
                      child: _DateAndAction(
                        date: Text(
                          DateFormat(
                            day.year == shown.first.year
                                ? 'EEEE d MMMM'
                                : 'd MMMM y',
                            Localizations.localeOf(context).languageCode,
                          ).format(day),
                          style: const TextStyle(fontSize: 15.5),
                        ),
                        action: Builder(
                          builder: (button) => OutlinedButton(
                            key: ValueKey(
                              'made-up-${dateKey(day)}-${prayer.name}',
                            ),
                            onPressed: gone.contains(day)
                                ? null
                                : switch (widget.onMadeUp(day, prayer)) {
                                    null => null,
                                    final record => () => makeUp(
                                      button,
                                      mint,
                                      record,
                                    ),
                                  },
                            style: madeUpStyle(mint),
                            child: Text(tr(context, 'Made up')),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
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
        Padding(
          padding: EdgeInsets.only(top: mint.cards ? 4 : 10),
          child: OutlinedButton(
            key: const ValueKey('older-qada'),
            onPressed: widget.onEditOlder,
            style: OutlinedButton.styleFrom(
              foregroundColor: mint.ink,
              backgroundColor: Colors.transparent,
              minimumSize: const Size(48, 56),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
              side: BorderSide(color: mint.line, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(mint.cards ? 18 : 28),
              ),
            ),
            child: OlderQadaLabel(
              entered: widget.olderLeft.values.any((n) => n > 0),
            ),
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
                        child: RollingText(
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
