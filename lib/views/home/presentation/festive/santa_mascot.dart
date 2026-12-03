import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';

import 'festive_config.dart';

/// Animated Santa mascot.
///
/// Uses [FestiveConfig.santaLottieAsset] when that file is bundled; otherwise
/// draws a soft-shaded, 3D-looking Santa with a [CustomPainter] that bobs,
/// waves and blinks.
class SantaMascot extends StatefulWidget {
  final double size;

  /// Plays the waving arm (the drawn Santa only).
  final bool waving;

  const SantaMascot({super.key, required this.size, this.waving = true});

  @override
  State<SantaMascot> createState() => _SantaMascotState();
}

class _SantaMascotState extends State<SantaMascot>
    with SingleTickerProviderStateMixin {
  /// Cached once per app run: whether the Lottie asset is bundled.
  static Future<bool>? _hasLottie;

  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void initState() {
    super.initState();
    _hasLottie ??= rootBundle
        .load(FestiveConfig.santaLottieAsset)
        .then((_) => true)
        .catchError((_) => false);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: FutureBuilder<bool>(
        future: _hasLottie,
        builder: (context, snap) {
          if (snap.data == true) {
            return Lottie.asset(
              FestiveConfig.santaLottieAsset,
              width: s,
              height: s,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _drawn(),
            );
          }
          return _drawn();
        },
      ),
    );
  }

  Widget _drawn() {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => CustomPaint(
          painter: _SantaPainter(t: _ctrl.value, waving: widget.waving),
        ),
      ),
    );
  }
}

class _SantaPainter extends CustomPainter {
  final double t; // 0..1 loop
  final bool waving;

  _SantaPainter({required this.t, required this.waving});

  static const _red = Color(0xFFE53935);
  static const _redDark = Color(0xFF9B1B1B);
  static const _redLight = Color(0xFFFF7A6E);
  static const _skin = Color(0xFFFFD2B3);
  static const _skinDark = Color(0xFFE9A483);
  static const _fur = Colors.white;
  static const _furShade = Color(0xFFDDE4EE);

