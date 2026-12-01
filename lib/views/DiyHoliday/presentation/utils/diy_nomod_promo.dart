import '../../data/models/diy_models.dart';

/// The promo discount the UAE backend (Nomod) actually takes off an
/// instalment — `nomod_payments/diy_holiday.py` `_promo_discount`:
///
/// * only on the FIRST payment (nothing paid on the booking yet);
/// * the whole discount comes off that payment (not spread across the
///   instalments);
/// * a percent code is worked out on the package price before tax
///   (`sub_total`), rounded to 2 decimals; a flat code is its value;
/// * never the whole instalment — at least 1 is left to charge.
///
/// [couponPercent] is the code's percentage for a percent code, null for a
/// flat one ([couponDiscount] is then the flat amount).
double diyNomodPromoDiscount({
  required DiyBooking booking,
  required double payNow,
  String? couponCode,
  double couponDiscount = 0,
  double? couponPercent,
}) {
  if (couponCode == null || couponCode.isEmpty) return 0;
  if (booking.amountPaid > 0 || payNow <= 0) return 0;
  final raw = couponPercent != null
      ? ((booking.subTotal * couponPercent / 100) * 100).round() / 100
      : couponDiscount;
  final cap = payNow - 1;
  if (cap <= 0) return 0;
  return raw.clamp(0, cap).toDouble();
}
