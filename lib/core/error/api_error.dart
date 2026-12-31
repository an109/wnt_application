import 'dart:convert';

import 'package:dio/dio.dart';

/// Turns any error (a [DioException], an exception, a string…) into one short
/// sentence a traveller can read, preferring the exact message the server
/// sent over Dio's long developer text.
class ApiError {
  ApiError._();

  /// Keys the backends use for a human-readable message, most specific first.
  static const _messageKeys = [
    'error',
    'message',
    'detail',
    'msg',
    'error_message',
    'errorMessage',
    'non_field_errors',
    'errors',
  ];

  /// Messages that are about the access token, not something the user can act
  /// on as written.
  static const _tokenMessages = [
    'token_not_valid',
    'token not valid',
    'token is invalid or expired',
    'authentication credentials were not provided',
    'given token not valid',
  ];

  static String message(Object? error, {String fallback = 'Something went wrong. Please try again.'}) {
    if (error == null) return fallback;
    if (error is DioException) return fromDio(error, fallback: fallback);
    if (error is String) return sanitize(error, fallback: fallback);

    var text = error.toString();
    for (final prefix in ['Exception: ', 'FormatException: ', 'StateError: ']) {
      if (text.startsWith(prefix)) text = text.substring(prefix.length);
    }
    // Raw Dart errors (null checks, type casts) mean nothing to a user.
    if (text.contains("is not a subtype of") ||
        text.contains('Null check operator') ||
        text.contains('NoSuchMethodError')) {
      return fallback;
    }
    return sanitize(text, fallback: fallback);
  }

  /// What we say when a travel supplier's API (e.g. Akbar) fails: formal,
  /// and never naming the supplier or what went wrong inside it.
  static const supplierUnavailable =
      'Our booking service is temporarily unavailable. Please try again in a few minutes.';

  static const _noInternet = 'No internet connection. Please check your network and try again.';
  static const _timedOut = 'The request timed out. Please check your connection and try again.';
  static const _searchExpired = 'This search has expired. Please search again for the latest fares.';

  /// Supplier and partner names users must never see.
  static final _supplierPattern = RegExp(
    r'akbar|tbo\b|tripjack|travclan|supplier|provider api|third[- ]party api|gds\b|amadeus|sabre\b|galileo',
    caseSensitive: false,
  );

  /// Text that only makes sense to a developer.
  static final _technicalPattern = RegExp(
    r'dioexception|dioerror|exception:|error:\s*\{|stack ?trace|traceback|instance of |is not a subtype of|'
    r'null check operator|nosuchmethoderror|rangeerror|typeerror|formatexception|unexpected character|'
    r'<!doctype|<html|status code of|validatestatus|developer\.mozilla|xmlhttprequest|'
    r'internal server error|bad gateway|gateway time-?out|service unavailable|nginx|django|'
    r'\bnull\b.*\bnull\b|\{\s*"|\[\s*\{|/api/|https?://',
    caseSensitive: false,
  );

  /// Makes any message safe to show a traveller: Dio's developer text,
  /// supplier names (Akbar…), raw exceptions and server internals are
  /// replaced by a plain, formal sentence. Readable messages pass through.
  static String sanitize(String text, {String fallback = 'Something went wrong. Please try again.'}) {
    var t = text.trim();
    for (final prefix in ['Exception: ', 'Error: ', 'error: ']) {
      if (t.startsWith(prefix)) t = t.substring(prefix.length).trim();
    }
    if (t.isEmpty || t == 'null') return fallback;

    final lower = t.toLowerCase();
    if (lower.contains('socketexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection refused') ||
        lower.contains('network is unreachable') ||
        lower.contains('connection errored')) {
      return _noInternet;
    }
    if (lower.contains('timeoutexception') ||
        lower.contains('timed out') && lower.contains('exception') ||
        lower.startsWith('the request connection took longer') ||
        lower.startsWith('the request took longer')) {
      return _timedOut;
    }
    if (lower.contains('no record found') || RegExp(r'\b1601\b').hasMatch(lower) || lower.contains('tui already used')) {
      return _searchExpired;
    }
    if (_supplierPattern.hasMatch(t)) return supplierUnavailable;
    if (_isDioBoilerplate(t) || _technicalPattern.hasMatch(t)) return fallback;
    if (t.length > 200) t = '${t.substring(0, 197)}…';
    return t;
  }

