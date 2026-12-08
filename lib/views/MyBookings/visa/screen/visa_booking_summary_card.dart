import 'dart:io';

import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';

import '../../../../core/resources/app_colours.dart';
import '../../../../core/services/pdf_generator.dart';
import '../../../UpcomingTrips/data/models/tripModel.dart';
import 'visa_pdf_builder.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
class VisaBookingSummaryScreen extends StatefulWidget {
  final TripItem trip;

  const VisaBookingSummaryScreen({super.key, required this.trip});

  static void open(BuildContext context, TripItem trip) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => VisaBookingSummaryScreen(trip: trip)),
    );
  }

  @override
  State<VisaBookingSummaryScreen> createState() => _VisaBookingSummaryScreenState();
}

class _VisaBookingSummaryScreenState extends State<VisaBookingSummaryScreen> {
  static const _kInk = Color(0xFF111527);
  static const _kMuted = Color(0xFF757575);
  static const _kOrange = Color(0xFFEE7330);

  bool _isDownloading = false;

  TripItem get trip => widget.trip;

  bool get _isPending => trip.status.toLowerCase().contains('pending');
  bool get _isCancelled => trip.status.toLowerCase().contains('cancelled');

  Color get _statusColor => _isPending
      ? const Color(0xFFF59E0B)
      : (_isCancelled ? const Color(0xFFEF4444) : const Color(0xFF10B981));

