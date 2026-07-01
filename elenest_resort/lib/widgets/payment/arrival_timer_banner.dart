import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/payment_workflow.dart';
import '../../services/api_service.dart';

/// Prominent 3-hour down-payment arrival countdown.
class ArrivalTimerBanner extends StatelessWidget {
  const ArrivalTimerBanner({
    super.key,
    required this.booking,
    this.compact = false,
  });

  final Map<String, dynamic> booking;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (!PaymentWorkflow.isDownPayment(booking)) {
      return const SizedBox.shrink();
    }

    final live = PaymentWorkflow.shouldShowArrivalTimer(booking);
    final workflow = booking['workflow'] as String? ?? '';
    final pendingApproval = workflow == PaymentWorkflow.pendingPayment ||
        workflow == PaymentWorkflow.verifiedByReceptionist;

    if (!live && !pendingApproval) {
      return const SizedBox.shrink();
    }

    final countdown = live
        ? ApiService.instance.holdCountdown(booking)
        : null;
    final expired = countdown == 'Expired';

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: compact ? 10 : 14),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 16,
        vertical: compact ? 10 : 14,
      ),
      decoration: BoxDecoration(
        color: expired ? Colors.red.shade50 : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: expired ? Colors.red.shade300 : Colors.orange.shade300,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.timer_outlined,
            color: expired ? Colors.red.shade700 : Colors.orange.shade800,
            size: compact ? 22 : 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  live ? '3-HOUR ARRIVAL TIMER' : 'DOWN PAYMENT — 3-HOUR TIMER',
                  style: GoogleFonts.poppins(
                    fontSize: compact ? 10 : 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: expired ? Colors.red.shade800 : Colors.orange.shade900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  live
                      ? (expired
                          ? 'Time expired — booking will be cancelled'
                          : 'Guest must arrive within this time or booking is auto-cancelled')
                      : 'Timer starts after payment is approved',
                  style: GoogleFonts.poppins(
                    fontSize: compact ? 11 : 12,
                    color: expired ? Colors.red.shade700 : Colors.orange.shade900,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (countdown != null) ...[
            const SizedBox(width: 12),
            Text(
              countdown,
              style: GoogleFonts.poppins(
                fontSize: compact ? 20 : 26,
                fontWeight: FontWeight.w800,
                color: expired ? Colors.red.shade700 : Colors.orange.shade800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
