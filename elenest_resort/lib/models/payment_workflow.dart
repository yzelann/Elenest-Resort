/// Shared payment receipt workflow constants used across all roles.
class PaymentWorkflow {
  PaymentWorkflow._();

  static const holdDuration = Duration(hours: 3);

  /// Whether this booking uses the down-payment 3-hour hold window.
  static bool isDownPayment(Map<String, dynamic> booking) {
    final type = (booking['payment_type'] as String? ?? '').toLowerCase();
    if (type.contains('down')) return true;

    final notes = booking['notes'] as String? ?? '';
    for (final line in notes.split('\n')) {
      final match =
          RegExp(r'^__payment_type__:(.+)$').firstMatch(line.trim());
      if (match != null &&
          match.group(1)!.toLowerCase().contains('down')) {
        return true;
      }
    }
    for (final part in notes.split(' | ')) {
      if (part.startsWith('Payment: ') &&
          part.substring('Payment: '.length).toLowerCase().contains('down')) {
        return true;
      }
    }

    final payNow = _amount(booking['pay_now_amount']);
    final total = _amount(booking['total_price']);
    if (payNow > 0 && total > 0 && payNow < total * 0.95) return true;

    return false;
  }

  static double _amount(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().trim()) ?? 0;
  }

  /// Booking workflow states for payment pipeline.
  static const pendingPayment = 'pending_payment';
  static const verifiedByReceptionist = 'verified_by_receptionist';
  static const paymentRejected = 'payment_rejected';
  static const confirmed = 'confirmed';
  static const cancelled = 'cancelled';

  /// Payment status labels stored on each booking.
  static const statusPendingVerification = 'pending_verification';
  static const statusForApproval = 'for_approval';
  static const statusApprovedByReceptionist = 'approved_by_receptionist';
  static const statusApproved = 'approved';
  static const statusRejected = 'rejected';

  static String statusLabel(String? status) {
    switch (status) {
      case statusPendingVerification:
        return 'Pending Verification';
      case statusForApproval:
      case statusApprovedByReceptionist:
        return 'For Approval';
      case statusApproved:
        return 'Approved';
      case statusRejected:
        return 'Rejected';
      default:
        return 'Unknown';
    }
  }

  static String workflowBadge(String? workflow) {
    switch (workflow) {
      case pendingPayment:
        return 'PENDING VERIFICATION';
      case verifiedByReceptionist:
        return 'FOR APPROVAL';
      case paymentRejected:
        return 'REJECTED — HOLD ACTIVE';
      case confirmed:
        return 'CONFIRMED';
      case cancelled:
        return 'CANCELLED';
      default:
        return (workflow ?? 'PENDING').toUpperCase();
    }
  }

  static DateTime? parseHoldExpires(Map<String, dynamic> booking) {
    final raw = booking['hold_expires_at']?.toString();
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  /// Down-payment bookings confirmed and waiting for guest arrival.
  static bool isAwaitingArrival(Map<String, dynamic> booking) {
    final workflow = booking['workflow'] as String? ?? '';
    final status = (booking['status'] as String? ?? '').toLowerCase();
    return workflow == confirmed ||
        workflow == 'approved' ||
        status == 'confirmed';
  }

  static bool holdStillActive(Map<String, dynamic> booking) {
    final expires = parseHoldExpires(booking);
    if (expires == null) return false;
    return DateTime.now().isBefore(expires);
  }

  /// Live 3-hour arrival timer — down payment only, after approval.
  static bool shouldShowArrivalTimer(Map<String, dynamic> booking) {
    if (!isDownPayment(booking)) return false;
    if (!isAwaitingArrival(booking)) return false;
    return parseHoldExpires(booking) != null;
  }

  static String formatCountdown(DateTime? expiresAt) {
    if (expiresAt == null) return '—';
    final remaining = expiresAt.difference(DateTime.now());
    if (remaining.isNegative) return 'Expired';
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  static String arrivalTimerLabel(Map<String, dynamic> booking) =>
      formatCountdown(parseHoldExpires(booking));
}
