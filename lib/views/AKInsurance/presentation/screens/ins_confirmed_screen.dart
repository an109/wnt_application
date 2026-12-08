import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';

import '../../../../UI_helper/responsive_layout.dart';
import '../../domain/entity/AKInsurance_entity.dart';
import '../state/ins_booking_details.dart';
import '../state/ins_search_query.dart';
import '../tokens/ins_tokens.dart';
import '../widgets/ins_common.dart';
import '../widgets/ins_plan_card.dart';
import '../../../../newUIWidgets/FooterImage.dart';

/// "Payment Successful" — Figma `insurance booking payment done`.
///
/// Reached only after a verified charge. [issuePending] distinguishes the
/// two outcomes that both involve the customer's money having been taken:
/// the policy came back with a number, or the insurer has not returned one
/// yet and support will reconcile from [paymentReference]. It is never a
/// "payment failed" screen.
class InsConfirmedScreen extends StatelessWidget {
  final AkInsurancePlanEntity plan;
  final InsSearchQuery query;
  final InsBookingDetails details;
  final double amount;
  final String paymentReference;
  final String paymentId;
  final String transactionId;
  final String policyNumber;
  final bool issuePending;
  final String issueMessage;

  const InsConfirmedScreen({
    super.key,
    required this.plan,
    required this.query,
    required this.details,
    required this.amount,
    required this.paymentReference,
    required this.paymentId,
    this.transactionId = '',
    this.policyNumber = '',
    this.issuePending = false,
    this.issueMessage = '',
  });

