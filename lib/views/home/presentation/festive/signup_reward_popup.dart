import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wander_nova/UI_helper/currency_converter.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
/// New-signup reward popup, built from the Figma frame
/// "WanderNova Web {AS}" node 354-52366: blue card, party-popper GIF in a
/// white circle, "₹500 Rewards in your wallet" card and the
/// "Win a Free Goa Trip!" card.
///
/// Tapping outside or the X closes it.
/// What the new user entered in the code prompt after signing up.
enum SignupRewardKind {
  /// Skipped the prompt: ₹ wallet bonus only.
  walletOnly,

  /// Entered a unique (scratch) code: ₹ wallet + chance to win a Goa trip.
  uniqueCode,

  /// Entered a friend's referral code: ₹ wallet + ₹ reward wallet.
  referral,
}

class SignupRewardPopup extends StatelessWidget {
  final double amount;
  final SignupRewardKind kind;

  /// Referral only: amount credited to the reward wallet (hidden when 0).
  final double rewardBonus;
  final String referrerName;

  // const SignupRewardPopup({super.key, required this.amount});
  const SignupRewardPopup({
    super.key,
    required this.amount,
    this.kind = SignupRewardKind.uniqueCode,
    this.rewardBonus = 0,
    this.referrerName = '',
  });

  /// The backend credits signup and referral bonuses in rupees (both the
  /// India and UAE servers report `currency: INR`). Shown in the user's own
  /// currency, e.g. ₹500 → ⃃21.6 for a UAE user.
  static String _rupees(double a) => CurrencyConverter.display(a, fromCurrency: 'INR');

  /// google_fonts replaces the theme's fallback fonts; the Dirham sign
  /// (U+20C3) needs the bundled Dirham font.
  static TextStyle _money(TextStyle s) =>
      s.copyWith(fontFamilyFallback: [...?s.fontFamilyFallback, 'Dirham']);

  static const _blue = Color(0xFF1B45B4);
  static const _navy = Color(0xFF13307E);
  static const _orange = Color(0xFFED742E);
  static const _gif = 'assets/animation/congrats.gif';
  // static const _beach = 'assets/images/beach_hut.webp';
  static const _beach = 'assets/NewIcons/goa.webp';
  static const _walletIcon = 'assets/NewIcons/walletIcon.png';

  String get _amountText => _rupees(amount);

