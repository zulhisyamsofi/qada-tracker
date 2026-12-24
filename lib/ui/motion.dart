import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Shared motion. Everything here is skipped when the phone is set to remove
/// animations, and nothing changes the layout of the prayers being marked.
abstract final class Motion {
  static bool off(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  static Duration ms(BuildContext context, int milliseconds) =>
      off(context) ? Duration.zero : Duration(milliseconds: milliseconds);
}

/// Fades and slides its child in when first shown.
class Enter extends StatefulWidget {
  const Enter({
    required this.child,
    this.offset = const Offset(0, 14),
    this.delay = 0,
    this.duration = 260,
    this.enabled = true,
    super.key,
  });
  final Widget child;
  final Offset offset;

  /// Milliseconds.
  final int delay, duration;

  /// Read once, when first shown.
  final bool enabled;
  @override
  State<Enter> createState() => _EnterState();
}

class _EnterState extends State<Enter> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.delay + widget.duration),
  );
  late final progress = CurvedAnimation(
    parent: controller,
    curve: Interval(
      widget.delay / (widget.delay + widget.duration),
      1,
      curve: Curves.easeOutCubic,
    ),
  );
  bool started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    started = true;
    if (!widget.enabled || Motion.off(context)) {
      controller.value = 1;
    } else {
      controller.forward();
    }
  }

  @override
  void dispose() {
    progress.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: progress,
    child: AnimatedBuilder(
      animation: progress,
      builder: (context, child) => Transform.translate(
        offset: widget.offset * (1 - progress.value),
        child: child,
      ),
      child: widget.child,
    ),
  );
}

/// Swells briefly each time [trigger] changes while [when] is true.
class Bump extends StatefulWidget {
  const Bump({
    required this.trigger,
    required this.child,
    this.when = true,
    this.delay = 0,
    this.scale = .12,
    this.turns = 0,
    super.key,
  });
  final Object? trigger;
  final bool when;
  final Widget child;

  /// Milliseconds.
  final int delay;
  final double scale, turns;
  @override
  State<Bump> createState() => _BumpState();
}

class _BumpState extends State<Bump> with SingleTickerProviderStateMixin {
  static const length = 420;
  late final controller = AnimationController(vsync: this, value: 1);
  @override
  void didUpdateWidget(Bump oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trigger == widget.trigger ||
        !widget.when ||
        Motion.off(context)) {
      return;
    }
    controller
      ..duration = Duration(milliseconds: widget.delay + length)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, child) {
      final wait = widget.delay / (widget.delay + length);
      final t = ((controller.value - wait) / (1 - wait)).clamp(0.0, 1.0);
      return Transform.rotate(
        angle: t == 1
            ? 0
            : Curves.easeInOutCubic.transform(t) * widget.turns * 2 * math.pi,
        child: Transform.scale(
          scale: 1 + math.sin(t * math.pi) * (1 - t * .4) * widget.scale,
          child: child,
        ),
      );
    },
    child: widget.child,
  );
}

/// Text whose value rolls up when it grows and down when it shrinks.
class RollingText extends StatefulWidget {
  const RollingText(
    this.value, {
    this.style,
    this.textKey,
    this.textAlign,
    this.delay = 0,
    this.alignment = Alignment.center,
    super.key,
  });
  final String value;
  final TextStyle? style;
  final Key? textKey;
  final TextAlign? textAlign;

  /// Milliseconds to keep showing the old value, for example while a badge is
  /// still on its way.
  final int delay;
  final AlignmentGeometry alignment;
  @override
  State<RollingText> createState() => _RollingTextState();
}

