import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wander_nova/newUIWidgets/ai_scan_button.dart';

import '../../../../UI_helper/responsive_layout.dart';
import '../../../../core/resources/app_colours.dart';

/// Colours, type and assets of the Trisha AI screens ("AI 1/2/3" Figma frames).
class TrishaStyle {
  TrishaStyle._();

  static const brandBlue = Color(0xFF3D8BE8);
  static const brandBlueLight = Color(0xFF6BB8F5);
  static const userBubble = Color(0xFF479FE1);
  static const accent = AppColors.orange;
  static const text = Color(0xFF1A1A1A);
  static const hint = Color(0xFF8A8F98);
  static const cardBorder = Color(0xFFE6EBF2);
  static const listBg = Color(0xFFF7F9FD);
  static const quickReplyBg = Color(0xFFEEF7FE);
  static const quickReplyDivider = Color(0xFFDCEAF7);

  // Exported from the Figma file (frame "AI 1"). Until a file is added, the
  // widgets below fall back to a plain placeholder rather than crashing.
  static const orbAsset = 'assets/trisha/thrisha.png'; // Trisha AI image (static)
  static const cardFlightAsset = 'assets/NewIcons/aiflight.png';
  static const cardStayAsset = 'assets/NewIcons/aihotel.png';
  static const cardHolidayAsset = 'assets/NewIcons/aiholiday.png';
  static const micAsset = 'assets/NewIcons/aimic.png'; // mingcute:mic-ai-fill


// inside TrishaStyle:

  // ── AI typography ──────────────────────────────────────────────────────
  // Headings: Sora (geometric, "AI product" feel). Body/UI: Plus Jakarta
  // Sans (clean, very readable in chat). Old fonts kept in comments.

  /// Body/UI font for the whole Trisha screen (also applied as the screen's
  /// text theme, so plain TextStyles in cards pick it up too).
  static TextTheme textTheme(TextTheme base) =>
      GoogleFonts.plusJakartaSansTextTheme(base).apply(fontFamilyFallback: const [_dirham]);

  /// The bundled font that draws the UAE Dirham sign (U+20C3).
  static const _dirham = 'Dirham';

  /// google_fonts sets each style's `fontFamilyFallback` to its own family,
  /// which replaces the app theme's `['Dirham']` fallback. Without this the
  /// Dirham sign in AED prices is drawn by the phone's system font as a
  /// wrong glyph (three bars) or a box.
  static TextStyle _withDirham(TextStyle s) =>
      s.copyWith(fontFamilyFallback: [...?s.fontFamilyFallback, _dirham]);

  /// "Hi, ANJLI" — Manrope Bold 24 / 100% / 0 tracking (Figma AI 2).
  // static TextStyle welcomeGreeting(BuildContext context) => GoogleFonts.manuale(
  static TextStyle welcomeGreeting(BuildContext context) => _withDirham(GoogleFonts.sora(
    fontSize: context.ffs(24),
    fontWeight: FontWeight.w700,
    height: 1.0,
    letterSpacing: 0.4,
  ));

  /// Greeting sub-line — Manrope 12 / 18px / 1px tracking (Figma AI 2).
  static TextStyle welcomeSub(BuildContext context, {FontWeight weight = FontWeight.w400}) =>
      // GoogleFonts.manrope(
      _withDirham(GoogleFonts.plusJakartaSans(
        fontSize: context.ffs(12),
        fontWeight: weight,
        height: 18 / 12,        // 1.5
        letterSpacing: 1,
      ));

