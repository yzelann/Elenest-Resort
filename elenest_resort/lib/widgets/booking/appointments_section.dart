import 'dart:convert';
import 'dart:typed_data';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/payment_workflow.dart';
import '../../utils/constants.dart';
import '../payment/arrival_timer_banner.dart';

/// "Your appointments" panel — shows device bookings with full details.
class AppointmentsSection extends StatefulWidget {
  const AppointmentsSection({
    super.key,
    required this.bookings,
    required this.onDelete,
    this.scrollKey,
  });

  final List<Map<String, dynamic>> bookings;
  final Future<void> Function(String bookingId) onDelete;
  final Key? scrollKey;

  @override
  State<AppointmentsSection> createState() => _AppointmentsSectionState();
}

class _AppointmentsSectionState extends State<AppointmentsSection> {
  static const _mintBg = Color(0xFFE8F5E9);

  int _page = 0;
  final _expandedIds = <String>{};
  Timer? _holdTimer;

  @override
  void initState() {
    super.initState();
    _holdTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted &&
          widget.bookings.any(
            (b) =>
                PaymentWorkflow.shouldShowArrivalTimer(b) ||
                (PaymentWorkflow.isDownPayment(b) &&
                    ((b['workflow'] as String?) == 'pending_payment' ||
                        (b['workflow'] as String?) ==
                            'verified_by_receptionist')),
          )) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  int get _safePage {
    if (widget.bookings.isEmpty) return 0;
    return _page.clamp(0, widget.bookings.length - 1);
  }