class _RollingTextState extends State<RollingText>
    with SingleTickerProviderStateMixin {
  static const length = 380;
  late final controller = AnimationController(vsync: this, value: 1);
  String? previous;
  bool up = true;
  static final _digits = RegExp(r'\d[\d,]*');
  static int? _number(String text) => int.tryParse(
    (_digits.firstMatch(text)?.group(0) ?? '').replaceAll(',', ''),
  );

  @override
  void didUpdateWidget(RollingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    final from = _number(oldWidget.value), to = _number(widget.value);
    // The same number in other words, such as a translation, just changes.
    if (Motion.off(context) || (from != null && from == to)) {
      controller.value = 1;
      return;
    }
    previous = oldWidget.value;
    up = (to ?? 0) >= (from ?? 0);
    controller
      ..duration = Duration(milliseconds: widget.delay + length)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Widget text(String value, {Key? key}) =>
      Text(value, key: key, style: widget.style, textAlign: widget.textAlign);

  @override
  Widget build(BuildContext context) {
    final current = text(widget.value, key: widget.textKey);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final old = previous;
        if (controller.isCompleted || old == null) return current;
        final wait = widget.delay / (widget.delay + length);
        final t = ((controller.value - wait) / (1 - wait)).clamp(0.0, 1.0);
        final leaving = Curves.easeInCubic.transform((t * 2).clamp(0, 1));
        final arriving = Curves.easeOutBack.transform((t * 2 - 1).clamp(0, 1));
        final direction = up ? 1.0 : -1.0;
        return Stack(
          alignment: widget.alignment,
          children: [
            // The new value sets the size at once, so nothing moves later.
            Opacity(
              opacity: arriving.clamp(0, 1),
              child: FractionalTranslation(
                translation: Offset(0, direction * .45 * (1 - arriving)),
                child: current,
              ),
            ),
            if (t < .5)
              Positioned.fill(
                child: ExcludeSemantics(
                  child: OverflowBox(
                    alignment: widget.alignment,
                    minWidth: 0,
                    minHeight: 0,
                    maxWidth: double.infinity,
                    maxHeight: double.infinity,
                    child: Opacity(
                      opacity: 1 - leaving,
                      child: FractionalTranslation(
                        translation: Offset(0, -direction * .45 * leaving),
                        child: text(old),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Motion for a Done or Missed button: it gives under the finger, springs back
/// when chosen, and then either releases a small burst (Done) or sends a "+1"
/// to [target] (Missed).
class MarkMotion extends StatefulWidget {
  const MarkMotion({
    required this.selected,
    required this.done,
    required this.color,
    required this.onColor,
    required this.builder,
    this.target,
    this.onArrive,
    super.key,
  });
  final bool selected, done;
  final Color color, onColor;

  /// [fill] runs from 0 to 1 while the button is being chosen, back to 0 while
  /// it is being cleared, and is null at rest.
  final Widget Function(BuildContext context, double? fill) builder;
  final GlobalKey? target;
  final VoidCallback? onArrive;
  @override
  State<MarkMotion> createState() => _MarkMotionState();
}

class _MarkMotionState extends State<MarkMotion> with TickerProviderStateMixin {
  late final fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 200),
    value: widget.selected ? 1 : 0,
  );
  late final press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    reverseDuration: const Duration(milliseconds: 160),
  );

  @override
  void didUpdateWidget(MarkMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    if (Motion.off(context)) {
      fill.value = widget.selected ? 1 : 0;
      return;
    }
    if (!widget.selected) {
      fill.reverse();
      return;
    }
    fill.forward(from: 0);
    // Positions are known, and the overlay can change, only after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.done) {
        showBurst(context, widget.color);
      } else if (widget.target case final target?) {
        flyBadge(
          context,
          target: target,
          text: '+1',
          color: widget.color,
          onColor: widget.onColor,
          onArrive: widget.onArrive,
        );
      }
    });
  }

  @override
  void dispose() {
    fill.dispose();
    press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) {
      if (!Motion.off(context)) press.forward();
    },
    onPointerUp: (_) => press.reverse(),
    onPointerCancel: (_) => press.reverse(),
    child: AnimatedBuilder(
      animation: Listenable.merge([fill, press]),
      builder: (context, _) {
        final t = fill.value;
        final spring = fill.status == AnimationStatus.forward
            ? math.sin(t * math.pi * 2) * (1 - t) * .16
            : 0.0;
        return Transform.scale(
          scale: 1 + spring - press.value * .08,
          child: widget.builder(context, fill.isAnimating ? t : null),
        );
      },
    ),
  );
}

/// Paints [color] spreading from the middle of a button.
ButtonLayerBuilder fillLayer(Color color, double fill) =>
    (context, states, child) => CustomPaint(
      painter: _FillPainter(
        color,
        Curves.easeOutCubic.transform((fill * 1.5).clamp(0, 1)),
      ),
      child: child,
    );

class _FillPainter extends CustomPainter {
  const _FillPainter(this.color, this.progress);
  final Color color;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(
    size.center(Offset.zero),
    size.bottomRight(Offset.zero).distance / 2 * progress,
    Paint()..color = color,
  );
  @override
  bool shouldRepaint(_FillPainter old) =>
      old.progress != progress || old.color != color;
}

/// Uncovers its child from left to right, so a check mark appears to be drawn.
class DrawnIcon extends StatelessWidget {
  const DrawnIcon({required this.fill, required this.child, super.key});
  final double? fill;
  final Widget child;
  @override
  Widget build(BuildContext context) => fill == null
      ? child
      : ClipRect(
          clipper: _FromLeft(
            Curves.easeInOut.transform(((fill! - .15) / .6).clamp(0, 1)),
          ),
          child: child,
        );
}

class _FromLeft extends CustomClipper<Rect> {
  const _FromLeft(this.share);
  final double share;
  @override
  Rect getClip(Size size) =>
      Offset.zero & Size(size.width * share, size.height);
  @override
  bool shouldReclip(_FromLeft old) => old.share != share;
}

Rect? _rectIn(BuildContext? context, RenderBox overlay) {
  final box = context?.findRenderObject();
  return box is RenderBox && box.attached && box.hasSize
      ? box.localToGlobal(Offset.zero, ancestor: overlay) & box.size
      : null;
}

/// Runs a short effect above the page, then removes it.
void _play(
  BuildContext context, {
  required int duration,
  required Widget Function(double t) builder,
  VoidCallback? onEnd,
}) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null || Motion.off(context)) {
    onEnd?.call();
    return;
  }
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: TweenAnimationBuilder(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: Duration(milliseconds: duration),
            onEnd: () {
              entry
                ..remove()
                ..dispose();
              onEnd?.call();
            },
            builder: (context, t, _) => builder(t),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
}

/// The outline of the button at [context] and a few dots, spreading from it.
void showBurst(BuildContext context, Color color) {
  final overlay = Overlay.maybeOf(context)?.context.findRenderObject();
  if (overlay is! RenderBox) return;
  final rect = _rectIn(context, overlay);
  if (rect == null) return;
  _play(
    context,
    duration: 560,
    builder: (t) => CustomPaint(painter: _BurstPainter(rect, color, t)),
  );
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter(this.rect, this.color, this.t);
  final Rect rect;
  final Color color;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final out = Curves.easeOutCubic.transform(t);
    final paint = Paint()
      ..color = color.withValues(alpha: (1 - t) * .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * (1 - t);
    final corner = math.min(rect.shortestSide / 2, 22.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.inflate(14 * out),
        Radius.circular(corner + 14 * out),
      ),
      paint,
    );
    paint
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: (1 - t * t).clamp(0, 1));
    const dots = 12;
    for (var i = 0; i < dots; i++) {
      final far = i.isEven;
      final angle = (i + .5) / dots * 2 * math.pi;
      final reach = (far ? 26 : 16) * out;
      canvas.drawCircle(
        rect.center +
            Offset(
              math.cos(angle) * (rect.width / 2 + reach),
              math.sin(angle) * (rect.height / 2 + reach),
            ),
        (far ? 4 : 3) * (1 - t),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// How long [flyBadge] takes to arrive, in milliseconds.
const flightTime = 620;

/// Lifts a small badge out of [context] and drops it into [target]. It starts
/// at the middle, or at a point [at] inside the widget.
void flyBadge(
  BuildContext context, {
  required GlobalKey target,
  required String text,
  required Color color,
  required Color onColor,
  Offset? at,
  VoidCallback? onArrive,
}) {
  final overlay = Overlay.maybeOf(context)?.context.findRenderObject();
  if (overlay is! RenderBox) return;
  final source = _rectIn(context, overlay);
  final from = at == null
      ? source?.center
      : source?.topLeft.translate(at.dx, at.dy);
  final to = _rectIn(target.currentContext, overlay)?.center;
  if (from == null || to == null) return;
  // Clear of the button it comes from, which has the same color.
  final rise = at == null ? source!.height / 2 + 14 : 34.0;
  final font = DefaultTextStyle.of(context).style.fontFamily;
  _play(
    context,
    duration: flightTime,
    onEnd: onArrive,
    builder: (t) {
      // Lift first, then travel.
      final lift = Curves.easeOutBack.transform((t / .35).clamp(0, 1));
      final travel = Curves.easeInOutCubic.transform(
        ((t - .25) / .75).clamp(0, 1),
      );
      final start = from - Offset(0, rise * lift);
      final bend = Offset(
        start.dx + (to.dx - start.dx) * .15,
        start.dy + (to.dy - start.dy) * .55,
      );
      final position = Offset.lerp(
        Offset.lerp(start, bend, travel),
        Offset.lerp(bend, to, travel),
        travel,
      )!;
      return Stack(
        children: [
          Positioned(
            left: position.dx - 24,
            top: position.dy - 15,
            width: 48,
            height: 30,
            child: Opacity(
              opacity: ((1 - t) / .12).clamp(0, 1),
              child: Transform.scale(
                scale: lift * (1 - travel * .45),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(15),
                    // Keeps its edge while crossing a surface of its color.
                    border: Border.all(color: onColor, width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      text,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontFamily: font,
                        fontSize: 16,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: onColor,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Opens from nothing when [grow] is set, and closes when [leaving] turns true.
class CollapsingRow extends StatefulWidget {
  const CollapsingRow({
    required this.child,
    required this.leaving,
    required this.grow,
    required this.onGone,
    super.key,
  });
  final Widget child;
  final bool leaving, grow;
  final VoidCallback onGone;
  @override
  State<CollapsingRow> createState() => _CollapsingRowState();
}

class _CollapsingRowState extends State<CollapsingRow>
    with SingleTickerProviderStateMixin {
  late final controller =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 420),
        value: widget.grow ? 0 : 1,
      )..addStatusListener((status) {
        if (status.isDismissed && widget.leaving) widget.onGone();
      });
  late final height = CurvedAnimation(
    parent: controller,
    curve: const Interval(0, .6, curve: Curves.easeInOutCubic),
  );
  late final shown = CurvedAnimation(
    parent: controller,
    curve: const Interval(.4, 1, curve: Curves.easeOutCubic),
  );
  @override
  void initState() {
    super.initState();
    if (widget.grow) controller.forward();
  }

  @override
  void didUpdateWidget(CollapsingRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leaving == widget.leaving) return;
    widget.leaving ? controller.reverse() : controller.forward();
  }

  @override
  void dispose() {
    height.dispose();
    shown.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizeTransition(
    sizeFactor: height,
    axisAlignment: -1,
    child: FadeTransition(
      opacity: shown,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(.18, 0),
          end: Offset.zero,
        ).animate(shown),
        child: IgnorePointer(ignoring: widget.leaving, child: widget.child),
      ),
    ),
  );
}
