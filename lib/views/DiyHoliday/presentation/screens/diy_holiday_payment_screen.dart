import 'package:wander_nova/views/flight_payment/data/nomod_checkout_service.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:intl/intl.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/core/resources/app_colours.dart';
import 'package:wander_nova/core/services/payment_gateway_service.dart';
import '../utils/diy_nomod_promo.dart';
import 'package:wander_nova/views/flight_payment/data/razorpay_custom_checkout_service.dart';
import 'package:wander_nova/views/flight_payment/presentation/screen/nomod_payment_methods.dart';
import 'package:wander_nova/views/wallet/wallet/screen/checkout/card_form.dart';
import 'package:wander_nova/views/wallet/wallet/screen/checkout/checkout_ui.dart';
import 'package:wander_nova/views/wallet/wallet/screen/checkout/method_sections.dart';
import 'package:wander_nova/views/wallet/wallet/screen/checkout/upi_section.dart';

import '../../../../injection_container.dart';
import 'package:wander_nova/core/utils/storage/shared_preference.dart';
import '../../data/diy_holiday_api.dart';
import '../../data/diy_traveller.dart';
import '../../data/models/diy_models.dart';
import '../widgets/diy_common.dart';
import 'diy_booking_confirmed_screen.dart';
import 'diy_booking_payment_screen.dart';
import 'package:wander_nova/common_widgets/app_loader.dart';

/// Figma `Payment option Holiday 1` — paying one instalment of a holiday
/// booking inside the app.
///
/// The same seamless checkout the flight payment screen uses: Razorpay Custom
/// Checkout through [RazorpayCustomCheckoutService], with the shared method
/// sections (UPI, card, net banking, EMI, wallets & pay later) — no hosted
/// page. The money goes to the **DIY booking**: the DIY backend creates the
/// order for the instalment (POST /bookings/{id}/order/), so the amount is
/// fixed server-side, and checks Razorpay's signature and records what was
/// captured (POST /bookings/{id}/verify/).
///
/// On a device the native SDK does not support, it falls back to the hosted
/// payment page ([DiyBookingPaymentScreen]).
class DiyHolidayPaymentScreen extends StatefulWidget {
  final DiyBooking booking;
  final DiyInstalment instalment;
  final String packageTitle;
  final String origin;
  final String destination;
  final DateTime? departureDate;
  final int nights;
  final List<DiyTraveller> travellers;
  final String? couponCode;
  final double couponDiscount;

  /// The code's percentage for a percent code, null for a flat one. Needed
  /// to show the UAE (Nomod) charge, which the backend works out on the
  /// pre-tax package price.
  final double? couponPercent;

  const DiyHolidayPaymentScreen({
    super.key,
    required this.booking,
    required this.instalment,
    required this.packageTitle,
    required this.origin,
    required this.destination,
    required this.departureDate,
    required this.nights,
    required this.travellers,
    this.couponCode,
    this.couponDiscount = 0,
    this.couponPercent,
  });

  @override
  State<DiyHolidayPaymentScreen> createState() =>
      _DiyHolidayPaymentScreenState();
}

class _DiyHolidayPaymentScreenState extends State<DiyHolidayPaymentScreen> {
  static const _stroke = Color(0xFFE6E8EC);
  static const _muted = AppColors.subhead;

  /// A UI guard only, as on the flight screen: past it the customer goes back
  /// and re-opens the booking rather than paying against a stale screen.
  static const _holdDuration = Duration(minutes: 15);

  final DiyHolidayApi _api = sl<DiyHolidayApi>();

  /// The lead traveller, used to prefill the gateway. The planner used to
  /// send these back on the order; the Wander Nova backend does not.
  DiyTraveller? get _lead =>
      widget.travellers.isEmpty ? null : widget.travellers.first;
  String get _leadName =>
      _lead == null ? '' : '${_lead!.firstName} ${_lead!.lastName}'.trim();
  String get _leadPhone => _lead?.phone ?? '';
  final _rz = RazorpayCustomCheckoutService();
  late final Future<List<UpiApp>> _upiApps = _rz.getUpiApps().catchError(
    (_) => <UpiApp>[],
  );

  Timer? _timer;
  Duration _left = _holdDuration;
  bool get _expired => _left <= Duration.zero;

