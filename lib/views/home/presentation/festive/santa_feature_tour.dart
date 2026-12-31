import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';

// import 'santa_mascot.dart';
import 'package:wander_nova/newUIWidgets/ai_scan_button.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
/// One stop of Santa's tour: the widget to spotlight and what Santa says.
class SantaTourStep {
  final GlobalKey targetKey;
  final String title;
  final String message;

  /// Corner radius of the spotlight hole.
  final double radius;

  const SantaTourStep({
    required this.targetKey,
    required this.title,
    required this.message,
    this.radius = 20,
  });
}

/// Shows Santa's feature tour on top of the current screen. Steps whose
/// target isn't on screen are skipped. Completes when the tour is finished
/// or skipped.
Future<void> showSantaFeatureTour(BuildContext context, List<SantaTourStep> steps) async {
  final visible = steps.where((s) => s.targetKey.currentContext != null).toList();
  if (visible.isEmpty) return;
  await Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => _SantaTourOverlay(steps: visible),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
    ),
  );
}

class _SantaTourOverlay extends StatefulWidget {
  final List<SantaTourStep> steps;
  const _SantaTourOverlay({required this.steps});

  @override
  State<_SantaTourOverlay> createState() => _SantaTourOverlayState();
}

class _SantaTourOverlayState extends State<_SantaTourOverlay> {
  int _index = 0;

  SantaTourStep get _step => widget.steps[_index];
  bool get _isLast => _index == widget.steps.length - 1;

  Rect? _targetRect() {
    final ctx = _step.targetKey.currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    final topLeft = box.localToGlobal(Offset.zero);
    return (topLeft & box.size).inflate(8);
  }

  void _next() {
    if (_isLast) {
      Navigator.of(context).pop();
    } else {
      setState(() => _index++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final rect = _targetRect() ??
        Rect.fromCenter(center: screen.center(Offset.zero), width: 0, height: 0);
    final below = rect.center.dy < screen.height / 2;
    final santaSize = context.fx(92);

    return PopScope(
      canPop: true,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // Dimmed backdrop with a hole over the highlighted feature.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _next,
                child: TweenAnimationBuilder<Rect?>(
                  tween: RectTween(end: rect),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeInOutCubic,
                  builder: (_, r, __) => CustomPaint(
                    painter: _SpotlightPainter(r ?? rect, _step.radius),
                  ),
                ),
              ),
            ),
            // Glowing pulse ring around the target.
            Positioned.fromRect(
              rect: rect,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(_step.radius),
                    // Yellow highlight replaced with bright white.
                    // border: Border.all(color: const Color(0xFFFFD54F), width: 2.5),
                    // border: Border.all(color: Colors.white, width: 3),
                    // See-through white box: faint white tint over the
                    // feature with a soft translucent white edge.
                    color: Colors.white.withValues(alpha: 0.1),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.5),
                    boxShadow: [
                      // BoxShadow(
                      //   color: const Color(0xFFFFD54F).withValues(alpha: 0.6),
                      //   blurRadius: 18,
                      // ),
                      // BoxShadow(
                      //   color: Colors.white.withValues(alpha: 0.85),
                      //   blurRadius: 22,
                      //   spreadRadius: 2,
                      // ),
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.18),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                )
                    .animate(key: ValueKey(_index), onPlay: (c) => c.repeat(reverse: true))
                    .scaleXY(begin: 1.0, end: 1.04, duration: 800.ms, curve: Curves.easeInOut),
              ),
            ),
            // Santa + speech bubble.
            Positioned(
              left: 12,
              right: 12,
              top: below ? rect.bottom + 14 : null,
              bottom: below ? null : screen.height - rect.top + 14,
              child: _bubbleRow(context, santaSize, below)
                  .animate(key: ValueKey('b$_index'))
                  .fadeIn(duration: 300.ms)
                  .slideY(begin: below ? -0.08 : 0.08, curve: Curves.easeOut),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubbleRow(BuildContext context, double santaSize, bool below) {
    return Row(
      crossAxisAlignment: below ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        // SantaMascot(size: santaSize),
        // Thrisha AI guides the tour now (same mark as the bottom-bar button).
        AiScanIcon(size: santaSize),
        const SizedBox(width: 6),
        Expanded(child: _bubble(context)),
      ],
    );
  }

  Widget _bubble(BuildContext context) {
    final total = widget.steps.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 20, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _step.title,
            style: TextStyle(
              fontSize: context.fx(16),
              fontWeight: FontWeight.w800,
              color: context.tFg(Color(0xFFB71C1C)),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _step.message,
            style: TextStyle(
              fontSize: context.fx(13),
              height: 1.4,
              color: context.tFg(Color(0xFF37474F)),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Step dots.
              for (var i = 0; i < total; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.only(right: 4),
                  width: i == _index ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _index ? const Color(0xFFB71C1C) : const Color(0xFFE0E0E0),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              const Spacer(),
              if (!_isLast)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(foregroundColor: context.tFg(Colors.grey.shade600)),
                  child: const Text('Skip'),
                ),
              const SizedBox(width: 4),
              FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(
                  backgroundColor: context.tBg(Color(0xFFB71C1C)),
                  // White label in both themes: dark mode turns the red fill
                  // dark, and the default label colour vanished on it.
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: Text(_isLast ? 'Got it!' : 'Next'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect hole;
  final double radius;
  _SpotlightPainter(this.hole, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(hole, Radius.circular(radius)));
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: 0.72));
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) => old.hole != hole || old.radius != radius;
}
