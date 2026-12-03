import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wander_nova/core/resources/app_colours.dart';
import 'package:wander_nova/views/ScratchReward/scratch_reward_service.dart';

final _codePattern = RegExp(r'WN[A-Z0-9]{8}');

/// Asks for the code scratched on the QR page. Returns the reward when the code is claimed, or null when skipped.
Future<ScratchRewardData?> showScratchCodeSheet(BuildContext context) {
  return showModalBottomSheet<ScratchRewardData>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _ScratchCodeSheet(),
  );
}

class _ScratchCodeSheet extends StatefulWidget {
  const _ScratchCodeSheet();

  @override
  State<_ScratchCodeSheet> createState() => _ScratchCodeSheetState();
}

class _ScratchCodeSheetState extends State<_ScratchCodeSheet> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prefillFromClipboard();
  }

  /// The scratch page copies the code, so most people only need to tap Claim.
  Future<void> _prefillFromClipboard() async {
    try {
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      final match = _codePattern.firstMatch((clip?.text ?? '').toUpperCase());
      if (match != null && mounted && _controller.text.isEmpty) {
        setState(() => _controller.text = match.group(0)!);
      }
    } catch (_) {
      // No clipboard access: they type it.
    }
  }

  Future<void> _claim() async {
    final code = _controller.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _error = 'Enter your referral or scratch code.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await ScratchRewardService.redeem(code);
      if (mounted) Navigator.of(context).pop(data);
    } catch (message) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = message.toString();
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 20),
            const Text('🎁', style: TextStyle(fontSize: 36)),
            const SizedBox(height: 8),
            const Text(
              'Have a referral or unique code?',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enter the scratch code from our QR page, or a referral code from a friend, to unlock your bonus.',
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _controller,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              enabled: !_busy,
              maxLength: 12,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 3),
              decoration: InputDecoration(
                counterText: '',
                hintText: 'Referral or unique code',
                errorText: _error,
                filled: true,
                fillColor: AppColors.fieldFill,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
              onSubmitted: (_) => _claim(),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _busy ? null : _claim,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Text('Apply code', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: const Text('I don\'t have a code', style: TextStyle(color: AppColors.textSecondary)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