  Paint _radial(Rect r, List<Color> colors,
      {Alignment center = const Alignment(-0.35, -0.45), double radius = 0.95}) {
    return Paint()
      ..shader = RadialGradient(
        center: center,
        radius: radius,
        colors: colors,
      ).createShader(r);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final wave = math.sin(t * 2 * math.pi);
    final bob = wave * h * 0.018;
    // Blink for a short window each loop.
    final blinking = t > 0.90 && t < 0.95;

    // Ground shadow (shrinks a little as Santa bobs up).
    final shadowW = w * (0.52 - wave * 0.02);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.95), width: shadowW, height: h * 0.06),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    canvas.save();
    canvas.translate(0, bob);

    // ── Boots ───────────────────────────────────────────────
    for (final dx in [-0.12, 0.12]) {
      final r = Rect.fromCenter(
          center: Offset(w * (0.5 + dx), h * 0.885), width: w * 0.2, height: h * 0.09);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(w * 0.05)),
          _radial(r, const [Color(0xFF4A4A4A), Color(0xFF111111)]));
    }

    // ── Left arm (static) ──────────────────────────────────
    _arm(canvas, Offset(w * 0.27, h * 0.58), -0.35, w, h);

    // ── Body ────────────────────────────────────────────────
    final body = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.67), width: w * 0.58, height: h * 0.42);
    canvas.drawOval(body, _radial(body, const [_redLight, _red, _redDark]));
    // Front fur strip
    final strip = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.7), width: w * 0.1, height: h * 0.34);
    canvas.drawRRect(RRect.fromRectAndRadius(strip, Radius.circular(w * 0.05)),
        _radial(strip, const [_fur, _furShade]));
    // Belt
    final belt = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.73), width: w * 0.56, height: h * 0.065);
    canvas.save();
    canvas.clipPath(Path()..addOval(body));
    canvas.drawRect(
        belt,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3A3A3A), Color(0xFF0E0E0E)],
          ).createShader(belt));
    canvas.restore();
    final buckle = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.73), width: w * 0.12, height: h * 0.075);
    canvas.drawRRect(
        RRect.fromRectAndRadius(buckle, Radius.circular(w * 0.015)),
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFFFF0A0), Color(0xFFFFC107), Color(0xFFB8860B)],
          ).createShader(buckle));
    canvas.drawRRect(
        RRect.fromRectAndRadius(buckle.deflate(w * 0.022), Radius.circular(w * 0.006)),
        Paint()..color = const Color(0xFF1A1A1A));

    // ── Right arm (waving) ─────────────────────────────────
    final armAngle = waving ? -2.3 + wave * 0.35 : 0.35;
    _arm(canvas, Offset(w * 0.73, h * 0.56), armAngle, w, h, mirror: true);

    // ── Head ────────────────────────────────────────────────
    final headC = Offset(w * 0.5, h * 0.36);
    final head = Rect.fromCircle(center: headC, radius: w * 0.17);
    canvas.drawOval(head, _radial(head, const [Color(0xFFFFE6D5), _skin, _skinDark]));

    // Beard: a cloud of overlapping fur puffs.
    final beardPaintRect = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.46), width: w * 0.42, height: h * 0.3);
    final beardPaint = _radial(beardPaintRect, const [_fur, _fur, _furShade],
        center: const Alignment(-0.2, -0.6), radius: 1.0);
    for (final p in const [
      (-0.15, 0.40, 0.08),
      (0.15, 0.40, 0.08),
      (-0.11, 0.47, 0.09),
      (0.11, 0.47, 0.09),
      (0.0, 0.50, 0.11),
      (-0.06, 0.55, 0.08),
      (0.06, 0.55, 0.08),
    ]) {
      canvas.drawCircle(Offset(w * (0.5 + p.$1), h * p.$2), w * p.$3, beardPaint);
    }
    // Moustache
    for (final dx in [-1.0, 1.0]) {
      final m = Rect.fromCenter(
          center: Offset(w * (0.5 + dx * 0.055), h * 0.42), width: w * 0.13, height: h * 0.06);
      canvas.drawOval(m, _radial(m, const [_fur, _furShade]));
    }
    // Nose
    final nose = Rect.fromCircle(center: Offset(w * 0.5, h * 0.39), radius: w * 0.035);
    canvas.drawOval(nose, _radial(nose, const [Color(0xFFFFB3A0), Color(0xFFE57373)]));
    // Cheeks
    for (final dx in [-0.1, 0.1]) {
      canvas.drawCircle(
          Offset(w * (0.5 + dx), h * 0.385),
          w * 0.035,
          Paint()
            ..color = const Color(0xFFFF8A80).withValues(alpha: 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    }
    // Eyes
    for (final dx in [-0.06, 0.06]) {
      final c = Offset(w * (0.5 + dx), h * 0.335);
      if (blinking) {
        canvas.drawLine(
            c - Offset(w * 0.02, 0),
            c + Offset(w * 0.02, 0),
            Paint()
              ..color = const Color(0xFF2B1B17)
              ..strokeWidth = w * 0.012
              ..strokeCap = StrokeCap.round);
      } else {
        canvas.drawCircle(c, w * 0.022, Paint()..color = const Color(0xFF2B1B17));
        canvas.drawCircle(c + Offset(-w * 0.007, -w * 0.008), w * 0.008,
            Paint()..color = Colors.white);
      }
    }
    // Eyebrows
    for (final dx in [-0.065, 0.065]) {
      final r = Rect.fromCenter(
          center: Offset(w * (0.5 + dx), h * 0.3), width: w * 0.07, height: h * 0.025);
      canvas.drawOval(r, Paint()..color = _fur);
    }

    // ── Hat ─────────────────────────────────────────────────
    final tipSwing = wave * w * 0.03;
    final hat = Path()
      ..moveTo(w * 0.32, h * 0.29)
      ..quadraticBezierTo(w * 0.36, h * 0.08, w * 0.6, h * 0.08)
      ..quadraticBezierTo(w * 0.78 + tipSwing, h * 0.09, w * 0.82 + tipSwing, h * 0.21)
      ..quadraticBezierTo(w * 0.7, h * 0.16, w * 0.68, h * 0.29)
      ..close();
    canvas.drawPath(hat, _radial(hat.getBounds(), const [_redLight, _red, _redDark]));
    // Pom-pom
    final pom = Rect.fromCircle(
        center: Offset(w * 0.82 + tipSwing, h * 0.22), radius: w * 0.055);
    canvas.drawOval(pom, _radial(pom, const [_fur, _furShade]));
    // Brim
    final brim = Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.285), width: w * 0.42, height: h * 0.085);
    canvas.drawRRect(RRect.fromRectAndRadius(brim, Radius.circular(h * 0.045)),
        _radial(brim, const [_fur, _fur, _furShade], center: const Alignment(-0.3, -0.8)));

    canvas.restore();
  }

  void _arm(Canvas canvas, Offset shoulder, double angle, double w, double h,
      {bool mirror = false}) {
    canvas.save();
    canvas.translate(shoulder.dx, shoulder.dy);
    canvas.rotate(angle);
    final len = h * 0.2;
    final sleeve = Rect.fromLTWH(-w * 0.055, 0, w * 0.11, len);
    canvas.drawRRect(RRect.fromRectAndRadius(sleeve, Radius.circular(w * 0.055)),
        _radial(sleeve, const [_redLight, _red, _redDark]));
    final cuff = Rect.fromCenter(center: Offset(0, len), width: w * 0.13, height: h * 0.045);
    canvas.drawRRect(RRect.fromRectAndRadius(cuff, Radius.circular(w * 0.03)),
        _radial(cuff, const [_fur, _furShade]));
    final glove = Rect.fromCircle(center: Offset(0, len + h * 0.04), radius: w * 0.05);
    canvas.drawOval(glove, _radial(glove, const [Color(0xFF4A4A4A), Color(0xFF111111)]));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SantaPainter old) => old.t != t || old.waving != waving;
}