  @override
  void didUpdateWidget(AppointmentsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bookings.isNotEmpty && _page >= widget.bookings.length) {
      _page = 0;
    }
  }

  String _statusLabel(String? workflow) {
    switch (workflow) {
      case 'confirmed':
      case 'checked_in':
      case 'checked_out':
        return 'CONFIRMED — FULLY PAID';
      case 'approved':
        return 'CONFIRMED — APPROVED';
      case 'verified_by_receptionist':
        return 'FOR APPROVAL';
      case 'pending_payment':
        return 'PENDING VERIFICATION';
      case 'payment_rejected':
        return 'REJECTED — HOLD ACTIVE';
      case 'pending':
        return 'PENDING';
      case 'cancelled':
        return 'CANCELLED';
      default:
        return (workflow ?? 'PENDING').toUpperCase();
    }
  }

  Color _statusColor(String? workflow) {
    switch (workflow) {
      case 'confirmed':
      case 'checked_in':
      case 'checked_out':
      case 'approved':
        return AppColors.green;
      case 'verified_by_receptionist':
        return const Color(0xFF1565C0);
      case 'pending_payment':
        return const Color(0xFFE65100);
      case 'payment_rejected':
        return Colors.orange.shade800;
      case 'cancelled':
        return Colors.red.shade700;
      default:
        return Colors.grey.shade700;
    }
  }

  Future<void> _confirmDelete(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete booking?'),
        content: const Text(
          'This removes the reservation from your appointments on this device.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) await widget.onDelete(id);
  }

  void _goToPage(int index) {
    if (widget.bookings.isEmpty) return;
    setState(() => _page = index.clamp(0, widget.bookings.length - 1));
  }

  String? _formatCurrency(num? value) {
    if (value == null) return null;
    return '₱${value.toStringAsFixed(0)}';
  }

  Uint8List? _proofBytes(Map<String, dynamic> booking) {
    final encoded = booking['proof_base64'] as String?;
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  bool _proofIsImage(String? fileName) {
    final name = fileName?.toLowerCase() ?? '';
    return name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png') ||
        name.endsWith('.webp');
  }

  String _str(Map<String, dynamic> booking, String key, [String fallback = '—']) {
    final value = booking[key];
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  DateTime? _parseDate(Map<String, dynamic> booking, String key) {
    final raw = booking[key];
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    return DateTime.tryParse(raw.toString());
  }

  Widget _proofPreview(Map<String, dynamic> booking) {
    final fileName = booking['proof_file_name'] as String?;
    final bytes = _proofBytes(booking);
    if (fileName == null && bytes == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PROOF OF PAYMENT',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF757575)),
        ),
        const SizedBox(height: 8),
        if (fileName != null)
          Text(fileName, style: const TextStyle(fontSize: 13, color: Colors.black87)),
        if (bytes != null) ...[
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE0E0E0)),
            ),
            clipBehavior: Clip.antiAlias,
            child: _proofIsImage(fileName)
                ? Image.memory(bytes, height: 160, width: double.infinity, fit: BoxFit.contain)
                : const Padding(
                    padding: EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(Icons.picture_as_pdf, color: Colors.red),
                        SizedBox(width: 8),
                        Text('PDF receipt attached'),
                      ],
                    ),
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> b) {
    final id = _str(b, 'id', '0');
    final workflow = b['workflow'] as String?;
    final checkIn = _parseDate(b, 'check_in');
    final checkOut = _parseDate(b, 'check_out');
    final created = _parseDate(b, 'created_at');
    final expanded = _expandedIds.contains(id);
    final statusColor = _statusColor(workflow);
    final displayDate = DateFormat('EEE, d MMM yyyy');
    final submittedFormat = DateFormat('d MMM yyyy, HH:mm');
    final hasProof = b['proof_file_name'] != null || b['proof_base64'] != null;

    return Material(
      color: Colors.white,
      elevation: 1,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: statusColor, width: 4),
            left: BorderSide(color: AppColors.green.withValues(alpha: 0.25)),
            right: BorderSide(color: AppColors.green.withValues(alpha: 0.25)),
            bottom: BorderSide(color: AppColors.green.withValues(alpha: 0.25)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 0),
              child: Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _statusLabel(workflow),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => _confirmDelete(id),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text('Delete', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ArrivalTimerBanner(booking: b),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Text(
                _str(b, 'guest_name', 'Guest'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black),
              ),
            ),
            const SizedBox(height: 14),
            _cardRow('BOOKING DATE', checkIn != null ? displayDate.format(checkIn) : '—'),
            _cardRow(
              'STAY DATES',
              checkIn != null && checkOut != null
                  ? '${displayDate.format(checkIn)} — ${displayDate.format(checkOut)}'
                  : '—',
            ),
            _cardRow('ROOM TYPE', _str(b, 'room_name')),
            _cardRow('PAYMENT', _str(b, 'payment_method', _str(b, 'payment_type', '—'))),
            if (b['pay_now_amount'] != null)
              _cardRow('PAY NOW', _formatCurrency(b['pay_now_amount'] as num?) ?? '—'),
            if (b['payment_status'] != null)
              _cardRow(
                'PAYMENT STATUS',
                PaymentWorkflow.statusLabel(b['payment_status'] as String?),
              ),
            _cardRow('PHONE', _str(b, 'guest_phone')),
            _cardRow('EMAIL', _str(b, 'guest_email')),
            if (hasProof) _cardRow('RECEIPT', _str(b, 'proof_file_name', 'Uploaded')),
            if (created != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'Submitted ${submittedFormat.format(created)}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF9E9E9E)),
                ),
              ),
            if (expanded) ...[
              const Divider(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _cardRow('ADULTS', _str(b, 'adults', '0')),
                    _cardRow('CHILDREN', _str(b, 'children', '0')),
                    _cardRow('TOTAL', _formatCurrency(b['total_price'] as num?) ?? '—'),
                    if (b['arrival_time'] != null) _cardRow('ARRIVAL', _str(b, 'arrival_time')),
                    if (b['departure_time'] != null) _cardRow('DEPARTURE', _str(b, 'departure_time')),
                    if (hasProof) ...[
                      const SizedBox(height: 12),
                      _proofPreview(b),
                    ],
                  ],
                ),
              ),
            ],
            InkWell(
              onTap: () => setState(() {
                if (expanded) {
                  _expandedIds.remove(id);
                } else {
                  _expandedIds.add(id);
                }
              }),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(vertical: 14),
                color: const Color(0xFFF5FBF5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      expanded ? 'Hide receipt & details' : 'View receipt & details',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.green,
                      ),
                    ),
                    Icon(
                      expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      color: AppColors.green,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF888888),
                letterSpacing: 0.3,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: highlight ? 16 : 14,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                color: highlight ? Colors.orange.shade800 : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = _safePage;

    return Container(
      key: widget.scrollKey,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
      decoration: BoxDecoration(
        color: _mintBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.green.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Your appointments',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.black),
          ),
          const SizedBox(height: 6),
          const Text(
            'Your reservations on this device.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xFF616161)),
          ),
          const SizedBox(height: 20),
          if (widget.bookings.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.green.withValues(alpha: 0.25)),
              ),
              child: const Text(
                'No appointments yet.\nComplete a booking above to see it here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF757575), fontSize: 14, height: 1.5),
              ),
            )
          else ...[
            if (widget.bookings.length > 1) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _NavArrow(
                    enabled: page > 0,
                    icon: Icons.chevron_left,
                    onTap: () => _goToPage(page - 1),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      '${page + 1} / ${widget.bookings.length}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.pink,
                      ),
                    ),
                  ),
                  _NavArrow(
                    enabled: page < widget.bookings.length - 1,
                    icon: Icons.chevron_right,
                    onTap: () => _goToPage(page + 1),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            _buildBookingCard(widget.bookings[page]),
          ],
        ],
      ),
    );
  }
}

class _NavArrow extends StatelessWidget {
  const _NavArrow({
    required this.enabled,
    required this.icon,
    required this.onTap,
  });

  final bool enabled;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: enabled ? AppColors.pink : AppColors.pink.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}
