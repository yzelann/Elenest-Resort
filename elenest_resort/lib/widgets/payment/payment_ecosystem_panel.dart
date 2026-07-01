import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../models/payment_workflow.dart';
import '../../services/api_service.dart';
import '../../services/realtime_sync_service.dart';
import '../../utils/constants.dart';
import 'arrival_timer_banner.dart';

double _parseAmount(dynamic value, {double fallback = 0}) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return double.tryParse(value.toString()) ?? fallback;
}

enum PaymentPanelRole { receptionist, manager, admin }

/// Real-time payment receipt queue shared across Admin, Manager, and Receptionist.
class PaymentEcosystemPanel extends StatefulWidget {
  const PaymentEcosystemPanel({
    super.key,
    required this.role,
    this.onDataChanged,
    this.compact = false,
  });

  final PaymentPanelRole role;
  final VoidCallback? onDataChanged;
  final bool compact;

  @override
  State<PaymentEcosystemPanel> createState() => _PaymentEcosystemPanelState();
}

class _PaymentEcosystemPanelState extends State<PaymentEcosystemPanel> {
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _activeArrivalHolds = [];
  bool _loading = true;
  String? _loadError;
  String? _actingBookingId;
  StreamSubscription<void>? _realtimeSub;
  Timer? _countdownTimer;
  static final _dateFormat = DateFormat('d MMM yyyy, HH:mm');

  bool get _hasLiveTimers =>
      _activeArrivalHolds.any(PaymentWorkflow.shouldShowArrivalTimer) ||
      _bookings.any(PaymentWorkflow.shouldShowArrivalTimer);

