import 'package:dio/dio.dart';
import 'package:wander_nova/core/constants/urls.dart';
import 'package:wander_nova/core/network/dio_client.dart';
import 'package:wander_nova/injection_container.dart';

class NomodCheckoutException implements Exception {
  final String message;
  final String? code;
  const NomodCheckoutException(this.message, {this.code});
  @override
  String toString() => message;
}

class NomodCheckoutResult {
  final String checkoutId;
  final String checkoutUrl;
  final String? orderId;

  const NomodCheckoutResult({
    required this.checkoutId,
    required this.checkoutUrl,
    this.orderId,
  });
}

class NomodPaymentResult {
  final String paymentId;
  final String? orderId;
  final bool success;
  final String? error;

  const NomodPaymentResult({
    required this.paymentId,
    this.orderId,
    this.success = true,
    this.error,
  });
}

class NomodCheckoutService {
  final Dio _dio = sl<DioClient>().instance;

  /// Where Nomod redirects after payment. The backend requires these; the
  /// paths match what NomodCheckoutScreen's WebView watches for
  /// ('/payment/success' → verify, '/payment/failed' → failure,
  /// '/payment/cancel' → cancelled).
  static const String defaultSuccessUrl =
      'https://thewandernova.com/payment/success';
  static const String defaultFailureUrl =
      'https://thewandernova.com/payment/failed';
  static const String defaultCancelledUrl =
      'https://thewandernova.com/payment/cancel';

  /// App method key → backend `nomod_sub_mode` (limits the Nomod page to the
  /// method the user picked; see backend nomod_create_checkout).
  static const Map<String, String> _subModes = {
    'card': 'cards',
    'google_pay': 'google_pay',
    'apple_pay': 'apple_pay',
    'tabby': 'tabby',
    'tamara': 'tamara',
  };

  /// Dial code for numbers typed without one. The traveller/contact forms
  /// show a fixed "🇮🇳 +91" prefix and store only the local digits.
  static const String defaultDialCode = '+91';

  /// "8596859685" → "+918596859685"; "+971 50 123 4567" → "+971501234567";
  /// "918596859685" / "00918596859685" → "+918596859685".
  static String internationalPhone(String? raw) => _internationalPhone(raw);

  static String _internationalPhone(String? raw) {
    var p = (raw ?? '').replaceAll(RegExp(r'[^\d+]'), '');
    if (p.isEmpty || p.startsWith('+')) return p;
    if (p.startsWith('00')) return '+${p.substring(2)}';
    p = p.replaceFirst(RegExp(r'^0+'), '');
    final dialDigits = defaultDialCode.substring(1);
    if (p.length == 10) return '$defaultDialCode$p';
    if (p.length == 12 && p.startsWith(dialDigits)) return '+$p';
    return '$defaultDialCode$p';
  }