  @override
  Widget build(BuildContext context) {
    // Design frame is 928px wide; everything scales from the card width.
    final cardW = math.min(context.screenWidth * 0.9, 400.0);
    double u(double px) => px * cardW / 928;

    return Center(
      child: Material(
        type: MaterialType.transparency,
        // The close button sits in this outer Stack, which is exactly the
        // card's size. Inside the content Stack it hung outside that Stack's
        // bounds (negative offsets), where Flutter drops taps: it showed but
        // did nothing.
        child: Stack(
          children: [
        Container(
          width: cardW,
          padding: EdgeInsets.fromLTRB(u(54), u(110), u(54), u(70)),
          decoration: BoxDecoration(
            color: context.tBg(_blue),
            borderRadius: BorderRadius.circular(u(36)),
            boxShadow: const [
              BoxShadow(color: Colors.black38, blurRadius: 30, offset: Offset(0, 14)),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            // Stack defaults to top-left, which pushed the content left when
            // it's narrower than the card (e.g. no Goa card). Centre it.
            alignment: Alignment.topCenter,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _popperCircle(u)
                      .animate()
                      .scale(begin: const Offset(0.6, 0.6), duration: 500.ms, curve: Curves.easeOutBack)
                      .fadeIn(),
                  SizedBox(height: u(60)),
                  _walletCard(context, u)
                      .animate()
                      .fadeIn(delay: 200.ms)
                      .slideY(begin: 0.2, curve: Curves.easeOut),
                  // SizedBox(height: u(56)),
                  // _goaCard(context, u) ...
                  if (kind == SignupRewardKind.uniqueCode) ...[
                    SizedBox(height: u(56)),
                    _goaCard(context, u)
                        .animate()
                        .fadeIn(delay: 350.ms)
                        .slideY(begin: 0.2, curve: Curves.easeOut),
                    SizedBox(height: u(22)),
                    // Goa offer validity + T&C, under the Goa card.
                    Text(
                      'Valid up to 10 Jan 2027  •  Terms & Conditions apply',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: u(20),
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ).animate().fadeIn(delay: 450.ms),
                  ],
                  if (kind == SignupRewardKind.referral && rewardBonus > 0) ...[
                    SizedBox(height: u(36)),
                    _rewardWalletCard(context, u)
                        .animate()
                        .fadeIn(delay: 350.ms)
                        .slideY(begin: 0.2, curve: Curves.easeOut),
                  ],
                ],
              ),
            ],
          ),
        ),
            // Close button (not in the frame, but the popup must be easy to
            // dismiss). Same spot as before: top-right of the card.
            Positioned(
              top: u(30),
              right: u(24),
              child: Semantics(
                button: true,
                label: 'Close',
                child: InkResponse(
                  onTap: () => Navigator.of(context).pop(false),
                  radius: 26,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close_rounded, color: context.tFg(Colors.white), size: 20),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// White circle with a soft darker-blue ring; the GIF is larger than the
  /// circle so its stars and rays spill out onto the blue, as in the frame.
  Widget _popperCircle(double Function(double) u) {
    final circle = u(300);
    return SizedBox(
      height: u(340),
      width: u(520),
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: circle + u(36),
            height: circle + u(36),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF1E4FCC),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0E2E86).withValues(alpha: 0.55),
                  blurRadius: u(30),
                  offset: Offset(0, u(8)),
                ),
              ],
            ),
          ),
          Container(
            width: circle,
            height: circle,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
          ),
          Image.asset(_gif, width: u(550), height: u(550), fit: BoxFit.contain),
        ],
      ),
    );
  }

  Widget _walletCard(BuildContext context, double Function(double) u) {
    return Container(
      width: u(568),
      padding: EdgeInsets.symmetric(vertical: u(10)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(u(24)),
        gradient:  LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [context.tBg(Colors.white), context.tBg(Color(0xFFF2F6FF))],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B2A80).withValues(alpha: 0.35),
            blurRadius: u(24),
            offset: Offset(0, u(10)),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            // SizedBox(width: u(200), child: Center(child: _WalletIcon(size: u(110)))),
            SizedBox(
              width: u(200),
              child: Center(
                child: Image.asset(_walletIcon, width: u(130), height: u(130), fit: BoxFit.contain),
              ),
            ),
            Container(width: 1.5, color: context.tBg(Color(0xFFBFD3F5))),
            SizedBox(width: u(40)),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _amountText,
                      style: _money(GoogleFonts.plusJakartaSans(
                        fontSize: u(60),
                        fontWeight: FontWeight.w800,
                        color: context.tFg(_navy),
                        height: 1.1,
                      )),
                    ),
                  ),
                  SizedBox(height: u(6)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Rewards in your wallet',
                      style: GoogleFonts.merriweather(
                        fontSize: u(24),
                        color: context.tFg(_navy),
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Referral signups: "₹250 in your reward wallet", styled like the
  /// wallet card above it.
  Widget _rewardWalletCard(BuildContext context, double Function(double) u) {
    return Container(
      width: u(568),
      padding: EdgeInsets.symmetric(vertical: u(16)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(u(24)),
        gradient:  LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [context.tBg(Color(0xFFFFFBF0)), context.tBg(Color(0xFFFFF1D6))],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B2A80).withValues(alpha: 0.35),
            blurRadius: u(24),
            offset: Offset(0, u(10)),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            SizedBox(
              width: u(200),
              child: Center(
                child: Container(
                  width: u(110),
                  height: u(110),
                  alignment: Alignment.center,
                  decoration:  BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: Alignment(-0.3, -0.4),
                      colors: [context.tBg(Color(0xFFFFF3C4)), context.tBg(Color(0xFFFFCA28)), context.tBg(Color(0xFFE09B00))],
                    ),
                  ),
                  child: Text('🎁', style: TextStyle(fontSize: u(54))),
                ),
              ),
            ),
            Container(width: 1.5, color: context.tBg(Color(0xFFF3D9A4))),
            SizedBox(width: u(40)),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _rupees(rewardBonus),
                      style: _money(GoogleFonts.plusJakartaSans(
                        fontSize: u(60),
                        fontWeight: FontWeight.w800,
                        color: context.tFg(Color(0xFF8D5A00)),
                        height: 1.1,
                      )),
                    ),
                  ),
                  SizedBox(height: u(6)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'In your reward wallet',
                      style: GoogleFonts.merriweather(
                        fontSize: u(24),
                        color: context.tFg(Color(0xFF8D5A00)),
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  if (referrerName.isNotEmpty) ...[
                    SizedBox(height: u(6)),
                    Text(
                      "Joined with $referrerName's referral code",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: u(18),
                        fontWeight: FontWeight.w600,
                        color: context.tFg(Color(0xFFB07A2A)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: u(16)),
          ],
        ),
      ),
    );
  }

  Widget _goaCard(BuildContext context, double Function(double) u) {
    final h = u(234);
    return Container(
      height: h,
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(u(26)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Beach photo on the right, faded into the white on its left edge.
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: u(270),
            child: ShaderMask(
              shaderCallback: (r) =>  LinearGradient(
                colors: [Colors.transparent, context.tBg(Colors.black)],
                stops: [0.0, 0.25],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              // child: Image.asset(_beach, fit: BoxFit.cover, alignment: const Alignment(0.3, 0)),
              child: Image.asset(_beach, fit: BoxFit.cover, alignment: const Alignment(0.2, 0)),
            ),
          ),
          // "GOA" tag.
          Positioned(
            right: u(14),
            bottom: u(60),
            child: Transform.rotate(
              angle: -0.05,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: u(18), vertical: u(6)),
                color: context.tBg(Color(0xFF594139)),
                child: Text(
                  'GOA',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: u(26),
                    fontWeight: FontWeight.w800,
                    color: context.tFg(Colors.white),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(u(38), u(22), u(270), u(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chance to',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: u(25),
                    fontWeight: FontWeight.w700,
                    color: context.tFg(_navy),
                  ),
                ),
                SizedBox(height: u(6)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Text.rich(
                        TextSpan(
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: u(33),
                            fontWeight: FontWeight.w800,
                            fontStyle: FontStyle.italic,
                            color: context.tFg(_navy),
                          ),
                          children: const [
                            TextSpan(text: 'Win a Free '),
                            TextSpan(text: 'Goa Trip!', style: TextStyle(color: _orange)),
                          ],
                        ),
                      ),
                      // Hand-drawn orange underline under "Goa Trip!".
                      Positioned(
                        right: -u(70),
                        bottom: -u(14),
                        width: u(240),
                        height: u(14),
                        child: CustomPaint(painter: _SwooshPainter(_orange)),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(horizontal: u(14), vertical: u(12)),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(u(40)),
                    gradient:  LinearGradient(
                      colors: [context.tBg(Color(0xFF2860D1)), context.tBg(Color(0xFF3B86F2))],
                    ),
                  ),
                  child: Text.rich(
                    TextSpan(
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: u(18),
                        fontWeight: FontWeight.w800,
                        color: context.tFg(Colors.white),
                        height: 1.3,
                      ),
                      children: const [
                        TextSpan(text: 'YOU ARE ALSO ELIGIBLE FOR A\nCHANCE TO WIN A '),
                        TextSpan(text: 'FREE GOA TRIP!', style: TextStyle(color: Color(0xFFFFD43B))),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Blue wallet with two gold ₹ coins and an orange-pink clasp.
/// Replaced by assets/NewIcons/walletIcon.png; kept for reference.
// ignore: unused_element
class _WalletIcon extends StatelessWidget {
  final double size;
  const _WalletIcon({required this.size});

  @override
  Widget build(BuildContext context) {
    Widget coin(double d) => Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient:  RadialGradient(
              center: Alignment(-0.3, -0.4),
              colors: [context.tBg(Color(0xFFFFE89A)), context.tBg(Color(0xFFF5B82E)), context.tBg(Color(0xFFD8901A))],
            ),
            border: Border.all(color: context.tLine(Color(0xFFFFF3C4)), width: d * 0.06),
          ),
          alignment: Alignment.center,
          child: Text('₹',
              style: TextStyle(
                  fontSize: d * 0.5, fontWeight: FontWeight.w900, color: context.tFg(Color(0xFFB0650A)))),
        );

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Positioned(left: size * 0.12, top: size * 0.12, child: coin(size * 0.36)),
          Positioned(left: size * 0.3, top: 0, child: coin(size * 0.4)),
          Positioned(
            left: 0,
            right: size * 0.1,
            bottom: 0,
            height: size * 0.62,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.12),
                gradient:  LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [context.tBg(Color(0xFF4A90F0)), context.tBg(Color(0xFF1E4FB8))],
                ),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3)),
                ],
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: size * 0.18,
            width: size * 0.52,
            height: size * 0.24,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.08),
                gradient:  LinearGradient(colors: [context.tBg(Color(0xFFF2753A)), context.tBg(Color(0xFFE9558C))]),
              ),
              alignment: const Alignment(-0.6, 0),
              child: Container(
                width: size * 0.09,
                height: size * 0.09,
                decoration:  BoxDecoration(color: context.tBg(Colors.white), shape: BoxShape.circle),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwooshPainter extends CustomPainter {
  final Color color;
  _SwooshPainter(this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()
      ..moveTo(0, s.height * 0.75)
      ..quadraticBezierTo(s.width * 0.5, s.height * 0.05, s.width, s.height * 0.6);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.height * 0.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SwooshPainter old) => old.color != color;
}
