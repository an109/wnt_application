import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wander_nova/core/constants/urls.dart';
import 'package:wander_nova/core/services/push_notification_service.dart';
import 'package:wander_nova/core/utils/storage/shared_preference.dart';
import 'package:wander_nova/injection_container.dart';
import 'package:wander_nova/views/ScratchReward/scratch_code_sheet.dart';
import 'package:wander_nova/views/ScratchReward/scratch_reward_screen.dart';
import 'package:wander_nova/views/home/presentation/festive/welcome_reward.dart';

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

  /// "Prompt answered" is remembered per account, not per phone: the old
  /// device-wide flag meant that once anyone on the phone had seen (or
  /// dismissed) the prompt, later signups were never asked for a code.
  static String _promptDoneFor() {
    final id = sl<PreferencesManager>().getUserId();
    return id == null ? _promptDone : '${_promptDone}_$id';
  }
  static String _celebrated(String code) => 'scratch_celebrated_$code';

  /// Runs [check] whenever someone signs in (keeps any callback already set, e.g. push notifications).
  static void init() {
    if (_hooked) return;
    _hooked = true;
    final previous = PreferencesManager.onSignedIn;
    PreferencesManager.onSignedIn = () {
      previous?.call();
      // Future.delayed(const Duration(seconds: 2), check);
      // A new signup is asked for the code by the home screen, right before
      // its congrats popup. Asking here (2s after the token is saved) put
      // the prompt on the signup confirmation screen, where tapping
      // Continue swept it away unanswered — so the user was never asked.
      Future.delayed(const Duration(seconds: 2), () async {
        if (await _signupPopupWillShow()) return;
        await check();
      });
    };
  }

  static BuildContext? get _context => PushNotificationService.navigatorKey.currentContext;

  static Dio get _dio => sl<Dio>();

  /// The check in progress, so a second caller (e.g. the home screen, which
  /// shows its signup congrats popup only after this finishes) can wait for
  /// it instead of returning straight away.
  static Future<ScratchRewardData?>? _inFlight;

  /// Looks at the customer's claim and shows the code prompt or the reward screen when one is due.
  /// Completes once the prompt / reward screen has been closed, with the
  /// code the customer claimed (unique or referral), or null when they
  /// skipped / nothing was claimed. The home screen uses it to pick the
  /// signup popup: referral → ₹ wallet + ₹ reward wallet, unique code →
  /// ₹ wallet + Goa trip, none → ₹ wallet only.
  static Future<ScratchRewardData?> check() {
    return _inFlight ??= _check().then((data) {
      if (data != null) _lastClaim = data;
      return data;
    }).whenComplete(() => _inFlight = null);
  }

  /// The last code claimed in this app run. The sign-in hook may run the
  /// prompt before the home screen asks, so the home screen reads the claim
  /// from here rather than from its own [check] call. Cleared once read.
  static ScratchRewardData? _lastClaim;
  static ScratchRewardData? takeLastClaim() {
    final data = _lastClaim;
    _lastClaim = null;
    return data;
  }

  /// A brand-new signup gets the home screen's congrats popup (congrats.gif,
  /// ₹ wallet bonus, Goa trip) right after the code prompt, so the separate
  /// reward screen is skipped for them.
  static Future<bool> _signupPopupWillShow() async {
    try {
      return await WelcomeReward.isPending() &&
          await WelcomeReward.pendingKind() == WelcomeReward.kindSignup;
    } catch (_) {
      return false;
    }
  }

  static Future<ScratchRewardData?> _check() async {
    if (_running || Urls.isUae) return null;
    final token = sl<PreferencesManager>().getToken();
    if (token == null) return null;
    _running = true;
    try {
      final prefs = sl<SharedPreferences>();
      final res = await _dio.get(Urls.scratchMine);
      final body = Map<String, dynamic>.from(res.data as Map);
      if (body['claimed'] == true) {
        final data = ScratchRewardData.fromJson(body);
        if (prefs.getBool(_celebrated(data.code)) == true) return null;
        await prefs.setBool(_celebrated(data.code), true);
        // await _show(data);
        // return;
        // New signup: the home screen's popup covers this claim instead.
        if (!await _signupPopupWillShow()) await _show(data);
        return data;
      }
      // if (prefs.getBool(_promptDone) == true) return null;
      // New signups are always asked; anyone else once per account.
      final isSignup = await _signupPopupWillShow();
      if (!isSignup && prefs.getBool(_promptDoneFor()) == true) return null;
      final context = _context;
      if (context == null || !context.mounted) {
        debugPrint('ScratchReward: no navigator context, code prompt not shown');
        return null;
      }
      final data = await showScratchCodeSheet(context);
      // await prefs.setBool(_promptDone, true);
      await prefs.setBool(_promptDoneFor(), true);
      if (data != null) {
        await prefs.setBool(_celebrated(data.code), true);
        // await _show(data);
        if (!await _signupPopupWillShow()) await _show(data);
      }
      return data;
    } catch (e) {
      // Offline or the offer is off: the customer simply does not see the prompt.
      debugPrint('ScratchReward: check failed, code prompt not shown: $e');
      return null;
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
