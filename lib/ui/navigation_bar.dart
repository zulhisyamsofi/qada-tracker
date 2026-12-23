import 'package:flutter/material.dart';
import '../localization.dart';
import 'app_theme.dart';
import 'color_combinations.dart';
import 'review_indicators.dart';

/// Rounded bar shared by every theme. The open tab is a pill with its icon and
/// name; the other tabs are icons whose names are tooltips and spoken labels.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    required this.selectedIndex,
    required this.onSelected,
    required this.destinationKeys,
    required this.pendingPrayerCount,
    super.key,
  });
  final int selectedIndex, pendingPrayerCount;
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
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            if (i == selectedIndex)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: _destination(context, i, colors.onPill, colors.pill),
              )
            else
              Expanded(child: _destination(context, i, colors.ink, null)),
        ],
      ),
    );
  }

  Widget _destination(BuildContext context, int index, Color ink, Color? pill) {
    final badge = index == 2 && pendingPrayerCount > 0;
    final description = tr(
      context,
      badge
          ? 'History, $pendingPrayerCount missed prayers awaiting qada'
          : labels[index],
    );
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    Widget icon = Icon(
      pill != null ? selectedIcons[index] : icons[index],
      size: 24,
      color: ink,
    );
    if (index == 2) {
      icon = Badge(
        key: const ValueKey('history-review-badge'),
        isLabelVisible: badge,
        backgroundColor: reviewIndicatorColor(context),
        textColor: reviewIndicatorTextColor(context),
        label: Text('$pendingPrayerCount', textScaler: scaler),
        child: icon,
      );
    }
    return Semantics(
      key: destinationKeys[index],
      button: true,
      selected: pill != null,
      label: description,
      onTap: () => onSelected(index),
      child: ExcludeSemantics(
        child: Tooltip(
          message: description,
          // The whole bar height responds, not only the pill or the icon.
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(32),
              onTap: () => onSelected(index),
              child: SizedBox(
                height: 64,
                child: Center(
                  widthFactor: pill == null ? null : 1,
                  child: pill == null
                      ? icon
                      : Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: pill,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              children: [
                                icon,
                                SizedBox(width: badge ? 14 : 8),
                                Text(
                                  tr(context, labels[index]),
                                  maxLines: 1,
                                  textScaler: scaler,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: ink,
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
