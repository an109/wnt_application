import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wander_nova/UI_helper/responsive_layout.dart';
import 'package:wander_nova/core/resources/app_colours.dart';

import '../../../common_widgets/country_flag_image.dart';
import '../../../newUIWidgets/FooterImage.dart';

import 'package:wander_nova/core/resources/app_palette.dart';
/// Dial codes offered by the phone field on the auth screens.
class AuthDial {
  const AuthDial(this.isoCode, this.code, this.country, {this.flag});

  final String isoCode;
  final String code;
  final String country;
  final String? flag;

  static const india = AuthDial('in', '+91', 'India', flag: '🇮🇳');

  static const all = <AuthDial>[india];

  static bool get isPickable => all.length > 1;
}

/// The white page every auth screen sits on: optional back arrow, scrolling
/// body, and the "Thank you for choosing Wander Nova" strip pinned to the end.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.children,
    this.onBack,
    this.showBadge = true,
  });

  final List<Widget> children;
  final VoidCallback? onBack;
  final bool showBadge;

  @override
  Widget build(BuildContext context) {
    // The badge sits at the foot of the page, so the Scaffold's keyboard
    // inset would otherwise carry it up the screen with the keyboard. Drop
    // it while typing instead: it belongs at the bottom or nowhere.
    final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: context.tPage(Colors.white),
      body: SafeArea(
        child: Column(                          // 👈 NEW
          children: [
            Expanded(                           // 👈 NEW
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      // Top-aligned, not centred: every screen in the design
                      // starts at the top, with the badge pinned below.
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: context.isMobile ? double.infinity : 460,
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: context.w(20)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(height: context.w(8)),
                                if (onBack != null)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: IconButton(
                                      onPressed: onBack,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      icon: Icon(
                                        Icons.arrow_back,
                                        size: context.w(22),
                                        color: context.tFg(AppColors.authInk),
                                      ),
                                    ),
                                  ),
                                ...children,
                                SizedBox(height: context.w(28)),
                                // 👇 footer lines REMOVED from here
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (showBadge && !isKeyboardOpen)
              Padding(
                padding: EdgeInsets.only(bottom: context.w(2)),
                child: const AuthFooterBadge(),
              ),
          ],
        ),
      ),
    );
  }
}


TextStyle authDisplayStyle(BuildContext context, {double size = 20}) {
  return GoogleFonts.merienda(
    fontSize: context.fs(size),
    fontWeight: FontWeight.w700,
    color: context.tFg(AppColors.authInk),
    height: 1,
  );
}

/// Notched outline field shared by every auth screen — white fill, hairline
/// border, and a small uppercase label sitting in the border gap.
InputDecoration authFieldDecoration(
  BuildContext context, {
  String? label,
  String? hintText,
  IconData? icon,
  Widget? suffix,
  bool hasError = false,
}) {
  final labelStyle = TextStyle(
    fontSize: context.fs(8),
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
    color: context.tFg(AppColors.subhead),
  );

  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(context.w(8)),
        borderSide: BorderSide(color: color, width: 0.8),
      );

  final idle = hasError ? AppColors.OrangeColor : AppColors.authFieldBorder;

  return InputDecoration(
    labelText: label,
    hintText: hintText,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    labelStyle: labelStyle,
    floatingLabelStyle: labelStyle,
    hintStyle: TextStyle(
      fontSize: context.fs(10),
      fontWeight: FontWeight.w600,
      color: context.tFg(AppColors.authHint),
    ),
    filled: true,
    fillColor: context.tBg(Colors.white),
    prefixIcon: icon == null
        ? null
        : Padding(
            padding: EdgeInsets.only(left: context.w(14), right: context.w(10)),
            child: Icon(icon, size: context.w(18), color: context.tFg(AppColors.authFieldIcon)),
          ),
    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    suffixIcon: suffix,
    contentPadding: EdgeInsets.only(
      left: icon == null ? context.w(16) : 0,
      right: context.w(16),
      top: context.w(14),
      bottom: context.w(14),
    ),
    border: border(idle, 1),
    enabledBorder: border(idle, 1),
    focusedBorder: border(hasError ? AppColors.OrangeColor : AppColors.AppBlue, 1.4),
    errorBorder: border(AppColors.OrangeColor, 1),
    focusedErrorBorder: border(AppColors.OrangeColor, 1.4),
  );
}

/// Full-width orange action button used for LOGIN OR SIGNUP, VERIFY CODE, …
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: context.w(48),
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: context.tBg(AppColors.OrangeColor),
          disabledBackgroundColor: AppColors.OrangeColor.withOpacity(0.55),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.w(12)),
          ),
        ),
        child: isLoading
            ? SizedBox(
                height: context.w(18),
                width: context.w(18),
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: TextStyle(
                  fontSize: context.fs(13),
                  fontWeight: FontWeight.w600,
                  // letterSpacing: 0.4,
                  color: context.tFg(Colors.white),
                ),
              ),
      ),
    );
  }
}