  /// What the big "CONFIRMATION NUMBER" band shows: the policy number when
  /// the insurer has issued one, otherwise the provider's transaction id,
  /// otherwise the payment reference — always something support can trace.
  String get _confirmation {
    if (policyNumber.isNotEmpty) return policyNumber;
    if (transactionId.isNotEmpty) return transactionId;
    return paymentReference;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // There is nothing useful to go back to — the quote is spent.
      canPop: false,
      child: Scaffold(
        backgroundColor: context.tPage(Colors.white),
        body: SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              context.w(14),
              context.h(30),
              context.w(14),
              context.h(20),
            ),
            children: [
              _headline(context),
              SizedBox(height: context.h(22)),
              _bookingIdPill(context),
              SizedBox(height: context.h(22)),
              if (issuePending) ...[
                InsErrorCard(
                  message: issueMessage.isEmpty
                      ? 'Your payment went through. The insurer has not '
                          'returned the policy document yet — our team will '
                          'email it to you shortly. Quote reference '
                          '$paymentReference.'
                      : '$issueMessage Your payment went through; quote '
                          'reference $paymentReference.',
                ),
                SizedBox(height: context.h(18)),
              ],
              _holderCard(context),
              SizedBox(height: context.h(16)),
              _planCard(context),
              SizedBox(height: context.h(16)),
              _amountCard(context),
              SizedBox(height: context.h(16)),
              _summaryCard(context),
              SizedBox(height: context.h(26)),
              _footerBrand(context),
            ],
          ),
        ),
        bottomNavigationBar: _actions(context),
      ),
    );
  }

  // ------------------------------------------------------------ headline

  Widget _headline(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: context.h(150),            // was 180 in Akbar, trimmed a bit
          child: Lottie.asset(
            'assets/animation/celebrate.json',
            repeat: true,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Center(
              child: Container(
                width: context.w(74),
                height: context.w(74),
                decoration: BoxDecoration(
                  color: context.tBg(Color(0xFFEAFBF1)),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  issuePending
                      ? Icons.hourglass_top_rounded
                      : Icons.check_circle_rounded,
                  color: context.tFg(issuePending
                      ? InsTokens.orange
                      : const Color(0xFF16A34A)),
                  size: context.w(44),
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: context.h(4)),
        ShaderMask(
          shaderCallback: (rect) => const LinearGradient(
            colors: [Color(0xFF00A1E4), Color(0xFF0088FF)],
          ).createShader(rect),
          child: Text(
            issuePending ? 'Payment Received!' : 'Payment Successful!',
            textAlign: TextAlign.center,
            style: GoogleFonts.pottaOne(
              fontSize: context.fs(24),
              fontWeight: FontWeight.w400,
              color: context.tFg(Colors.white),          // ShaderMask needs white to tint
              letterSpacing: -0.6,
            ),
          ),
        ),
        SizedBox(height: context.h(6)),
        Text(
          issuePending ? 'Your policy is being issued.' : 'Your booking is confirmed.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: context.fs(14),
            fontWeight: FontWeight.w500,
            color: context.tFg(InsTokens.subGrey),       // closest analogue of _muted
          ),
        ),

      ],
    );
  }

  Widget _bookingIdPill(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: () {
          Clipboard.setData(ClipboardData(text: paymentReference));
          insSnack(context, 'Booking ID copied');
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: context.w(18),
            vertical: context.h(12),
          ),
          decoration: BoxDecoration(
            color: context.tBg(InsTokens.blue.withOpacity(0.10)),
            borderRadius: BorderRadius.circular(context.r(10)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Booking ID: ',
                style: TextStyle(
                  fontSize: context.fs(15),
                  color: context.tFg(InsTokens.subGrey),
                ),
              ),
              Flexible(
                child: Text(
                  paymentReference,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.fs(15),
                    fontWeight: FontWeight.w600,
                    color: context.tFg(InsTokens.blue),
                  ),
                ),
              ),
              SizedBox(width: context.w(10)),
              Icon(Icons.copy_rounded,
                  size: context.w(19), color: context.tFg(InsTokens.blue)),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- holder

  Widget _holderCard(BuildContext context) {
    final lead = details.lead;
    final p = details.proposer;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.r(12)),
        border: Border.all(color: context.tLine(InsTokens.line)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(gradient: InsTokens.confirmBand),
            padding: EdgeInsets.fromLTRB(
              context.w(16),
              context.h(14),
              context.w(16),
              context.h(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  policyNumber.isNotEmpty
                      ? 'POLICY NUMBER:'
                      : 'CONFIRMATION NUMBER:',
                  style: TextStyle(
                    fontSize: context.fs(12),
                    letterSpacing: 0.3,
                    color: context.tFg(Colors.white.withOpacity(0.9)),
                  ),
                ),
                SizedBox(height: context.h(5)),
                Text(
                  _confirmation,
                  style: TextStyle(
                    fontSize: context.fs(21),
                    fontWeight: FontWeight.w600,
                    color: context.tFg(Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.w(16),
              context.h(14),
              context.w(16),
              context.h(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'POLICY HOLDER',
                  style: TextStyle(
                    fontSize: context.fs(12),
                    letterSpacing: 0.3,
                    color: context.tFg(InsTokens.subGrey),
                  ),
                ),
                SizedBox(height: context.h(4)),
                Text(
                  '${lead.title} ${lead.fullName}',
                  style: TextStyle(
                    fontSize: context.fs(18),
                    fontWeight: FontWeight.w600,
                    color: context.tFg(InsTokens.navy),
                  ),
                ),
                SizedBox(height: context.h(10)),
                Wrap(
                  spacing: context.w(14),
                  runSpacing: context.h(6),
                  children: [
                    _iconText(context, Icons.mail_outline_rounded, p.email),
                    _iconText(context, Icons.phone_outlined,
                        '${p.dialCode} ${p.mobile}'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconText(BuildContext context, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: context.w(17), color: context.tFg(InsTokens.subGrey)),
        SizedBox(width: context.w(6)),
        Text(
          text,
          style: TextStyle(
            fontSize: context.fs(14),
            color: context.tFg(InsTokens.subGrey),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- plan

  Widget _planCard(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(context.w(14)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.r(12)),
        border: Border.all(color: context.tLine(InsTokens.line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InsProviderLogo(
            provider: plan.provider,
            logoUrl: plan.logoUrl,
            width: 96,
            height: 74,
          ),
          SizedBox(width: context.w(14)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.planName,
                  style: TextStyle(
                    fontSize: context.fs(16),
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                    color: context.tFg(InsTokens.navy),
                  ),
                ),
                SizedBox(height: context.h(10)),
                _infoChip(
                  context,
                  Icons.location_on_rounded,
                  query.destinationLabel,
                ),
                SizedBox(height: context.h(8)),
                _infoChip(
                  context,
                  Icons.calendar_month_rounded,
                  query.tripSummary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoChip(BuildContext context, IconData icon, String text) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: context.w(10),
        vertical: context.h(8),
      ),
      decoration: BoxDecoration(
        color: context.tBg(InsTokens.pageBg),
        borderRadius: BorderRadius.circular(context.r(8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: context.w(16), color: context.tFg(InsTokens.blue)),
          SizedBox(width: context.w(7)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: context.fs(13.5),
                height: 1.3,
                color: context.tFg(InsTokens.navy),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- amount

  Widget _amountCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.r(12)),
        gradient: InsTokens.confirmBand,
      ),
      padding: EdgeInsets.all(context.w(4)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: context.w(92),
            child: Column(
              children: [
                // Icon(Icons.account_balance_wallet_outlined,
                //     size: context.w(28), color: Colors.white),
                Image.asset('assets/HbookImage/amountPaid.png', width: context.w(38), height: context.w(38)),
                SizedBox(height: context.h(6)),
                Text(
                  'Amount Paid',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.fs(13.5),
                    color: context.tFg(Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: GlassCard(borderRadius: BorderRadius.circular(context.r(9)), child: Container(
              padding: EdgeInsets.all(context.w(14)),
              decoration: BoxDecoration(
                color: context.tBg(Colors.white),
                borderRadius: BorderRadius.circular(context.r(9)),
              ),
              child: Column(
                children: [
                  _amountRow(context, 'Base Fare', InsTokens.rupees(amount)),
                  SizedBox(height: context.h(8)),
                  _amountRow(
                    context,
                    'Taxes & Fees',
                    'Included',
                    muted: true,
                  ),
                  SizedBox(height: context.h(10)),
                  Divider(height: 1, color: context.tLine(InsTokens.line)),
                  SizedBox(height: context.h(10)),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Total Paid',
                          style: TextStyle(
                            fontSize: context.fs(17),
                            fontWeight: FontWeight.w500,
                            color: context.tFg(InsTokens.navy),
                          ),
                        ),
                      ),
                      Text(
                        InsTokens.rupees(amount),
                        style: TextStyle(
                          fontSize: context.fs(19),
                          fontWeight: FontWeight.w700,
                          color: context.tFg(InsTokens.green),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )),
          ),
        ],
      ),
    );
  }

  Widget _amountRow(
    BuildContext context,
    String label,
    String value, {
    bool muted = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: context.fs(15),
              color: context.tFg(InsTokens.navy),
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: context.fs(15),
            color: context.tFg(muted ? InsTokens.subGrey : InsTokens.navy),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------- summary

  Widget _summaryCard(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(context.w(14)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.r(12)),
        border: Border.all(color: context.tLine(InsTokens.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'BOOKING SUMMARY',
                  style: TextStyle(
                    fontSize: context.fs(15),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    color: context.tFg(InsTokens.blue),
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.w(12),
                  vertical: context.h(6),
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(context.r(20)),
                  border: Border.all(
                    color: context.tLine(issuePending ? InsTokens.orange : InsTokens.green),
                  ),
                ),
                child: Text(
                  issuePending ? 'Issuing' : 'Confirmed',
                  style: TextStyle(
                    fontSize: context.fs(13),
                    color: context.tFg(issuePending ? InsTokens.orange : InsTokens.green),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: context.h(14)),
          Container(
            padding: EdgeInsets.symmetric(vertical: context.h(12)),
            decoration: BoxDecoration(
              color: context.tBg(InsTokens.pageBg),
              borderRadius: BorderRadius.circular(context.r(8)),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _summaryCell(
                      context,
                      Icons.credit_card_rounded,
                      'PAYMENT METHOD',
                      // The shared checkout settles every method through
                      // Razorpay, and the payment id is the only per-charge
                      // identifier it hands back.
                      'Razorpay',
                    ),
                  ),
                  VerticalDivider(width: 1, color: context.tLine(InsTokens.line)),
                  Expanded(
                    child: _summaryCell(
                      context,
                      Icons.event_rounded,
                      'BOOKING DATE',
                      DateFormat("d MMM''yy").format(DateTime.now()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCell(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.w(12)),
      child: Row(
        children: [
          Icon(icon, size: context.w(19), color: context.tFg(InsTokens.labelGrey)),
          SizedBox(width: context.w(10)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: context.fs(11.5),
                    letterSpacing: 0.2,
                    color: context.tFg(InsTokens.subGrey),
                  ),
                ),
                SizedBox(height: context.h(2)),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.fs(15),
                    color: context.tFg(InsTokens.navy),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _footerBrand(BuildContext context) {
    return const AuthFooterBadge();
  }

  // ------------------------------------------------------------- actions

  Widget _actions(BuildContext context) {
    return Container(
      color: context.tBg(Colors.white),
      padding: EdgeInsets.fromLTRB(
        context.w(14),
        context.h(12),
        context.w(14),
        context.h(12),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: context.h(50),
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context)
                      .popUntil((route) => route.isFirst),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: context.tLine(InsTokens.orange)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(context.r(12)),
                    ),
                  ),
                  child: Text(
                    'GO TO HOME',
                    style: TextStyle(
                      fontSize: context.fs(14.5),
                      fontWeight: FontWeight.w600,
                      color: context.tFg(InsTokens.orange),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: context.w(12)),
            Expanded(
              child: InsPrimaryButton(
                label: 'COPY DETAILS',
                leading:
                    Icon(Icons.copy_all_rounded, size: context.w(19)),
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(
                      text: [
                        plan.planName,
                        if (policyNumber.isNotEmpty) 'Policy: $policyNumber',
                        if (transactionId.isNotEmpty)
                          'Transaction: $transactionId',
                        'Booking ID: $paymentReference',
                        'Payment: $paymentId',
                        'Amount: ${InsTokens.rupees(amount)}',
                      ].join('\n'),
                    ),
                  );
                  insSnack(context, 'Booking details copied');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
