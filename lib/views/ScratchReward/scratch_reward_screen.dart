import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:wander_nova/views/ScratchReward/scratch_reward_service.dart';

const _navy = Color(0xff07163B);
const _blue = Color(0xff0054A0);
const _gold = Color(0xffF5B301);

/// Shown once after a scratch code is claimed: the code, the wallet bonus and the Free Goa trip draw.
class ScratchRewardScreen extends StatefulWidget {
  const ScratchRewardScreen({super.key, required this.data});

  final ScratchRewardData data;

  @override
  State<ScratchRewardScreen> createState() => _ScratchRewardScreenState();
}

class _ScratchRewardScreenState extends State<ScratchRewardScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _confetti = AnimationController(vsync: this, duration: const Duration(seconds: 5))..forward();
  bool _copied = false;

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.data.code));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return Scaffold(
      backgroundColor: _navy,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_navy, _blue]),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _confetti,
                builder: (_, __) => CustomPaint(painter: _ConfettiPainter(_confetti.value)),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                children: [
                  const Text('🎉', style: TextStyle(fontSize: 56))
                      .animate()
                      .scale(duration: 600.ms, curve: Curves.elasticOut)
                      .then()
                      .shake(hz: 3, duration: 500.ms),
                  const SizedBox(height: 12),
                  const Text(
                    'Congratulations!',
                    style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800),
                  ).animate().fadeIn(duration: 500.ms).slideY(begin: .3, end: 0),
                  const SizedBox(height: 6),
                  Text(
                    data.isReferral
                        ? (data.referrerName.isEmpty ? 'Welcome to Wander Nova' : "You joined with ${data.referrerName}'s code")
                        : 'Your Wander Nova reward is unlocked',
                    style: const TextStyle(color: Colors.white70, fontSize: 15),
                  ).animate().fadeIn(delay: 150.ms),
                  const SizedBox(height: 26),

                  // The unique code.
                  GestureDetector(
                    onTap: _copy,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: _gold, width: 2),
                        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 24, offset: Offset(0, 10))],
                      ),
                      child: Column(
                        children: [
                          Text(
                            data.isReferral ? 'REFERRAL CODE APPLIED' : 'YOUR UNIQUE CODE',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 2, color: Colors.black54),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            data.code,
                            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 4, color: _navy),
                          ),
                          const SizedBox(height: 6),
                          Text(_copied ? 'Copied' : 'Tap to copy',
                              style: const TextStyle(fontSize: 12, color: Colors.black45)),
                        ],
                      ),
                    ),
                  ).animate().fadeIn(delay: 250.ms).scale(begin: const Offset(.85, .85), curve: Curves.easeOutBack, duration: 600.ms),
                  const SizedBox(height: 16),

                  // The wallet bonus.
                  if (data.bonusAmount > 0)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.account_balance_wallet_rounded, color: _gold, size: 34),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0, end: data.bonusAmount),
                                  duration: const Duration(milliseconds: 1600),
                                  curve: Curves.easeOutCubic,
                                  builder: (_, value, __) => Text(
                                    '₹${value.round()}',
                                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                                  ),
                                ),
                                Text(
                                  data.bonusCredited
                                      ? 'added to your wallet as a welcome bonus'
                                      : 'welcome bonus for new members, credited on sign-up',
                                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 600.ms).slideY(begin: .2, end: 0),
                  const SizedBox(height: 16),

                  // Referral: the friend's own reward-wallet bonus.
                  if (data.isReferral && data.rewardBonus > 0) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.savings_rounded, color: _gold, size: 34),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '₹${data.rewardBonus.round()}',
                                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                                ),
                                const Text(
                                  'added to your reward wallet. Use up to 10% of it on every booking.',
                                  style: TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 750.ms).slideY(begin: .2, end: 0),
                    const SizedBox(height: 16),
                  ],

                  // The Goa trip draw (scratch codes only).
                  if (!data.isReferral)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xffFFB800), Color(0xffFF7A00)]),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 46)
                            .animate(onPlay: (c) => c.repeat(reverse: true))
                            .scale(begin: const Offset(1, 1), end: const Offset(1.18, 1.18), duration: 900.ms, curve: Curves.easeInOut),
                        const SizedBox(height: 8),
                        const Text(
                          'You\'re eligible for a chance to win a FREE Goa trip!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, height: 1.25),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Keep the app installed. Our team announces the winner soon.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 900.ms).slideY(begin: .2, end: 0).then().shimmer(duration: 1400.ms, color: Colors.white54),
                  const SizedBox(height: 26),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: _navy,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text('Start exploring', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                  ).animate().fadeIn(delay: 1200.ms),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Confetti falling once when the screen opens: a fixed set of pieces so every frame is cheap.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);

  final double t;
  static const _colors = [Color(0xffF5B301), Color(0xffFF5A5F), Color(0xff36D1DC), Color(0xff7C3AED), Colors.white, Color(0xff19A463)];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    for (var i = 0; i < 60; i++) {
      final x = rnd.nextDouble() * size.width;
      final delay = rnd.nextDouble() * .35;
      final speed = .55 + rnd.nextDouble() * .45;
      final local = ((t - delay) / speed).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final y = -20 + local * (size.height + 40);
      final sway = math.sin(local * 9 + i) * 18;
      final paint = Paint()..color = _colors[i % _colors.length].withValues(alpha: 1 - local * .6);
      canvas.save();
      canvas.translate(x + sway, y);
      canvas.rotate(local * 12 + i);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -3, 9, 6), const Radius.circular(1.5)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
