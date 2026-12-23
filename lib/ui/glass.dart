import '../localization.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'color_combinations.dart';
import 'review_indicators.dart';

class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final mint = MintPalette.of(context);
    final tint = Tint.of(context);
    if (mint != null) return ColoredBox(color: mint.background, child: child);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? [
                        tint.surface(const Color(0xff0b2a21)),
                        tint.surface(const Color(0xff061e17)),
                        tint.surface(const Color(0xff10382b)),
                      ]
                    : [
                        tint.surface(const Color(0xffedf9f2)),
                        tint.surface(const Color(0xffe5f7ee)),
                        tint.surface(const Color(0xffd9f5e8)),
                      ],
              ),
            ),
          ),
        ),
        if (!MediaQuery.highContrastOf(context)) ...[
          Positioned(
            top: size.height * .1,
            right: -size.width * .3,
            width: size.width * 1.05,
            height: size.width * 1.05,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: dark
                        ? [
                            tint
                                .surface(const Color(0xff208367))
                                .withValues(alpha: .4),
                            Colors.transparent,
                          ]
                        : [
                            tint
                                .surface(const Color(0xff9eeacb))
                                .withValues(alpha: .5),
                            Colors.transparent,
                          ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: size.height * .08,
            left: -size.width * .4,
            width: size.width * 1.3,
            height: size.width * 1.3,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: dark
                        ? [
                            tint
                                .surface(const Color(0xff127655))
                                .withValues(alpha: .32),
                            Colors.transparent,
                          ]
                        : [
                            tint
                                .surface(const Color(0xff94e6c1))
                                .withValues(alpha: .38),
                            Colors.transparent,
                          ],
                  ),
                ),
              ),
            ),
          ),
        ],
        child,
      ],
    );
  }
}

/// Blur is opt-in for the summary/navigation, not every scrolling row.
class GlassCard extends StatelessWidget {
  const GlassCard({
    required this.child,
    this.margin = const EdgeInsets.only(bottom: 10),
    this.color,
    this.borderColor,
    this.borderWidth,
    this.leadingBorderColor,
    this.solid = false,
    this.frosted = false,
    this.radius = 24,
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final double? borderWidth;
  final Color? leadingBorderColor;
  final bool solid;
  final bool frosted;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final contrast = MediaQuery.highContrastOf(context);
    final mint = MintPalette.of(context);
    if (mint != null) {
      // Grid and Ring are flat; Mint grid groups content on solid cards.
      return Padding(
        padding: margin,
        child: Material(
          color: mint.cards ? mint.soft : Colors.transparent,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(mint.cards ? 20 : 0),
            side: contrast && mint.cards
                ? BorderSide(color: mint.line)
                : BorderSide.none,
          ),
          child: child,
        ),
      );
    }
    final tint = Tint.of(context);
    final base = color ?? theme.colorScheme.surface;
    final decoration = BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      color: solid ? base : null,
      gradient: solid
          ? null
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: contrast
                  ? [theme.colorScheme.surface, theme.colorScheme.surface]
                  : dark
                  ? [
                      Color.lerp(
                        base,
                        tint.surface(const Color(0xff437f6a)),
                        .25,
                      )!.withValues(alpha: .72),
                      base.withValues(alpha: .52),
                    ]
                  : [
                      Color.lerp(
                        base,
                        Colors.white,
                        color == null ? .65 : .18,
                      )!.withValues(alpha: .86),
                      base.withValues(alpha: .58),
                    ],
            ),
      border: Border.all(
        color:
            borderColor ??
            (contrast
                ? theme.colorScheme.outline
                : dark
                ? tint.surface(const Color(0xffa6dbc6)).withValues(alpha: .42)
                : Colors.white.withValues(alpha: .94)),
        width: borderWidth ?? (contrast ? 1.8 : 1.2),
      ),
    );
    final leadingBorder = leadingBorderColor;
    Widget panel = DecoratedBox(
      decoration: decoration,
      child: Material(
        type: MaterialType.transparency,
        child: leadingBorder == null
            ? child
            : Stack(
                children: [
                  child,
                  PositionedDirectional(
                    start: 0,
                    top: 0,
                    bottom: 0,
                    width: 4,
                    child: IgnorePointer(
                      child: ColoredBox(color: leadingBorder),
                    ),
                  ),
                ],
              ),
      ),
    );
    if (frosted && !contrast) {
      panel = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: panel,
      );
    }
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: (dark ? Colors.black : tint.surface(const Color(0xff1c7653)))
                .withValues(alpha: dark ? 0.08 : 0.015),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: panel,
      ),
    );
  }
}