  @override
  void initState() {
    super.initState();
    _load();
    _realtimeSub = RealtimeSyncService.instance.subscribeReservations(_load);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _hasLiveTimers) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loadError = null);
    final api = ApiService.instance;
    try {
      final bookings = switch (widget.role) {
        PaymentPanelRole.receptionist => await api.getReceptionistPaymentQueue(),
        PaymentPanelRole.manager => await api.getManagerPaymentApprovalQueue(),
        PaymentPanelRole.admin => await api.getAdminPaymentQueue(),
      };
      final activeHolds = await api.getActivePaymentHolds();
      if (mounted) {
        setState(() {
          _bookings = bookings;
          _activeArrivalHolds = activeHolds;
          _loading = false;
          _loadError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _bookings = [];
          _activeArrivalHolds = [];
          _loading = false;
          _loadError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  String _bookingId(Map<String, dynamic> booking) =>
      booking['id']?.toString() ?? '';

  Future<void> _run(
    Map<String, dynamic> booking,
    Future<void> Function() action,
    String message,
  ) async {
    final bookingId = _bookingId(booking);
    if (bookingId.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Action failed: missing booking id')),
      );
      return;
    }
    if (_actingBookingId != null) return;

    setState(() => _actingBookingId = bookingId);
    try {
      await action();
      widget.onDataChanged?.call();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Action failed: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _actingBookingId = null);
    }
  }

  String _title() => switch (widget.role) {
        PaymentPanelRole.receptionist => 'Payment verification',
        PaymentPanelRole.manager => 'Payment approval',
        PaymentPanelRole.admin => 'Payment management — live queue',
      };

  String _subtitle() => switch (widget.role) {
        PaymentPanelRole.receptionist =>
          'Verify customer receipts first. Approved receipts move to Manager and Admin for final approval.',
        PaymentPanelRole.manager =>
          'Receipts verified by reception appear here. You can approve, reject, or send back for re-verification.',
        PaymentPanelRole.admin =>
          'All pending and reception-verified receipts sync here in real time across the ecosystem.',
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(widget.compact ? 16 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFC8E6C9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title(),
                      style: GoogleFonts.poppins(
                        fontSize: widget.compact ? 18 : 20,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF2E7D32),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _subtitle(),
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusChip(
                label: '${_bookings.length} active',
                background: const Color(0xFFFFF3CD),
                foreground: const Color(0xFF856404),
              ),
              const SizedBox(width: 8),
              TextButton(onPressed: _load, child: const Text('Refresh')),
            ],
          ),
          const SizedBox(height: 20),
          if (!_loading && _loadError == null) ...[
            if (_activeArrivalHolds.isNotEmpty) ...[
              Text(
                'Live 3-hour arrival timers',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.orange.shade900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Down-payment guests must check in before the timer ends or the booking is cancelled.',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 12),
              for (final hold in _activeArrivalHolds) ...[
                _ActiveHoldCard(booking: hold, dateFormat: _dateFormat),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 12),
            ],
          ],
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_loadError != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Could not load payment queue.',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _loadError!,
                  style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 8),
                Text(
                  'Run supabase/fix_bookings_payment_queue.sql in Supabase SQL Editor, '
                  'then sign in again as Admin and tap Refresh.',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            )
          else if (_bookings.isEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No payment receipts in this queue.',
                  style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 8),
                Text(
                  'After a customer submits a booking with a receipt, it appears here automatically. '
                  'Make sure the customer is signed in when submitting, and you are signed in as staff.',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade500),
                ),
              ],
            )
          else
            for (final booking in _bookings) ...[
              _ReceiptCard(
                booking: booking,
                role: widget.role,
                dateFormat: _dateFormat,
                busy: _actingBookingId == _bookingId(booking),
                onVerify: () => _run(
                  booking,
                  () => ApiService.instance.verifyPaymentByReceptionist(
                    _bookingId(booking),
                  ),
                  'Receipt verified — sent for Manager/Admin approval',
                ),
                onApprove: () => _run(
                  booking,
                  () => ApiService.instance.approvePaymentFinal(
                    _bookingId(booking),
                  ),
                  'Payment approved — booking confirmed',
                ),
                onReject: () => _run(
                  booking,
                  () => ApiService.instance.rejectPayment(
                    _bookingId(booking),
                  ),
                  ApiService.instance.holdCountdown(booking) != 'Expired' &&
                      PaymentWorkflow.isDownPayment(booking)
                      ? 'Payment rejected — slot held until timer expires'
                      : 'Payment rejected — slot released',
                ),
                onReVerify: () => _run(
                  booking,
                  () => ApiService.instance.requestPaymentReVerification(
                    _bookingId(booking),
                  ),
                  'Sent back to reception for re-verification',
                ),
              ),
              const SizedBox(height: 16),
            ],
        ],
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({
    required this.booking,
    required this.role,
    required this.dateFormat,
    this.busy = false,
    this.onVerify,
    this.onApprove,
    this.onReject,
    this.onReVerify,
  });

  final Map<String, dynamic> booking;
  final PaymentPanelRole role;
  final DateFormat dateFormat;
  final bool busy;
  final VoidCallback? onVerify;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onReVerify;

  @override
  Widget build(BuildContext context) {
    final workflow = booking['workflow'] as String? ?? '';
    final total = _parseAmount(booking['total_price']);
    final paid = _parseAmount(booking['pay_now_amount'], fallback: total);
    final isDown = PaymentWorkflow.isDownPayment(booking);
    final proofBase64 = booking['proof_base64'] as String?;
    Uint8List? proofBytes;
    if (proofBase64 != null && proofBase64.isNotEmpty) {
      try {
        proofBytes = base64Decode(proofBase64);
      } catch (_) {}
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F9F0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD4E2D4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ArrivalTimerBanner(booking: booking, compact: true),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusChip(
                label: PaymentWorkflow.workflowBadge(workflow),
                background: const Color(0xFFFFF3CD),
                foreground: const Color(0xFF856404),
              ),
              _StatusChip(
                label: ApiService.instance.paymentStatusLabel(booking).toUpperCase(),
                background: const Color(0xFFE3F2FD),
                foreground: const Color(0xFF1565C0),
              ),
              if (isDown)
                const _StatusChip(
                  label: 'DOWN PAYMENT',
                  background: Color(0xFFFCE4D6),
                  foreground: Color(0xFFBF8040),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            booking['guest_name'] as String? ?? 'Guest',
            style: GoogleFonts.playfairDisplay(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 8),
          _DetailRow(label: 'BOOKING ID', value: booking['id']?.toString() ?? '—'),
          _DetailRow(
            label: 'EMAIL / PHONE',
            value:
                '${booking['guest_email'] ?? booking['record_key'] ?? '—'} • ${booking['guest_phone'] ?? '—'}',
          ),
          _DetailRow(
            label: 'ROOM / FACILITY',
            value: booking['room_name'] as String? ?? '—',
          ),
          _DetailRow(
            label: 'PAYMENT METHOD',
            value: booking['payment_method'] as String? ?? '—',
          ),
          _DetailRow(
            label: 'AMOUNT PAID',
            value: '₱${paid.toStringAsFixed(0)}',
          ),
          _DetailRow(label: 'TOTAL ESTIMATE', value: '₱${total.toStringAsFixed(0)}'),
          _DetailRow(
            label: 'SUBMITTED',
            value: _formatDate(booking['created_at']),
          ),
          if (booking['verified_by'] != null)
            _DetailRow(
              label: 'VERIFIED BY',
              value: '${booking['verified_by']} • ${_formatDate(booking['verified_at'])}',
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (proofBytes != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.memory(
                    proofBytes,
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _proofPlaceholder(),
                  ),
                )
              else
                _proofPlaceholder(),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _actions(workflow),
          ),
        ],
      ),
    );
  }

  List<Widget> _actions(String workflow) {
    final buttons = <Widget>[];

    final pendingVerification = _isPendingVerification(workflow, booking);

    if (role == PaymentPanelRole.receptionist && pendingVerification) {
      buttons.addAll([
        _ActionButton(label: 'Verify receipt', onPressed: onVerify, busy: busy),
        _ActionButton(
          label: 'Reject',
          onPressed: onReject,
          outlined: true,
          busy: busy,
        ),
      ]);
    }

    if ((role == PaymentPanelRole.manager || role == PaymentPanelRole.admin) &&
        workflow == PaymentWorkflow.verifiedByReceptionist) {
      buttons.addAll([
        _ActionButton(label: 'Approve', onPressed: onApprove, busy: busy),
        _ActionButton(
          label: 'Reject',
          onPressed: onReject,
          outlined: true,
          busy: busy,
        ),
        _ActionButton(
          label: 'Request re-verification',
          onPressed: onReVerify,
          outlined: true,
          busy: busy,
        ),
      ]);
    }

    if (role == PaymentPanelRole.admin && pendingVerification) {
      buttons.addAll([
        _ActionButton(label: 'Verify', onPressed: onVerify, busy: busy),
        _ActionButton(label: 'Approve', onPressed: onApprove, busy: busy),
        _ActionButton(
          label: 'Reject',
          onPressed: onReject,
          outlined: true,
          busy: busy,
        ),
      ]);
    }

    return buttons;
  }

  bool _isPendingVerification(String workflow, Map<String, dynamic> booking) {
    if (workflow == PaymentWorkflow.pendingPayment) return true;
    if (workflow != 'pending') return false;

    final status =
        (booking['payment_status'] as String? ?? '').toLowerCase();
    if (status.contains('pending') && status.contains('verif')) return true;
    if (status == PaymentWorkflow.statusPendingVerification) return true;

    return booking['proof_base64'] != null ||
        (booking['proof_file_name'] as String? ?? '').isNotEmpty ||
        (booking['proof_storage_path'] as String? ?? '').isNotEmpty;
  }

  String _formatDate(dynamic value) {
    final dt = DateTime.tryParse(value?.toString() ?? '');
    return dt != null ? dateFormat.format(dt) : '—';
  }

  Widget _proofPlaceholder() => Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(Icons.receipt_long, color: Colors.grey.shade600),
      );
}

