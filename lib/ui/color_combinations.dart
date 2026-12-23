import 'package:flutter/material.dart';
import '../model.dart';

/// The flat colours of one combination in light or dark mode.
class Combination {
  const Combination({
    required this.background,
    required this.soft,
    required this.line,
    required this.muted,
    required this.ink,
    required this.fill,
    required this.onFill,
  });
  final Color background, soft, line, muted, ink, fill, onFill;
}

/// Missed stays red in every combination, so none of them uses red, orange, or
/// another colour that could be mistaken for it.
///
/// The home-screen widget repeats these values in
/// `res/drawable/widget_<name>_*.xml` and `PrayerHomeWidget.kt`.
const combinations =
    <AppColor, ({String label, Combination light, Combination dark})>{
      AppColor.mint: (
        label: 'Mint and forest',
        light: Combination(
          background: Color(0xff98ebc4),
          soft: Color(0xffc4f6df),
          line: Color(0xff5dbb90),
          muted: Color(0xff1f5a43),
          ink: Color(0xff07301f),
          fill: Color(0xff07301f),
          onFill: Color(0xff98ebc4),
        ),
        dark: Combination(
          background: Color(0xff07301f),
          soft: Color(0xff124631),
          line: Color(0xff2c6d50),
          muted: Color(0xff93cbb1),
          ink: Color(0xffd9f8e9),
          fill: Color(0xff98ebc4),
          onFill: Color(0xff07301f),
        ),
      ),
      AppColor.snow: (
        label: 'White and mint',
        light: Combination(
          background: Color(0xfff7fbf8),
          soft: Color(0xffdcf3e7),
          line: Color(0xff8fc4aa),
          muted: Color(0xff40604f),
          ink: Color(0xff10301f),
          fill: Color(0xff17694a),
          onFill: Color(0xffffffff),
        ),
        dark: Combination(
          background: Color(0xff121614),
          soft: Color(0xff222926),
          line: Color(0xff47524c),
          muted: Color(0xffaebdb5),
          ink: Color(0xfff1f6f3),
          fill: Color(0xff98ebc4),
          onFill: Color(0xff07301f),
        ),
      ),
      AppColor.sky: (
        label: 'White and blue',
        light: Combination(
          background: Color(0xfff8fafd),
          soft: Color(0xffe0eafa),
          line: Color(0xff9db4da),
          muted: Color(0xff46566f),
          ink: Color(0xff14233f),
          fill: Color(0xff1f4fa8),
          onFill: Color(0xffffffff),
        ),
        dark: Combination(
          background: Color(0xff121418),
          soft: Color(0xff23272f),
          line: Color(0xff4a515e),
          muted: Color(0xffb2bbc9),
          ink: Color(0xfff2f5fa),
          fill: Color(0xffa9c8ff),
          onFill: Color(0xff10244a),
        ),
      ),
      AppColor.blue: (
        label: 'Blue and yellow',
        light: Combination(
          background: Color(0xffffe066),
          soft: Color(0xfffff1b3),
          line: Color(0xffc9a52a),
          muted: Color(0xff45506f),
          ink: Color(0xff12204a),
          fill: Color(0xff2450e0),
          onFill: Color(0xffffffff),
        ),
        dark: Combination(
          background: Color(0xff0e1730),
          soft: Color(0xff1d2a50),
          line: Color(0xff3d4f85),
          muted: Color(0xffb3c0e2),
          ink: Color(0xfff3f6ff),
          fill: Color(0xffffd84a),
          onFill: Color(0xff12204a),
        ),
      ),
      AppColor.teal: (
        label: 'Teal and mango',
        light: Combination(
          background: Color(0xffffc163),
          soft: Color(0xffffe0ad),
          line: Color(0xffcf8c26),
          muted: Color(0xff3b4c43),
          ink: Color(0xff0b3032),
          fill: Color(0xff0e5e5b),
          onFill: Color(0xffffffff),
        ),
        dark: Combination(
          background: Color(0xff0b3b3c),
          soft: Color(0xff164c4a),
          line: Color(0xff3a7774),
          muted: Color(0xffb4d6cf),
          ink: Color(0xfff1fbf6),
          fill: Color(0xffffb938),
          onFill: Color(0xff0b3032),
        ),
      ),
      AppColor.lime: (
        label: 'Green and lime',
        light: Combination(
          background: Color(0xffcff05e),
          soft: Color(0xffe8f9ae),
          line: Color(0xff94b52c),
          muted: Color(0xff3c5637),
          ink: Color(0xff10301f),
          fill: Color(0xff0f6b45),
          onFill: Color(0xffffffff),
        ),
        dark: Combination(
          background: Color(0xff0d2218),
          soft: Color(0xff1b3b2b),
          line: Color(0xff3b6650),
          muted: Color(0xffaecbb9),
          ink: Color(0xfff1faf0),
          fill: Color(0xffcff05e),
          onFill: Color(0xff10301f),
        ),
      ),
      AppColor.navy: (
        label: 'Navy and pink',
        light: Combination(
          background: Color(0xffffc2d2),
          soft: Color(0xffffe4eb),
          line: Color(0xffd98aa1),
          muted: Color(0xff4a4f77),
          ink: Color(0xff1d2c5e),
          fill: Color(0xff1d2c5e),
          onFill: Color(0xffffffff),
        ),
        dark: Combination(
          background: Color(0xff121a38),
          soft: Color(0xff232e58),
          line: Color(0xff4a5690),
          muted: Color(0xffd9b6c5),
          ink: Color(0xffffe3ec),
          fill: Color(0xfff4f5ff),
          onFill: Color(0xff1d2c5e),
        ),
      ),
      AppColor.plum: (
        label: 'Plum and lilac',
        light: Combination(
          background: Color(0xffd6c4ff),
          soft: Color(0xffece3ff),
          line: Color(0xff9d82db),
          muted: Color(0xff553d7d),
          ink: Color(0xff2b1050),
          fill: Color(0xff43207a),
          onFill: Color(0xffffffff),
        ),
        dark: Combination(
          background: Color(0xff1f1036),
          soft: Color(0xff35205a),
          line: Color(0xff61468f),
          muted: Color(0xffc3b1e3),
          ink: Color(0xfff4eeff),
          fill: Color(0xffd0b8ff),
          onFill: Color(0xff2b1050),
        ),
      ),
      AppColor.sand: (
        label: 'Charcoal and sand',
        light: Combination(
          background: Color(0xffe6d5b8),
          soft: Color(0xfff6ecda),
          line: Color(0xffb39d76),
          muted: Color(0xff57503f),
          ink: Color(0xff2a2824),
          fill: Color(0xff2a2824),
          onFill: Color(0xfff6ecda),
        ),
        dark: Combination(
          background: Color(0xff1d1c1a),
          soft: Color(0xff322f2a),
          line: Color(0xff5c564b),
          muted: Color(0xffc6bba6),
          ink: Color(0xfff6efe2),
          fill: Color(0xffe6d5b8),
          onFill: Color(0xff2a2824),
        ),
      ),
    };

