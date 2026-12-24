import '../localization.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../model.dart';
import 'app_theme.dart';
import 'motion.dart';
import 'prayer_ring.dart';
import 'review_indicators.dart';

/// Editable Gregorian calendar with completed and pending prayer badges.
class HistoryCalendar extends StatefulWidget {
  const HistoryCalendar({
    required this.selectedDate,
    required this.today,
    required this.pendingPrayerCounts,
    required this.onDateChanged,
    this.exemptDays = const {},
    this.completedDays = const {},
    this.onTodaySelected,
    this.showSelection = true,
    this.dayColors,
    super.key,
  });
  final DateTime selectedDate, today;
  final Map<DateTime, int> pendingPrayerCounts;
  final Set<DateTime> exemptDays;
  final Set<DateTime> completedDays;
  final ValueChanged<DateTime> onDateChanged;
  final VoidCallback? onTodaySelected;
  final bool showSelection;

  /// One colour per prayer for tracked days, used by the mint themes.
  final List<Color>? Function(DateTime day)? dayColors;
  @override
  State<HistoryCalendar> createState() => _HistoryCalendarState();
}

class _HistoryCalendarState extends State<HistoryCalendar> {
  late DateTime month;

  /// Which way the days slide in: 1 for a later month, -1 for an earlier one.
  double direction = 0;
  void showMonth(DateTime next) {
    if (next == month) return;
    direction = next.isAfter(month) ? 1 : -1;
    month = next;
  }

  DateTime monthOf(DateTime date) => DateTime(date.year, date.month);
  @override
  void initState() {
    super.initState();
    month = monthOf(widget.selectedDate);
  }

  @override
  void didUpdateWidget(HistoryCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (monthOf(oldWidget.selectedDate) != monthOf(widget.selectedDate)) {
      showMonth(monthOf(widget.selectedDate));
    }
    if (month.isAfter(monthOf(widget.today))) showMonth(monthOf(widget.today));
  }

  Future<void> chooseDate() async {
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final candidate = DateTime(
      month.year,
      month.month,
      math.min(widget.selectedDate.day, days),
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: candidate.isAfter(widget.today) ? widget.today : candidate,
      firstDate: earliestJournalDay,
      lastDate: widget.today,
      currentDate: widget.today,
      helpText: tr(context, 'Choose a date'),
    );
    if (!mounted || picked == null) return;
    setState(() => showMonth(monthOf(picked)));
    selectDate(picked);
  }

  void selectDate(DateTime date) {
    if (date == widget.today && widget.onTodaySelected != null) {
      widget.onTodaySelected!();
    } else {
      widget.onDateChanged(date);
    }
  }