class _ActiveHoldCard extends StatelessWidget {
  const _ActiveHoldCard({
    required this.booking,
    required this.dateFormat,
  });

  final Map<String, dynamic> booking;
  final DateFormat dateFormat;

  @override
  Widget build(BuildContext context) {
    final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
    final stayLabel = checkIn != null ? dateFormat.format(checkIn) : '—';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ArrivalTimerBanner(booking: booking, compact: true),
          Text(
            booking['guest_name'] as String? ?? 'Guest',
            style: GoogleFonts.playfairDisplay(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${booking['room_name'] ?? '—'} · Stay $stayLabel',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: RichText(
        text: TextSpan(
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade800),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: foreground,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    this.onPressed,
    this.outlined = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool outlined;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = !busy && onPressed != null;
    final child = busy
        ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: outlined ? AppColors.pink : Colors.white,
            ),
          )
        : Text(label, style: GoogleFonts.poppins(fontSize: 13));

    if (outlined) {
      return OutlinedButton(
        onPressed: enabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.pink,
          side: BorderSide(color: AppColors.pink.withValues(alpha: 0.6)),
          minimumSize: const Size(88, 36),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: child,
      );
    }
    return FilledButton(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.pink,
        disabledBackgroundColor: AppColors.pink.withValues(alpha: 0.5),
        minimumSize: const Size(88, 36),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      child: child,
    );
  }
}