  DiyCheckoutOrder? _order;
  Future<Map<String, dynamic>>? _methods;
  String? _open;
  bool _processing = false;
  String _status = '';
  String? _error;

  double _discountedAmount(double amount) {
    final total = widget.booking.grandTotal;
    final discount = widget.couponDiscount;
    if (total <= 0 || discount <= 0) return amount;
    final ratio = amount / total;
    return (amount - (discount * ratio)).clamp(0, double.infinity);
  }

  // double get _amount => _discountedAmount(widget.instalment.payNow);

  /// UAE (Nomod): the discount the backend takes off this instalment (the
  /// whole promo, first payment only, on the pre-tax price). 0 elsewhere.
  double get _nomodDiscount => diyNomodPromoDiscount(
        booking: widget.booking,
        payNow: widget.instalment.payNow,
        couponCode: widget.couponCode,
        couponDiscount: widget.couponDiscount,
        couponPercent: widget.couponPercent,
      );

  /// What this payment charges. UAE shows exactly what the backend charges
  /// (it prices the checkout itself); India keeps the spread-out discount.
  double get _amount => PaymentGatewayService.isNomod
      ? widget.instalment.payNow - _nomodDiscount
      : _discountedAmount(widget.instalment.payNow);

  /// The discount row's amount.
  double get _shownDiscount =>
      PaymentGatewayService.isNomod ? _nomodDiscount : widget.couponDiscount;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      final next = _left - const Duration(seconds: 1);
      setState(() => _left = next.isNegative ? Duration.zero : next);
      if (_expired) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------- the order