  Future<NomodCheckoutResult> createCheckout({
    String successUrl = defaultSuccessUrl,
    String failureUrl = defaultFailureUrl,
    String cancelledUrl = defaultCancelledUrl,
    required double amount,
    required String currency,
    required String referenceId,
    required String transactionType,
    String? paymentMethod,
    String? email,
    String? phone,
    String? customerName,
    int? userId,
  }) async {
    // The backend forwards this body to Nomod's POST /v1/checkout, which
    // requires `items`, a `customer` object and all three redirect URLs —
    // same shape the web frontend sends.
    final total = double.parse(amount.toStringAsFixed(2));
    final nameParts = (customerName ?? '').trim().split(RegExp(r'\s+'));
    final firstName = nameParts.isNotEmpty ? nameParts.first : '';
    final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';
    final itemName = transactionType.isEmpty
        ? 'Booking'
        : '${transactionType[0].toUpperCase()}${transactionType.substring(1)} booking';
    final subMode = paymentMethod == null ? null : _subModes[paymentMethod];

    // Nomod only accepts an international phone number (+<country><number>)
    // — same rule as the backend's own builder (diy_holiday._customer).
    // backend-uae's create-checkout always sets customer.phone_number (to ''
    // when it is missing), and Nomod rejects that as
    // customer_invalid_phone_number, so a phone must always be sent.
    final cleanEmail = (email ?? '').trim();
    final cleanPhone = _internationalPhone(phone);
    final validPhone = RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(cleanPhone);

    try {
      final response = await _dio.post(
        Urls.nomodCreateCheckout,
        data: {
          'amount': total,
          'currency': currency,
          'reference_id': referenceId,
          'transaction_type': transactionType,
          'items': [
            {
              'item_id': 'item_${transactionType}_001',
              'name': itemName,
              'quantity': 1,
              'unit_amount': total,
              'discount_type': 'flat',
              'discount_amount': 0,
              'total_amount': total,
              'net_amount': total,
            },
          ],
          'discount': 0,
          'customer': {
            'first_name': firstName,
            'last_name': lastName,
            if (cleanEmail.contains('@')) 'email': cleanEmail.toLowerCase(),
            if (validPhone) 'phone_number': cleanPhone,
          },
          'success_url': successUrl,
          'failure_url': failureUrl,
          'cancelled_url': cancelledUrl,
          if (subMode != null) 'nomod_sub_mode': subMode,
          if (userId != null) 'user_id': userId,
          // Previous flat fields, replaced by `customer` / `nomod_sub_mode`:
          // if (paymentMethod != null) 'payment_method': paymentMethod,
          // if (email != null) 'email': email,
          // if (phone != null) 'phone': phone,
          // if (customerName != null) 'customer_name': customerName,
        },
      );

      final data = response.data as Map<String, dynamic>;
      final checkoutId = data['checkout_id'] as String?;
      final checkoutUrl = data['checkout_url'] as String?;

      if (checkoutId == null || checkoutUrl == null) {
        throw const NomodCheckoutException(
            'Could not create payment session. Please try again.');
      }

      return NomodCheckoutResult(
        checkoutId: checkoutId,
        checkoutUrl: checkoutUrl,
        orderId: data['order_id'] as String?,
      );
    } on DioException catch (e) {
      final body = e.response?.data;
      final msg = body is Map ? (body['error'] ?? body['message']) : null;
      throw NomodCheckoutException(
        msg?.toString() ?? 'Could not create payment session. Please try again.',
      );
    }
  }

  /// backend-uae has no /payments/nomod/verify/ or /status/ route; this is
  /// its checkout-status route. It asks Nomod for the live status and, when
  /// paid, marks our PaymentTransaction paid — the record flight/hotel
  /// StartPay checks before booking (flights/views_tbo._payment_is_confirmed).
  static String _checkoutUrl(String checkoutId) =>
      '${Urls.baseUrl}payments/nomod/checkout/$checkoutId/';

  /// Statuses the backend treats as paid (nomod_get_checkout and
  /// _payment_is_confirmed).
  static const _paidStatuses = {
    'paid',
    'completed',
    'succeeded',
    'authorized',
    'authorised',
  };

  static bool _isPaid(Map<String, dynamic> data) {
    final status =
        (data['status'] ?? data['payment_status'] ?? '').toString().toLowerCase();
    return _paidStatuses.contains(status);
  }

  Future<NomodPaymentResult> verifyPayment({
    required String checkoutId,
    required String referenceId,
  }) async {
    // Previously: POST Urls.nomodVerify {checkout_id, reference_id} — that
    // route does not exist on backend-uae (404).
    //
    // Nomod can redirect to success_url a moment before the checkout reads
    // "paid", so give it a few short tries before calling it a failure.
    const attempts = 4;
    Map<String, dynamic> data = const {};
    try {
      for (var i = 0; i < attempts; i++) {
        data = await checkStatus(checkoutId);
        if (_isPaid(data)) {
          final charge = data['charge'];
          final chargeId = data['charge_id'] ??
              (charge is Map ? charge['id'] : null);
          return NomodPaymentResult(
            paymentId: (chargeId ?? checkoutId).toString(),
            orderId: (data['reference_id'] ?? referenceId).toString(),
          );
        }
        if (i < attempts - 1) {
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }
      final status = (data['status'] ?? data['payment_status'] ?? 'unknown')
          .toString();
      return NomodPaymentResult(
        paymentId: checkoutId,
        success: false,
        error: 'Payment not confirmed yet (status: $status). '
            'If you were charged, please contact support.',
      );
    } on DioException catch (e) {
      final body = e.response?.data;
      final msg = body is Map ? (body['error'] ?? body['message']) : null;
      throw NomodCheckoutException(
        msg?.toString() ?? 'Could not verify payment. Please contact support.',
      );
    }
  }

  Future<Map<String, dynamic>> checkStatus(String checkoutId) async {
    // Previously: GET Urls.nomodCheckoutStatus(checkoutId) → /status/<id>/,
    // which does not exist on backend-uae.
    final response = await _dio.get(_checkoutUrl(checkoutId));
    return (response.data as Map).cast<String, dynamic>();
  }
}
