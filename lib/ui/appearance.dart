import 'package:flutter/material.dart';
import '../localization.dart';
import '../model.dart';
import 'app_theme.dart';
import 'color_combinations.dart';
import 'motion.dart';
import 'prayer_ring.dart';

const styleLabels = {
  AppStyle.mintGrid: 'Mint grid',
  AppStyle.grid: 'Grid',
  AppStyle.ring: 'Ring',
  AppStyle.original: 'Original',
};

/// Theme and colour choices. Each tap applies at once, so the screen behind
/// and this sheet show the result.
class AppearancePicker extends StatelessWidget {
  const AppearancePicker({
    required this.style,
    required this.color,
    required this.onStyle,
    required this.onColor,
    super.key,
  });
  final AppStyle style;
  final AppColor color;
  final ValueChanged<AppStyle> onStyle;
  final ValueChanged<AppColor> onColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    // Enlarged text needs wider options.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    Widget heading(String text) => Semantics(
      header: true,
      child: Text(
        tr(context, text),
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          heading('Theme'),
          const SizedBox(height: 10),
          _Options(
            // Four across would split names on narrow phones.
            columns: large || MediaQuery.sizeOf(context).width < 350 ? 2 : 4,
            children: [
              for (final MapEntry(key: value, value: label)
                  in styleLabels.entries)
                _Option(
                  key: ValueKey('app-style-${value.name}'),
                  label: label,
                  selected: value == style,
                  onTap: () => onStyle(value),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: StylePreview(
                      value == AppStyle.original
                          ? null
                          : MintPalette(value, theme.brightness, color: color),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          heading('Colors'),
          const SizedBox(height: 10),
          _Options(
            columns: large ? 2 : 3,
            children: [
              for (final MapEntry(key: value, value: set)
                  in combinations.entries)
                _Option(
                  key: ValueKey('app-color-${value.name}'),
                  label: set.label,
                  selected: value == color,
                  onTap: () => onColor(value),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: _Dots(dark ? set.dark : set.light),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Equal columns, with every option in a row as tall as the tallest.
class _Options extends StatelessWidget {
  const _Options({required this.columns, required this.children});
  final int columns;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      for (var start = 0; start < children.length; start += columns)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (var i = start; i < start + columns; i++)
                Expanded(
                  child: i < children.length ? children[i] : const SizedBox(),
                ),
            ],
          ),
        ),
    ],
  );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
    super.key,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: tr(context, label),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Bump(
          trigger: selected,
          when: selected,
          scale: .06,
          child: AnimatedContainer(
            duration: Motion.ms(context, 220),
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                width: selected ? 2.5 : 1,
                color: selected ? scheme.primary : scheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                child,
                const SizedBox(height: 6),
                Text(
                  tr(context, label),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    color: scheme.onSurface,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