/// Hairline rule with a caption in the middle: "Or Login/Signup with".
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Container(height: 1, color: context.tBg(AppColors.authFieldBorder)),
    );

    return Row(
      children: [
        line,
        Padding(
          padding: EdgeInsets.symmetric(horizontal: context.w(14)),
          child: Text(
            label,
            style: TextStyle(
              fontSize: context.fs(12),
              fontWeight: FontWeight.w600,
              color: context.tFg(AppColors.authHint),
            ),
          ),
        ),
        line,
      ],
    );
  }
}

/// Google / Apple row — plain glyphs on white, as in the designs.
class AuthSocialRow extends StatelessWidget {
  const AuthSocialRow({
    super.key,
    required this.onGoogle,
    required this.onApple,
    this.isGoogleLoading = false,
    this.isAppleLoading = false,
    this.showApple = true,
  });

  final VoidCallback? onGoogle;
  final VoidCallback? onApple;
  final bool isGoogleLoading;
  final bool isAppleLoading;
  final bool showApple;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _AuthSocialButton(
          onTap: onGoogle,
          isLoading: isGoogleLoading,
          child: Image.asset(
            // 'assets/images/google2.webp',
            'assets/images/google3.png',
            height: context.w(28),
            fit: BoxFit.contain,
          ),
        ),
        if (showApple) ...[
          SizedBox(width: context.w(28)),
          _AuthSocialButton(
            onTap: onApple,
            isLoading: isAppleLoading,
            child: Icon(
              Icons.apple,
              size: context.w(32),
              color: context.tFg(AppColors.black),
            ),
          ),
        ],
      ],
    );
  }
}

class _AuthSocialButton extends StatelessWidget {
  const _AuthSocialButton({
    required this.child,
    required this.onTap,
    required this.isLoading,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isLoading ? null : onTap,
      child: SizedBox(
        width: context.w(52),
        height: context.w(52),
        child: Center(
          child: isLoading
              ? SizedBox(
                  width: context.w(22),
                  height: context.w(22),
                  child: const CircularProgressIndicator(strokeWidth: 2),
                )
              : child,
        ),
      ),
    );
  }
}

/// Country code box + phone number field, split exactly as in the designs.
class AuthPhoneRow extends StatelessWidget {
  const AuthPhoneRow({
    super.key,
    required this.dial,
    required this.controller,
    required this.onDialTap,
    this.hintText = '9999999999',
    this.hasError = false,
    this.onChanged,
  });

  final AuthDial dial;
  final TextEditingController controller;
  final VoidCallback onDialTap;
  final String hintText;
  final bool hasError;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: AuthDial.isPickable ? onDialTap : null,
          child: Container(
            height: context.w(48),
            padding: EdgeInsets.symmetric(horizontal: context.w(8)),
            decoration: BoxDecoration(
              color: context.tBg(Colors.white),
              borderRadius: BorderRadius.circular(context.w(8)),
              border: Border.all(color: context.tLine(AppColors.authFieldBorder)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CountryFlagImage(
                  isoCode: dial.isoCode,
                  width: context.w(24),
                  height: context.w(16),
                  borderRadius: context.w(2),
                  fallbackFlag: dial.flag,
                ),
                SizedBox(width: context.w(6)),
                Text(
                  dial.code,
                  style: TextStyle(
                    fontSize: context.fs(11),
                    fontWeight: FontWeight.w600,
                    color: context.tFg(AppColors.authInk),
                  ),
                ),
                if (AuthDial.isPickable)
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: context.w(20),
                    color: context.tFg(AppColors.authFieldIcon),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(width: context.w(10)),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.phone,
            cursorColor: AppColors.AppBlue,
            onChanged: onChanged,
            style: TextStyle(
              fontSize: context.fs(14.5),
              fontWeight: FontWeight.w500,
              color: context.tFg(AppColors.authInk),
            ),
            decoration: authFieldDecoration(
              context,
              hintText: hintText,
              hasError: hasError,
            ),
          ),
        ),
      ],
    );
  }
}

/// Bottom sheet listing the dial codes.
Future<AuthDial?> showAuthDialPicker(BuildContext context) {
  FocusScope.of(context).unfocus();

  return showModalBottomSheet<AuthDial>(
    context: context,
    backgroundColor: context.tBg(Colors.white),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(context.w(20))),
    ),
    builder: (sheetContext) {
      // A list, not a Column: eight rows are taller than the sheet's own
      // max height on shorter devices, which overflowed instead of scrolling.
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: AuthDial.all.map((dial) {
            return ListTile(
              onTap: () => Navigator.of(sheetContext).pop(dial),
              leading: CountryFlagImage(
                isoCode: dial.isoCode,
                width: context.w(30),
                height: context.w(20),
                borderRadius: context.w(3),
                fallbackFlag: dial.flag,
              ),
              title: Text(
                dial.country,
                style: TextStyle(
                  fontSize: context.fs(14.5),
                  fontWeight: FontWeight.w500,
                  color: context.tFg(AppColors.authInk),
                ),
              ),
              trailing: Text(
                dial.code,
                style: TextStyle(
                  fontSize: context.fs(14.5),
                  fontWeight: FontWeight.w600,
                  color: context.tFg(AppColors.authSubtle),
                ),
              ),
            );
          }).toList(),
        ),
      );
    },
  );
}
