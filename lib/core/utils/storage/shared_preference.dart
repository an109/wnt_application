import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/urls.dart';

class PreferencesManager {
  static const String _tokenKey = 'auth_token';
  /// Backend ("IN" or "AE") that issued the saved session. India and UAE
  /// run separate servers, so a token from one is rejected by the other.
  static const String _authBackendKey = 'auth_backend';
  static const String _userTypeKey = 'user_type';
  static const String _userDataKey = 'user_data';
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _isSocialLoginKey = 'is_social_login';
  static const String _userPasswordKey = 'user_password_internal';

  final SharedPreferences _prefs;

  PreferencesManager._(this._prefs);

  static Future<PreferencesManager> create(SharedPreferences prefs) async {
    return PreferencesManager._(prefs);
  }

  static const String _selectedCountryKey = 'selected_country';
  static const String _preferredCurrencyKey = 'preferred_currency';
  static const String _exchangeRatesKey = 'exchange_rates_cache';
  static const String _currencyAutoDetectKey = 'currency_auto_detect';

  static const String _lastSearchKey = 'last_search_data';
  static const String _searchHistoryKey = 'search_history';
  static const String _recentlyViewedHotelsKey = 'recently_viewed_hotels';

  static const String _thrishaGuestIdKey = 'thrisha_guest_id';

  /// An id this device makes up and keeps, sent to Thrisha as `X-Guest-Id` so
  /// someone who has not logged in still gets a chat (the server refuses a
  /// request that carries neither a login nor this id). It proves nothing about
  /// who they are, survives logging in and out, and is never sent anywhere else.
  String getThrishaGuestId() {
    final saved = _prefs.getString(_thrishaGuestIdKey);
    if (saved != null && saved.length >= 16) return saved;
    final random = Random.secure();
    final id = List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
    _prefs.setString(_thrishaGuestIdKey, id);
    return id;
  }

  // Token methods
  String? getToken() {
    final token = _prefs.getString(_tokenKey);
    return (token != null && token.isNotEmpty) ? token : null;
  }
  /// Told when the session starts (`true`) or ends (`false`), so the push
  /// service can link or unlink this device's FCM token. Every login path
  /// ends in [saveToken] and every logout in [clearToken] / [clearAuth].
  static void Function(bool loggedIn)? onAuthChanged;

  /// Fired only when someone actually signs in — not when a background token
  /// refresh rotates the access token. Both go through [saveToken], so
  /// without this split the app would announce a new sign-in every time the
  /// session quietly renewed itself.
  static void Function()? onSignedIn;

  /// [isNewSession] is false for the silent refresh in `DioClient`, which
  /// replaces the access token on an existing session rather than starting
  /// one. Device registration still runs either way; only the sign-in
  /// announcement is suppressed.
  Future<bool> saveToken(String token, {bool isNewSession = true}) async {
    final saved = await _prefs.setString(_tokenKey, token);
    await _prefs.setString(_authBackendKey, _currentBackend);
    onAuthChanged?.call(true);
    if (isNewSession) onSignedIn?.call();
    return saved;
  }

  Future<bool> clearToken() async {
    final removed = await _prefs.remove(_tokenKey);
    onAuthChanged?.call(false);
    return removed;
  }

  // User type methods
  int? getUserType() => _prefs.getInt(_userTypeKey);
  Future<bool> saveUserType(int type) => _prefs.setInt(_userTypeKey, type);

  // User data methods
  Future<bool> saveUserData(Map<String, dynamic> userData) async {
    final jsonString = jsonEncode(userData);
    await _prefs.setString(_userDataKey, jsonString);

    // Keep the separately-keyed user_id in sync whenever user data is saved,
    // so getUserId() never drifts from what user_data contains.
    final id = userData['id'];
    if (id != null) {
      final intId = id is int ? id : int.tryParse(id.toString());
      if (intId != null) {
        await _prefs.setInt('user_id', intId);
      }
    }

    return _prefs.setBool(_isLoggedInKey, true);
  }

  Map<String, dynamic>? getUserData() {
    final jsonString = _prefs.getString(_userDataKey);
    if (jsonString == null) return null;
    return jsonDecode(jsonString) as Map<String, dynamic>;
  }

  bool isLoggedIn() => _prefs.getBool(_isLoggedInKey) ?? false;

  // Tracks whether the current session came from Google/Apple sign-in (no
  // password on file) vs a normal email/phone + password login.
  Future<bool> saveIsSocialLogin(bool isSocialLogin) => _prefs.setBool(_isSocialLoginKey, isSocialLogin);
  bool isSocialLogin() => _prefs.getBool(_isSocialLoginKey) ?? false;

  // Kept only so a normal (email/phone + password) login can silently
  // re-confirm identity for sensitive actions like account deletion,
  // without prompting the user for their password again.
  Future<bool> saveUserPassword(String password) => _prefs.setString(_userPasswordKey, password);
  String? getUserPassword() => _prefs.getString(_userPasswordKey);
  Future<bool> clearUserPassword() => _prefs.remove(_userPasswordKey);

