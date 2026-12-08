import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/core/resources/app_colours.dart';

import '../../data/nomod_checkout_service.dart';

/// WebView-based Nomod checkout screen used for all UAE payments.
///
/// Opens the hosted Nomod checkout URL and monitors navigation for
/// success/failure redirects. Pops with a [NomodPaymentResult] on
/// success, or null on cancellation/failure.
class NomodCheckoutScreen extends StatefulWidget {
  final String checkoutUrl;
  final String checkoutId;
  final String referenceId;

  const NomodCheckoutScreen({
    super.key,
    required this.checkoutUrl,
    required this.checkoutId,
    required this.referenceId,
  });

  @override
  State<NomodCheckoutScreen> createState() => _NomodCheckoutScreenState();
}

class _NomodCheckoutScreenState extends State<NomodCheckoutScreen> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _processing = false;

  /// Set once a success/failure/cancel redirect has been handled, so the
  /// same redirect seen twice (navigation request + page start) can never
  /// verify twice or pop the screen twice.
  bool _resolved = false;

  /// Routes a Nomod redirect to success_url / failure_url / cancelled_url
  /// (see NomodCheckoutService defaults). Returns true when [rawUrl] was one
  /// of them and has been handled.
  bool _handleRedirect(String rawUrl) {
    final url = rawUrl.toLowerCase();
    // '?payment=…' is what backend-made checkouts return to (wallet top-up:
    // /wallet?payment=success&ref=…).
    final isSuccess = url.contains('/payment/success') ||
        url.contains('status=success') ||
        url.contains('payment_status=paid') ||
        url.contains('payment=success');
    final isFailure = url.contains('/payment/failed') ||
        url.contains('status=failed') ||
        url.contains('payment_status=failed') ||
        url.contains('payment=failed') ||
        url.contains('payment=failure');
    final isCancel = url.contains('/payment/cancel') ||
        url.contains('status=cancelled') ||
        url.contains('payment=cancelled');
    if (!isSuccess && !isFailure && !isCancel) return false;
    if (_resolved) return true;
    _resolved = true;
    if (isSuccess) {
      _handleSuccess();
    } else if (isFailure) {
      _handleFailure('Payment was not completed. Please try again.');
    } else {
      _handleFailure(null);
    }
    return true;
  }
  final _nomodService = NomodCheckoutService();

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (url) {
          // Fallback for redirects that don't go through onNavigationRequest
          // (e.g. some server-side 302s on Android).
          if (_handleRedirect(url)) return;
          if (mounted) setState(() => _loading = true);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onNavigationRequest: (request) {
          if (_handleRedirect(request.url)) return NavigationDecision.prevent;
          return NavigationDecision.navigate;
        },
      ))
      ..loadRequest(Uri.parse(widget.checkoutUrl));
  }

  Future<void> _handleSuccess() async {
    if (_processing) return;
    setState(() => _processing = true);

    try {
      final result = await _nomodService.verifyPayment(
        checkoutId: widget.checkoutId,
        referenceId: widget.referenceId,
      );
      if (!mounted) return;
      if (result.success) {
        Navigator.of(context).pop(result);
      } else {
        Navigator.of(context).pop(null);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(result.error ?? 'Payment verification failed'),
          backgroundColor: context.tBg(Colors.red),
        ));
      }
    } on NomodCheckoutException catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop(null);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.message),
        backgroundColor: context.tBg(Colors.red),
      ));
    }
  }

  void _handleFailure(String? message) {
    if (!mounted) return;
    Navigator.of(context).pop(null);
    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.tPage(Colors.white),
      appBar: AppBar(
        backgroundColor: context.tPage(Colors.white),
        elevation: 0,
        leading: IconButton(
          icon: GlassClose(size: context.w(34), child: Icon(Icons.close, color: context.tFg(Colors.black))),
          onPressed: () => Navigator.of(context).pop(null),
        ),
        title: Text(
          'Complete Payment',
          style: TextStyle(
            color: context.tFg(Colors.black),
            fontSize: context.fs(18),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading || _processing)
            Container(
              color: context.tBg(Colors.white.withValues(alpha: 0.7)),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: context.tFg(AppColors.AppBlue)),
                    SizedBox(height: context.h(16)),
                    Text(
                      _processing ? 'Verifying payment...' : 'Loading checkout...',
                      style: TextStyle(
                        fontSize: context.fs(14),
                        color: context.tFg(AppColors.subhead),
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
}