  static String fromDio(DioException e, {String fallback = 'Something went wrong. Please try again.'}) =>
      sanitize(_fromDio(e, fallback: fallback), fallback: fallback);

  static String _fromDio(DioException e, {required String fallback}) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'The request timed out. Please check your connection and try again.';
      case DioExceptionType.connectionError:
        return 'No internet connection. Please check your network and try again.';
      case DioExceptionType.badCertificate:
        return 'Could not connect securely to the server.';
      case DioExceptionType.cancel:
        return 'The request was cancelled.';
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        break;
    }

    final status = e.response?.statusCode;
    final server = _extract(e.response?.data);

    if (status == 401) {
      if (server == null || _isTokenMessage(server)) {
        return 'Your session has expired. Please log in again.';
      }
      return server;
    }
    if (server != null) return server;

    // Our own repositories throw DioException(message: 'Readable text').
    final own = e.message;
    if (own != null && !_isDioBoilerplate(own)) {
      final cleaned = _clean(own);
      if (cleaned != null) return cleaned;
    }

    switch (status) {
      case 400:
        return 'Some details are invalid. Please check and try again.';
      case 403:
        return 'You don\'t have permission to do this.';
      case 404:
        return 'We couldn\'t find what you were looking for.';
      case 408:
        return 'The request timed out. Please try again.';
      case 409:
        return 'This was already done or conflicts with another request.';
      case 422:
        return 'Some details are invalid. Please check and try again.';
      case 429:
        return 'Too many requests. Please wait a moment and try again.';
    }
    if (status != null && status >= 500) {
      return 'Our server is having trouble right now. Please try again shortly.';
    }
    if (e.error != null && e.error is! DioException) {
      final inner = e.error.toString();
      if (inner.contains('SocketException') || inner.contains('Failed host lookup')) {
        return 'No internet connection. Please check your network and try again.';
      }
    }
    return fallback;
  }

  static bool _isTokenMessage(String m) {
    final lower = m.toLowerCase();
    return _tokenMessages.any(lower.contains);
  }

  /// Dio's own `message` for bad responses: "This exception was thrown
  /// because the response has a status code of 401 and …".
  static bool _isDioBoilerplate(String m) =>
      m.contains('RequestOptions.validateStatus') ||
      m.contains('This exception was thrown because') ||
      m.contains('developer.mozilla.org') ||
      m.startsWith('The connection errored') ||
      m.startsWith('The request connection took longer') ||
      m.startsWith('The request took longer') ||
      m.startsWith('The request was manually cancelled');

  /// Pulls the first readable message out of a response body.
  static String? _extract(dynamic data, [int depth = 0]) {
    if (data == null || depth > 4) return null;

    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.isEmpty) return null;
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          return _extract(jsonDecode(trimmed), depth + 1);
        } catch (_) {}
      }
      // An HTML error page (proxy 502, Django debug page) is not a message.
      if (trimmed.startsWith('<')) return null;
      return _clean(trimmed);
    }

    if (data is List) {
      for (final item in data) {
        final m = _extract(item, depth + 1);
        if (m != null) return m;
      }
      return null;
    }

    if (data is Map) {
      for (final key in _messageKeys) {
        if (data.containsKey(key)) {
          final m = _extract(data[key], depth + 1);
          if (m != null) return m;
        }
      }
      // DRF field errors: {"email": ["Enter a valid email."]}
      for (final entry in data.entries) {
        final key = entry.key.toString();
        if (const {'success', 'status', 'code', 'status_code', 'data'}.contains(key)) continue;
        final value = entry.value;
        if (value is List || value is String) {
          final m = _extract(value, depth + 1);
          if (m != null) {
            return depth == 0 && value is List ? '${_label(key)}: $m' : m;
          }
        }
      }
    }
    return null;
  }

  static String _label(String key) {
    final words = key.replaceAll('_', ' ').trim();
    if (words.isEmpty) return key;
    return words[0].toUpperCase() + words.substring(1);
  }

  static String? _clean(String text) {
    var t = text.trim();
    if (t.isEmpty || t == 'null') return null;
    if (_isDioBoilerplate(t)) return null;
    if (t.length > 200) t = '${t.substring(0, 197)}…';
    return t;
  }
}