  Future<bool> clearUserData() async {
    await _prefs.remove(_userDataKey);
    await _prefs.remove(_isSocialLoginKey);
    await _prefs.remove(_userPasswordKey);
    return _prefs.setBool(_isLoggedInKey, false);
  }

  // ============ Last Search ===========
  Future<bool> saveLastSearch(Map<String, dynamic> searchData) async {
    final jsonString = jsonEncode(searchData);
    return _prefs.setString(_lastSearchKey, jsonString);
  }

  Map<String, dynamic>? getLastSearch() {
    final jsonString = _prefs.getString(_lastSearchKey);
    if (jsonString == null) return null;
    try {
      return jsonDecode(jsonString) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

// Optional: Save search history (keep last 5-10 searches)
  // Scoped per logged-in user (by user_id) so switching accounts on the same
  // device doesn't leak one user's recent searches into another's. Guests
  // (no user_id yet) fall back to the shared/unscoped key, same as before.
  String _searchHistoryStorageKey() {
    final userId = getUserId();
    return userId != null ? '${_searchHistoryKey}_$userId' : _searchHistoryKey;
  }

  Future<void> addToSearchHistory(Map<String, dynamic> searchData) async {
    final key = _searchHistoryStorageKey();
    List<String> history = _prefs.getStringList(key) ?? [];

    // Add new search to the beginning
    history.insert(0, jsonEncode(searchData));

    // Keep only last 10 searches
    if (history.length > 10) {
      history = history.sublist(0, 10);
    }

    await _prefs.setStringList(key, history);
  }

  List<Map<String, dynamic>> getSearchHistory() {
    final history = _prefs.getStringList(_searchHistoryStorageKey()) ?? [];
    return history.map((item) {
      try {
        return jsonDecode(item) as Map<String, dynamic>;
      } catch (e) {
        return <String, dynamic>{};
      }
    }).where((item) => item.isNotEmpty).toList();
  }

  Future<void> clearSearchHistory() async {
    await _prefs.remove(_searchHistoryStorageKey());
  }

  // ============ Recently Viewed Hotels ============
  // Distinct from search history above: this tracks individual hotels the
  // user actually opened the details of, not the searches they ran. Scoped
  // per logged-in user the same way search history is.
  String _recentlyViewedHotelsStorageKey() {
    final userId = getUserId();
    return userId != null
        ? '${_recentlyViewedHotelsKey}_$userId'
        : _recentlyViewedHotelsKey;
  }

  /// Records a hotel the user opened the details of. Moves an existing
  /// entry (matched by `hotelCode`) to the front instead of duplicating it,
  /// and keeps only the most recent 10.
  Future<void> addRecentlyViewedHotel(Map<String, dynamic> hotel) async {
    final key = _recentlyViewedHotelsStorageKey();
    List<String> viewed = _prefs.getStringList(key) ?? [];
    final code = hotel['hotelCode']?.toString() ?? '';

    if (code.isNotEmpty) {
      viewed.removeWhere((item) {
        try {
          final decoded = jsonDecode(item) as Map<String, dynamic>;
          return decoded['hotelCode']?.toString() == code;
        } catch (e) {
          return false;
        }
      });
    }

    viewed.insert(0, jsonEncode(hotel));
    if (viewed.length > 10) {
      viewed = viewed.sublist(0, 10);
    }

    await _prefs.setStringList(key, viewed);
  }

  List<Map<String, dynamic>> getRecentlyViewedHotels() {
    final viewed = _prefs.getStringList(_recentlyViewedHotelsStorageKey()) ?? [];
    return viewed.map((item) {
      try {
        return jsonDecode(item) as Map<String, dynamic>;
      } catch (e) {
        return <String, dynamic>{};
      }
    }).where((item) => item.isNotEmpty).toList();
  }

  // ============ GENERIC METHODS ============

  Future<bool> setInt(String key, int value) => _prefs.setInt(key, value);
  int? getInt(String key) => _prefs.getInt(key);

  Future<bool> setString(String key, String value) => _prefs.setString(key, value);
  String? getString(String key) => _prefs.getString(key);

  Future<bool> setBool(String key, bool value) => _prefs.setBool(key, value);
  bool? getBool(String key) => _prefs.getBool(key);

  Future<bool> setStringList(String key, List<String> value) => _prefs.setStringList(key, value);
  List<String>? getStringList(String key) => _prefs.getStringList(key);

  Future<bool> setStringMap(String key, Map<String, String> value) {
    return _prefs.setStringList(key, value.entries.map((e) => '${e.key}=${e.value}').toList());
  }

  Map<String, String>? getStringMap(String key) {
    final list = _prefs.getStringList(key);
    if (list == null) return null;
    return Map.fromEntries(list.map((item) {
      final parts = item.split('=');
      return MapEntry(parts[0], parts.sublist(1).join('='));
    }));
  }

  Future<bool> remove(String key) => _prefs.remove(key);

  Future<bool> clear() async {
    await _prefs.clear();
    return true;
  }


  Future<void> saveRefreshToken(String token) async {
    await _prefs?.setString('refresh_token', token);
  }

  Future<void> saveUserId(int id) async {
    await _prefs?.setInt('user_id', id);
  }

  /// The signed-in account's email, when one was saved at login.
  String? getUserEmail() => _prefs?.getString('user_email');

  Future<void> saveUserEmail(String email) async {
    await _prefs?.setString('user_email', email);
  }

  String? getUserPhone() => _prefs?.getString('user_phone');

  Future<void> saveUserPhone(String phone) async {
    await _prefs?.setString('user_phone', phone);
  }

  Future<void> saveUserName(String name) async {
    await _prefs?.setString('user_name', name);
  }

  String? getRefreshToken() => _prefs?.getString('refresh_token');
  int? getUserId() => _prefs?.getInt('user_id');

  static String get _currentBackend => Urls.isUae ? 'AE' : 'IN';

  /// Signs the user out locally when the saved session was issued by the
  /// other country's backend (e.g. logged in on India, then picked UAE).
  /// Otherwise every request would carry a token the current server
  /// rejects with 401, even public ones like travel stories.
  ///
  /// Sessions saved before the backend was recorded came from India: UAE
  /// was not selectable then. Returns true when a session was dropped.
  Future<bool> dropSessionFromOtherBackend() async {
    final hasSession = getToken() != null ||
        (getRefreshToken()?.isNotEmpty ?? false);
    if (!hasSession) return false;
    final owner = _prefs.getString(_authBackendKey) ?? 'IN';
    if (owner == _currentBackend) return false;
    await clearToken();
    await clearUserData();
    await clearAuth();
    return true;
  }

  Future<void> clearAuth() async {
    onAuthChanged?.call(false);
    await _prefs.remove(_tokenKey); // 'auth_token'
    await _prefs.remove(_authBackendKey);
    await _prefs.remove('refresh_token');
    await _prefs.remove('user_id');
    await _prefs.remove('user_email');
    await _prefs.remove('user_phone');
    await _prefs.remove('user_name');
    await _prefs.remove(_isSocialLoginKey);
    await _prefs.remove(_userPasswordKey);
  }

  /// Country picked on the splash screen, as an ISO code ("IN", "US", …).
  /// Null until the user has been through that screen once.
  String? getSelectedCountry() => _prefs.getString(_selectedCountryKey);

  Future<bool> saveSelectedCountry(String isoCode) =>
      _prefs.setString(_selectedCountryKey, isoCode);

  String? getPreferredCurrency() => _prefs.getString(_preferredCurrencyKey);

  Future<bool> savePreferredCurrency(String currency) => _prefs.setString(_preferredCurrencyKey, currency);

  bool isCurrencyAutoDetect() => _prefs.getBool(_currencyAutoDetectKey) ?? true;

  Future<bool> setCurrencyAutoDetect(bool value) => _prefs.setBool(_currencyAutoDetectKey, value);

  // ============ Booking Coupon Info ============
  static const String _couponInfoPrefix = 'booking_coupon_';

  Future<void> saveCouponInfo({
    required int bookingId,
    required String couponCode,
    required double couponDiscount,
    double benefitDiscount = 0,
    required double totalPaid,
  }) async {
    final data = jsonEncode({
      'coupon_code': couponCode,
      'coupon_discount': couponDiscount,
      'benefit_discount': benefitDiscount,
      'total_paid': totalPaid,
    });
    await _prefs.setString('$_couponInfoPrefix$bookingId', data);
  }

  Map<String, dynamic>? getCouponInfo(int bookingId) {
    final json = _prefs.getString('$_couponInfoPrefix$bookingId');
    if (json == null) return null;
    try {
      return jsonDecode(json) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Map<String, double>? getCachedExchangeRates() {
    final jsonString = _prefs.getString(_exchangeRatesKey);
    if (jsonString == null) return null;
    try {
      final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
      Map<String, dynamic>? ratesMap;
      if (decoded['AED'] != null || decoded['INR'] != null) {
        ratesMap = decoded;
      } else if (decoded['conversion_rates'] != null) {
        ratesMap = decoded['conversion_rates'] as Map<String, dynamic>;
      } else if (decoded['rates'] != null) {
        ratesMap = decoded['rates'] as Map<String, dynamic>;
      } else {
        return null;
      }
      final result = <String, double>{};
      for (final entry in ratesMap.entries) {
        if (entry.value is num) {
          result[entry.key.toString().toUpperCase()] = (entry.value as num).toDouble();
        }
      }
      return result;
    } catch (e) {
      return null;
    }
  }
}