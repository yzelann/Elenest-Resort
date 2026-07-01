import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../../utils/constants.dart';

/// Rules agreement modal shown before a guest selects down payment.
class DownPaymentRulesDialog extends StatelessWidget {
  const DownPaymentRulesDialog({super.key});

  static Future<bool> show(BuildContext context) {
    final rootContext =
        AuthService.instance.navigatorKey.currentContext ?? context;

    return showDialog<bool>(
      context: rootContext,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (_) => const DownPaymentRulesDialog(),
    ).then((value) => value ?? false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Down payment rules',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Please read and agree before continuing with a down payment reservation.',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  height: 1.5,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 20),
              _ruleItem(
                '3-hour strict hold only',
                'your slot is held for 3 hours after admin verifies your payment.',
              ),
              const SizedBox(height: 12),
              _ruleItem(
                'Admin verification required',
                'your reservation is temporary until the owner confirms your receipt.',
              ),
              const SizedBox(height: 12),
              _ruleItem(
                'No arrival = auto cancel',
                'if you do not arrive within 3 hours, the booking is cancelled and the slot is released.',
              ),
              const SizedBox(height: 12),
              _ruleItem(
                'Temporary reservation only',
                'down payment does not guarantee a confirmed stay until you check in on time.',
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  FilledButton(
                    onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.pink,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      'I Agree',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.pink,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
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

  static Widget _ruleItem(String title, String description) {
    return RichText(
      text: TextSpan(
        style: GoogleFonts.poppins(fontSize: 14, height: 1.5, color: Colors.black87),
        children: [
          TextSpan(
            text: '$title — ',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: description),
        ],
      ),
    );
  }
}
