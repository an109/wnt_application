import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wander_nova/core/constants/urls.dart';
import 'package:wander_nova/core/services/push_notification_service.dart';
import 'package:wander_nova/core/utils/storage/shared_preference.dart';
import 'package:wander_nova/injection_container.dart';
import 'package:wander_nova/views/ScratchReward/scratch_code_sheet.dart';
import 'package:wander_nova/views/ScratchReward/scratch_reward_screen.dart';

/// What the customer won by claiming a scratch code.
class ScratchRewardData {
  const ScratchRewardData({
    required this.code,
    required this.rewardTitle,
    required this.bonusAmount,
    required this.bonusCredited,
    this.isReferral = false,
    this.rewardBonus = 0,
    this.referrerName = '',
  });

  final String code;
  final String rewardTitle;

  /// The welcome bonus in rupees; 0 when it is switched off.
  final double bonusAmount;

  /// True when the bonus is already in this customer's wallet (they are a new member).
  final bool bonusCredited;

  /// A friend's referral code was used instead of a scratch code: no Goa draw, but a reward-wallet bonus.
  final bool isReferral;
  final double rewardBonus;
  final String referrerName;

  factory ScratchRewardData.fromJson(Map<String, dynamic> json) {
    final bonus = (json['welcome_bonus'] as Map?) ?? const {};
    final reward = (json['reward'] as Map?) ?? const {};
    final enabled = bonus['enabled'] == true;
    return ScratchRewardData(
      code: (json['code'] ?? '').toString(),
      rewardTitle: (reward['title'] ?? 'Chance to win a FREE Goa trip').toString(),
      bonusAmount: enabled ? (double.tryParse('${bonus['amount']}') ?? 0) : 0,
      bonusCredited: bonus['credited'] == true,
      isReferral: json['type'] == 'referral',
      rewardBonus: double.tryParse('${json['reward_bonus'] ?? 0}') ?? 0,
      referrerName: (json['referrer_name'] ?? '').toString(),
    );
  }
}

/// Scratch & Win, app side: after the customer logs in, ask for the code they scratched on the QR page,
/// claim it, and show the reward screen. Everything is best effort and never blocks the app.
class ScratchRewardService {
  static bool _hooked = false;
  static bool _running = false;

  static const _promptDone = 'scratch_prompt_done_v1';
  static String _celebrated(String code) => 'scratch_celebrated_$code';

  /// Runs [check] whenever someone signs in (keeps any callback already set, e.g. push notifications).
  static void init() {
    if (_hooked) return;
    _hooked = true;
    final previous = PreferencesManager.onSignedIn;
    PreferencesManager.onSignedIn = () {
      previous?.call();
      Future.delayed(const Duration(seconds: 2), check);
    };
  }

  static BuildContext? get _context => PushNotificationService.navigatorKey.currentContext;

  static Dio get _dio => sl<Dio>();

  /// Looks at the customer's claim and shows the code prompt or the reward screen when one is due.
  static Future<void> check() async {
    if (_running || Urls.isUae) return;
    final token = sl<PreferencesManager>().getToken();
    if (token == null) return;
    _running = true;
    try {
      final prefs = sl<SharedPreferences>();
      final res = await _dio.get(Urls.scratchMine);
      final body = Map<String, dynamic>.from(res.data as Map);
      if (body['claimed'] == true) {
        final data = ScratchRewardData.fromJson(body);
        if (prefs.getBool(_celebrated(data.code)) == true) return;
        await prefs.setBool(_celebrated(data.code), true);
        await _show(data);
        return;
      }
      if (prefs.getBool(_promptDone) == true) return;
      final context = _context;
      if (context == null || !context.mounted) return;
      final data = await showScratchCodeSheet(context);
      await prefs.setBool(_promptDone, true);
      if (data != null) {
        await prefs.setBool(_celebrated(data.code), true);
        await _show(data);
      }
    } catch (_) {
      // Offline or the offer is off: the customer simply does not see the prompt.
    } finally {
      _running = false;
    }
  }

  /// Claims [code] for the logged-in customer. Throws a readable message on a refused code.
  static Future<ScratchRewardData> redeem(String code) async {
    try {
      final res = await _dio.post(Urls.scratchRedeem, data: {'code': code, 'via': 'app'});
      return ScratchRewardData.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      final data = e.response?.data;
      final message = data is Map && data['error'] != null ? data['error'].toString() : null;
      throw message ?? 'Could not check the code. Please try again.';
    }
  }

  static Future<void> _show(ScratchRewardData data) async {
    final context = _context;
    if (context == null || !context.mounted) return;
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => ScratchRewardScreen(data: data),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
      ),
    );
  }
}
