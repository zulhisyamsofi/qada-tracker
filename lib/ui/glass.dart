import 'dart:ui';
import 'package:flutter/material.dart';
import 'app_theme.dart';
import 'color_combinations.dart';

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
