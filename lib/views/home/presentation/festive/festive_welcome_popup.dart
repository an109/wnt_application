import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:wander_nova/UI_helper/currency_converter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lottie/lottie.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';

import 'festive_config.dart';
import 'signup_reward_popup.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
export 'signup_reward_popup.dart' show SignupRewardKind;
// import 'santa_mascot.dart'; // Santa no longer shown on the popup

/// Welcome popup shown after every login (see welcome_reward.dart).
///  * New signup ([amount] given): "Congratulations, you won ₹[amount] in
///    your wallet" + the free Goa trip promo.
///  * Normal login ([amount] null): "Welcome back, [name]!".
/// Tapping outside, the X or the button closes it. Returns true when the
/// user tapped the button.
Future<bool?> showFestiveWelcomePopup(
  BuildContext context, {
  double? amount,
  String name = '',
  SignupRewardKind rewardKind = SignupRewardKind.uniqueCode,
  double rewardBonus = 0,
  String referrerName = '',
}) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 450),
    // pageBuilder: (_, __, ___) => _FestiveWelcomePopup(amount: amount, name: name),
    // New signups get the Figma reward design; logins keep "Welcome back".
    pageBuilder: (_, __, ___) => amount != null
        // ? SignupRewardPopup(amount: amount)
        ? SignupRewardPopup(
            amount: amount,
            kind: rewardKind,
            rewardBonus: rewardBonus,
            referrerName: referrerName,
          )
        : _FestiveWelcomePopup(amount: amount, name: name),
    transitionBuilder: (_, anim, __, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(curved), child: child),
      );
    },
  );
}

class _FestiveWelcomePopup extends StatelessWidget {
  /// Signup bonus credited; null for a normal (returning) login.
  final double? amount;
  final String name;
  const _FestiveWelcomePopup({required this.amount, this.name = ''});

  bool get _isSignup => amount != null;

  /// The bonus is credited in rupees; shown in the user's own currency.
  String get _amountText => CurrencyConverter.display(amount ?? 0, fromCurrency: 'INR');

  String get _headline => _isSignup
      ? 'You have won $_amountText in your Wander Nova Wallet!'
      : (name.isNotEmpty ? 'Welcome back, $name!' : 'Welcome back!');

  String get _body => _isSignup
      ? 'You can redeem this amount whenever you wish to use it.'
      : 'Great to see you again. Your next trip is just a tap away — '
          'flights, hotels, holidays and visas in one place.';