/// Moves Original's greens to another combination. Each colour keeps its
/// luminance, so text contrast stays the same in every combination.
class Tint extends ThemeExtension<Tint> {
  const Tint(this.color, this.brightness);
  final AppColor color;
  final Brightness brightness;
  static final _cache = <(AppColor, Brightness, bool, Color), Color>{};

  static Tint of(BuildContext context) =>
      Theme.of(context).extension<Tint>() ??
      const Tint(AppColor.mint, Brightness.light);

  /// For backgrounds, cards, and their borders.
  Color surface(Color green) => _move(green, true);

  /// For text, icons, and selected controls.
  Color accent(Color green) => _move(green, false);

  /// For the selected tab, which shows the second colour in light mode.
  Color highlight(Color green) => _move(green, brightness == Brightness.light);

  Color _move(Color green, bool surface) {
    if (color == AppColor.mint) return green;
    return _cache.putIfAbsent((color, brightness, surface, green), () {
      final set = combinations[color]!;
      // Dark accents also follow the light main colour, because yellow, mango,
      // and sand would read as Original's amber "needs review" state. Lime does
      // not, and tells this combination apart from mint.
      final target = HSLColor.fromColor(
        !surface
            ? brightness == Brightness.dark && color == AppColor.lime
                  ? set.dark.fill
                  : set.light.fill
            : brightness == Brightness.dark
            ? set.dark.background
            : set.light.background,
      );
      final source = HSLColor.fromColor(green);
      final saturation = (source.saturation * target.saturation / .7).clamp(
        0.0,
        1.0,
      );
      final luminance = green.computeLuminance();
      var low = 0.0, high = 1.0;
      for (var i = 0; i < 16; i++) {
        final middle = (low + high) / 2;
        final candidate = HSLColor.fromAHSL(
          1,
          target.hue,
          saturation,
          middle,
        ).toColor();
        candidate.computeLuminance() < luminance ? low = middle : high = middle;
      }
      return HSLColor.fromAHSL(
        green.a,
        target.hue,
        saturation,
        (low + high) / 2,
      ).toColor();
    });
  }

  @override
  Tint copyWith() => this;
  @override
  Tint lerp(Tint? other, double t) => t < .5 || other == null ? this : other;
}
