import 'package:flutter/material.dart';

import '../core/error/api_error.dart';
import '../core/resources/app_palette.dart';

enum AppSnackType { error, success, info, warning }

/// One floating, rounded snackbar style for the whole app, with colours
/// tuned for both the light theme and the glass-black dark theme.
class AppSnackBar {
  AppSnackBar._();

  static void error(BuildContext context, String message) =>
      show(context, message, type: AppSnackType.error);

  static void success(BuildContext context, String message) =>
      show(context, message, type: AppSnackType.success);

  static void info(BuildContext context, String message) =>
      show(context, message, type: AppSnackType.info);

  static void warning(BuildContext context, String message) =>
      show(context, message, type: AppSnackType.warning);

  /// Shows the readable message for any error: the server's own text for
  /// API errors, never Dio's developer text.
  static void fromError(BuildContext context, Object? error, {String? fallback}) =>
      show(
        context,
        fallback == null
            ? ApiError.message(error)
            : ApiError.message(error, fallback: fallback),
        type: AppSnackType.error,
      );

  static void show(
    BuildContext context,
    String message, {
    AppSnackType type = AppSnackType.info,
    Duration duration = const Duration(seconds: 4),
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    message = ApiError.sanitize(message);
    final colors = _SnackColors.of(type, dark: context.isDarkMode);

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          elevation: 0,
          backgroundColor: Colors.transparent,
          padding: EdgeInsets.zero,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          duration: duration,
          content: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: context.isDarkMode ? 0.5 : 0.15),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(colors.icon, color: colors.accent, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    message,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: messenger.hideCurrentSnackBar,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(Icons.close_rounded, size: 18, color: colors.text.withValues(alpha: 0.7)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }
}

class _SnackColors {
  const _SnackColors({
    required this.background,
    required this.border,
    required this.text,
    required this.accent,
    required this.icon,
  });

  final Color background;
  final Color border;
  final Color text;
  final Color accent;
  final IconData icon;

  static _SnackColors of(AppSnackType type, {required bool dark}) {
    switch (type) {
      case AppSnackType.error:
        return dark
            ? const _SnackColors(
                background: Color(0xFF2B1316),
                border: Color(0x66FF6B6B),
                text: Color(0xFFFFE1E1),
                accent: Color(0xFFFF7A7A),
                icon: Icons.error_outline_rounded,
              )
            : const _SnackColors(
                background: Color(0xFFFFF1F1),
                border: Color(0xFFF5B5B5),
                text: Color(0xFF7A1C1C),
                accent: Color(0xFFD93025),
                icon: Icons.error_outline_rounded,
              );
      case AppSnackType.success:
        return dark
            ? const _SnackColors(
                background: Color(0xFF0F2419),
                border: Color(0x664ADE80),
                text: Color(0xFFD9F7E5),
                accent: Color(0xFF4ADE80),
                icon: Icons.check_circle_outline_rounded,
              )
            : const _SnackColors(
                background: Color(0xFFEEFBF3),
                border: Color(0xFFA7E3BF),
                text: Color(0xFF14532D),
                accent: Color(0xFF16A34A),
                icon: Icons.check_circle_outline_rounded,
              );
      case AppSnackType.warning:
        return dark
            ? const _SnackColors(
                background: Color(0xFF2A1F0D),
                border: Color(0x66FBBF24),
                text: Color(0xFFFFF0CC),
                accent: Color(0xFFFBBF24),
                icon: Icons.warning_amber_rounded,
              )
            : const _SnackColors(
                background: Color(0xFFFFF8E6),
                border: Color(0xFFF5D58A),
                text: Color(0xFF713F12),
                accent: Color(0xFFD97706),
                icon: Icons.warning_amber_rounded,
              );
      case AppSnackType.info:
        return dark
            ? const _SnackColors(
                background: Color(0xFF0E1C2E),
                border: Color(0x6638BDF8),
                text: Color(0xFFDCEFFF),
                accent: Color(0xFF38BDF8),
                icon: Icons.info_outline_rounded,
              )
            : const _SnackColors(
                background: Color(0xFFEFF7FF),
                border: Color(0xFFB3D7F5),
                text: Color(0xFF0C3A63),
                accent: Color(0xFF0284C7),
                icon: Icons.info_outline_rounded,
              );
    }
  }
}