  @override
  Widget build(BuildContext context) {
    final cardW = math.min(context.screenWidth * 0.86, 380.0);
    // final santa = cardW * 0.42;
    final santa = cardW * 0.36; // size of the gold coin badge on top

    return Stack(
      alignment: Alignment.center,
      children: [
        // Confetti burst across the whole screen (non-interactive).
        Positioned.fill(
          child: IgnorePointer(
            child: Lottie.asset(
              FestiveConfig.confettiLottieAsset,
              fit: BoxFit.cover,
              repeat: false,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: SizedBox(
            width: cardW,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Container(
                  margin: EdgeInsets.only(top: santa * 0.55),
                  padding: EdgeInsets.fromLTRB(22, santa * 0.55, 22, 22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    // Seasonal red/green card replaced with the brand blue.
                    // gradient: const LinearGradient(
                    //   begin: Alignment.topLeft,
                    //   end: Alignment.bottomRight,
                    //   colors: [Color(0xFFB71C1C), Color(0xFF7F0E1E), Color(0xFF0B3D2E)],
                    // ),
                    gradient:  LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [context.tBg(Color(0xFF0A8DB8)), context.tBg(Color(0xFF005B7F)), context.tBg(Color(0xFF062F4A))],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF005B7F).withValues(alpha: 0.5),
                        blurRadius: 30,
                        offset: const Offset(0, 14),
                      ),
                    ],
                    border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.2),
                  ),
                  child: Stack(
                    children: [
                      // const Positioned.fill(child: _Snowfall()),
                      const Positioned.fill(child: _Snowfall()), // reused as gold sparkles
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            // 'Congratulations!',
                            _isSignup ? 'Congratulations!' : 'Login successful',
                            style: TextStyle(
                              color: context.tFg(Color(0xFFFFD54F)),
                              fontSize: context.fx(13),
                              letterSpacing: 2.4,
                              fontWeight: FontWeight.w700,
                            ),
                          ).animate().fadeIn(delay: 250.ms),
                          const SizedBox(height: 6),
                          // Text('Merry Christmas & Happy New Year', ...) — seasonal copy removed.
                          Text(
                            // 'You have won $_amountText in your Wander Nova Wallet!',
                            _headline,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.tFg(Colors.white),
                              fontSize: context.fx(22),
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              shadows: const [
                                Shadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 3)),
                              ],
                            ),
                          ).animate().fadeIn(delay: 350.ms).slideY(begin: 0.2),
                          const SizedBox(height: 10),
                          // "Season's greetings from Wander Nova! ..." — seasonal copy removed.
                          Text(
                            // 'You can redeem this amount whenever you wish to use it.',
                            _body,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: context.fx(13.5),
                              height: 1.45,
                            ),
                          ).animate().fadeIn(delay: 450.ms),
                          // Free Goa trip promo: new signups only.
                          if (_isSignup) ...[
                            const SizedBox(height: 16),
                            const _GoaTripBanner()
                                .animate()
                                .fadeIn(delay: 520.ms)
                                .scale(begin: const Offset(0.92, 0.92), curve: Curves.easeOutBack),
                          ],
                          const SizedBox(height: 18),
                          _ExploreButton(onTap: () => Navigator.of(context).pop(true))
                              .animate()
                              .fadeIn(delay: 550.ms)
                              .scale(begin: const Offset(0.9, 0.9)),
                        ],
                      ),
                    ],
                  ),
                ),
                // Santa pops out of the top of the card.
                // SantaMascot(size: santa)
                // A 3D gold ₹ coin pops out of the top of the card instead.
                // _GoldCoin(size: santa)
                _GoldCoin(size: santa, symbol: _isSignup ? CurrencyConverter.getSymbol(CurrencyConverter.getPreferredCurrency()).trim() : '👋')
                    .animate()
                    .slideY(begin: 0.4, duration: 600.ms, curve: Curves.easeOutBack)
                    .fadeIn(),
                // Close button.
                Positioned(
                  top: santa * 0.55 + 10,
                  right: 10,
                  child: InkResponse(
                    onTap: () => Navigator.of(context).pop(false),
                    radius: 22,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child:  Icon(Icons.close_rounded, color: context.tFg(Colors.white), size: 18),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Big bold "free Goa trip" promo under the reward message.
class _GoaTripBanner extends StatelessWidget {
  const _GoaTripBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withValues(alpha: 0.1),
        border: Border.all(color: context.tLine(Color(0xFFFFD54F)), width: 1.6),
      ),
      child: Column(
        children: [
          const Text('🌴 🏖️ ✈️', style: TextStyle(fontSize: 22)),
          const SizedBox(height: 6),
          ShaderMask(
            shaderCallback: (r) =>  LinearGradient(
              colors: [context.tBg(Color(0xFFFFF59D)), context.tBg(Color(0xFFFFC107)), context.tBg(Color(0xFFFFE082))],
            ).createShader(r),
            child: Text(
              'YOU ARE ALSO ELIGIBLE FOR A CHANCE TO WIN A FREE GOA TRIP!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.tFg(Colors.white),
                fontSize: context.fx(19),
                height: 1.25,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shiny 3D-looking gold coin with a ₹ sign.
class _GoldCoin extends StatelessWidget {
  final double size;
  final String symbol;
  const _GoldCoin({required this.size, this.symbol = '₹'});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient:  RadialGradient(
          center: Alignment(-0.35, -0.4),
          radius: 0.9,
          colors: [context.tBg(Color(0xFFFFF8C4)), context.tBg(Color(0xFFFFCA28)), context.tBg(Color(0xFFE09B00)), context.tBg(Color(0xFFA86B00))],
          stops: [0.0, 0.45, 0.8, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFB300).withValues(alpha: 0.6),
            blurRadius: 28,
            spreadRadius: 2,
          ),
          const BoxShadow(color: Colors.black38, blurRadius: 12, offset: Offset(0, 8)),
        ],
      ),
      child: Container(
        margin: EdgeInsets.all(size * 0.1),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFFF3B0).withValues(alpha: 0.8), width: 2),
          gradient:  LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [context.tBg(Color(0xFFFFD54F)), context.tBg(Color(0xFFF9A825))],
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          // '₹',
          symbol,
          style: TextStyle(
            fontFamilyFallback: const ['Dirham'],
            fontSize: size * 0.46,
            fontWeight: FontWeight.w900,
            color: context.tFg(Color(0xFF8D5A00)),
            shadows: const [Shadow(color: Color(0xFFFFF8C4), offset: Offset(-1, -1))],
          ),
        ),
      ),
    )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(duration: 2200.ms, delay: 800.ms, color: Colors.white70);
  }
}

class _ExploreButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ExploreButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient:  LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [context.tBg(Color(0xFFFFE082)), context.tBg(Color(0xFFFFB300))],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFFB300).withValues(alpha: 0.5),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Text(
          "Let's explore  🎁",
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.tFg(Color(0xFF5D1010)),
            fontSize: context.fx(15),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// Light drifting snow inside the popup card.
class _Snowfall extends StatefulWidget {
  const _Snowfall();

  @override
  State<_Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<_Snowfall> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();
  final _flakes = List.generate(26, (i) {
    final r = math.Random(i * 7919);
    return (r.nextDouble(), r.nextDouble(), 1.0 + r.nextDouble() * 2.2, 0.5 + r.nextDouble());
  });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _SnowPainter(_c.value, _flakes)),
        ),
      ),
    );
  }
}

class _SnowPainter extends CustomPainter {
  final double t;
  final List<(double, double, double, double)> flakes;
  _SnowPainter(this.t, this.flakes);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xFFFFE082).withValues(alpha: 0.35);
    for (final f in flakes) {
      final y = ((f.$2 + t * f.$4) % 1.0) * size.height;
      final x = f.$1 * size.width + math.sin((t + f.$1) * 2 * math.pi) * 6;
      canvas.drawCircle(Offset(x, y), f.$3, p);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.t != t;
}
