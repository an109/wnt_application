import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:wander_nova/core/constants/urls.dart';
import 'package:wander_nova/injection_container.dart';

/// The customer's reward wallet: balance and the share of it one booking may use (percent).
class RewardInfo {
  final double balance;
  final double percent;

  const RewardInfo(this.balance, this.percent);
}

/// Null when the customer has no reward wallet or the call fails — callers then just don't offer rewards.
Future<RewardInfo?> fetchRewardInfo() async {
  try {
    final res = await sl<Dio>().get(Urls.userReferral);
    final d = res.data is Map ? res.data as Map : const {};
    final balance = double.tryParse('${d['reward_balance'] ?? 0}') ?? 0;
    final percent = double.tryParse('${d['reward_redeem_percent'] ?? 10}') ?? 10;
    return RewardInfo(balance, percent);
  } catch (_) {
    return null;
  }
}

/// What the reward wallet can pay: [RewardInfo.percent]% of its own balance, never more than the booking.
/// Rounded down to paise, like the server does.
double rewardShareFor(RewardInfo? r, double amount) {
  if (r == null || r.balance <= 0 || amount <= 0) return 0;
  final cap = r.balance * r.percent / 100;
  final share = cap < amount ? cap : amount;
  return (share * 100).floorToDouble() / 100;
}

/// "Use ₹X from my reward wallet" tick-box. State lives in [use] so the payment code can read it.
class RewardTick extends StatelessWidget {
  final ValueNotifier<bool> use;
  final RewardInfo reward;
  final double share;
  final String Function(double) money;

  const RewardTick({super.key, required this.use, required this.reward, required this.share, required this.money});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: use,
      builder: (context, on, _) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => use.value = !on,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFE8FFEE),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? const Color(0xFF2EAD5B) : const Color(0xFFD6EBDD)),
          ),
          child: Row(
            children: [
              Checkbox(value: on, onChanged: (v) => use.value = v ?? false, activeColor: const Color(0xFF2EAD5B)),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: const TextStyle(fontSize: 13, color: Color(0xFF1B1B1B), height: 1.35),
                    children: [
                      const TextSpan(text: 'Use '),
                      TextSpan(text: money(share), style: const TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(
                        text: ' from my reward wallet (${reward.percent.toStringAsFixed(reward.percent % 1 == 0 ? 0 : 1)}% of '
                            'your reward balance of ${money(reward.balance)})',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
