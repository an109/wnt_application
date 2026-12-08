import 'dart:ui';

import 'package:flutter/material.dart';

/// Theme-aware colours for screens that support dark mode.
///
/// Light values match the colours the screens used before dark mode, so a
/// migrated screen looks identical in light mode. Read them with
/// `context.palette` (see [AppPaletteX]).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.divider,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.icon,
    required this.fieldFill,
    required this.fieldBorder,
    required this.shimmerBase,
    required this.shimmerHighlight,
    required this.cardShadow,
  });

  final bool isDark;

  /// Page / scaffold background.
  final Color background;

  /// Cards, sheets, dialogs, bars.
  final Color surface;

  /// Slightly raised or tinted surface (chips, inner panels).
  final Color surfaceAlt;

  /// Hairline around cards and inputs.
  final Color border;
  final Color divider;

  final Color text;
  final Color textSecondary;
  final Color textMuted;
  final Color icon;

  final Color fieldFill;
  final Color fieldBorder;

  final Color shimmerBase;
  final Color shimmerHighlight;

  final List<BoxShadow> cardShadow;

  static const light = AppPalette(
    isDark: false,
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF7F9FC),
    border: Color(0xFFE0E0E0),
    divider: Color(0xFFE0E0E0),
    text: Color(0xFF1A1A1A),
    textSecondary: Color(0xFF666666),
    textMuted: Color(0xFF999999),
    icon: Color(0xFF1A1A1A),
    fieldFill: Color(0xffF6F7FB),
    fieldBorder: Color(0xffECEEF4),
    shimmerBase: Color(0xFFE0E0E0),
    shimmerHighlight: Color(0xFFF5F5F5),
    cardShadow: [
      BoxShadow(color: Color(0xD6E2F6FF), offset: Offset(0, 6), blurRadius: 24),
    ],
  );

  /// "Glass black": near-black page, translucent smoky surfaces with a
  /// faint white rim.
  static const dark = AppPalette(
    isDark: true,
    background: Color(0xFF0A0A0B),
    surface: Color(0xFF151517),
    surfaceAlt: Color(0xFF1E1E21),
    border: Color(0x1FFFFFFF),
    divider: Color(0x14FFFFFF),
    text: Color(0xFFF2F2F4),
    textSecondary: Color(0xFFB4B4BB),
    textMuted: Color(0xFF8A8A92),
    icon: Color(0xFFE6E6EA),
    fieldFill: Color(0xFF1A1A1D),
    fieldBorder: Color(0x24FFFFFF),
    shimmerBase: Color(0xFF1C1C1F),
    shimmerHighlight: Color(0xFF2A2A2E),
    cardShadow: [
      BoxShadow(color: Color(0x66000000), offset: Offset(0, 8), blurRadius: 24),
    ],
  );

  /// Translucent fill for glass panels (use over [background] or imagery).
  Color get glass => isDark ? const Color(0xB3141416) : surface;

  /// Card decoration: solid white in light mode, smoky glass with a hairline
  /// rim in dark mode.
  BoxDecoration card({
    double radius = 16,
    bool shadow = true,
    Color? color,
  }) {
    return BoxDecoration(
      color: color ?? (isDark ? glass : surface),
      borderRadius: BorderRadius.circular(radius),
      border: isDark ? Border.all(color: border) : null,
      boxShadow: shadow ? cardShadow : null,
    );
  }

  /// Picks [light] or [dark] for one-off colours that have no token.
  Color pick(Color light, Color dark) => isDark ? dark : light;

  @override
  AppPalette copyWith({bool? isDark}) => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return t < 0.5 ? this : other;
  }
}

