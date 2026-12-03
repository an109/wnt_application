import 'package:shared_preferences/shared_preferences.dart';
import 'package:wander_nova/core/utils/storage/shared_preference.dart';

/// Switches and remembered state for the festive home experience: the
/// once-a-day "congrats" popup and Santa's feature tour.
///
/// The whole thing is seasonal — it only shows between [seasonStart] and
/// [seasonEnd] (inclusive). Set [forceEnabled] to true to test it out of
/// season, or [enabled] to false to switch it off entirely.
class FestiveConfig {
  const FestiveConfig._();

  /// Master switch. false hides the popup, Santa and the tour.
  static const bool enabled = true;

  /// true shows the festive UI whatever the date (handy for testing).
  static const bool forceEnabled = false;

  /// Season window as (month, day). It may wrap over New Year.
  static const (int, int) seasonStart = (12, 1); // 1 Dec
  static const (int, int) seasonEnd = (1, 7); // 7 Jan

  /// Optional Santa Lottie. Drop a LottieFiles JSON here (the folder is
  /// already declared in pubspec) and the mascot switches to it
  /// automatically after a rebuild; until then a drawn 3D-style Santa shows.
  static const String santaLottieAsset = 'assets/animation/santa.json';
  static const String confettiLottieAsset = 'assets/animation/celebrate.json';

  static const String _popupDateKey = 'festive_popup_last_shown_date';
  static const String _tourSeenKey = 'festive_santa_tour_seen_v1';

  static bool isSeason([DateTime? now]) {
    if (!enabled) return false;
    if (forceEnabled) return true;
    final d = now ?? DateTime.now();
    final md = d.month * 100 + d.day;
    final start = seasonStart.$1 * 100 + seasonStart.$2;
    final end = seasonEnd.$1 * 100 + seasonEnd.$2;
    // Window wraps over New Year when start > end (e.g. Dec → Jan).
    return start <= end ? (md >= start && md <= end) : (md >= start || md <= end);
  }

  static Future<PreferencesManager> _prefs() async =>
      PreferencesManager.create(await SharedPreferences.getInstance());

  static String _today() {
    final d = DateTime.now();
    return '${d.year}-${d.month}-${d.day}';
  }

  /// True when the congrats popup hasn't been shown yet today.
  static Future<bool> shouldShowPopupToday() async {
    final prefs = await _prefs();
    return prefs.getString(_popupDateKey) != _today();
  }

  static Future<void> markPopupShown() async {
    final prefs = await _prefs();
    await prefs.setString(_popupDateKey, _today());
  }

  // Tour "seen" was once per phone, so after the first test no new account
  // ever saw the intro steps again. Now once per account (guests share one).
  static String _tourKeyFor(PreferencesManager prefs) {
    final id = prefs.isLoggedIn() ? prefs.getUserId() : null;
    return id == null ? _tourSeenKey : '${_tourSeenKey}_$id';
  }

  static Future<bool> hasSeenTour() async {
    final prefs = await _prefs();
    // return prefs.getBool(_tourSeenKey) ?? false;
    return prefs.getBool(_tourKeyFor(prefs)) ?? false;
  }

  static Future<void> markTourSeen() async {
    final prefs = await _prefs();
    // await prefs.setBool(_tourSeenKey, true);
    await prefs.setBool(_tourKeyFor(prefs), true);
  }
}
