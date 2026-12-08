import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
/// Circular white "AI scan" button for the home bottom nav (Figma "scan").
///
/// 61.5 x 70 frame, a 53 x 53 white circle at the top (4px white border,
/// 8px padding) holding a 37px [AiScanIcon]. Tap handling is left to the
/// parent.
class AiScanButton extends StatelessWidget {
  const AiScanButton({super.key});

  @override
  Widget build(BuildContext context) {
    // final iconBox = context.fx(37);
    // Bigger so the robot GIF reads clearly; fills the 45px inside of the
    // white ring, spilling a touch over it like the old icon did.
    final iconBox = context.fx(AiScanIcon.useRoboGif ? 55 : 42);

    return Container(
      width: context.fx(64),
      height: context.fx(73),
      padding: EdgeInsets.only(bottom: context.fx(14)),
      alignment: Alignment.topCenter,
      child: Container(
        width: context.fx(62),
        height: context.fx(62),
        // padding: EdgeInsets.all(context.fx(8)),
        padding: EdgeInsets.all(context.fx(AiScanIcon.useRoboGif ? 2 : 8)),
        decoration: BoxDecoration(
          color: context.tBg(Colors.white),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: context.tLine(Colors.white), width: context.fx(4)),
        ),
        child: OverflowBox(
          // 53 - 2*4 border - 2*8 padding leaves 29; the 37px icon box
          // spills over the padding as in the Figma frame.
          maxWidth: iconBox,
          maxHeight: iconBox,
          child: AiScanIcon(size: iconBox),
        ),
      ),
    );
  }
}

/// The Remix Icon `color-filter-ai-fill` used as the Trisha AI mark: three
/// gradient circles and an orange sparkle star, laid out on the Figma 37px
/// grid and scaled to [size]. Used in place of the old
/// `assets/trisha/thrisha.png` image.
///
/// Animation (when [animate] is true):
/// * each circle's gradient rotates around that circle's centre, one full
///   turn every 4s, so the colours flow;
/// * the star spins one full clockwise turn every 2.4s.
class AiScanIcon extends StatefulWidget {
  final double size;
  final bool animate;

  const AiScanIcon({super.key, required this.size, this.animate = true});

  /// Mirrors [_AiScanIconState.useRobo] for callers sizing around the icon.
  static const bool useRoboGif = true;

  @override
  State<AiScanIcon> createState() => _AiScanIconState();
}

/// One circle of the icon: a white mask SVG on the shared 25x24 viewBox,
/// its centre/radius in that viewBox, the gradient colours, and the angle
/// at which the first colour starts (radians, 0 = right, clockwise).
class _Circle {
  final String asset;
  final double cx, cy, r;
  final List<Color> colors;
  final double startAngle;

  const _Circle(
    this.asset,
    this.cx,
    this.cy,
    this.r,
    this.colors,
    this.startAngle,
  );

  static const _vbW = 25.0, _vbH = 24.0;

  /// Linear gradient across the circle, rotated by [turn] radians.
  LinearGradient gradient(double turn) {
    final a = startAngle + turn;
    final ax = cx / _vbW * 2 - 1, ay = cy / _vbH * 2 - 1;
    final rx = r / _vbW * 2, ry = r / _vbH * 2;
    final dx = math.cos(a), dy = math.sin(a);
    return LinearGradient(
      begin: Alignment(ax + rx * dx, ay + ry * dy),
      end: Alignment(ax - rx * dx, ay - ry * dy),
      colors: colors,
    );
  }
}

class _AiScanIconState extends State<AiScanIcon> with TickerProviderStateMixin {
  static const _sparkleAsset = 'assets/trisha/ai_scan_sparkle.svg';

  static const _circles = [
    // Top: indigo → purple.
    _Circle('assets/trisha/ai_scan_top.svg', 12, 6, 5.6, [
      Color(0xFF3D58DB),
      Color(0xFF7A53C8),
    ], -math.pi / 4),
    // Bottom-right: blue → light blue.
    _Circle('assets/trisha/ai_scan_br.svg', 17.2, 15, 5.6, [
      Color(0xFF6A8FE6),
      Color(0xFF93D6FB),
    ], -math.pi / 4),
    // Bottom-left: purple → pink.
    _Circle('assets/trisha/ai_scan_bl.svg', 6.8, 15, 5.6, [
      Color(0xFF9B55C3),
      Color(0xFFE256B5),
    ], -3 * math.pi / 4),
  ];

  // Figma grid: 37px box, 13px sparkle at left 25, top 1.
  static const _grid = 37.0;
  static const _sparkleLeft = 25.0;
  static const _sparkleTop = 1.0;
  static const _sparkleSize = 13.0;

  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  late final AnimationController _flow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4000),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _start();
  }

  void _start() {
    _spin.repeat();
    _flow.repeat();
  }

  @override
  void didUpdateWidget(covariant AiScanIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate == oldWidget.animate) return;
    if (widget.animate) {
      _start();
    } else {
      _spin.stop();
      _flow.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _flow.dispose();
    super.dispose();
  }

  /// Animated robot mascot that replaces the gradient-circles mark
  /// everywhere [AiScanIcon] is used (bottom nav, AI buttons, Trisha orb).
  /// A square crop of assets/trisha/robo.gif so the robot fills the circle.
  static const String roboGif = 'assets/trisha/robo_ai.gif';

  /// false brings back the old gradient-circles + sparkle icon below.
  static const bool useRobo = true;

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    if (useRobo) {
      return SizedBox(
        width: s,
        height: s,
        child: Image.asset(
          roboGif,
          width: s,
          height: s,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      );
    }
    final k = s / _grid;
    final sparkleSize = _sparkleSize * k;
    final masks = [
      for (final c in _circles) SvgPicture.asset(c.asset, width: s, height: s),
    ];

    return RepaintBoundary(
      child: SizedBox(
        width: s,
        height: s,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Transform.rotate(
                angle: 1.41 * math.pi / 180,
                child: AnimatedBuilder(
                  animation: _flow,
                  builder: (context, _) {
                    final turn = _flow.value * 2 * math.pi;
                    return Stack(
                      children: [
                        for (var i = 0; i < _circles.length; i++)
                          ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback: _circles[i]
                                .gradient(turn)
                                .createShader,
                            child: masks[i],
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            Positioned(
              left: _sparkleLeft * k,
              top: _sparkleTop * k,
              child: RotationTransition(
                turns: _spin,
                child: SvgPicture.asset(
                  _sparkleAsset,
                  width: sparkleSize,
                  height: sparkleSize,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
