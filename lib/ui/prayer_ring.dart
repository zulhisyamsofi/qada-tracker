import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../model.dart';
import 'app_theme.dart';
import 'color_combinations.dart';

class RingSegment {
  const RingSegment({
    required this.color,
    this.weight = 1,
    this.outlined = false,
    this.label,
    this.detail,
    this.textColor,
    this.semanticLabel,
  });
  final Color color;

  /// Share of the circle relative to the other segments.
  final double weight;
  final bool outlined;
  final String? label, detail, semanticLabel;
  final Color? textColor;
}

/// A segmented ring that starts at twelve o'clock and runs clockwise.
class PrayerRing extends StatelessWidget {
  const PrayerRing({
    required this.segments,
    required this.size,
    this.radius = 160,
    this.stroke = 58,
    this.gap = 5,
    this.onTap,
    this.child,
    super.key,
  });
  final List<RingSegment> segments;
  final double size;

  /// Radius, stroke, and gap (degrees) on a 400-unit canvas.
  final double radius, stroke, gap;
  final ValueChanged<int>? onTap;
  final Widget? child;

  int? _segmentAt(Offset position) {
    final scale = size / 400;
    final offset = (position - Offset(size / 2, size / 2)) / scale;
    if ((offset.distance - radius).abs() > stroke / 2 + 8) return null;
    var turn = (math.atan2(offset.dx, -offset.dy) / (2 * math.pi)) % 1;
    final total = segments.fold(0.0, (sum, s) => sum + s.weight);
    for (var i = 0; i < segments.length; i++) {
      final share = segments[i].weight / total;
      if (turn < share) return i;
      turn -= share;
    }
    return segments.length - 1;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ring = CustomPaint(
      size: Size.square(size),
      painter: _RingPainter(
        segments: segments,
        radius: radius,
        stroke: stroke,
        gap: gap,
        outline: theme.colorScheme.onSurface,
        fontFamily: theme.textTheme.bodyMedium?.fontFamily,
        textScale: MediaQuery.textScalerOf(
          context,
        ).clamp(maxScaleFactor: 1.2).scale(1),
        onTap: onTap,
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (onTap == null)
            ExcludeSemantics(child: ring)
          else
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (details) {
                final index = _segmentAt(details.localPosition);
                if (index != null) onTap!(index);
              },
              child: ring,
            ),
          if (child != null)
            IgnorePointer(
              child: SizedBox(
                width: size * (radius - stroke / 2) / 400 * 1.62,
                child: FittedBox(fit: BoxFit.scaleDown, child: child),
              ),
            ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.segments,
    required this.radius,
    required this.stroke,
    required this.gap,
    required this.outline,
    required this.fontFamily,
    required this.textScale,
    required this.onTap,
  });
  final List<RingSegment> segments;
  final double radius, stroke, gap, textScale;
  final Color outline;
  final String? fontFamily;
  final ValueChanged<int>? onTap;

  Iterable<(int, double, double)> get _arcs sync* {
    final total = segments.fold(0.0, (sum, s) => sum + s.weight);
    var start = 0.0;
    for (var i = 0; i < segments.length; i++) {
      final sweep = segments[i].weight / total * 2 * math.pi;
      yield (i, start, sweep);
      start += sweep;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 400);
    for (final (i, start, sweep) in _arcs) {
      final segment = segments[i];
      final space = segments.length == 1
          ? 0.0
          : math.min(gap * math.pi / 180, sweep * .24);
      final from = start + space / 2 - math.pi / 2, arc = sweep - space;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = segment.color;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius),
        from,
        arc,
        false,
        paint,
      );
      if (segment.outlined) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: radius + stroke / 2 + 7),
          from,
          arc,
          false,
          paint
            ..strokeWidth = 5
            ..color = outline,
        );
      }
      if (segment.label != null) {
        final middle = start + sweep / 2;
        // Text in the lower half runs the other way so it stays upright.
        final flipped = math.cos(middle) < 0;
        final outer = radius + 10, inner = radius - 11;
        _curvedText(
          canvas,
          segment.label!,
          middle,
          flipped ? inner : outer,
          flipped,
          19,
          FontWeight.w700,
          segment.textColor ?? outline,
        );
        if (segment.detail != null) {
          _curvedText(
            canvas,
            segment.detail!,
            middle,
            flipped ? outer : inner,
            flipped,
            15,
            FontWeight.w600,
            segment.textColor ?? outline,
          );
        }
      }
    }
    canvas.restore();
  }

  void _curvedText(
    Canvas canvas,
    String text,
    double middle,
    double radius,
    bool flipped,
    double fontSize,
    FontWeight weight,
    Color color,
  ) {
    final glyphs = [
      for (final char in text.characters)
        TextPainter(
          text: TextSpan(
            text: char,
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: fontSize * textScale,
              fontWeight: weight,
              color: color,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final width = glyphs.fold(0.0, (sum, g) => sum + g.width);
    var x = -width / 2;
    for (final glyph in glyphs) {
      final turn = (x + glyph.width / 2) / radius;
      canvas.save();
      canvas.rotate(flipped ? middle - turn + math.pi : middle + turn);
      canvas.translate(0, flipped ? radius : -radius);
      glyph.paint(canvas, Offset(-glyph.width / 2, -glyph.height / 2));
      canvas.restore();
      x += glyph.width;
      glyph.dispose();
    }
  }

  @override
  SemanticsBuilderCallback? get semanticsBuilder => onTap == null
      ? null
      : (size) => [
          for (final (i, start, sweep) in _arcs)
            CustomPainterSemantics(
              rect: Rect.fromCenter(
                center:
                    size.center(Offset.zero) +
                    Offset(
                          math.sin(start + sweep / 2),
                          -math.cos(start + sweep / 2),
                        ) *
                        radius *
                        size.width /
                        400,
                width: 64,
                height: 64,
              ),
              properties: SemanticsProperties(
                label: segments[i].semanticLabel,
                button: true,
                selected: segments[i].outlined,
                textDirection: TextDirection.ltr,
                onTap: () => onTap!(i),
              ),
            ),
        ];
  @override
  bool shouldRepaint(_RingPainter oldDelegate) => true;
  @override
  bool shouldRebuildSemantics(_RingPainter oldDelegate) => true;
}

/// Small ring used beside the date and in Ring's calendar.
class MiniRing extends StatelessWidget {
  const MiniRing({
    required this.colors,
    required this.size,
    required this.child,
    super.key,
  });
  final List<Color> colors;
  final double size;
  final Widget child;
  @override
  Widget build(BuildContext context) => PrayerRing(
    segments: [for (final color in colors) RingSegment(color: color)],
    size: size,
    radius: 172,
    stroke: 50,
    gap: 14,
    child: child,
  );
}

/// Theme thumbnail for Settings.
class StylePreview extends StatelessWidget {
  const StylePreview(this.palette, {super.key});
  final MintPalette? palette;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.25,
    child: CustomPaint(
      painter: _PreviewPainter(
        palette,
        Theme.of(context).brightness == Brightness.dark,
        Tint.of(context),
      ),
    ),
  );
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.palette, this.dark, this.tint);
  final Tint tint;
  final MintPalette? palette;
  final bool dark;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 125);
    final p = palette;
    final paint = Paint();
    void box(double x, double y, double w, double h, double r, Color color) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          paint
            ..style = PaintingStyle.fill
            ..color = color,
        );
    void ring(double x, double y, double r, double stroke) {
      for (var i = 0; i < 5; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset(x, y), radius: r),
          -math.pi / 2 + i * 2 * math.pi / 5 + .06,
          2 * math.pi / 5 - .12,
          false,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..color = i < 2 ? p!.fill : p!.soft,
        );
      }
    }

    if (p == null) {
      final accent = dark
          ? tint.accent(const Color(0xff88e5b0))
          : tint.accent(const Color(0xff11633d));
      box(
        0,
        0,
        125,
        100,
        14,
        dark
            ? tint.surface(const Color(0xff0b2a21))
            : tint.surface(const Color(0xffe5f7ee)),
      );
      box(
        14,
        12,
        97,
        22,
        8,
        dark
            ? tint.surface(const Color(0xff245844))
            : tint.surface(const Color(0xffcaf2df)),
      );
      for (var i = 0; i < 3; i++) {
        box(
          14,
          40 + i * 17,
          97,
          13,
          4,
          dark ? tint.surface(const Color(0xff202825)) : Colors.white,
        );
        box(
          14,
          40 + i * 17,
          3,
          13,
          1,
          i == 0 ? accent : accent.withValues(alpha: .3),
        );
        box(
          76,
          43 + i * 17,
          14,
          7,
          2,
          i == 0 ? accent : accent.withValues(alpha: .25),
        );
        box(93, 43 + i * 17, 14, 7, 2, accent.withValues(alpha: .25));
      }
      return;
    }
    box(0, 0, 125, 100, 14, p.background);
    switch (p.style) {
      case AppStyle.mintGrid:
        for (var i = 0; i < 4; i++) {
          final y = 11 + i * 20.0;
          box(12, y, 101, 17, 5, p.soft);
          box(18, y + 6, 30 - i * 3, 5, 2, p.ink);
          box(77, y + 2.5, 15, 12, 3.5, i < 2 ? p.fill : p.background);
          box(95, y + 2.5, 15, 12, 3.5, p.background);
        }
      case AppStyle.grid:
        ring(62.5, 31, 17, 8);
        for (var i = 0; i < 3; i++) {
          final y = 60 + i * 12.0;
          box(16, y + 2, 26 - i * 3, 4, 2, p.ink);
          box(76, y, 15, 8, 4, i < 2 ? p.fill : p.soft);
          box(94, y, 15, 8, 4, p.soft);
        }
      case AppStyle.ring || AppStyle.original:
        ring(62.5, 50, 31, 13);
        box(50, 47, 25, 6, 3, p.ink);
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.palette != palette || old.dark != dark || old.tint != tint;
}
