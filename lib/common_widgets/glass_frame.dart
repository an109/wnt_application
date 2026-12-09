import 'package:flutter/material.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/core/resources/app_palette.dart';

// ===========================================================================
// Liquid glass (iOS-style) via the `liquid_glass_easy` package, tuned to the
// Figma "Glass" effect of the dark home screen: Light −12° / 80 %,
// Refraction 80, Depth 20, Dispersion 50, Frost 4.
//
// Two render modes:
//  * [LiquidGlass.refract] = true → `LiquidGlassLens`: real shader glass that
//    bends and colour-splits whatever is behind it (Impeller). Costly, so
//    only for a few floating surfaces outside scroll views (bottom nav, AI
//    button) — inside a scroll view Android's stretch overscroll turns a
//    backdrop-reading lens black.
//  * false (default) → a hand-painted lit rim (see [_FastGlassRim]): no
//    shader, no clip, no backdrop or framebuffer read; cheap enough for any
//    number of cards in scrolling lists.
// ===========================================================================

/// Figma light: −12° off vertical, i.e. the package's 90° (top/bottom)
/// axis tilted 12°.
const double _kLightAngle = 78;

/// A rounded pane of liquid glass with [child] on top.
class LiquidGlass extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;

  /// Optional gradient painted inside the glass, under [child].
  final Gradient? tint;

  /// Flat glass tint. Figma's default is `rgba(255,255,255,0.1)`.
  final Color? color;

  /// Backdrop blur sigma (Frost). Ignored in lite mode inside lists, where
  /// it must stay 0 (see the note above); used by [refract] lenses.
  final double frost;

  /// 0–1(+) strength of the rim light and glow.
  final double intensity;

  /// Real refraction (shader lens). See the note above before turning on.
  final bool refract;

  const LiquidGlass({
    super.key,
    required this.child,
    required this.borderRadius,
    this.tint,
    this.color = const Color(0x1AFFFFFF),
    this.frost = 0,
    this.intensity = 1,
    this.refract = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius.topLeft.x;
    final shape = LiquidGlassShape.continuousRoundedRectangle(cornerRadius: radius);
    final specular = LiquidGlassLight.specular(
      angle: _kLightAngle,
      thickness: refract ? 5 : 3,
      sharpness: 0.6,
      spread: 0.85,
      intensity: 1.4 * intensity,
      oppositeIntensity: 0.65,
      color: Colors.white,
    );
    final glow = LiquidGlassLight.glow(
      angle: _kLightAngle,
      thickness: refract ? 14 : 9,
      spread: 0.6,
      intensity: 0.8 * intensity,
      oppositeIntensity: 0.5,
    );

    final content = tint == null
        ? child
        : DecoratedBox(
            decoration: BoxDecoration(borderRadius: borderRadius, gradient: tint),
            child: child,
          );

    if (refract) {
      return LiquidGlassLens(
        style: LiquidGlassStyle(
          shape: shape,
          specular: specular,
          glow: glow,
          refractionIndex: 1.32, // Refraction 80
          refractionWidth: 20, // Depth 20
          dispersion: 6.5, // Dispersion 50
          blur: frost, // Frost
          saturation: 1.15,
          color: color ?? const Color(0x1AFFFFFF),
        ),
        child: content,
      );
    }
    // Cards, chips and frames (often dozens on screen, inside scroll views):
    // a hand-painted rim instead of LiquidGlassLite. Lite clips to an exact
    // path and blends its rim mesh with overlay/screen, which on Impeller
    // reads the framebuffer back for every card on every frame — that is
    // what made dark mode scroll worse than light. Same look, plain
    // source-over painting, no clip.
    final fill = color ?? const Color(0x00000000);
    return CustomPaint(
      foregroundPainter: _FastGlassRim(
        radius: radius,
        intensity: intensity,
      ),
      child: fill.a > 0
          ? DecoratedBox(
              decoration: BoxDecoration(color: fill, borderRadius: borderRadius),
              child: content,
            )
          : content,
    );
  }
}

/// The lit rim of the glass, painted with ordinary blending: a bright
/// specular arc on the light's side (top-left), a softer one opposite, and
/// a faint inner glow line.
class _FastGlassRim extends CustomPainter {
  final double radius;
  final double intensity;

  const _FastGlassRim({required this.radius, required this.intensity});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final k = intensity.clamp(0.0, 1.5);
    final r = radius.clamp(0.0, size.shortestSide / 2);
    final rect = Offset.zero & size;

    // Specular edge: brightest top-left, quiet along the sides, a second
    // weaker highlight bottom-right (the "opposite" light).
    final edge = RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(r));
    canvas.drawRRect(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.62 * k),
            Colors.white.withValues(alpha: 0.14 * k),
            Colors.white.withValues(alpha: 0.08 * k),
            Colors.white.withValues(alpha: 0.34 * k),
          ],
          stops: const [0.0, 0.35, 0.68, 1.0],
        ).createShader(rect),
    );

    // Inner glow: a soft, wider band just inside the rim.
    final inner = RRect.fromRectAndRadius(
      rect.deflate(2.2),
      Radius.circular((r - 1.6).clamp(0.0, r)),
    );
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.10 * k),
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: 0.05 * k),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_FastGlassRim old) =>
      old.radius != radius || old.intensity != intensity;
}

/// Rounded card corners. In dark mode it also adds a thick liquid-glass rim
/// around the card (Figma dark home), the [child] sitting inset in it.
/// In light mode it only clips, so light screens look as before.
///
/// Give it a fixed size from outside (e.g. a SizedBox); the rim is drawn
/// inside that size.
class GlassFrame extends StatelessWidget {
  final Widget child;

  /// Corner radius of the inner card, in design pixels.
  final double radius;

