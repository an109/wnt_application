import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import '../../injection_container.dart';
import '../constants/urls.dart';
import '../error/api_error.dart';
import '../utils/storage/shared_preference.dart';

class DioClient {
  final Dio _dio;
  Future<_RefreshOutcome>? _refreshing;

  DioClient(String baseUrl)
      : _dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 120),
      receiveTimeout: const Duration(seconds: 120),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  ) {
    // Logging every request/response body stringifies large JSON (flight
    // and hotel searches) on the UI thread and leaks auth headers to the
    // device log — debug builds only.
    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          requestBody: true,
          responseBody: true,
          error: true,
          requestHeader: true,
          responseHeader: false,
        ),
      );
    }

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final prefs = sl<PreferencesManager>();
          var token = prefs.getToken();
          final skipAuth = options.extra['_noAuthRetried'] == true;

          // Refresh ahead of time when the access token is about to expire,
          // so requests don't fail with 401 first and need a retry.
          if (!skipAuth &&
              token != null &&
              token.isNotEmpty &&
              !_isAuthPath(options.uri.path) &&
              _expiresSoon(token) &&
              (prefs.getRefreshToken()?.isNotEmpty ?? false)) {
            final outcome = await _refreshAccessToken();
            if (outcome.token != null) {
              token = outcome.token;
            } else if (outcome.status == _RefreshStatus.sessionEnded) {
              token = null;
            }
          }

          if (!skipAuth && token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          if (e.response?.statusCode != 401) return handler.next(e);
          if (_isAuthPath(e.requestOptions.uri.path) ||
              _isAuthPath(e.requestOptions.path)) {
            return handler.next(e);
          }

          // A request that was already retried with a fresh token and is
          // still 401 is not a session problem (e.g. an endpoint the user
          // can't access): pass the error on, don't refresh/log out again.
          if (e.requestOptions.extra['_authRetried'] == true) {
            return handler.next(e);
          }

          final prefs = sl<PreferencesManager>();

          // Another request may already have refreshed the token while this
          // one was in flight: retry with the stored one instead of
          // refreshing again.
          final sent = (e.requestOptions.headers['Authorization'] as String?)
              ?.replaceFirst('Bearer ', '');
          final stored = prefs.getToken();
          if (stored != null && sent != null && stored != sent) {
            return _retryWithToken(e, handler, stored);
          }

          final outcome = await _refreshAccessToken();
          switch (outcome.status) {
            case _RefreshStatus.refreshed:
              return _retryWithToken(e, handler, outcome.token!);
            case _RefreshStatus.noRefreshToken:
            case _RefreshStatus.sessionEnded:
              return _retryWithoutAuth(e, handler);
            case _RefreshStatus.failed:
              return handler.next(e);
          }
        },
        onResponse: (response, handler) {
          response.data = _repairMediaUrls(response.data);
          return handler.next(response);
        },
      ),
    );

    // Last: replace Dio's long developer text ("This exception was thrown
    // because the response has a status code of 401…") with the server's
    // own message, so every `e.message` the UI shows is readable.
    _dio.interceptors.add(
      InterceptorsWrapper(
        onError: (e, handler) =>
            handler.next(e.copyWith(message: ApiError.fromDio(e))),
      ),
    );
  }

  static bool _isAuthPath(String path) =>
      path.contains('auth/token/refresh') ||
      path.contains('auth/login') ||
      path.contains('auth/signup') ||
      path.contains('auth/send-otp') ||
      path.contains('auth/verify-otp');

  /// True when the JWT expires within the next 30 seconds (or already has).
  static bool _expiresSoon(String token) {
    final exp = _jwtClaim(token, 'exp');
    if (exp is! num) return false;
    final expiry = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    return DateTime.now().isAfter(expiry.subtract(const Duration(seconds: 30)));
  }

  /// One refresh at a time: every caller that needs a new token while a
  /// refresh is running waits for that same refresh. Two parallel refreshes
  /// would send the same rotated refresh token twice, the second would be
  /// rejected as blacklisted, and the user would be signed out.
  Future<_RefreshOutcome> _refreshAccessToken() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<_RefreshOutcome> _doRefresh() async {
    final prefs = sl<PreferencesManager>();
    final refreshToken = prefs.getRefreshToken();
    final storedUserId = prefs.getUserId();

    if (refreshToken == null || refreshToken.isEmpty) {
      return const _RefreshOutcome(_RefreshStatus.noRefreshToken);
    }

    String? newAccessToken;
    try {
      final refreshDio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
      ));
      final refreshResponse = await refreshDio.post(
        Urls.tokenRefresh,
        data: {'refresh': refreshToken},
        options: Options(headers: {'Content-Type': 'application/json'}),
      );
      newAccessToken = refreshResponse.data['access'] as String?;
      // Simple JWT with ROTATE_REFRESH_TOKENS returns a new refresh token and
      // blacklists the old one. It must be stored, or the next refresh is
      // rejected and the user gets signed out.
      final rotated = refreshResponse.data['refresh'];
      if (rotated is String && rotated.isNotEmpty) {
        await prefs.saveRefreshToken(rotated);
      }
    } on DioException catch (re) {
      // Only a definite rejection of the refresh token ends the session.
      // Timeouts, no network, 5xx… keep the user signed in.
      final code = re.response?.statusCode;
      if (code == 400 || code == 401) {
        developer.log('Refresh token rejected ($code). Logging out.', name: 'auth');
        await _endSession(prefs);
        return const _RefreshOutcome(_RefreshStatus.sessionEnded);
      }
      developer.log('Token refresh failed (${re.type}); keeping session.', name: 'auth');
      return const _RefreshOutcome(_RefreshStatus.failed);
    } catch (err) {
      developer.log('Token refresh failed: $err', name: 'auth');
      return const _RefreshOutcome(_RefreshStatus.failed);
    }

    if (newAccessToken == null || newAccessToken.isEmpty) {
      return const _RefreshOutcome(_RefreshStatus.failed);
    }

    // Verify the refreshed token belongs to the same user.
    final newTokenUserId = _userIdFromJwt(newAccessToken);
    if (storedUserId != null && newTokenUserId != null && newTokenUserId != storedUserId) {
      developer.log(
        'Token refresh returned a different user '
        '(stored=$storedUserId, token=$newTokenUserId). Forcing logout.',
        name: 'auth',
      );
      await _endSession(prefs);
      return const _RefreshOutcome(_RefreshStatus.sessionEnded);
    }

    await prefs.saveToken(newAccessToken, isNewSession: false);
    developer.log('Access token refreshed.', name: 'auth');
    return _RefreshOutcome(_RefreshStatus.refreshed, newAccessToken);
  }

  static Future<void> _endSession(PreferencesManager prefs) async {
    await prefs.clearToken();
    await prefs.clearUserData();
    await prefs.clearAuth();
  }

  /// Retries the original request once with [token]. Its failure is that
  /// request's own error, never a reason to sign the user out.
  Future<void> _retryWithToken(
      DioException e, ErrorInterceptorHandler handler, String token) async {
    final opts = e.requestOptions;
    opts.headers['Authorization'] = 'Bearer $token';
    opts.extra['_authRetried'] = true;
    try {
      return handler.resolve(await _dio.fetch(opts));
    } on DioException catch (retryError) {
      return handler.next(retryError);
    } catch (_) {
      return handler.next(e);
    }
  }

  /// A GET the server refused only because of a stale token (e.g. one from
  /// the other country's server) is retried once without it, so public
  /// content such as travel stories and routes still loads. Anything else,
  /// and a retry that fails again, keeps the original error.
  Future<void> _retryWithoutAuth(
      DioException e, ErrorInterceptorHandler handler) async {
    final opts = e.requestOptions;
    if (opts.method.toUpperCase() != 'GET' ||
        opts.extra['_noAuthRetried'] == true ||
        !opts.headers.containsKey('Authorization')) {
      return handler.next(e);
    }
    opts.headers.remove('Authorization');
    opts.extra['_noAuthRetried'] = true;
    opts.extra['_authRetried'] = true;
    try {
      return handler.resolve(await _dio.fetch(opts));
    } on DioException catch (retryError) {
      return handler.next(retryError);
    } catch (_) {
      return handler.next(e);
    }
  }

  /// The UAE server's proxy drops the port when Django builds absolute media
  /// URLs (`http://167.71.233.208/media/…` → 404 instead of `:8002`). Puts
  /// the API's port back on every such `/media/` link in a response, so
  /// stories, deals, hotels… all load their images.
  ///
  /// Does nothing when the API address has no explicit port (India), so
  /// those responses are passed through untouched.
  static dynamic _repairMediaUrls(dynamic data) {
    final api = Uri.parse(Urls.baseUrl);
    if (!api.hasPort) return data;
    final broken = '${api.scheme}://${api.host}/media/';
    final fixed = '${api.scheme}://${api.host}:${api.port}/media/';

    dynamic walk(dynamic v) {
      if (v is String) {
        return v.contains(broken) ? v.replaceAll(broken, fixed) : v;
      }
      if (v is Map) {
        for (final key in v.keys.toList()) {
          v[key] = walk(v[key]);
        }
        return v;
      }
      if (v is List) {
        for (var i = 0; i < v.length; i++) {
          v[i] = walk(v[i]);
        }
        return v;
      }
      return v;
    }

    try {
      return walk(data);
    } catch (_) {
      // Unmodifiable collections or odd types: leave the response as it is.
      return data;
    }
  }

  /// Extracts `user_id` from a JWT access token without a crypto library.
  /// Django Simple JWT stores it in the payload as `user_id`.
  static int? _userIdFromJwt(String token) {
    final id = _jwtClaim(token, 'user_id');
    return id is int ? id : null;
  }

  /// Reads one claim from a JWT payload; null on any malformed input.
  static Object? _jwtClaim(String token, String claim) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      return map[claim];
    } catch (_) {
      return null;
    }
  }

  Dio get instance => _dio;
}

enum _RefreshStatus { refreshed, noRefreshToken, sessionEnded, failed }

class _RefreshOutcome {
  const _RefreshOutcome(this.status, [this.token]);
  final _RefreshStatus status;
  final String? token;
}
