import 'package:flutter/material.dart';

import '../../core/utils/auth_errors.dart';
import '../../utils/constants.dart';

enum ResortAlertType { success, error, warning, info }

/// SweetAlert-style modal alerts for the resort app (all platforms).
class ResortAlert {
  ResortAlert._();

  static Future<void> show(
    BuildContext context, {
    required ResortAlertType type,
    required String title,
    required String message,
    String confirmLabel = 'OK',
  }) {
    final colors = _palette(type);

    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: colors.background,
                shape: BoxShape.circle,
              ),
              child: Icon(colors.icon, size: 36, color: colors.foreground),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: colors.button,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                confirmLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> showLoginFailed(BuildContext context) => show(
        context,
        type: ResortAlertType.error,
        title: 'Login Failed',
        message: 'Incorrect password. Please try again.',
      );

  static Future<void> showAccountNotFound(BuildContext context) => show(
        context,
        type: ResortAlertType.error,
        title: 'Account Not Found',
        message: 'The username or email you entered does not exist.',
      );

  static Future<void> showMissingFields(BuildContext context) => show(
        context,
        type: ResortAlertType.warning,
        title: 'Missing Information',
        message: 'Please fill out all required fields.',
      );

  static Future<void> showAccessDenied(BuildContext context, {String? message}) =>
      show(
        context,
        type: ResortAlertType.error,
        title: 'Access Denied',
        message: message ??
            'You do not have permission to access this page.',
      );

  static Future<void> showSystemError(BuildContext context) => show(
        context,
        type: ResortAlertType.error,
        title: 'System Error',
        message: 'Something went wrong. Please try again later.',
      );

  static Future<void> showAuthError(BuildContext context, Object error) {
    final alert = resolveAuthAlert(error);
    return show(
      context,
      type: _fromAuthKind(alert.kind),
      title: alert.title,
      message: alert.message,
    );
  }

  static ResortAlertType _fromAuthKind(AuthAlertKind kind) {
    switch (kind) {
      case AuthAlertKind.success:
        return ResortAlertType.success;
      case AuthAlertKind.error:
        return ResortAlertType.error;
      case AuthAlertKind.warning:
        return ResortAlertType.warning;
      case AuthAlertKind.info:
        return ResortAlertType.info;
    }
  }

  static _AlertPalette _palette(ResortAlertType type) {
    switch (type) {
      case ResortAlertType.success:
        return const _AlertPalette(
          background: Color(0xFFE8F5E9),
          foreground: AppColors.green,
          icon: Icons.check_circle_outline,
          button: AppColors.green,
        );
      case ResortAlertType.error:
        return const _AlertPalette(
          background: Color(0xFFFFEBEE),
          foreground: Color(0xFFC62828),
          icon: Icons.error_outline,
          button: Color(0xFFC62828),
        );
      case ResortAlertType.warning:
        return const _AlertPalette(
          background: Color(0xFFFFF3E0),
          foreground: Color(0xFFED6C02),
          icon: Icons.warning_amber_rounded,
          button: Color(0xFFED6C02),
        );
      case ResortAlertType.info:
        return const _AlertPalette(
          background: Color(0xFFE1F5FE),
          foreground: Color(0xFF0288D1),
          icon: Icons.info_outline,
          button: Color(0xFF0288D1),
        );
    }
  }
}

class _AlertPalette {
  const _AlertPalette({
    required this.background,
    required this.foreground,
    required this.icon,
    required this.button,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final Color button;
}