  Widget dayCell(DateTime date) {
    final theme = Theme.of(context);
    final enabled =
        !date.isBefore(earliestJournalDay) && !date.isAfter(widget.today);
    final selected = widget.showSelection && date == widget.selectedDate;
    final isToday = date == widget.today;
    final pendingCount = date.isBefore(widget.today)
        ? widget.pendingPrayerCounts[date] ?? 0
        : 0;
    final pending = pendingCount > 0;
    final exempt = widget.exemptDays.contains(date);
    final completed = widget.completedDays.contains(date);
    final red = reviewIndicatorColor(context);
    final text = !enabled
        ? theme.colorScheme.onSurface.withValues(alpha: .35)
        : pending
        ? red
        : selected
        ? theme.colorScheme.onPrimary
        : isToday
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurface;
    final onTap = enabled ? () => selectDate(date) : null;
    final mint = MintPalette.of(context);
    return Semantics(
      label:
          '${DateFormat.yMMMMEEEEd(Localizations.localeOf(context).languageCode).format(date)}${isToday ? ', today' : ''}${isToday && widget.onTodaySelected != null ? ', opens Today' : ''}'
          '${completed ? tr(context, ', all five prayers completed') : ''}${pending ? ', ${tr(context, '$pendingCount missed prayers awaiting qada')}' : ''}${exempt ? ', exempt, no prayers required' : ''}',
      button: true,
      enabled: enabled,
      selected: selected,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Bump(
          trigger: selected,
          when: selected,
          child: mint != null
              ? mintDay(mint, date, enabled, selected, onTap)
              : SizedBox(
                  height: 48,
                  child: InkWell(
                    key: ValueKey('history-date-${dateKey(date)}'),
                    onTap: onTap,
                    customBorder: const CircleBorder(),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: DecoratedBox(
                            key: ValueKey('history-day-${dateKey(date)}'),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected
                                  ? pending
                                        ? red.withValues(alpha: .16)
                                        : theme.colorScheme.primary
                                  : exempt
                                  ? theme.colorScheme.surfaceContainerHighest
                                  : null,
                              border: pending
                                  ? Border.all(color: red, width: 2)
                                  : isToday && !selected
                                  ? Border.all(
                                      color: theme.colorScheme.primary,
                                      width: 1.2,
                                    )
                                  : null,
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Center(
                                  child: Text(
                                    tr(context, '${date.day}'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: text,
                                      fontWeight: pending || selected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (completed || pending)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      key: ValueKey(
                                        '${completed ? 'history-completed' : 'history-pending'}-${dateKey(date)}',
                                      ),
                                      constraints: const BoxConstraints(
                                        minWidth: 16,
                                        minHeight: 16,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: completed
                                            ? theme.colorScheme.primary
                                            : red,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: completed
                                          ? Icon(
                                              Icons.check_rounded,
                                              size: 12,
                                              color:
                                                  theme.colorScheme.onPrimary,
                                            )
                                          : Text(
                                              '$pendingCount',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: reviewIndicatorTextColor(
                                                  context,
                                                ),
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
                ),
        ),
      ),
    );
  }

  Widget mintDay(
    MintPalette mint,
    DateTime date,
    bool enabled,
    bool selected,
    VoidCallback? onTap,
  ) {
    final colors = enabled ? widget.dayColors?.call(date) : null;
    final isToday = date == widget.today;
    final filled = selected && mint.cards;
    final number = Text(
      '${date.day}',
      style: TextStyle(
        fontSize: mint.cards ? 16 : 13,
        fontWeight: enabled ? FontWeight.w700 : FontWeight.w400,
        color: !enabled
            ? mint.muted.withValues(alpha: .7)
            : filled
            ? mint.onFill
            : mint.ink,
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        key: ValueKey('history-day-${dateKey(date)}'),
        color: filled
            ? mint.fill
            : enabled && (mint.cards || selected)
            ? mint.soft
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(mint.cards ? 13 : 16),
          side: isToday
              ? BorderSide(color: mint.ink, width: 1.5)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('history-date-${dateKey(date)}'),
          onTap: onTap,
          child: SizedBox(
            height: mint.cards ? 52 : 46,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: mint.cards
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          number,
                          if (enabled) ...[
                            const SizedBox(height: 4),
                            SizedBox(
                              height: 7,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final color in colors ?? const <Color>[])
                                    AnimatedContainer(
                                      duration: Motion.ms(context, 300),
                                      width: 6,
                                      height: 7,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(2),
                                        color: color == mint.fill && filled
                                            ? mint.onFill
                                            : color == mint.soft
                                            ? null
                                            : color,
                                        border: color == mint.soft
                                            ? Border.all(
                                                color: filled
                                                    ? mint.onFill
                                                    : mint.ink,
                                              )
                                            : null,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      )
                    : colors == null
                    ? number
                    : MiniRing(
                        size: 38,
                        colors: [
                          for (final color in colors)
                            color == mint.soft ? mint.line : color,
                        ],
                        child: number,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context);
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final offset =
        (month.weekday % 7 - localizations.firstDayOfWeekIndex + 7) % 7;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final rows = (offset + days + 6) ~/ 7;
    return Padding(
      padding: EdgeInsets.all(mint == null ? 8 : 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextButton(
                  key: const ValueKey('history-choose-date'),
                  onPressed: chooseDate,
                  style: TextButton.styleFrom(padding: const EdgeInsets.all(8)),
                  child: Text(
                    tr(
                      context,
                      DateFormat.yMMMM(
                        Localizations.localeOf(context).languageCode,
                      ).format(month),
                    ),
                    textAlign: TextAlign.start,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: tr(context, localizations.previousMonthTooltip),
                onPressed: month.isAfter(monthOf(earliestJournalDay))
                    ? () => setState(
                        () => showMonth(DateTime(month.year, month.month - 1)),
                      )
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: tr(context, localizations.nextMonthTooltip),
                onPressed: month.isBefore(monthOf(widget.today))
                    ? () => setState(
                        () => showMonth(DateTime(month.year, month.month + 1)),
                      )
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: FocusTraversalGroup(
              child: Column(
                children: [
                  Row(
                    children: [
                      for (var col = 0; col < 7; col++)
                        Expanded(
                          child: SizedBox(
                            height: 32,
                            child: Center(
                              child: Text(
                                tr(
                                  context,
                                  localizations.narrowWeekdays[(col +
                                          localizations.firstDayOfWeekIndex) %
                                      7],
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Enter(
                    key: ValueKey(month),
                    enabled: direction != 0,
                    offset: Offset(36 * direction, 0),
                    child: Column(
                      children: [
                        for (var row = 0; row < rows; row++)
                          Row(
                            children: [
                              for (var col = 0; col < 7; col++)
                                Expanded(
                                  child:
                                      row * 7 + col - offset + 1 < 1 ||
                                          row * 7 + col - offset + 1 > days
                                      ? const SizedBox(height: 48)
                                      : dayCell(
                                          DateTime(
                                            month.year,
                                            month.month,
                                            row * 7 + col - offset + 1,
                                          ),
                                        ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (mint == null && widget.onTodaySelected != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                tr(context, 'Tap today’s date to open Today.'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (widget.exemptDays.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  const Icon(Icons.pause_circle_outline, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr(context, 'Shaded dates are exempt'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          if (mint == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.circle_outlined,
                    size: 16,
                    color: reviewIndicatorColor(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr(context, 'Missed prayers awaiting qada on past dates'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