class GlassNavigationBar extends StatelessWidget {
  const GlassNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.destinationKeys,
    this.pendingPrayerCount = 0,
    super.key,
  });
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<GlobalKey>? destinationKeys;
  final int pendingPrayerCount;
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
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tint = Tint.of(context);
    final accent = tint.highlight(
      dark ? const Color(0xffa4ebd0) : const Color(0xff9ceac5),
    );
    return Row(
      children: [
        for (var index = 0; index < labels.length; index++)
          Expanded(
            child: Semantics(
              key: destinationKeys?[index],
              button: true,
              selected: index == selectedIndex,
              label: tr(
                context,
                index == 2 && pendingPrayerCount > 0
                    ? 'History, $pendingPrayerCount missed prayers awaiting qada'
                    : labels[index],
              ),
              onTap: () => onDestinationSelected(index),
              child: ExcludeSemantics(
                child: Tooltip(
                  message: tr(
                    context,
                    index == 2 && pendingPrayerCount > 0
                        ? 'History, $pendingPrayerCount missed prayers awaiting qada'
                        : labels[index],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: InkWell(
                      onTap: () => onDestinationSelected(index),
                      borderRadius: BorderRadius.circular(31),
                      child: AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 160),
                        constraints: const BoxConstraints(minHeight: 64),
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 2,
                        ),
                        decoration: BoxDecoration(
                          color: index == selectedIndex
                              ? accent
                              : theme.colorScheme.onSurface.withValues(
                                  alpha: .06,
                                ),
                          borderRadius: BorderRadius.circular(31),
                          border: Border.all(
                            color: index == selectedIndex
                                ? Colors.white.withValues(alpha: .35)
                                : Colors.transparent,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (index == 2)
                              Badge(
                                key: const ValueKey('history-review-badge'),
                                label: Text(
                                  tr(context, '$pendingPrayerCount'),
                                  textScaler: MediaQuery.textScalerOf(
                                    context,
                                  ).clamp(maxScaleFactor: 1.3),
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                                isLabelVisible: pendingPrayerCount > 0,
                                backgroundColor: reviewIndicatorColor(context),
                                textColor: reviewIndicatorTextColor(context),
                                child: Icon(
                                  icons[index],
                                  size: 23,
                                  color: index == selectedIndex
                                      ? tint.accent(const Color(0xff103b2c))
                                      : theme.colorScheme.onSurface,
                                ),
                              )
                            else
                              Icon(
                                index == 0 && index == selectedIndex
                                    ? Icons.wb_sunny_rounded
                                    : icons[index],
                                size: 23,
                                color: index == selectedIndex
                                    ? tint.accent(const Color(0xff103b2c))
                                    : theme.colorScheme.onSurface,
                              ),
                            const SizedBox(height: 4),
                            // Fit full destination names in the fixed tab
                            // bar; tooltips and semantics retain their labels.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                tr(context, labels[index]),
                                maxLines: 1,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: index == selectedIndex
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                  color: index == selectedIndex
                                      ? tint.accent(const Color(0xff103b2c))
                                      : theme.colorScheme.onSurface,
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
      ],
    );
  }
}
