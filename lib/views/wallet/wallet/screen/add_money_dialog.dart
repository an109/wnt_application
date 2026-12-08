import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:flutter/services.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';

import '../../../../core/utils/storage/shared_preference.dart';
import '../../../../injection_container.dart' as di;
import 'wallet_topup_checkout_screen.dart';

class AddMoneyDialog extends StatefulWidget {
  final Function(double amount, String paymentMethod) onConfirm;

  const AddMoneyDialog({
    super.key, // Allow external key assignment
    required this.onConfirm,
  });

  @override
  State<AddMoneyDialog> createState() => _AddMoneyDialogState();
}

class _AddMoneyDialogState extends State<AddMoneyDialog> {
  // Use local TextEditingController without GlobalKey
  late final TextEditingController _amountController;
  String _selectedPaymentMethod = 'Razorpay';
  double? _selectedQuickAmount;

  final List<double> _quickAmounts = [500, 1000, 2000, 5000];

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose(); // Proper cleanup
    super.dispose();
  }

  void _onQuickAmountSelected(double amount) {
    setState(() {
      _selectedQuickAmount = amount;
      _amountController.text = amount.toString();
    });
  }

  void _onAmountChanged(String value) {
    setState(() {
      _selectedQuickAmount = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final amount = double.tryParse(_amountController.text) ?? 0;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.borderRadiusLarge),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: context.isDesktop ? 500 : double.infinity,
          maxHeight: context.hp(70),
        ),
        padding: context.responsivePadding,
        child: SingleChildScrollView(
          // 👈 Add this to make content scrollable
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Add money / Recharge',
                    style: TextStyle(
                      fontSize: context.titleLarge,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: GlassClose(size: context.w(30), child: const Icon(Icons.close)),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),

              SizedBox(height: context.gapLarge),

              // Amount Input
              Text(
                'Amount (₹ INR)',
                style: TextStyle(
                  fontSize: context.bodyMedium,
                  fontWeight: FontWeight.w500,
                ),
              ),

              SizedBox(height: context.gapSmall),

              TextField(
                controller: _amountController,
                onChanged: _onAmountChanged,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                decoration: InputDecoration(
                  hintText: 'e.g. 500',
                  prefixText: '₹ ',
                  prefixStyle: TextStyle(
                    fontSize: context.bodyLarge,
                    fontWeight: FontWeight.w600,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      context.borderRadiusMedium,
                    ),
                  ),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: context.gapMedium,
                    vertical: context.gapMedium,
                  ),
                ),
              ),

              SizedBox(height: context.gapMedium),

              // Quick Amount Buttons
              Wrap(
                spacing: context.gapSmall,
                runSpacing: context.gapSmall,
                children: _quickAmounts.map((amt) {
                  final isSelected = _selectedQuickAmount == amt;
                  return ChoiceChip(
                    key: ValueKey('quick_amount_$amt'),
                    label: Text('₹${amt.toInt()}'),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) _onQuickAmountSelected(amt);
                    },
                    selectedColor: Colors.red.shade50,
                    labelStyle: TextStyle(
                      color: context.tFg(isSelected ? Colors.red.shade700 : Colors.black87),
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  );
                }).toList(),
              ),

              SizedBox(height: context.gapLarge),

              // Payment Method
              Text(
                'Payment method',
                style: TextStyle(
                  fontSize: context.bodyMedium,
                  fontWeight: FontWeight.w500,
                ),
              ),

              SizedBox(height: context.gapSmall),

              _buildPaymentMethodCard(),

              SizedBox(height: context.gapMedium),

              Text(
                'Choose UPI, card, net banking or e-wallet on the next step.',
                style: TextStyle(
                  fontSize: context.bodySmall,
                  color: context.tFg(Colors.grey.shade600),
                ),
              ),

              SizedBox(height: context.gapXLarge),

              // Actions
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          vertical: context.gapMedium,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            context.borderRadiusMedium,
                          ),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: TextStyle(fontSize: context.bodyMedium),
                      ),
                    ),
                  ),

                  SizedBox(width: context.gapMedium),

                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: amount > 0 ? () => _pay(amount) : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.tBg(Colors.red.shade600),
                        foregroundColor: context.tFg(Colors.white),
                        padding: EdgeInsets.symmetric(
                          vertical: context.gapMedium,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            context.borderRadiusMedium,
                          ),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        'Pay ₹${amount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: context.bodyMedium,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // @override
  // Widget build(BuildContext context) {
  //   final amount = double.tryParse(_amountController.text) ?? 0;
  //
  //   return Dialog(
  //     shape: RoundedRectangleBorder(
  //       borderRadius: BorderRadius.circular(context.borderRadiusLarge),
  //     ),
  //     child: Container(
  //       constraints: BoxConstraints(
  //         maxWidth: context.isDesktop ? 500 : double.infinity,
  //         maxHeight: context.hp(70),
  //       ),
  //       padding: context.responsivePadding,
  //       child: Column(
  //         mainAxisSize: MainAxisSize.min,
  //         crossAxisAlignment: CrossAxisAlignment.start,
  //         children: [
  //           // Header
  //           Row(
  //             mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //             children: [
  //               Text(
  //                 'Add money / Recharge',
  //                 style: TextStyle(
  //                   fontSize: context.titleLarge,
  //                   fontWeight: FontWeight.bold,
  //                 ),
  //               ),
  //               IconButton(
  //                 onPressed: () => Navigator.pop(context),
  //                 icon: const Icon(Icons.close),
  //                 padding: EdgeInsets.zero,
  //                 constraints: const BoxConstraints(),
  //                 // No key needed for simple IconButton
  //               ),
  //             ],
  //           ),
  //
  //           SizedBox(height: context.gapLarge),
  //
  //           // Amount Input
  //           Text(
  //             'Amount (₹ INR)',
  //             style: TextStyle(
  //               fontSize: context.bodyMedium,
  //               fontWeight: FontWeight.w500,
  //             ),
  //           ),
  //
  //           SizedBox(height: context.gapSmall),
  //
  //           TextField(
  //             controller: _amountController,
  //             onChanged: _onAmountChanged,
  //             keyboardType: const TextInputType.numberWithOptions(decimal: true),
  //             inputFormatters: [
  //               FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
  //             ],
  //             decoration: InputDecoration(
  //               hintText: 'e.g. 500',
  //               prefixText: '₹ ',
  //               prefixStyle: TextStyle(
  //                 fontSize: context.bodyLarge,
  //                 fontWeight: FontWeight.w600,
  //               ),
  //               border: OutlineInputBorder(
  //                 borderRadius: BorderRadius.circular(context.borderRadiusMedium),
  //               ),
  //               contentPadding: EdgeInsets.symmetric(
  //                 horizontal: context.gapMedium,
  //                 vertical: context.gapMedium,
  //               ),
  //             ),
  //             // No key - TextField doesn't need GlobalKey unless form validation
  //           ),
  //
  //           SizedBox(height: context.gapMedium),
  //
  //           // Quick Amount Buttons - Use ValueKey for uniqueness
  //           Wrap(
  //             spacing: context.gapSmall,
  //             runSpacing: context.gapSmall,
  //             children: _quickAmounts.map((amt) {
  //               final isSelected = _selectedQuickAmount == amt;
  //               return ChoiceChip(
  //                 key: ValueKey('quick_amount_$amt'), // Unique key per amount
  //                 label: Text('₹${amt.toInt()}'),
  //                 selected: isSelected,
  //                 onSelected: (selected) {
  //                   if (selected) _onQuickAmountSelected(amt);
  //                 },
  //                 selectedColor: Colors.red.shade50,
  //                 labelStyle: TextStyle(
  //                   color: isSelected ? Colors.red.shade700 : Colors.black87,
  //                   fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
  //                 ),
  //               );
  //             }).toList(),
  //           ),
  //
  //           SizedBox(height: context.gapLarge),
  //
  //           // Payment Method
  //           Text(
  //             'Payment method',
  //             style: TextStyle(
  //               fontSize: context.bodyMedium,
  //               fontWeight: FontWeight.w500,
  //             ),
  //           ),
  //
  //           SizedBox(height: context.gapSmall),
  //
  //           _buildPaymentMethodCard(),
  //
  //           SizedBox(height: context.gapMedium),
  //
  //           Text(
  //             'You will be redirected to CCavenue\'s secure checkout (INR).',
  //             style: TextStyle(
  //               fontSize: context.bodySmall,
  //               color: Colors.grey.shade600,
  //             ),
  //           ),
  //
  //           SizedBox(height: context.gapXLarge),
  //
  //           // Actions
  //           Row(
  //             children: [
  //               Expanded(
  //                 child: OutlinedButton(
  //                   onPressed: () => Navigator.pop(context),
  //                   style: OutlinedButton.styleFrom(
  //                     padding: EdgeInsets.symmetric(vertical: context.gapMedium),
  //                     shape: RoundedRectangleBorder(
  //                       borderRadius: BorderRadius.circular(context.borderRadiusMedium),
  //                     ),
  //                   ),
  //                   child: Text(
  //                     'Cancel',
  //                     style: TextStyle(fontSize: context.bodyMedium),
  //                   ),
  //                 ),
  //               ),
  //
  //               SizedBox(width: context.gapMedium),
  //
  //               Expanded(
  //                 flex: 2,
  //                 child: ElevatedButton(
  //                   onPressed: amount > 0
  //                       ? () {
  //                     widget.onConfirm(amount, _selectedPaymentMethod);
  //                     Navigator.pop(context);
  //                   }
  //                       : null,
  //                   style: ElevatedButton.styleFrom(
  //                     backgroundColor: Colors.red.shade600,
  //                     foregroundColor: Colors.white,
  //                     padding: EdgeInsets.symmetric(vertical: context.gapMedium),
  //                     shape: RoundedRectangleBorder(
  //                       borderRadius: BorderRadius.circular(context.borderRadiusMedium),
  //                     ),
  //                     elevation: 0,
  //                   ),
  //                   child: Text(
  //                     'Pay ₹${amount.toStringAsFixed(2)}',
  //                     style: TextStyle(
  //                       fontSize: context.bodyMedium,
  //                       fontWeight: FontWeight.w600,
  //                     ),
  //                   ),
  //                 ),
  //               ),
  //             ],
  //           ),
  //         ],
  //       ),
  //     ),
  //   );
  // }

  void _snack(String message, {Color color = Colors.red}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: context.tBg(color),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Opens the full-screen wallet checkout. It pops `true` only once the
  /// wallet backend confirms the credit; then the parent's [onConfirm] runs
  /// (refreshes balance) and this dialog closes. Backing out of the checkout
  /// returns here so the amount can be changed.
  Future<void> _pay(double amount) async {
    if (!di.sl<PreferencesManager>().isLoggedIn()) {
      _snack('Please log in to add money to your wallet.');
      return;
    }

    final payable = double.parse(amount.toStringAsFixed(2));
    final credited = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => WalletTopUpCheckoutScreen(initialAmount: payable),
      ),
    );

    if (credited == true && mounted) {
      widget.onConfirm(payable, _selectedPaymentMethod);
      Navigator.pop(context);
    }
  }

  Widget _buildPaymentMethodCard() {
    return Container(
      key: const ValueKey('payment_method_card'), // Unique key for this card
      padding: EdgeInsets.all(context.w(12)),
      decoration: BoxDecoration(
        border: Border.all(color: context.tLine(Colors.red.shade200)),
        borderRadius: BorderRadius.circular(context.borderRadiusMedium),
        color: context.tBg(Colors.red.shade50),
      ),
      child: Row(
        children: [
          GlassCard(borderRadius: BorderRadius.circular(context.borderRadiusSmall), child: Container(
            padding: EdgeInsets.all(context.gapSmall),
            decoration: BoxDecoration(
              color: context.tBg(Colors.white),
              borderRadius: BorderRadius.circular(context.borderRadiusSmall),
            ),
            child: Icon(
              Icons.payment,
              color: context.tFg(Colors.red.shade600),
              size: context.iconMedium,
            ),
          )),
          SizedBox(width: context.gapMedium),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Continue',
                  style: TextStyle(
                    fontSize: context.bodyMedium,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'UPI, Card, Net Banking, Wallets (INR)',
                  style: TextStyle(
                    fontSize: context.bodySmall,
                    color: context.tFg(Colors.grey.shade600),
                  ),
                ),
              ],
            ),
          ),
          Radio<String>(
            value: 'Razorpay',
            groupValue: _selectedPaymentMethod,
            onChanged: (value) {
              if (value != null) {
                setState(() => _selectedPaymentMethod = value);
              }
            },
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