  /// Made the first time any method is used, then reused: one order takes
  /// one payment, so switching from card to UPI must not create another.
  Future<bool> _ensureOrder() async {
    if (_order != null) return true;
    setState(() {
      _processing = true;
      _status = 'Preparing payment...';
      _error = null;
    });
    try {
      final order = await _api.createBookingOrder(
        bookingId: widget.booking.bookingId,
        percent: widget.instalment.percent,
        // The backend returns no prefill, so hand it what this screen holds:
        // the lead traveller, falling back to the signed-in account.
        userId: sl<PreferencesManager>().getUserId()?.toString(),
        name: _leadName,
        email: sl<PreferencesManager>().getUserEmail() ?? '',
        contact: _leadPhone,
        description: widget.packageTitle,
      );
      if (!mounted) return false;
      setState(() {
        _order = order;
        _processing = false;
      });
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() {
        _processing = false;
        _error = 'Could not start the payment. ${e.toString()}';
      });
      return false;
    }
  }

  Future<Map<String, dynamic>> _loadMethods() {
    return _methods ??=
        () async {
          if (!await _ensureOrder()) throw Exception('order');
          return _rz.getPaymentMethods(keyId: _order!.keyId);
        }().catchError((Object e) {
          _methods = null;
          throw e;
        });
  }

  void _toggle(String id) => setState(() => _open = _open == id ? null : id);

  // ---------------------------------------------------------------- paying

  Future<void> _pay(Map<String, dynamic> method) async {
    if (_expired || _processing) return;
    FocusScope.of(context).unfocus();

    if (!_rz.isSupported) {
      await _hostedFallback();
      return;
    }
    if (!await _ensureOrder() || !mounted) return;
    final order = _order!;

    setState(() {
      _processing = true;
      _status = 'Complete the payment to continue...';
      _error = null;
    });
    try {
      final result = await _rz.submitPayment(
        keyId: order.keyId,
        data: {
          'amount': order.amountPaise,
          'currency': order.currency,
          'order_id': order.orderId,
          'email': order.email,
          'contact': order.contact,
          'description': order.description,
          ...method,
        },
      );
      await _verify(
        orderId: result.orderId ?? order.orderId,
        paymentId: result.paymentId,
        signature: result.signature ?? '',
      );
    } on RazorpayCustomCheckoutException catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      if (e.message.toLowerCase().contains('cancel')) {
        diySnack(context, 'Payment cancelled. You can try again.');
      } else {
        setState(() => _error = e.message);
      }
    }
  }

  Future<void> _payWithGooglePay() async {
    if (_expired || _processing) return;
    final apps = await _upiApps;
    final gpay = apps.where((a) => a.isGooglePay).firstOrNull;
    if (!mounted) return;
    if (gpay == null) {
      diySnack(context, "Google Pay isn't installed. Try another UPI app.");
      setState(() => _open = 'upi');
      return;
    }
    await _pay({
      'method': 'upi',
      '_[flow]': 'intent',
      'upi_app_package_name': gpay.package,
    });
  }

  /// The DIY backend checks the signature and records what Razorpay
  /// captured. If the money has not shown up yet, it asks a few more times —
  /// a captured payment is recorded by the webhook or the sync either way.
  /// UAE: /payments/nomod/diy-holiday/order/. orderId carries the
  /// checkout id through to [_verifyNomod].
  Future<NomodCheckoutResult> _createNomodCheckout(String methodKey) async {
    try {
      final data = await _api.createNomodBookingCheckout(
        bookingId: widget.booking.bookingId,
        percent: widget.instalment.percent,
        // The promo was never sent, so the backend charged the full
        // instalment while this screen showed the discounted one.
        promoCode: widget.couponCode,
        userId: sl<PreferencesManager>().getUserId()?.toString(),
        name: _leadName,
        email: sl<PreferencesManager>().getUserEmail() ?? '',
        phone: NomodCheckoutService.internationalPhone(_leadPhone),
      );
      final checkoutId = data['checkout_id']?.toString();
      final checkoutUrl = data['checkout_url']?.toString();
      if (data['success'] != true || checkoutId == null || checkoutUrl == null) {
        throw NomodCheckoutException(
          data['error']?.toString() ?? 'Could not start the payment. Please try again.',
        );
      }
      return NomodCheckoutResult(
        checkoutId: checkoutId,
        checkoutUrl: checkoutUrl,
        orderId: checkoutId,
      );
    } on NomodCheckoutException {
      rethrow;
    } catch (e) {
      throw NomodCheckoutException(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  /// UAE: /payments/nomod/diy-holiday/verify/ — confirms the checkout is
  /// paid and records the holiday booking. Same response shape as the
  /// Razorpay verify, so the confirmation screen is reused.
  Future<void> _verifyNomod({required String checkoutId}) async {
    setState(() {
      _processing = true;
      _status = 'Verifying payment...';
    });
    try {
      final result = await _api.verifyNomodBookingPayment(
        bookingId: widget.booking.bookingId,
        checkoutId: checkoutId,
        userId: sl<PreferencesManager>().getUserId()?.toString(),
        name: _leadName,
        email: sl<PreferencesManager>().getUserEmail() ?? '',
        phone: _leadPhone,
        package: {
          'title': widget.packageTitle,
          'destination': widget.destination,
          'origin': widget.origin,
          if (widget.departureDate != null)
            'departure': widget.departureDate!.toIso8601String().substring(0, 10),
          'nights': widget.nights,
          'guests': widget.travellers.isEmpty ? 1 : widget.travellers.length,
        },
        travellers: [
          for (final t in widget.travellers)
            {
              'title': t.title,
              'first_name': t.firstName,
              'last_name': t.lastName,
              'pax_type': t.paxType,
            },
        ],
      );
      if (!mounted) return;
      if (result['success'] == true) {
        _confirmed(result, checkoutId);
      } else {
        setState(() {
          _processing = false;
          _error =
              'We have your payment ($checkoutId) but could not confirm it '
              'yet. It will show on your booking ${widget.booking.reference} '
              'shortly — please do not pay again.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error =
            'Could not verify the payment ($checkoutId). Please contact '
            'support with booking ${widget.booking.reference} — do not pay again.';
      });
    }
  }

  Future<void> _verify({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    setState(() {
      _processing = true;
      _status = 'Verifying payment...';
    });
    try {
      // Verified by OUR backend, which records the RazorpayTransaction and
      // the holiday booking. It does NOT notify the planner, so the
      // planner's amount_paid does not move — polling it (as this screen
      // used to) would always time out. A successful response here is the
      // confirmation.
      final result = await _api.verifyBookingPayment(
        bookingId: widget.booking.bookingId,
        orderId: orderId,
        paymentId: paymentId,
        signature: signature,
      );
      if (!mounted) return;
      if (result['success'] == true) {
        _confirmed(result, paymentId);
      } else {
        setState(() {
          _processing = false;
          _error =
              'We have your payment ($paymentId) but could not confirm it '
              'yet. It will show on your booking ${widget.booking.reference} '
              'shortly — please do not pay again.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error =
            'Could not verify the payment ($paymentId). Please contact '
            'support with booking ${widget.booking.reference} — do not pay again.';
      });
    }
  }

  /// [paid] is the backend's verify payload (amount charged, reference,
  /// balance_after, balance_due_on), not a planner [DiyBooking].
  void _confirmed(Map<String, dynamic> paid, String paymentId) {
    _timer?.cancel();
    final currency = widget.booking.currency;
    final charged = double.tryParse('${paid['amount'] ?? ''}') ?? 0;
    final balance = double.tryParse('${paid['balance_after'] ?? ''}') ?? 0;
    final dueOn = '${paid['balance_due_on'] ?? ''}';
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => DiyBookingConfirmedScreen(
          packageTitle: widget.packageTitle,
          destination: widget.destination,
          departureDate: widget.departureDate,
          nights: widget.nights,
          travellers: widget.travellers.length,
          amount: charged,
          currency: currency,
          paymentReference: '${paid['reference'] ?? widget.booking.reference}',
          paymentId: paymentId,
          enquiryReference: balance > 0
              ? 'Balance ${diyChargeMoney(balance, currency: currency)}'
                    '${dueOn.isEmpty ? '' : ' due by ${diyDayDate(dueOn)}'}'
              : null,
        ),
      ),
    );
  }

  /// No native checkout on this device: Razorpay's hosted page instead.
  Future<void> _hostedFallback() async {
    setState(() {
      _processing = true;
      _status = 'Opening secure payment...';
    });
    try {
      final link = await _api.payBooking(
        bookingId: widget.booking.bookingId,
        percent: widget.instalment.percent,
      );
      if (!mounted) return;
      setState(() => _processing = false);
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => DiyBookingPaymentScreen(
            booking: widget.booking,
            link: link,
            packageTitle: widget.packageTitle,
            destination: widget.destination,
            departureDate: widget.departureDate,
            nights: widget.nights,
            travellers: widget.travellers.length,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _processing = false;
          _error = e.toString();
        });
      }
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_processing,
      child: Scaffold(
        backgroundColor: context.tPage(Colors.white),
        body: SafeArea(
          child: Column(
            children: [
              _header(),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.only(bottom: context.h(32)),
                  children: [
                    _summary(),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        context.w(14),
                        context.h(20),
                        context.w(14),
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _processing
                            ? [_processingCard()]
                            : _methodsList(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final minutes = _left.inMinutes.toString().padLeft(2, '0');
    final seconds = (_left.inSeconds % 60).toString().padLeft(2, '0');
    final timerColor = _expired ? const Color(0xffB42318) : AppColors.AppBlue;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(16),
        vertical: context.h(14),
      ),
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _processing ? null : () => Navigator.of(context).maybePop(),
            child: Image.asset(
              'assets/NewIcons/arrowBack.png',
              width: context.w(15),
              height: context.h(15),
              color: context.tFg(Colors.black),
            ),
          ),
          SizedBox(width: context.w(15)),
          Expanded(
            child: Text(
              'Payment',
              style: TextStyle(
                fontSize: context.fs(18),
                fontWeight: FontWeight.w500,
                color: context.tFg(Colors.black),
              ),
            ),
          ),
          Icon(Icons.timer_rounded, size: context.w(15), color: context.tFg(timerColor)),
          SizedBox(width: context.w(4)),
          Text(
            '$minutes:$seconds',
            style: TextStyle(
              fontSize: context.fs(12),
              fontWeight: FontWeight.w500,
              color: context.tFg(timerColor),
            ),
          ),
        ],
      ),
    );
  }

  /// Total Due, the route, and the package with its travellers — on a white
  /// panel with rounded bottom corners and a soft shadow, as in the design.
  Widget _summary() {
    final start = widget.departureDate;
    final end = start == null ? null : start.add(Duration(days: widget.nights));
    final dates = start == null
        ? ''
        : '${DateFormat('d MMM').format(start)} - '
              '${DateFormat('d MMM').format(end!)} | '
              '${widget.nights} Night${widget.nights == 1 ? '' : 's'} & '
              '${widget.nights + 1} Days';
    final lead = widget.travellers.isEmpty ? null : widget.travellers.first;
    final others = widget.travellers.length - 1;
    final leadLine = lead == null
        ? ''
        : '${lead.fullName.toUpperCase()}'
              '${lead.gender.isEmpty ? '' : ' (${lead.gender[0].toUpperCase()})'}'
              '${lead.age == null ? '' : ' ${lead.age}yrs'}'
              '${others > 0 ? ', +$others traveller${others == 1 ? '' : 's'}' : ''}';

    return GlassCard(borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(context.r(22)),
        ), child: Container(
      padding: EdgeInsets.fromLTRB(
        context.w(14),
        context.h(8),
        context.w(14),
        context.h(16),
      ),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(context.r(22)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _amountDetails,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Due',
                        style: TextStyle(
                          fontSize: context.fs(17),
                          fontWeight: FontWeight.w600,
                          color: context.tFg(Colors.black),
                        ),
                      ),
                      Text(
                        '${widget.origin} → ${widget.destination}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.fs(12),
                          color: context.tFg(_muted),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  diyChargeMoney(_amount, currency: widget.booking.currency),
                  style: TextStyle(
                    fontSize: context.fs(19),
                    fontWeight: FontWeight.w700,
                    color: context.tFg(Colors.black),
                  ),
                ),
                SizedBox(width: context.w(4)),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: context.w(20),
                  color: context.tFg(AppColors.AppBlue),
                ),
              ],
            ),
          ),
          SizedBox(height: context.h(14)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.w(8)),
            child: Row(
              children: [
                Container(
                  width: context.w(34),
                  height: context.w(34),
                  decoration: BoxDecoration(
                    color: context.tBg(const Color(0xFFFFF4E5)),
                    borderRadius: BorderRadius.circular(context.r(8)),
                  ),
                  child: Icon(
                    Icons.beach_access_rounded,
                    size: context.w(20),
                    color: context.tFg(const Color(0xFFF59E0B)),
                  ),
                ),
                SizedBox(width: context.w(10)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.packageTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.fs(12.5),
                          fontWeight: FontWeight.w500,
                          color: context.tFg(Colors.black),
                        ),
                      ),
                      if (dates.isNotEmpty)
                        Text(
                          dates,
                          style: TextStyle(
                            fontSize: context.fs(10),
                            color: context.tFg(_muted),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (leadLine.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.w(8),
                vertical: context.h(10),
              ),
              child: Divider(height: 1, color: context.tLine(_stroke)),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: context.w(8)),
              child: Text(
                leadLine,
                style: TextStyle(fontSize: context.fs(9.5), color: context.tFg(_muted)),
              ),
            ),
          ],
        ],
      ),
    ));
  }

  /// What this payment is: the share now, the total, the rest and its date.
  void _amountDetails() {
    final b = widget.booking;
    final i = widget.instalment;
    Widget line(String label, double value, {bool strong = false}) => Padding(
      padding: EdgeInsets.symmetric(vertical: context.h(7)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: context.fs(strong ? 14 : 12.5),
                fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
                color: context.tFg(Colors.black),
              ),
            ),
          ),
          Text(
            diyChargeMoney(value, currency: b.currency),
            style: TextStyle(
              fontSize: context.fs(strong ? 16 : 12.5),
              fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
              color: context.tFg(strong ? AppColors.AppBlue : Colors.black),
            ),
          ),
        ],
      ),
    );
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.tBg(Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.r(20)),
        ),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            context.w(18),
            context.h(18),
            context.w(18),
            context.h(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              line('Package total (incl. taxes)', b.grandTotal),
              // if (widget.couponCode != null && widget.couponDiscount > 0)
              if (widget.couponCode != null && _shownDiscount > 0)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: context.h(7)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Discount (${widget.couponCode})',
                          style: TextStyle(
                            fontSize: context.fs(12.5),
                            color: context.tFg(const Color(0xff10B981)),
                          ),
                        ),
                      ),
                      Text(
                        // '- ${diyChargeMoney(widget.couponDiscount, currency: b.currency)}',
                        '- ${diyChargeMoney(_shownDiscount, currency: b.currency)}',
                        style: TextStyle(
                          fontSize: context.fs(12.5),
                          fontWeight: FontWeight.w500,
                          color: context.tFg(const Color(0xff10B981)),
                        ),
                      ),
                    ],
                  ),
                ),
              if (b.amountPaid > 0) line('Already paid', b.amountPaid),
              if (i.balance > 0)
                line(
                  i.balanceDueOn.isEmpty
                      ? 'Remaining balance'
                      : 'Remaining balance (by ${diyDayDate(i.balanceDueOn)})',
                  // _discountedAmount(i.balance),
                  // UAE: the promo all comes off the first payment, so the
                  // balance is not reduced.
                  PaymentGatewayService.isNomod
                      ? i.balance
                      : _discountedAmount(i.balance),
                ),
              Divider(color: context.tLine(_stroke)),
              line(
                i.balance > 0 ? 'Pay now (${i.percent}%)' : 'Pay now',
                _amount,
                strong: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _methodsList() {
    return [
      if (_error != null) ...[
        _banner(_error!),
        SizedBox(height: context.h(14)),
      ],
      if (_expired) ...[
        _banner(
          'This payment session has timed out. Go back and continue from the '
          'review screen again.',
        ),
        SizedBox(height: context.h(14)),
      ],
      if (PaymentGatewayService.isNomod) ...[
        _label('Payment Options'),
        SizedBox(height: context.h(10)),
        NomodPaymentMethods(
          amount: _amount,
          currency: PaymentGatewayService.currency,
          referenceId: widget.booking.reference,
          transactionType: 'diy_holiday',
          phone: _leadPhone,
          customerName: _leadName,
          processing: _processing,
          // DIY holidays have their own Nomod routes on the backend; it
          // prices the instalment itself from the booking.
          createCheckout: _createNomodCheckout,
          onPaymentComplete: (result) async {
            // Razorpay verify doesn't exist on the UAE backend:
            // await _verify(
            //   orderId: result.orderId ?? '',
            //   paymentId: result.paymentId,
            //   signature: '',
            // );
            await _verifyNomod(checkoutId: result.orderId ?? result.paymentId);
          },
          onError: (error) {
            if (mounted) setState(() => _error = error);
          },
        ),
      ] else ...[
      _label('Suggested options'),
      SizedBox(height: context.h(10)),
      _googlePayTile(),
      SizedBox(height: context.h(8)),
      CheckoutAccordion(
        title: 'UPI Options',
        subtitle: 'Pay Directly From Your Bank Account',
        badge: 'INSTANT',
        leading: const CheckoutIcon('assets/NewIcons/upi.png'),
        enabled: !_expired,
        expanded: _open == 'upi',
        onTap: () => _toggle('upi'),
        child: _open == 'upi'
            ? UpiSection(
                amount: _amount,
                busy: _processing,
                apps: _upiApps,
                onPayWithApp: (app) => _pay({
                  'method': 'upi',
                  '_[flow]': 'intent',
                  'upi_app_package_name': app.package,
                }),
                onPayWithVpa: (vpa) =>
                    _pay({'method': 'upi', '_[flow]': 'collect', 'vpa': vpa}),
              )
            : const SizedBox.shrink(),
      ),
      CheckoutAccordion(
        title: 'EMI',
        subtitle: 'Credit/Debit Card & Cardless EMI available',
        leading: _emiIcon(),
        enabled: !_expired,
        expanded: _open == 'emi',
        onTap: () => _toggle('emi'),
        child: _open == 'emi'
            ? EmiSection(
                amount: _amount,
                busy: _processing,
                methods: _loadMethods(),
                onPay: (months, card) => _pay({
                  'method': 'emi',
                  'emi_duration': months,
                  'card': card,
                }),
              )
            : const SizedBox.shrink(),
      ),
      SizedBox(height: context.h(10)),
      _label('Other Payment Options'),
      SizedBox(height: context.h(10)),
      CheckoutAccordion(
        title: 'Credit & Debit Cards',
        subtitle: 'Visa, Mastercard, Amex, Rupay and more',
        leading: const CheckoutIcon('assets/NewIcons/credit.png'),
        enabled: !_expired,
        expanded: _open == 'card',
        onTap: () => _toggle('card'),
        child: _open == 'card'
            ? CardForm(
                payLabel: 'Pay ${formatInr(_amount)}',
                busy: _processing,
                onSubmit: (card) => _pay({'method': 'card', 'card': card}),
              )
            : const SizedBox.shrink(),
      ),
      CheckoutAccordion(
        title: 'Net Banking',
        subtitle: 'All major banks available',
        leading: const CheckoutIcon('assets/NewIcons/net_banking.png'),
        enabled: !_expired,
        expanded: _open == 'netbanking',
        onTap: () => _toggle('netbanking'),
        child: _open == 'netbanking'
            ? NetbankingSection(
                amount: _amount,
                busy: _processing,
                methods: _loadMethods(),
                onPay: (bank) => _pay({'method': 'netbanking', 'bank': bank}),
              )
            : const SizedBox.shrink(),
      ),
      CheckoutAccordion(
        title: 'Pay Later & Wallets',
        subtitle: 'LazyPay, Simpl · Paytm, PhonePe, Amazon Pay & more',
        leading: const CheckoutIcon('assets/NewIcons/wallet.png'),
        enabled: !_expired,
        expanded: _open == 'wallet',
        onTap: () => _toggle('wallet'),
        child: _open == 'wallet'
            ? WalletsPayLaterSection(
                amount: _amount,
                busy: _processing,
                methods: _loadMethods(),
                onPayWallet: (w) => _pay({'method': 'wallet', 'wallet': w}),
                onPayLater: (p) => _pay({'method': 'paylater', 'provider': p}),
              )
            : const SizedBox.shrink(),
      ),
      ],
      SizedBox(height: context.h(14)),
      Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_rounded, size: context.w(13), color: context.tFg(_muted)),
            SizedBox(width: context.w(5)),
            Text(
              'Payments are secured by Razorpay',
              style: TextStyle(fontSize: context.fs(10.5), color: context.tFg(_muted)),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _label(String text) => Text(
    text,
    style: TextStyle(
      fontSize: context.fs(14),
      fontWeight: FontWeight.w500,
      color: context.tFg(Colors.black),
    ),
  );

  Widget _emiIcon() => Container(
    width: context.w(34),
    height: context.w(34),
    decoration: BoxDecoration(
      color: context.tBg(const Color(0xFFFFF4E5)),
      borderRadius: BorderRadius.circular(context.r(8)),
    ),
    child: Icon(
      Icons.calendar_month_rounded,
      size: context.w(20),
      color: context.tFg(const Color(0xFFF59E0B)),
    ),
  );

  Widget _googlePayTile() {
    return Material(
      color: context.tBg(Colors.white),
      borderRadius: BorderRadius.circular(context.r(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(context.r(14)),
        onTap: (_expired || _processing) ? null : _payWithGooglePay,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: context.w(14),
            vertical: context.h(14),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.r(14)),
            border: Border.all(color: context.tLine(const Color(0xFFE2E8F0))),
          ),
          child: Row(
            children: [
              const CheckoutIcon('assets/NewIcons/gpay.png'),
              SizedBox(width: context.w(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GooglePay',
                      style: TextStyle(
                        fontSize: context.fs(14),
                        fontWeight: FontWeight.w600,
                        color: context.tFg(Colors.black),
                      ),
                    ),
                    Text(
                      'Pay with GooglePay',
                      style: TextStyle(
                        fontSize: context.fs(11.5),
                        color: context.tFg(_muted),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: context.w(20),
                color: context.tFg(AppColors.AppBlue),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _processingCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: context.h(36)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.r(12)),
        border: Border.all(color: context.tLine(_stroke)),
      ),
      child: AppLoadingView(message: _status),
    );
  }

  Widget _banner(String message) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(12)),
      decoration: BoxDecoration(
        color: context.tBg(const Color(0xffFEF2F2)),
        borderRadius: BorderRadius.circular(context.r(10)),
        border: Border.all(color: context.tLine(const Color(0xffFCA5A5))),
      ),
      child: Text(
        message,
        style: TextStyle(
          fontSize: context.fs(12),
          color: context.tFg(const Color(0xffB42318)),
        ),
      ),
    );
  }
}
