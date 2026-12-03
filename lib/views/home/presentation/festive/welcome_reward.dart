import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wander_nova/core/constants/urls.dart';
import 'package:wander_nova/core/utils/storage/shared_preference.dart';
import 'package:wander_nova/injection_container.dart';
import 'package:wander_nova/views/benefits/data/data_source/benefit_api_service.dart';

/// First-signup wallet reward popup.
///
/// The backend credits a welcome bonus to every freshly created account
/// (email/phone signup, and Google/Apple when the response says
/// `created: true`) — see `handle_signup_bonuses` in the backend. The app
/// marks the signup as "pending" right there, and the home screen shows the
/// congrats popup once the next time it opens, then clears the flag.
class WelcomeReward {
  const WelcomeReward._();

  static const String _pendingKey = 'welcome_reward_popup_pending';

  /// 'signup' or 'login': which welcome popup the home screen owes.
  static const String _kindKey = 'welcome_popup_kind';
  static const String kindSignup = 'signup';
  static const String kindLogin = 'login';

  /// Shown when the amount can't be fetched (matches the admin default).
  static const double fallbackAmount = 500;

  static Future<PreferencesManager> _prefs() async =>
      PreferencesManager.create(await SharedPreferences.getInstance());

  /// Call right after a brand-new account is created (signup popup:
  /// ₹ bonus + free Goa trip).
  static Future<void> markPending() async {
    try {
      final prefs = await _prefs();
      await prefs.setBool(_pendingKey, true);
      await prefs.setString(_kindKey, kindSignup);
    } catch (e) {
      debugPrint('WelcomeReward.markPending failed: $e');
    }
  }

  /// Call after every successful login of an existing account (plain
  /// "Welcome back" popup). Never downgrades a pending signup popup.
  static Future<void> markLogin() async {
    try {
      final prefs = await _prefs();
      if ((prefs.getBool(_pendingKey) ?? false) &&
          prefs.getString(_kindKey) == kindSignup) {
        return;
      }
      await prefs.setBool(_pendingKey, true);
      await prefs.setString(_kindKey, kindLogin);
    } catch (e) {
      debugPrint('WelcomeReward.markLogin failed: $e');
    }
  }

  static Future<bool> isPending() async {
    final prefs = await _prefs();
    return (prefs.getBool(_pendingKey) ?? false) && prefs.isLoggedIn();
  }

  /// 'signup' or 'login' (older pending flags without a kind were signups).
  static Future<String> pendingKind() async {
    final prefs = await _prefs();
    return prefs.getString(_kindKey) ?? kindSignup;
  }

  /// Logged-in user's first name for "Welcome back, <name>!".
  static Future<String> firstName() async {
    final prefs = await _prefs();
    return (prefs.getUserData()?['firstname'] ?? '').toString().trim();
  }

  static Future<void> clearPending() async {
    final prefs = await _prefs();
    await prefs.setBool(_pendingKey, false);
  }

  /// Backend milestone code for the signup bonus (BenefitMilestoneConfig).
  static const String _signupMilestone = 'signup_verified';

  /// What the backend actually credited this account for signing up, so the
  /// popup never claims money that isn't there. Returns null when nothing
  /// was credited.
  ///
  /// The backend has two paths (authentication/views.py
  /// `handle_signup_bonuses`):
  ///  * Benefit programme ON → the signup milestone is paid into
  ///    `Wallet.promo_balance` ("Wander Nova credits", usable on bookings),
  ///    once per email/phone/device — a re-used email gets nothing.
  ///  * Programme OFF → LoyaltySettings welcome bonus into `Wallet.balance`.
  static Future<double?> fetchAmount() async {
    try {
      final summary = await sl<BenefitApiService>().getSummary();
      if (summary != null && summary.enabled) {
        for (final m in summary.milestones) {
          if (m.code == _signupMilestone) {
            return m.earned > 0 ? m.earned : null;
          }
        }
        return null; // programme on but no signup milestone paid
      }
    } catch (e) {
      debugPrint('WelcomeReward benefit summary failed: $e');
    }
    return _legacyWelcomeAmount();
  }

  /// Programme off: the LoyaltySettings welcome bonus from the public
  /// `/api/login-offers/` endpoint. null when switched off in admin,
  /// [fallbackAmount] when the call fails.
  static Future<double?> _legacyWelcomeAmount() async {
    try {
      final dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 6),
      ));
      final res = await dio.get('${Urls.basesUrl}/login-offers/');
      final bonus = (res.data is Map) ? res.data['welcome_bonus'] : null;
      if (bonus is Map) {
        if (bonus['enabled'] != true) return null;
        final amount = double.tryParse('${bonus['amount']}') ?? 0;
        return amount > 0 ? amount : null;
      }
    } catch (e) {
      debugPrint('WelcomeReward.fetchAmount failed: $e');
    }
    return fallbackAmount;
  }
}