  /// Figma gradient used on the greeting: #00A1E4 → #0080F3 → #2BFCFF.
  static const LinearGradient welcomeGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFF00A1E4),
      Color(0xFF0080F3),
      Color(0xFF2BFCFF),
    ],
    stops: [0.0, 0.5, 1.0],
  );

  /// Display serif used for "Thrisha.AI", "Hi, NAME" and the "Thrisha" label.
  // static TextStyle display(BuildContext context, double size, {FontWeight weight = FontWeight.w700}) =>
  //     GoogleFonts.gelasio(fontSize: context.ffs(size), fontWeight: weight, color: brandBlue);
  static TextStyle display(BuildContext context, double size, {FontWeight weight = FontWeight.w700}) =>
      _withDirham(GoogleFonts.sora(fontSize: context.ffs(size), fontWeight: weight, color: context.tFg(brandBlue)));

  // static TextStyle body(BuildContext context, double size,
  //         {Color color = text, FontWeight weight = FontWeight.w400, double height = 1.45}) =>
  //     TextStyle(fontSize: context.ffs(size), color: color, fontWeight: weight, height: height);
  static TextStyle body(BuildContext context, double size,
          {Color color = text, FontWeight weight = FontWeight.w400, double height = 1.5}) =>
      _withDirham(GoogleFonts.plusJakartaSans(fontSize: context.ffs(size), color: context.tFg(color), fontWeight: weight, height: height));

  /// User-bubble fill: brand blue gradient instead of a flat colour.
  static const LinearGradient userBubbleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3D8BE8), Color(0xFF479FE1), Color(0xFF5BB5F0)],
  );

  static List<BoxShadow> get softShadow => const [
        BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 2)),
      ];
}

class TrishaOrb extends StatelessWidget {
  final double size;
  final bool glow;
  final bool animate;

  const TrishaOrb({
    super.key,
    required this.size,
    this.glow = false,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    // Old Trisha orb (thrisha.png) replaced by the AI scan icon below.
    // final orb = SizedBox(
    //   width: size,
    //   height: size,
    //   child: ClipOval(
    //     child: Image.asset(
    //       TrishaStyle.orbAsset,
    //       width: size,
    //       height: size,
    //       fit: BoxFit.cover,
    //       gaplessPlayback: true,
    //       filterQuality: FilterQuality.medium,
    //       errorBuilder: (_, __, ___) => const _OrbFallback(),
    //     ),
    //   ),
    // );
    final orb = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        shape: BoxShape.circle,
      ),
      child: AiScanIcon(size: size * 0.7, animate: animate),
    );

    if (!glow) return orb;

    return SizedBox(
      width: size * 1.4,
      height: size * 1.4,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 1.4,
            height: size * 1.4,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // gradient: RadialGradient(
              //   colors: [
              //     Color(0x553D9BE9),
              //     Color(0x1A3D9BE9),
              //     Color(0x003D9BE9),
              //   ],
              //   stops: [0.3, 0.65, 1.0],
              // ),
            ),
          ),
          orb,
        ],
      ),
    );
  }
}

// ignore: unused_element (kept for the commented-out thrisha.png orb)
class _OrbFallback extends StatelessWidget {
  const _OrbFallback();
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [context.tBg(Color(0xFFFFF3C4)), context.tBg(Color(0xFFF97316)), context.tBg(Color(0xFF2F6FE0)), context.tBg(Colors.white)],
            stops: [0.0, 0.25, 0.6, 1.0],
          ),
        ),
      );
}

/// Asset image with an icon fallback until the Figma export is added.
class TrishaAssetImage extends StatelessWidget {
  final String asset;
  final double size;
  final IconData fallback;

  const TrishaAssetImage({super.key, required this.asset, required this.size, required this.fallback});

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        width: size,
        height: size,
        errorBuilder: (_, __, ___) => Icon(fallback, size: size, color: context.tFg(TrishaStyle.brandBlue)),
      );
}

class TrishaMicIcon extends StatelessWidget {
  final double size;

  const TrishaMicIcon({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      TrishaStyle.micAsset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          Icon(Icons.mic_rounded, size: size, color: context.tFg(TrishaStyle.brandBlue)),
    );
  }
}

/// White 32×32 round button of the top bar (close / menu).
class TrishaCircleButton extends StatelessWidget {
  final IconData icon;
  final double iconSize;
  final VoidCallback? onTap;

  const TrishaCircleButton({super.key, required this.icon, required this.iconSize, this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: context.fx(32),
          height: context.fx(32),
          decoration: BoxDecoration(
            color: context.isDarkMode ? Colors.transparent : Colors.white,
            shape: BoxShape.circle,
            boxShadow: context.isDarkMode ? null : TrishaStyle.softShadow,
          ),
          // Dark: liquid-glass bubble with a white glyph.
          child: GlassClose(child: Icon(icon, size: iconSize, color: context.tFg(TrishaStyle.text))),
        ),
      );
}
