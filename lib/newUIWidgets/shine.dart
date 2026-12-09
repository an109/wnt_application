import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:wander_nova/core/resources/app_palette.dart';

/// A pill-shaped button wrapper with a glowing "comet" of light that runs
/// around its border while keeping the child visually identical.
///
/// The light travels along the pill's outline at a constant speed (it used
/// to be a rotating sweep gradient, which raced along the straight edges and
/// crawled round the ends, and had a hard seam). Two comets chase each other
/// on opposite sides over a faint resting ring.
///
/// - [borderRadius] should match the child's own radius so the light hugs it.
/// - [borderWidth] is the gap around the child the ring is drawn in.
/// - [shineColor] tints the comet tails in dark mode; light mode uses warm
///   oranges so the ring still shows against a white page.
/// - [duration] is one full lap.
class ShineBorderButton extends StatefulWidget {
  final Widget child;
  final double borderRadius;
  final double borderWidth;
  final Color shineColor;
  final Duration duration;
  final bool enabled;

  const ShineBorderButton({
    super.key,
    required this.child,
    this.borderRadius = 30,
    this.borderWidth = 2.5,
    this.shineColor = const Color(0xFFFFE0B2), // warm glow on orange
    this.duration = const Duration(seconds: 2, milliseconds: 500),
    this.enabled = true,
  });

  @override
  State<ShineBorderButton> createState() => _ShineBorderButtonState();
}

class _ShineBorderButtonState extends State<ShineBorderButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  /// A lap a little slower than the old rotation reads calmer and smoother.
  Duration get _lap => widget.duration * 1.3;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _lap);
    if (widget.enabled) _controller.repeat();
  }

  @override
  void didUpdateWidget(ShineBorderButton old) {
    super.didUpdateWidget(old);
    if (old.duration != widget.duration) _controller.duration = _lap;
    // No ticking while disabled (e.g. during search).
    if (widget.enabled && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.enabled && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      // No shine while disabled (e.g. during search) — just show the child.
      return widget.child;
    }

    final dark = context.isDarkMode;
    return CustomPaint(
      // Only the ring repaints each frame; the button below stays cached.
      foregroundPainter: _CometRingPainter(
        progress: _controller,
        radius: widget.borderRadius,
        stroke: widget.borderWidth,
        tail: dark ? widget.shineColor : const Color(0xFFFFB066),
        head: dark ? Colors.white : const Color(0xFFFF7A1A),
        glow: dark ? const Color(0xFFFFB066) : const Color(0xFFFF8A3D),
        rest: dark ? const Color(0x33FFFFFF) : const Color(0x33F07A2D),
      ),
      child: Padding(
        // Room for the ring on the original edge without shifting layout.
        padding: EdgeInsets.all(widget.borderWidth),
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

class _CometRingPainter extends CustomPainter {
  final Animation<double> progress;
  final double radius;
  final double stroke;
  final Color tail;
  final Color head;
  final Color glow;
  final Color rest;

  _CometRingPainter({
    required this.progress,
    required this.radius,
    required this.stroke,
    required this.tail,
    required this.head,
    required this.glow,
    required this.rest,
  }) : super(repaint: progress);

  static const _tailFraction = 0.22; // of the outline
  static const _segments = 28;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = stroke / 2;
    final rect = (Offset.zero & size).deflate(inset);
    final r = (radius - inset).clamp(0.0, rect.shortestSide / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
    final metric = path.computeMetrics().first;
    final length = metric.length;
    final width = stroke.clamp(1.2, 3.0);

    // Faint resting ring so the outline is always there.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 0.8
        ..color = rest,
    );

    final t = progress.value;
    _comet(canvas, metric, length, (t * length) % length, width, 1.0);
    _comet(canvas, metric, length, ((t + 0.5) * length) % length, width, 0.55);
  }

  /// A tapered tail fading in toward a bright head, plus a soft glow.
  void _comet(Canvas canvas, ui.PathMetric metric, double length, double headAt,
      double width, double strength) {
    final tailLen = length * _tailFraction;
    final step = tailLen / _segments;
    for (var i = 0; i < _segments; i++) {
      final f = (i + 1) / _segments; // 0 = end of tail, 1 = head
      final end = headAt - (_segments - 1 - i) * step;
      final start = end - step - 0.5; // slight overlap, no gaps
      final color = Color.lerp(tail, head, Curves.easeIn.transform(f))!
          .withValues(alpha: strength * Curves.easeIn.transform(f));
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width * (0.55 + 0.6 * f)
        ..color = color;
      _drawSpan(canvas, metric, length, start, end, paint);
    }

    // Glow around the head, spilling softly past the edge.
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width * 3.2
      ..color = glow.withValues(alpha: 0.55 * strength)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    _drawSpan(canvas, metric, length, headAt - tailLen * 0.18, headAt, glowPaint);
  }

  /// Draws the outline between [from] and [to], wrapping past the start.
  void _drawSpan(Canvas canvas, ui.PathMetric metric, double length,
      double from, double to, Paint paint) {
    if (from < 0 && to <= 0) {
      canvas.drawPath(metric.extractPath(from + length, to + length), paint);
    } else if (from < 0) {
      canvas.drawPath(metric.extractPath(from + length, length), paint);
      canvas.drawPath(metric.extractPath(0, to), paint);
    } else {
      canvas.drawPath(metric.extractPath(from, to), paint);
    }
  }

  @override
  bool shouldRepaint(_CometRingPainter old) =>
      old.radius != radius ||
      old.stroke != stroke ||
      old.tail != tail ||
      old.head != head ||
      old.glow != glow ||
      old.rest != rest;
}