  Color get _statusBg => _isPending
      ? const Color(0xFFFFF7ED)
      : (_isCancelled ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5));

  String get _statusLabel {
    final s = trip.status.toLowerCase();
    if (s.contains('cancelled')) return 'Cancelled';
    if (s.contains('pending')) return 'Pending';
    return 'Confirmed';
  }

  Color get _chipColor {
    final s = trip.status.toLowerCase();
    if (s.contains('cancelled')) return const Color(0xFFEF4444);
    if (s.contains('pending')) return const Color(0xFFFF9800);
    return AppColors.AppBlue;
  }

  Future<void> _handleDownload() async {
    setState(() => _isDownloading = true);
    try {
      final pdf = VisaPdfBuilder.buildInvoice(trip);
      final filename = 'visa_invoice_${trip.refId}.pdf';
      final file = await PDFService.savePDF(pdf, filename);
      await PDFService.saveToDevice(file, fileName: filename);
      if (!mounted) return;
      _showDownloadSuccessDialog(file);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not generate invoice: $e'), backgroundColor: context.tBg(Colors.red)),
      );
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  void _showDownloadSuccessDialog(File file) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: EdgeInsets.symmetric(horizontal: ctx.w(24)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ctx.r(18))),
        child: Padding(
          padding: EdgeInsets.all(ctx.w(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: ctx.w(70),
                width: ctx.w(70),
                decoration: BoxDecoration(
                  color: context.tBg(Color(0xFFECFDF5)),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_circle_rounded, color: context.tFg(Color(0xFF10B981)), size: ctx.w(42)),
              ),
              SizedBox(height: ctx.h(16)),
              Text('Download Complete', style: TextStyle(fontSize: ctx.fs(18), fontWeight: FontWeight.w600)),
              SizedBox(height: ctx.h(10)),
              Text(
                file.path.split('/').last,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: ctx.fs(14), color: context.tFg(AppColors.textSecondary)),
              ),
              SizedBox(height: ctx.h(24)),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await PDFService.printPDF(file);
                      },
                      icon: Icon(Icons.print, size: ctx.w(18)),
                      label: const Text('Print'),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: ctx.h(12)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ctx.r(10))),
                      ),
                    ),
                  ),
                  SizedBox(width: ctx.w(12)),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await PDFService.sharePDF(file);
                      },
                      icon: Icon(Icons.share, size: ctx.w(18), color: context.tFg(Colors.white)),
                      label:  Text('Share', style: TextStyle(color: context.tFg(Colors.white))),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.tBg(AppColors.primary),
                        padding: EdgeInsets.symmetric(vertical: ctx.h(12)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ctx.r(10))),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: ctx.h(12)),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: EdgeInsets.fromLTRB(context.w(8), context.h(6), context.w(4), context.h(10)),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(Icons.arrow_back, size: context.w(24), color: context.tFg(_kInk)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Visa Invoice',
                      style: TextStyle(fontSize: context.fs(18), fontWeight: FontWeight.w600, color: context.tFg(_kInk)),
                    ),
                    SizedBox(width: context.w(8)),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: context.w(8), vertical: context.h(2)),
                      decoration: BoxDecoration(color: context.tBg(_chipColor), borderRadius: BorderRadius.circular(context.r(20))),
                      child: Text(
                        _statusLabel,
                        style: TextStyle(fontSize: context.fs(10.5), fontWeight: FontWeight.w600, color: context.tFg(Colors.white)),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Booking ID: ${trip.bookingId}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: context.fs(11), color: context.tFg(_kMuted)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar() {
    return Container(
      decoration:  BoxDecoration(
        color: context.tBg(Colors.white),
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, -3))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(context.w(16), context.h(12), context.w(16), context.h(12)),
          child: FilledButton(
            onPressed: _isDownloading ? null : _handleDownload,
            style: FilledButton.styleFrom(
              backgroundColor: context.tBg(_kOrange),
              disabledBackgroundColor: const Color(0xFFF5C3A6),
              disabledForegroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(context.r(10))),
              minimumSize: Size.fromHeight(context.h(50)),
            ),
            child: _isDownloading
                ? SizedBox(
                    width: context.w(20),
                    height: context.w(20),
                    child: CircularProgressIndicator(color: context.tFg(Colors.white), strokeWidth: 2),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.download_rounded, size: context.w(18)),
                      SizedBox(width: context.w(8)),
                      Text(
                        'DOWNLOAD INVOICE',
                        style: TextStyle(fontSize: context.fs(13.5), fontWeight: FontWeight.w600, letterSpacing: 0.2),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.tPage(Color(0xFFF8FAFC)),
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: EdgeInsets.all(context.w(16)),
                  child: Column(
                    children: [
                      _buildStatusCard(context),
                      SizedBox(height: context.h(16)),
                      _buildApplicationDetails(context),
                      SizedBox(height: context.h(16)),
                      _buildPricingCard(context),
                      SizedBox(height: context.h(16)),
                      _buildBillingInfo(context),
                      SizedBox(height: context.h(16)),
                      _buildTermsCard(context),
                      SizedBox(height: context.h(32)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _bottomBar(),
    );
  }

  Widget _buildStatusCard(BuildContext context) {
    return GlassCard(borderRadius: BorderRadius.circular(context.r(14)), child: Container(
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(14)),
        boxShadow: [BoxShadow(color: const Color(0x08000000), blurRadius: 12, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            width: context.w(48),
            height: context.w(48),
            decoration: BoxDecoration(
              color: context.tBg(Color(0xFFEFF6FF)),
              borderRadius: BorderRadius.circular(context.r(12)),
            ),
            child: Icon(Icons.receipt_long_rounded, color: context.tFg(AppColors.primary), size: context.w(24)),
          ),
          SizedBox(width: context.w(14)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invoice ${trip.bookingId}',
                  style: TextStyle(fontSize: context.fs(15), fontWeight: FontWeight.w600, color: context.tFg(Color(0xFF111827))),
                ),
                SizedBox(height: context.h(4)),
                Text(
                  trip.bookedDate.isNotEmpty ? trip.bookedDate : 'N/A',
                  style: TextStyle(fontSize: context.fs(12), color: context.tFg(Color(0xFF6B7280))),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: context.w(12), vertical: context.h(6)),
            decoration: BoxDecoration(
              color: context.tBg(_statusBg),
              borderRadius: BorderRadius.circular(context.r(20)),
            ),
            child: Text(
              trip.status.isNotEmpty ? trip.status : 'N/A',
              style: TextStyle(fontSize: context.fs(12), fontWeight: FontWeight.w600, color: context.tFg(_statusColor)),
            ),
          ),
        ],
      ),
    ));
  }

  Widget _buildApplicationDetails(BuildContext context) {
    return GlassCard(borderRadius: BorderRadius.circular(context.r(14)), child: Container(
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(14)),
        boxShadow: [BoxShadow(color: const Color(0x08000000), blurRadius: 12, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(context.w(16), context.h(16), context.w(16), context.h(12)),
            child: Row(
              children: [
                Icon(Icons.description_outlined, size: context.w(18), color: context.tFg(AppColors.primary)),
                SizedBox(width: context.w(8)),
                Text(
                  'Application Details',
                  style: TextStyle(fontSize: context.fs(14), fontWeight: FontWeight.w600, color: context.tFg(Color(0xFF111827))),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.tLine(Color(0xFFF3F4F6))),
          _detailRow(context, 'Service Type', 'Visa Application'),
          _detailRow(context, 'Category', trip.category.isNotEmpty ? trip.category : 'N/A'),
          _detailRow(context, 'Country', trip.destination.isNotEmpty ? trip.destination : 'N/A'),
          _detailRow(context, 'Visa Type', trip.type.isNotEmpty ? trip.type : 'N/A'),
          _detailRow(context, 'Applicants', trip.applicantCount.isNotEmpty ? trip.applicantCount : 'N/A'),
          _detailRow(context, 'Booked Date', trip.bookedDate.isNotEmpty ? trip.bookedDate : 'N/A'),
          _detailRow(context, 'Reference', trip.refId.isNotEmpty ? trip.refId : 'N/A', isLast: true),
        ],
      ),
    ));
  }

  Widget _detailRow(BuildContext context, String label, String value, {bool isLast = false}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: context.w(16), vertical: context.h(12)),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: context.tLine(Color(0xFFF3F4F6)))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: TextStyle(fontSize: context.fs(13), color: context.tFg(Color(0xFF6B7280))),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: TextStyle(fontSize: context.fs(13), fontWeight: FontWeight.w500, color: context.tFg(Color(0xFF111827))),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPricingCard(BuildContext context) {
    return GlassCard(borderRadius: BorderRadius.circular(context.r(14)), child: Container(
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(14)),
        boxShadow: [BoxShadow(color: const Color(0x08000000), blurRadius: 12, offset: const Offset(0, 2))],
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(context.w(16), context.h(16), context.w(16), context.h(12)),
            child: Row(
              children: [
                Icon(Icons.payments_outlined, size: context.w(18), color: context.tFg(AppColors.primary)),
                SizedBox(width: context.w(8)),
                Text(
                  'Payment Summary',
                  style: TextStyle(fontSize: context.fs(14), fontWeight: FontWeight.w600, color: context.tFg(Color(0xFF111827))),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.tLine(Color(0xFFF3F4F6))),
          _priceRow(context, 'Visa Fee', trip.getFormattedPrice()),
          _priceRow(context, 'Tax & Fees', '${trip.getPreferredCurrencyCode()} 0.00'),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.w(16)),
            child: Divider(height: 1, color: context.tLine(Color(0xFFE5E7EB))),
          ),
          Container(
            padding: EdgeInsets.all(context.w(16)),
            decoration: BoxDecoration(
              color: context.tBg(Color(0xFFF8FAFC)),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(context.r(14)),
                bottomRight: Radius.circular(context.r(14)),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Amount',
                  style: TextStyle(fontSize: context.fs(15), fontWeight: FontWeight.w700, color: context.tFg(Color(0xFF111827))),
                ),
                Text(
                  trip.getFormattedPrice(),
                  style: TextStyle(fontSize: context.fs(17), fontWeight: FontWeight.w700, color: context.tFg(AppColors.primary)),
                ),
              ],
            ),
          ),
        ],
      ),
    ));
  }

  Widget _priceRow(BuildContext context, String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.w(16), vertical: context.h(12)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: context.fs(13), color: context.tFg(Color(0xFF6B7280)))),
          Text(value, style: TextStyle(fontSize: context.fs(13), fontWeight: FontWeight.w500, color: context.tFg(Color(0xFF111827)))),
        ],
      ),
    );
  }

  Widget _buildBillingInfo(BuildContext context) {
    return GlassCard(borderRadius: BorderRadius.circular(context.r(14)), child: Container(
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(14)),
        boxShadow: [BoxShadow(color: const Color(0x08000000), blurRadius: 12, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.business_outlined, size: context.w(18), color: context.tFg(AppColors.primary)),
              SizedBox(width: context.w(8)),
              Text(
                'Billing Information',
                style: TextStyle(fontSize: context.fs(14), fontWeight: FontWeight.w600, color: context.tFg(Color(0xFF111827))),
              ),
            ],
          ),
          SizedBox(height: context.h(14)),
          _billingItem(context, 'Billed by', trip.destination.isNotEmpty ? '${trip.destination} Visa' : 'N/A'),
          _billingItem(context, 'Issued by', 'WANDER NOVA'),
          _billingItem(context, 'Billing Cycle', 'Immediate'),
          _billingItem(context, 'Payment Basis', 'Invoice Date'),
          _billingItem(context, 'Invoice Status', trip.status.isNotEmpty ? trip.status.toUpperCase() : 'N/A'),
        ],
      ),
    ));
  }

  Widget _billingItem(BuildContext context, String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.h(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: context.w(110),
            child: Text(label, style: TextStyle(fontSize: context.fs(12), color: context.tFg(Color(0xFF9CA3AF)))),
          ),
          Expanded(
            child: Text(value, style: TextStyle(fontSize: context.fs(12), fontWeight: FontWeight.w500, color: context.tFg(Color(0xFF374151)))),
          ),
        ],
      ),
    );
  }

  Widget _buildTermsCard(BuildContext context) {
    return GlassCard(borderRadius: BorderRadius.circular(context.r(14)), child: Container(
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(context.r(14)),
        boxShadow: [BoxShadow(color: const Color(0x08000000), blurRadius: 12, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.gavel_rounded, size: context.w(16), color: context.tFg(Color(0xFF9CA3AF))),
              SizedBox(width: context.w(8)),
              Text(
                'Terms and Conditions',
                style: TextStyle(fontSize: context.fs(13), fontWeight: FontWeight.w600, color: context.tFg(Color(0xFF6B7280))),
              ),
            ],
          ),
          SizedBox(height: context.h(10)),
          Text(
            'Visa processing fees are non-refundable once the application is submitted. '
            'All visa applications are subject to approval by the respective embassy/consulate. '
            'We recommend applying well in advance of your travel date. '
            'For any queries or support, please contact our visa assistance team.',
            style: TextStyle(fontSize: context.fs(11), color: context.tFg(Color(0xFF9CA3AF)), height: 1.6),
          ),
        ],
      ),
    ));
  }
}