extension AppPaletteX on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
  bool get isDarkMode => palette.isDark;

  // Adaptive wrappers for colours that were hard-coded for light mode.
  // In light mode each returns its argument unchanged, so screens look
  // exactly as before; in dark mode they remap neutrals to glass black.

  /// Text / icon colour: dark inks become light; brand colours stay.
  Color tFg(Color c) => isDarkMode ? DarkRemap.fg(c) : c;

  /// Card / container fill: whites and pale tints become dark glass.
  Color tBg(Color c) => isDarkMode ? DarkRemap.bg(c) : c;

  /// Page background: whites become the near-black page colour.
  Color tPage(Color c) => isDarkMode ? DarkRemap.page(c) : c;

  /// Border / divider: pale greys become a faint white hairline.
  Color tLine(Color c) => isDarkMode ? DarkRemap.line(c) : c;

  /// Shadow colour: pale glows (white / light-blue lift shadows that look
  /// good on the light page) become a deep shadow on the dark page.
  Color tShadow(Color c) {
    if (!isDarkMode) return c;
    if (HSLColor.fromColor(c).lightness < 0.6) return c;
    return const Color(0xFF02060F).withValues(alpha: (c.a * 0.6).clamp(0.0, 0.6));
  }
}

/// Dark-mode colour remapping used by the `t*` wrappers above.
class DarkRemap {
  DarkRemap._();

  static final Map<int, Color> _fg = {};
  static final Map<int, Color> _bg = {};
  static final Map<int, Color> _page = {};
  static final Map<int, Color> _line = {};

  static int _key(Color c) => c.toARGB32();

  static Color fg(Color c) => _fg.putIfAbsent(_key(c), () {
        if (c.a < 0.35) return c;
        final h = HSLColor.fromColor(c);
        final l = h.lightness;
        if (h.saturation < 0.28) {
          // Neutral greys / blacks: mirror the lightness.
          if (l >= 0.6) return c;
          final nl = (1.0 - l * 0.92).clamp(0.55, 0.95);
          return h.withLightness(nl).withSaturation(h.saturation * 0.3).toColor();
        }
        // Coloured inks (navy, deep green…): lift very dark ones.
        if (l < 0.32) {
          return h.withLightness(0.78).withSaturation(h.saturation * 0.55).toColor();
        }
        return c;
      });

  static Color bg(Color c) => _bg.putIfAbsent(_key(c), () {
        if (c.a < 0.35) return c;
        final h = HSLColor.fromColor(c);
        final l = h.lightness;
        if (l < 0.62) return c; // brand / dark fills stay as designed
        final nl = 0.085 + (1.0 - l) * 0.35;
        final ns = h.saturation < 0.15 ? 0.04 : h.saturation * 0.35;
        final out = h.withLightness(nl.clamp(0.07, 0.2)).withSaturation(ns).toColor();
        // Keep the glassy translucency the dark palette uses for cards.
        return out.withValues(alpha: c.a * 0.92);
      });

  static Color page(Color c) => _page.putIfAbsent(_key(c), () {
        if (c.a < 0.35) return c;
        final h = HSLColor.fromColor(c);
        if (h.lightness < 0.62) return c;
        return h.saturation < 0.15
            ? AppPalette.dark.background
            : h.withLightness(0.06).withSaturation(h.saturation * 0.3).toColor();
      });

  static Color line(Color c) => _line.putIfAbsent(_key(c), () {
        final h = HSLColor.fromColor(c);
        if (h.lightness < 0.6 && h.saturation > 0.28) return c;
        if (h.lightness < 0.6) return const Color(0x29FFFFFF);
        return AppPalette.dark.border;
      });
}

/// Frosted panel: blurs what's behind it in dark mode; a plain surface in
/// light mode. Use for bars and overlays, not for long list items.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.lightColor,
    this.border,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final Color? lightColor;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (!p.isDark) {
      return Container(
        decoration: BoxDecoration(
          color: lightColor ?? p.surface,
          borderRadius: borderRadius,
          border: border,
        ),
        child: child,
      );
    }
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: p.glass,
            borderRadius: borderRadius,
            border: border ?? Border.all(color: p.border),
          ),
          child: child,
        ),
      ),
    );
  }
}
