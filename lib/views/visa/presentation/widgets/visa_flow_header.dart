import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';

import '../utils/visa_theme.dart';

/// Steps of the cost-visa application (Figma "Start now …").
enum VisaFlowStep { dates, photo, passport, detail, documents, checkout }

/// Back arrow, processing-time pill and the six-step progress bar.
class VisaFlowHeader extends StatelessWidget {
  /// Estimated processing time ("5 working days"), from
  /// [visaProcessingEstimate]. Shown instead of a "Visa on <date>" promise,
  /// since that date isn't confirmed. Empty shows a neutral label.
  final String processing;
  final VisaFlowStep step;
  final VoidCallback onBack;
  /// "Traveller 2 of 3" when several travellers apply together.
  final String? subtitle;

  const VisaFlowHeader({
    super.key,
    required this.processing,
    required this.step,
    required this.onBack,
    this.subtitle,
  });

  static const _labels = ['Dates', 'Photo', 'Passport', 'Detail', 'Documents', 'Checkout'];
  static const _icons = [
    Icons.calendar_month,
    Icons.center_focus_strong_outlined,
    Icons.document_scanner_outlined,
    Icons.person_add_alt_1_outlined,
    Icons.folder_open_outlined,
    Icons.verified_outlined,
  ];

  String get _badge => processing.isEmpty ? 'Processing time on review' : 'Est. processing: $processing';

  @override
  Widget build(BuildContext context) {
    if (context.isDarkMode) return _dark(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(icon: Icon(Icons.arrow_back, color: context.tFg(VisaColors.title)), onPressed: onBack),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: context.tBg(const Color(0xFFCDEBF8)), borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule, size: 12, color: context.tFg(VisaColors.primary)),
                    const SizedBox(width: 4),
                    Text(_badge,
                        style: visaText(9, weight: FontWeight.w500, color: VisaColors.primary)),
                  ],
                ),
              ),
              const Spacer(),
              if (subtitle != null)
                Text(subtitle!, style: visaText(9, weight: FontWeight.w600, color: VisaColors.text)),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < _labels.length; i++) ...[
                  _node(i),
                  if (i < _labels.length - 1)
                    Expanded(
                      child: Container(
                        height: 3,
                        margin: const EdgeInsets.only(top: 13),
                        color: context.tBg(i < step.index ? VisaColors.primary : const Color(0xFFBFE6F8)),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _node(int i) {
    final done = i < step.index;
    final current = i == step.index;
    final filled = done || current;
    // Six steps have to fit the narrowest phone, so the node is only as wide
    // as its label needs.
    return SizedBox(
      width: 42,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 29,
                height: 29,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: filled ? VisaColors.primary : Colors.white,
                  border: Border.all(color: filled ? VisaColors.primary : const Color(0xFFBFE6F8), width: 1.5),
                ),
                child: Icon(_icons[i], size: 15, color: filled ? Colors.white : const Color(0xFF9BD8F3)),
              ),
              if (done)
                Positioned(
                  right: -2,
                  top: -3,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: const BoxDecoration(color: Color(0xFFE53935), shape: BoxShape.circle),
                    child: const Icon(Icons.check, size: 8, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(_labels[i],
                maxLines: 1,
                style: visaText(8.5,
                    weight: current ? FontWeight.w600 : FontWeight.w500,
                    color: filled ? VisaColors.primary : const Color(0xFF7CC6EA))),
          ),
        ],
      ),
    );
  }

  // ── Dark mode: liquid-glass back bubble, glass date pill and glass step
  // bubbles (blue-tinted when reached) joined by glass rails. ──

  static const _darkBlue = Color(0xFF4AA3E8);

  Widget _dark(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: onBack,
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: LiquidGlass(
                    borderRadius: BorderRadius.circular(20),
                    color: const Color(0x1AFFFFFF),
                    child: const Center(child: Icon(Icons.arrow_back, size: 20, color: Colors.white)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              LiquidGlass(
                borderRadius: BorderRadius.circular(16),
                color: const Color(0x14FFFFFF),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.schedule, size: 13, color: _darkBlue),
                      const SizedBox(width: 6),
                      Text(_badge,
                          style: visaText(10, weight: FontWeight.w500, color: _darkBlue)),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              if (subtitle != null)
                Text(subtitle!, style: visaText(9, weight: FontWeight.w600, color: VisaColors.text)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < _labels.length; i++) ...[
                _darkNode(i),
                if (i < _labels.length - 1)
                  Expanded(child: _darkRail(i < step.index)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _darkRail(bool done) {
    return Container(
      height: 4,
      margin: const EdgeInsets.only(top: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2),
        gradient: done
            ? const LinearGradient(colors: [Color(0xFF3A8BD4), Color(0xFF4AA3E8)])
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x4DFFFFFF), Color(0x1FFFFFFF)],
              ),
      ),
    );
  }

  Widget _darkNode(int i) {
    final done = i < step.index;
    final current = i == step.index;
    final reached = done || current;
    return SizedBox(
      width: 44,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: LiquidGlass(
                  borderRadius: BorderRadius.circular(16),
                  color: const Color(0x00000000),
                  tint: reached
                      ? const RadialGradient(
                          center: Alignment(0, 0.3),
                          radius: 0.9,
                          colors: [Color(0xCC3A8BD4), Color(0x661E4F80)],
                        )
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0x26FFFFFF), Color(0x0DFFFFFF)],
                        ),
                  child: Center(
                    child: Icon(_icons[i],
                        size: 16, color: reached ? const Color(0xFFDCEBFA) : const Color(0xFFD8D3DA)),
                  ),
                ),
              ),
              if (done)
                Positioned(
                  right: -4,
                  top: -5,
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: const BoxDecoration(color: Color(0xFFE53950), shape: BoxShape.circle),
                    child: const Icon(Icons.check, size: 9, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(_labels[i],
                maxLines: 1,
                style: visaText(9.5, weight: current ? FontWeight.w600 : FontWeight.w500, color: _darkBlue)),
          ),
        ],
      ),
    );
  }
}
