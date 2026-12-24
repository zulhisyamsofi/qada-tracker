import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../localization.dart';
import 'app_theme.dart';
import 'color_combinations.dart';
import 'motion.dart';
import 'review_indicators.dart';

/// Rounded bar shared by every theme. The open tab is a pill with its icon and
/// name; the other tabs are icons whose names are tooltips and spoken labels.
///
/// The pill slides to the tab that opens while its name unfolds.
class AppNavigationBar extends StatefulWidget {
  const AppNavigationBar({
    required this.selectedIndex,
    required this.onSelected,
    required this.destinationKeys,
    required this.pendingPrayerCount,
    this.qadaArrivals = 0,
    super.key,
  });
  final int selectedIndex, pendingPrayerCount;

  /// The Qada icon turns once each time this grows.
  final int qadaArrivals;
  final ValueChanged<int> onSelected;
  final List<GlobalKey> destinationKeys;
  static const labels = ['Today', 'Qada', 'History', 'Settings'];
  static const icons = [
    Icons.wb_sunny_outlined,
    Icons.restart_alt_rounded,
    Icons.calendar_month_outlined,
    Icons.settings_outlined,
  ];
  static const selectedIcons = [
    Icons.wb_sunny_rounded,
    Icons.restart_alt_rounded,
    Icons.calendar_month_rounded,
    Icons.settings_rounded,
  ];

  @override
  State<AppNavigationBar> createState() => _AppNavigationBarState();
}

class _AppNavigationBarState extends State<AppNavigationBar>
    with SingleTickerProviderStateMixin {
  static const pillLimit = 150.0;
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    value: 1,
  );

  /// How open each tab was when the last tap came, from 0 to 1.
  late List<double> from = _only(widget.selectedIndex);
  static List<double> _only(int index) => [
    for (var i = 0; i < AppNavigationBar.labels.length; i++) i == index ? 1 : 0,
  ];
  List<double> get open {
    final to = _only(widget.selectedIndex);
    final t = Curves.easeInOutCubicEmphasized.transform(controller.value);
    return [for (final (i, value) in from.indexed) value + (to[i] - value) * t];
  }

  @override
  void didUpdateWidget(AppNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex == widget.selectedIndex) return;
    if (Motion.off(context)) {
      controller.value = 1;
      return;
    }
    final to = _only(oldWidget.selectedIndex);
    final t = Curves.easeInOutCubicEmphasized.transform(controller.value);
    from = [for (final (i, v) in from.indexed) v + (to[i] - v) * t];
    controller.forward(from: 0);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  bool badge(int index) => index == 2 && widget.pendingPrayerCount > 0;
  TextScaler get scaler =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
  static const labelStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w800,
  );

  double pillWidth(int index) {
    final painter = TextPainter(
      text: TextSpan(
        text: tr(context, AppNavigationBar.labels[index]),
        style: DefaultTextStyle.of(context).style.merge(labelStyle),
      ),
      textScaler: scaler,
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    // Rounded up, so the name never has to shrink by a fraction of a pixel.
    final width = painter.width.ceilToDouble() + 24 + (badge(index) ? 14 : 8);
    painter.dispose();
    return math.min(width + 32, pillLimit);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mint = MintPalette.of(context);
    final tint = Tint.of(context);
    final dark = scheme.brightness == Brightness.dark;
    final colors = mint != null
        ? (bar: mint.soft, pill: mint.fill, onPill: mint.onFill, ink: mint.ink)
        : (
            bar: dark
                ? Colors.white.withValues(alpha: .1)
                : tint.accent(const Color(0xffd3efe2)),
            pill: tint.highlight(
              dark ? const Color(0xffa4ebd0) : const Color(0xff9ceac5),
            ),
            onPill: tint.accent(const Color(0xff103b2c)),
            ink: scheme.onSurface,
          );
    final count = AppNavigationBar.labels.length;
    final pills = [for (var i = 0; i < count; i++) pillWidth(i)];
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      height: 64,
      decoration: BoxDecoration(
        color: colors.bar,
        borderRadius: BorderRadius.circular(32),
        border: MediaQuery.highContrastOf(context)
            ? Border.all(color: mint?.line ?? scheme.outline)
            : null,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final open = this.open;
            var pill = 0.0;
            for (var i = 0; i < count; i++) {
              pill += open[i] * pills[i];
            }
            final rest = (constraints.maxWidth - pill) / (count - 1);
            final widths = [
              for (var i = 0; i < count; i++)
                open[i] * pills[i] + (1 - open[i]) * rest,
            ];
            var start = 0.0, left = 0.0;
            for (var i = 0; i < count; i++) {
              left += open[i] * start;
              start += widths[i];
            }
            return Stack(
              children: [
                PositionedDirectional(
                  start: left,
                  width: pill,
                  top: 10,
                  bottom: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.pill,
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < count; i++)
                      SizedBox(
                        width: widths[i],
                        child: _destination(
                          context,
                          i,
                          open[i],
                          pills[i],
                          Color.lerp(colors.ink, colors.onPill, open[i])!,
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _destination(
    BuildContext context,
    int index,
    double open,
    double pill,
    Color ink,
  ) {
    final selected = index == widget.selectedIndex;
    final badge = this.badge(index);
    final label = AppNavigationBar.labels[index];
    final description = tr(
      context,
      badge
          ? 'History, ${widget.pendingPrayerCount} missed prayers awaiting qada'
          : label,
    );
    Widget icon = Icon(
      selected
          ? AppNavigationBar.selectedIcons[index]
          : AppNavigationBar.icons[index],
      size: 24,
      color: ink,
    );
    if (index == 1) {
      icon = Bump(
        trigger: widget.qadaArrivals,
        scale: .35,
        turns: -1,
        child: icon,
      );
    }
    if (index == 2) {
      icon = Badge(
        key: const ValueKey('history-review-badge'),
        isLabelVisible: badge,
        backgroundColor: reviewIndicatorColor(context),
        textColor: reviewIndicatorTextColor(context),
        label: Text('${widget.pendingPrayerCount}', textScaler: scaler),
        child: icon,
      );
    }
    void onTap() => widget.onSelected(index);
    return Semantics(
      key: widget.destinationKeys[index],
      button: true,
      selected: selected,
      label: description,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Tooltip(
          message: description,
          // The whole bar height responds, not only the pill or the icon.
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(32),
              // The sliding pill answers the tap; a ripple would dull it.
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
              onTap: onTap,
              child: SizedBox(
                height: 64,
                child: Center(
                  child: open == 0
                      ? icon
                      : SizedBox(
                          width: (pill - 32) * open + 24 * (1 - open),
                          height: 44,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              children: [
                                icon,
                                // The name unfolds from the icon.
                                ClipRect(
                                  child: Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    widthFactor: open,
                                    child: Opacity(
                                      opacity: open,
                                      child: Padding(
                                        padding: EdgeInsetsDirectional.only(
                                          start: badge ? 14 : 8,
                                        ),
                                        child: Text(
                                          tr(context, label),
                                          maxLines: 1,
                                          textScaler: scaler,
                                          style: labelStyle.copyWith(
                                            color: ink,
                                          ),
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
}