  /// Rim thickness, in design pixels.
  final double rim;

  const GlassFrame({
    super.key,
    required this.child,
    this.radius = 12,
    this.rim = 5,
  });

  /// Frame only in dark mode; in light mode [child] is returned untouched
  /// (no extra clip), so light cards stay exactly as they were.
  static Widget dark(BuildContext context,
      {required Widget child, double radius = 12, double rim = 5}) {
    if (!context.isDarkMode) return child;
    return GlassFrame(radius: radius, rim: rim, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final inner = BorderRadius.circular(context.fx(radius));
    if (!context.isDarkMode) {
      return ClipRRect(borderRadius: inner, child: child);
    }
    final outer = BorderRadius.circular(context.fx(radius + rim));
    return LiquidGlass(
      borderRadius: outer,
      tint: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x40FFFFFF), Color(0x14FFFFFF), Color(0x2EFFFFFF)],
        stops: [0.0, 0.5, 1.0],
      ),
      child: Padding(
        padding: EdgeInsets.all(context.fx(rim)),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            ClipRRect(borderRadius: inner, child: child),
            // Glass lip over the picture: a faint lit edge so the image
            // looks like it sits under the pane (iOS style).
            Positioned.fill(
              child: IgnorePointer(
                child: LiquidGlass(
                  borderRadius: inner,
                  color: const Color(0x00000000),
                  intensity: 0.5,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Frosted liquid-glass fill for small controls (chips, pills).
class FrostedPanel extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final double blur;
  final List<Color> colors;

  const FrostedPanel({
    super.key,
    required this.child,
    required this.borderRadius,
    this.blur = 6,
    this.colors = const [Color(0x2EFFFFFF), Color(0x14FFFFFF)],
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      borderRadius: borderRadius,
      frost: blur,
      tint: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ),
      child: child,
    );
  }
}

/// Wraps an existing card (usually a `Container` with a white rounded
/// `BoxDecoration`) in the liquid-glass rim in dark mode. In light mode it is
/// only the card's outer [margin], so light screens are unchanged.
///
/// The card keeps its own fill (already remapped to dark glass by
/// `context.tBg`); this adds the lit edge and soft inner glow on top.
class GlassCard extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;

  /// The card's outer margin, moved out here so the rim hugs the card.
  final EdgeInsetsGeometry? margin;

  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    Widget card = child;
    if (context.isDarkMode) {
      card = LiquidGlass(
        borderRadius: borderRadius,
        color: const Color(0x00000000),
        intensity: 0.85,
        child: child,
      );
    }
    return margin == null ? card : Padding(padding: margin!, child: card);
  }
}

/// Close (✕) button glass. Dark mode: the icon sits in a round liquid-glass
/// bubble; light mode: returns [child] unchanged.
///
/// Pass [size] for a bare icon. Leave it null when the icon is already inside
/// a fixed-size round container: the bubble then fills that container.
class GlassClose extends StatelessWidget {
  final Widget child;
  final double? size;

  const GlassClose({super.key, required this.child, this.size});

  @override
  Widget build(BuildContext context) {
    if (!context.isDarkMode) return child;
    Widget bubble(double d) => LiquidGlass(
          borderRadius: BorderRadius.circular(d / 2),
          color: const Color(0x00000000),
          tint: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x33FFFFFF), Color(0x0FFFFFFF), Color(0x24FFFFFF)],
            stops: [0.0, 0.55, 1.0],
          ),
          child: Center(
            child: IconTheme.merge(
              data: const IconThemeData(color: Colors.white),
              child: child,
            ),
          ),
        );
    if (size != null) {
      return SizedBox(width: size, height: size, child: bubble(size!));
    }
    return LayoutBuilder(builder: (context, c) {
      final d = c.biggest.shortestSide.isFinite ? c.biggest.shortestSide : 32.0;
      return SizedBox(width: d, height: d, child: bubble(d));
    });
  }
}

/// Track behind a segmented tab control (One Way / Round Trip…). Dark mode:
/// a faint liquid-glass trough; light mode: returns [child] unchanged.
class GlassTrack extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;

  const GlassTrack({super.key, required this.child, required this.borderRadius});

  @override
  Widget build(BuildContext context) {
    if (!context.isDarkMode) return child;
    return LiquidGlass(
      borderRadius: borderRadius,
      color: const Color(0x00000000),
      intensity: 0.7,
      tint: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x14FFFFFF), Color(0x08FFFFFF)],
      ),
      child: child,
    );
  }
}

/// The selected segment of a [GlassTrack]. Dark mode + [selected]: a raised
/// liquid-glass pill; otherwise returns [child] unchanged.
class GlassPill extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final bool selected;

  const GlassPill({
    super.key,
    required this.child,
    required this.borderRadius,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    if (!context.isDarkMode || !selected) return child;
    return LiquidGlass(
      borderRadius: borderRadius,
      color: const Color(0x00000000),
      tint: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x47FFFFFF), Color(0x1AFFFFFF), Color(0x2EFFFFFF)],
        stops: [0.0, 0.55, 1.0],
      ),
      child: child,
    );
  }
}

/// Floating control bar (e.g. a Sort | Filter pill). Dark mode: a real
/// liquid-glass lens, as on the home bottom nav; light mode: returns [child]
/// unchanged. Only for bars that float outside scroll views (FABs, overlays).
class GlassBar extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;

  const GlassBar({super.key, required this.child, required this.borderRadius});

  @override
  Widget build(BuildContext context) {
    if (!context.isDarkMode) return child;
    return LiquidGlass(
      refract: true,
      frost: 8,
      borderRadius: borderRadius,
      color: const Color(0xA61C1C1F),
      child: child,
    );
  }
}
