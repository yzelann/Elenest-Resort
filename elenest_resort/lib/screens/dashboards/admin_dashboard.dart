import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/utils/responsive.dart';
import '../../services/api_service.dart';
import '../../services/realtime_sync_service.dart';import '../../utils/constants.dart';
import 'admin/admin_home_panel.dart';
import 'admin/admin_password_dialog.dart';
import 'admin/admin_payment_panel.dart';
import 'admin/admin_reports_panel.dart';
import 'admin/admin_sentiment_panel.dart';
import 'admin/admin_shared.dart';
import 'admin/admin_users_panel.dart';

/// Admin console — matches the original Elenest Event Center web dashboard layout.
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  static const _navItems = [
    'DASHBOARD',
    'REPORTS & ANALYTICS',
    'PAYMENT MANAGEMENT',
    'GUEST SENTIMENT',
    'USER ADMINISTRATION',
    'SETTINGS',
  ];

  static const _userAdminNavIndex = 4;

  int _activeNav = 0;
  DateTime _calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool _loading = true;

  int _pending = 0;
  int _confirmed = 0;
  int _cancelled = 0;
  int _totalReviews = 0;
  Set<DateTime> _bookedDates = {};
  Set<DateTime> _blockedDates = {};
  StreamSubscription<void>? _realtimeSub;

  double _monthlyIncome = 0;
  double _totalIncome = 0;
  List<int> _monthlyCounts = List.filled(6, 0);
  List<double> _monthlyRevenue = List.filled(6, 0);
  Map<String, int> _roomTypeCounts = {};
  int _validBookings = 0;
  List<Map<String, dynamic>> _reviews = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _realtimeSub =
        RealtimeSyncService.instance.subscribeAvailability(_loadDashboard);
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    setState(() => _loading = true);

    final stats = await ApiService.instance.getAdminDashboardStats();
    final booked = await ApiService.instance.getAdminBookedDates();
    final blocked = await ApiService.instance.getManagerBlockedDates();
    final bookings = await ApiService.instance.getAllAdminBookings();
    final reviews = await ApiService.instance.getReviews();

    if (!mounted) return;

    final now = DateTime.now();
    final monthlyCounts = List<int>.filled(6, 0);
    final monthlyRevenue = List<double>.filled(6, 0);
    final roomTypes = <String, int>{};
    var monthlyIncome = 0.0;
    var totalIncome = 0.0;
    var validBookings = 0;

    for (final booking in bookings) {
      final status = booking['status'] as String? ?? '';
      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      final checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
      final price = (booking['total_price'] as num?)?.toDouble() ?? 0;
      final roomName = booking['room_name'] as String? ?? 'Unknown';

      if (checkIn != null && checkOut != null && checkOut.isAfter(checkIn)) {
        validBookings++;
      }

      roomTypes[roomName] = (roomTypes[roomName] ?? 0) + 1;

      if (checkIn != null) {
        final monthIndex = _rollingMonthIndex(checkIn, now);
        if (monthIndex >= 0 && monthIndex < 6) {
          monthlyCounts[monthIndex]++;
          if (status == 'confirmed') {
            monthlyRevenue[monthIndex] += price;
          }
        }
        if (status == 'confirmed' &&
            checkIn.year == now.year &&
            checkIn.month == now.month) {
          monthlyIncome += price;
        }
      }

      if (status == 'confirmed') {
        totalIncome += price;
      }
    }

    setState(() {
      _pending = stats['pending'] ?? 0;
      _confirmed = stats['confirmed'] ?? 0;
      _cancelled = stats['cancelled'] ?? 0;
      _totalReviews = stats['totalReviews'] ?? 0;
      _bookedDates = booked;
      _blockedDates = blocked;
      _monthlyIncome = monthlyIncome;
      _totalIncome = totalIncome;
      _monthlyCounts = monthlyCounts;
      _monthlyRevenue = monthlyRevenue;
      _roomTypeCounts = roomTypes;
      _validBookings = validBookings;
      _reviews = reviews;
      _loading = false;
    });
  }

  int _rollingMonthIndex(DateTime date, DateTime now) {
    final anchor = DateTime(now.year, now.month);
    final diff = (anchor.year - date.year) * 12 + (anchor.month - date.month);
    if (diff < 0 || diff > 5) return -1;
    return 5 - diff;
  }

  void _shiftMonth(int delta) {
    setState(() {
      _calendarMonth = DateTime(_calendarMonth.year, _calendarMonth.month + delta);
    });
  }

  Future<void> _onNavSelected(int index) async {
    if (index == _userAdminNavIndex && _activeNav != _userAdminNavIndex) {
      final confirmed = await AdminPasswordDialog.show(context);
      if (!mounted || !confirmed) return;
    }

    setState(() => _activeNav = index);
  }

  @override
  Widget build(BuildContext context) {
    final pagePadding = context.responsive(
      mobile: AdminLayout.pagePaddingMobile,
      tablet: AdminLayout.pagePaddingTablet,
      desktop: AdminLayout.pagePaddingDesktop,
    );

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminTopNav(
            items: _navItems,
            activeIndex: _activeNav,
            onSelected: _onNavSelected,
            settingsIndex: 5,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(pagePadding, 28, pagePadding, 32),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AdminLayout.maxContentWidth),
                  child: _buildActivePanel(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivePanel() {
    switch (_activeNav) {
      case 0:
        return AdminHomePanel(
          loading: _loading,
          pending: _pending,
          confirmed: _confirmed,
          cancelled: _cancelled,
          totalReviews: _totalReviews,
          month: _calendarMonth,
          bookedDates: _bookedDates,
          blockedDates: _blockedDates,
          onRefresh: _loadDashboard,
          onPreviousMonth: () => _shiftMonth(-1),
          onNextMonth: () => _shiftMonth(1),
        );
      case 1:
        return AdminReportsPanel(
          loading: _loading,
          pending: _pending,
          confirmed: _confirmed,
          cancelled: _cancelled,
          monthlyIncome: _monthlyIncome,
          totalIncome: _totalIncome,
          monthlyCounts: _monthlyCounts,
          monthlyRevenue: _monthlyRevenue,
          roomTypeCounts: _roomTypeCounts,
          validBookings: _validBookings,
          onRefresh: _loadDashboard,
        );
      case 2:
        return AdminPaymentPanel(onDataChanged: _loadDashboard);
      case 3:
        return AdminSentimentPanel(
          reviews: _reviews,
          totalReviews: _totalReviews,
        );
      case 4:
        return const AdminUsersPanel();
      default:
        return const SizedBox.shrink();
    }
  }
}
