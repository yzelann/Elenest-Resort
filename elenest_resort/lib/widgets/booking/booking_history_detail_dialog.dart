import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/payment_workflow.dart';
import '../../utils/constants.dart';

/// Full booking detail dialog for profile history and notification deep-links.
class BookingHistoryDetailDialog extends StatelessWidget {
  const BookingHistoryDetailDialog({super.key, required this.booking});

  final Map<String, dynamic> booking;

  static Future<void> show(BuildContext context, Map<String, dynamic> booking) {
    return showDialog<void>(
      context: context,
      builder: (_) => BookingHistoryDetailDialog(booking: booking),
    );
  }

  String _statusLabel(String? workflow, String? status) {
    if (workflow != null && workflow.isNotEmpty) {
      return PaymentWorkflow.workflowBadge(workflow);
    }
    switch (status?.toLowerCase()) {
      case 'confirmed':
        return 'CONFIRMED';
      case 'cancelled':
        return 'CANCELLED';
      default:
        return 'PENDING';
    }
  }

  String _formatCurrency(dynamic value) {
    final amount = value is num ? value.toDouble() : double.tryParse('$value');
    if (amount == null) return '—';
    return '₱${amount.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d, yyyy');
    final submittedFormat = DateFormat('MMM d, yyyy • h:mm a');

    final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
    final checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
    final created = DateTime.tryParse(
      booking['created_at'] as String? ?? booking['createdAt'] as String? ?? '',
    );
    final workflow = booking['workflow'] as String?;
    final status = booking['status'] as String?;

    return AlertDialog(
      title: Text(
        booking['room_name'] as String? ?? booking['roomName'] as String? ?? 'Booking',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailRow('Guest', booking['guest_name'] as String? ?? '—'),
            if (checkIn != null) _DetailRow('Check-in', dateFormat.format(checkIn)),
            if (checkOut != null) _DetailRow('Check-out', dateFormat.format(checkOut)),
            _DetailRow('Adults', '${booking['adults'] ?? 0}'),
            _DetailRow('Children', '${booking['children'] ?? 0}'),
            _DetailRow('Total', _formatCurrency(booking['total_price'])),
            if (booking['payment_method'] != null)
              _DetailRow('Payment', booking['payment_method'] as String),
            if (booking['payment_status'] != null)
              _DetailRow(
                'Payment status',
                PaymentWorkflow.statusLabel(booking['payment_status'] as String?),
              ),
            _DetailRow('Status', _statusLabel(workflow, status)),
            if (booking['guest_phone'] != null)
              _DetailRow('Phone', booking['guest_phone'] as String),
            if (booking['guest_email'] != null)
              _DetailRow('Email', booking['guest_email'] as String),
            if (booking['arrival_time'] != null)
              _DetailRow('Arrival', booking['arrival_time'] as String),
            if (booking['departure_time'] != null)
              _DetailRow('Departure', booking['departure_time'] as String),
            if (created != null)
              _DetailRow('Submitted', submittedFormat.format(created)),
            if (booking['verified_by'] != null)
              _DetailRow('Verified by', booking['verified_by'] as String),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, color: AppColors.dark),
            ),
          ),
        ],
      ),
    );
  }
}
