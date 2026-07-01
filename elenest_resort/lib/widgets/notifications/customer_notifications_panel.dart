import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../models/customer_notification.dart';
import '../../services/api_service.dart';
import '../../services/realtime_sync_service.dart';
import '../../utils/constants.dart';
import '../booking/booking_history_detail_dialog.dart';

/// Customer notification panel — synced with admin / manager / receptionist actions.
class CustomerNotificationsPanel extends StatefulWidget {
  const CustomerNotificationsPanel({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CustomerNotificationsPanel(),
    );
  }

  @override
  State<CustomerNotificationsPanel> createState() =>
      _CustomerNotificationsPanelState();
}

class _CustomerNotificationsPanelState extends State<CustomerNotificationsPanel> {
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;
  StreamSubscription<void>? _realtimeSub;

  @override
  void initState() {
    super.initState();
    _load();
    _realtimeSub =
        RealtimeSyncService.instance.subscribeNotifications(_load);
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await ApiService.instance.getCustomerNotifications();
    if (mounted) {
      setState(() {
        _notifications = items;
        _loading = false;
      });
    }
  }

  Future<void> _openNotification(Map<String, dynamic> notification) async {
    final id = notification['id'] as String?;
    if (id != null && !id.startsWith('local-')) {
      await ApiService.instance.markCustomerNotificationRead(id);
    }

    final bookingId = notification['booking_id'] as String?;
    if (bookingId != null && bookingId.isNotEmpty && mounted) {
      final booking = await ApiService.instance.getBookingById(bookingId);
      if (booking != null && mounted) {
        await BookingHistoryDetailDialog.show(context, booking);
      }
    }

    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF8F6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.pink.withValues(alpha: 0.15)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A237E).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_rounded,
                    color: Color(0xFF1A237E),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'NOTIFICATIONS',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.pink,
                    letterSpacing: 0.5,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Flexible(
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : _notifications.isEmpty
                    ? Padding(
                        padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + bottomInset),
                        child: Text(
                          'No notifications yet. Updates from our team will appear here.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 20 + bottomInset),
                        itemCount: _notifications.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = _notifications[index];
                          return _NotificationTile(
                            notification: item,
                            onTap: () => _openNotification(item),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.onTap,
  });

  final Map<String, dynamic> notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = notification['type'] as String? ?? '';
    final title = notification['title'] as String? ?? 'Notification';
    final body = notification['body'] as String? ?? '';
    final readAt = notification['read_at'] as String?;
    final createdAt = DateTime.tryParse(
      notification['created_at'] as String? ?? '',
    );
    final staffRole = notification['staff_role'] as String?;
    final (icon, bg, fg) = _visualsForType(type);
    final dateFormat = DateFormat('MMM d');

    return Material(
      color: readAt == null ? Colors.white : Colors.white.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(14),
      elevation: readAt == null ? 1 : 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: fg, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppColors.dark,
                            ),
                          ),
                        ),
                        if (readAt == null)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.pink,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      body,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        height: 1.35,
                      ),
                    ),
                    if (staffRole != null || createdAt != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        [
                          if (staffRole != null) 'From ${_roleLabel(staffRole)}',
                          if (createdAt != null) dateFormat.format(createdAt),
                        ].join(' • '),
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'manager':
        return 'Manager';
      case 'receptionist':
        return 'Reception';
      default:
        return 'Resort team';
    }
  }

  (IconData, Color, Color) _visualsForType(String type) {
    switch (type) {
      case CustomerNotificationType.bookingConfirmed:
        return (Icons.check_circle_rounded, const Color(0xFFE8F5E9), AppColors.green);
      case CustomerNotificationType.bookingReminder:
        return (Icons.notifications_active_rounded, const Color(0xFFE3F2FD), const Color(0xFF1565C0));
      case CustomerNotificationType.bookingUpdated:
        return (Icons.edit_rounded, const Color(0xFFFFF3E0), const Color(0xFFEF6C00));
      case CustomerNotificationType.specialOffer:
        return (Icons.local_offer_rounded, const Color(0xFFF3E5F5), AppColors.pink);
      case CustomerNotificationType.reviewRequest:
        return (Icons.star_rounded, const Color(0xFFFCE4EC), const Color(0xFFC2185B));
      default:
        return (Icons.info_outline_rounded, Colors.grey.shade100, Colors.grey.shade700);
    }
  }
}
