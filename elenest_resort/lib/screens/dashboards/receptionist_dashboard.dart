import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/utils/responsive.dart';
import '../../models/payment_workflow.dart';
import '../../models/user_role.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../services/realtime_sync_service.dart';
import '../../utils/constants.dart';
import '../../widgets/payment/arrival_timer_banner.dart';
import '../../widgets/payment/payment_ecosystem_panel.dart';
import '../../widgets/resort_logo.dart';

/// Receptionist console — walk-in booking layout matching the original web UI.
class ReceptionistDashboard extends StatefulWidget {
  const ReceptionistDashboard({super.key});

  @override
  State<ReceptionistDashboard> createState() => _ReceptionistDashboardState();
}

class _ReceptionistDashboardState extends State<ReceptionistDashboard> {
  static const _navItems = [
    'WALK-IN',
    'PAYMENT VERIFY',
    'CHECK-IN',
    'CHECK-OUT',
    'CUSTOMER RECORD',
    'SETTINGS',
  ];

  static const _settingsNavIndex = 5;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _adultsController = TextEditingController(text: '2');
  final _childrenController = TextEditingController(text: '0');
  final _searchController = TextEditingController();

  int _activeNav = 0;
  DateTime? _checkIn;
  DateTime? _checkOut;
  String? _roomId;
  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> _bookings = [];
  bool _loadingRooms = true;
  bool _loadingBookings = true;
  bool _saving = false;
  String _checkInFilter = 'All';
  StreamSubscription<void>? _realtimeSub;
  Timer? _holdTimer;
  Set<DateTime> _unavailableDates = {};

  static final _submittedFormat = DateFormat('d MMM yyyy, HH:mm');

  DateTime get _today => DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      );

  @override
  void initState() {
    super.initState();
    _loadRooms();
    _loadBookings();
    _loadAvailability();
    _realtimeSub =
        RealtimeSyncService.instance.subscribeAvailability(() {
      _loadBookings();
      _loadAvailability();
    });
    _holdTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_bookings.any(PaymentWorkflow.shouldShowArrivalTimer)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    _holdTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _adultsController.dispose();
    _childrenController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadBookings() async {
    setState(() => _loadingBookings = true);
    try {
      final bookings = await ApiService.instance.getReceptionBookings();
      if (!mounted) return;
      setState(() {
        _bookings = bookings;
        _loadingBookings = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingBookings = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  Future<void> _loadRooms() async {
    final rooms = await ApiService.instance.getRooms();
    if (!mounted) return;
    setState(() {
      _rooms = rooms;
      _loadingRooms = false;
    });
  }

  Future<void> _loadAvailability() async {
    final unavailable = await ApiService.instance.getUnavailableDates(
      roomId: _roomId,
    );
    if (mounted) setState(() => _unavailableDates = unavailable);
  }

  bool _isDaySelectable(DateTime day) {
    final normalized = DateTime(day.year, day.month, day.day);
    return !normalized.isBefore(_today) &&
        !_unavailableDates.contains(normalized);
  }

  Future<void> _pickDate({required bool checkIn}) async {
    final initial = checkIn
        ? (_checkIn ?? _today)
        : (_checkOut ?? _checkIn?.add(const Duration(days: 1)) ?? _today.add(const Duration(days: 1)));
    final picked = await showDatePicker(
      context: context,
      initialDate: _isDaySelectable(initial) ? initial : _today,
      firstDate: _today,
      lastDate: _today.add(const Duration(days: 730)),
      selectableDayPredicate: _isDaySelectable,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (checkIn) {
        _checkIn = picked;
        if (_checkOut != null && !_checkOut!.isAfter(_checkIn!)) {
          _checkOut = _checkIn!.add(const Duration(days: 1));
        }
      } else {
        _checkOut = picked;
      }
    });
  }

  Future<void> _saveWalkIn() async {
    if (!_formKey.currentState!.validate()) return;
    if (_checkIn == null || _checkOut == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select check-in and check-out dates')),
      );
      return;
    }
    if (_roomId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a room type')),
      );
      return;
    }

    final room = _rooms.firstWhere((r) => r['id'] == _roomId);
    final adults = int.tryParse(_adultsController.text.trim()) ?? 2;
    final children = int.tryParse(_childrenController.text.trim()) ?? 0;
    final nights = _checkOut!.difference(_checkIn!).inDays.clamp(1, 365);
    final price = (room['price'] as num? ?? 0) * nights;

    setState(() => _saving = true);
    try {
      await ApiService.instance.createWalkInBooking(
        guestName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        roomId: _roomId!,
        roomName: room['name'] as String? ?? 'Room',
        checkIn: _checkIn!,
        checkOut: _checkOut!,
        adults: adults,
        children: children,
        totalPrice: price.toDouble(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Walk-in booking saved')),
      );
      await _loadBookings();
      _formKey.currentState!.reset();
      _nameController.clear();
      _emailController.clear();
      _phoneController.clear();
      _adultsController.text = '2';
      _childrenController.text = '0';
      setState(() {
        _checkIn = null;
        _checkOut = null;
        _roomId = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _onNavSelected(int index) {
    if (index == _settingsNavIndex) return;
    setState(() => _activeNav = index);
    if (index != 0) _loadBookings();
  }

  List<Map<String, dynamic>> get _checkInBookings {
    final active = _bookings.where((b) {
      final workflow = b['workflow'] as String? ?? 'pending';
      return workflow != 'checked_in' &&
          workflow != 'checked_out' &&
          workflow != 'cancelled';
    }).toList();

    return switch (_checkInFilter) {
      'Pending' => active
          .where((b) {
            final w = b['workflow'] as String? ?? '';
            return w == 'pending' || w == 'pending_payment';
          })
          .toList(),
      'Approved' => active.where((b) => b['workflow'] == 'approved').toList(),
      'Confirmed' => active.where((b) => b['workflow'] == 'confirmed').toList(),
      _ => active,
    };
  }

  int get _pendingCount => _bookings.where((b) {
        final w = b['workflow'] as String? ?? '';
        return w == 'pending' || w == 'pending_payment';
      }).length;

  int get _approvedAwaitingCount =>
      _bookings.where((b) => b['workflow'] == 'approved').length;

  int get _cancelledCount =>
      _bookings.where((b) => b['workflow'] == 'cancelled').length;

  List<Map<String, dynamic>> get _checkOutBookings =>
      _bookings.where((b) => b['workflow'] == 'checked_in').toList();

  List<Map<String, dynamic>> get _checkedInCustomers =>
      _bookings.where((b) => b['workflow'] == 'checked_in').toList();

  List<Map<String, dynamic>> get _checkedOutCustomers =>
      _bookings.where((b) => b['workflow'] == 'checked_out').toList();

  List<Map<String, dynamic>> _filterBySearch(List<Map<String, dynamic>> rows) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return rows;
    return rows.where((b) {
      final name = (b['guest_name'] as String? ?? '').toLowerCase();
      final key = (b['record_key'] as String? ?? '').toLowerCase();
      return name.contains(query) || key.contains(query);
    }).toList();
  }

  Future<void> _approveBooking(String id) async {
    await ApiService.instance.approveReceptionBooking(id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Booking approved')),
    );
    await _loadBookings();
  }

  Future<void> _cancelBooking(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: const Text('This will mark the booking as cancelled.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.pink),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ApiService.instance.cancelReceptionBooking(id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Booking cancelled')),
    );
    await _loadBookings();
  }

  Future<void> _checkInGuest(String id) async {
    await ApiService.instance.checkInReceptionGuest(id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Guest checked in')),
    );
    await _loadBookings();
  }

  Future<void> _checkOutGuest(String id) async {
    await ApiService.instance.checkOutReceptionGuest(id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Guest checked out')),
    );
    await _loadBookings();
  }

  void _viewBooking(Map<String, dynamic> booking) {
    final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
    final checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
    final created = DateTime.tryParse(booking['created_at'] as String? ?? '');
    final dateFormat = DateFormat('dd/MM/yyyy');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          booking['guest_name'] as String? ?? 'Guest',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailLine('Record key', booking['record_key'] as String? ?? '—'),
            _DetailLine('Room', booking['room_name'] as String? ?? '—'),
            if (checkIn != null) _DetailLine('Check-in', dateFormat.format(checkIn)),
            if (checkOut != null) _DetailLine('Check-out', dateFormat.format(checkOut)),
            _DetailLine('Adults', '${booking['adults'] ?? 0}'),
            _DetailLine('Children', '${booking['children'] ?? 0}'),
            _DetailLine(
              'Total',
              '₱${((booking['total_price'] as num?) ?? 0).toStringAsFixed(0)}',
            ),
            _DetailLine(
              'Status',
              ReceptionBookingUi.workflowLabel(booking['workflow'] as String? ?? ''),
            ),
            if (created != null)
              _DetailLine('Submitted', _submittedFormat.format(created)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _openReceptionProfile() async {
    final user = ApiService.instance.currentUser;
    final nameCtrl = TextEditingController(text: user?['fullName'] as String? ?? '');
    final phoneCtrl = TextEditingController(text: user?['phone'] as String? ?? '');
    final email = user?['email'] as String? ?? '';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Reception profile',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              TextField(
                enabled: false,
                decoration: InputDecoration(labelText: 'Email', hintText: email),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.pink),
            child: const Text('Save profile'),
          ),
        ],
      ),
    );

    if (saved != true || !mounted) {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      return;
    }
    await ApiService.instance.updateProfile(
      fullName: nameCtrl.text.trim(),
      phone: phoneCtrl.text.trim(),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pagePadding = context.responsive(mobile: 16.0, tablet: 28.0, desktop: 40.0);
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ReceptionistTopNav(
            items: _navItems,
            activeIndex: _activeNav,
            onSelected: _onNavSelected,
            onOpenProfile: _openReceptionProfile,
            onLogout: () => AuthService.instance.logout(redirectRole: UserRole.receptionist),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(pagePadding, 28, pagePadding, 32),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1320),
                  child: _buildActivePanel(twoColumns),
                ),
              ),
            ),
          ),
          const _ReceptionFooter(),
        ],
      ),
    );
  }

  Widget _buildActivePanel(bool twoColumns) {
    switch (_activeNav) {
      case 1:
        return PaymentEcosystemPanel(
          role: PaymentPanelRole.receptionist,
          onDataChanged: _loadBookings,
        );
      case 2:
        return _CheckInPanel(
          loading: _loadingBookings,
          pendingCount: _pendingCount,
          approvedCount: _approvedAwaitingCount,
          cancelledCount: _cancelledCount,
          filter: _checkInFilter,
          bookings: _checkInBookings,
          submittedFormat: _submittedFormat,
          onFilterChanged: (value) => setState(() => _checkInFilter = value),
          onRefresh: _loadBookings,
          onApprove: _approveBooking,
          onCancel: _cancelBooking,
          onView: _viewBooking,
          onCheckIn: _checkInGuest,
        );
      case 3:
        return _CheckOutPanel(
          loading: _loadingBookings,
          bookings: _checkOutBookings,
          submittedFormat: _submittedFormat,
          onRefresh: _loadBookings,
          onView: _viewBooking,
          onCheckOut: _checkOutGuest,
        );
      case 4:
        return _CustomerRecordPanel(
          loading: _loadingBookings,
          searchController: _searchController,
          checkedIn: _filterBySearch(_checkedInCustomers),
          checkedOut: _filterBySearch(_checkedOutCustomers),
          submittedFormat: _submittedFormat,
          onSearchChanged: () => setState(() {}),
          onView: _viewBooking,
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _WalkInHeaderCard(),
            const SizedBox(height: 24),
            _WalkInFormCard(
              formKey: _formKey,
              twoColumns: twoColumns,
              loadingRooms: _loadingRooms,
              saving: _saving,
              nameController: _nameController,
              emailController: _emailController,
              phoneController: _phoneController,
              adultsController: _adultsController,
              childrenController: _childrenController,
              checkIn: _checkIn,
              checkOut: _checkOut,
              roomId: _roomId,
              rooms: _rooms,
              onPickCheckIn: () => _pickDate(checkIn: true),
              onPickCheckOut: () => _pickDate(checkIn: false),
              onRoomChanged: (value) {
                setState(() => _roomId = value);
                _loadAvailability();
              },
              onSave: _saveWalkIn,
            ),
          ],
        );
    }
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          style: GoogleFonts.poppins(fontSize: 13, color: AppColors.dark),
          children: [
            TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}

class ReceptionBookingUi {
  static String workflowLabel(String workflow) => switch (workflow) {
        'pending_payment' => 'PENDING PAYMENT VERIFICATION',
        'verified_by_receptionist' => 'FOR APPROVAL',
        'payment_rejected' => 'REJECTED — HOLD ACTIVE',
        'approved' => 'APPROVED',
        'confirmed' => 'CONFIRMED / PAYMENT VERIFIED',
        'checked_in' => 'APPROVED — CHECKED IN',
        'checked_out' => 'CHECKED OUT',
        'cancelled' => 'CANCELLED',
        _ => 'PENDING',
      };

  static (Color bg, Color fg) badgeColors(String workflow) => switch (workflow) {
        'pending_payment' => (const Color(0xFFFFF3CD), const Color(0xFF856404)),
        'verified_by_receptionist' => (const Color(0xFFE3F2FD), const Color(0xFF1565C0)),
        'payment_rejected' => (const Color(0xFFFCE4D6), const Color(0xFFBF8040)),
        'approved' => (const Color(0xFFE8F5E9), AppColors.green),
        'confirmed' => (const Color(0xFFE0F2F1), const Color(0xFF00695C)),
        'checked_in' => (const Color(0xFFE8F5E9), AppColors.green),
        'checked_out' => (Colors.grey.shade200, Colors.grey.shade700),
        'cancelled' => (Colors.grey.shade300, Colors.grey.shade800),
        _ => (const Color(0xFFFFE0B2), const Color(0xFFE65100)),
      };
}

class _ReceptionistTopNav extends StatelessWidget {
  const _ReceptionistTopNav({
    required this.items,
    required this.activeIndex,
    required this.onSelected,
    required this.onOpenProfile,
    required this.onLogout,
  });

  final List<String> items;
  final int activeIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onOpenProfile;
  final VoidCallback onLogout;

  static const _settingsIndex = 4;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.pink,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          child: Row(
            children: [
              const ResortLogo(height: 42, tintWhite: true),
              const SizedBox(width: 12),
              Text(
                'Elenest Event Center',
                style: GoogleFonts.greatVibes(
                  color: Colors.white,
                  fontSize: 28,
                  height: 1.1,
                ),
              ),
              const Spacer(),
              Expanded(
                flex: 4,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        if (i == _settingsIndex)
                          PopupMenuButton<String>(
                            offset: const Offset(0, 42),
                            color: Colors.white,
                            elevation: 8,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            onSelected: (value) {
                              if (value == 'profile') {
                                onOpenProfile();
                              } else if (value == 'logout') {
                                onLogout();
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem<String>(
                                value: 'profile',
                                child: Text(
                                  'Reception Profile',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: AppColors.dark,
                                  ),
                                ),
                              ),
                              PopupMenuItem<String>(
                                value: 'logout',
                                child: Text(
                                  'Logout (receptionist)',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: Colors.red.shade700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFB8325C),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                items[i],
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                          )
                        else
                          _NavLink(
                            label: items[i],
                            selected: i == activeIndex,
                            onTap: () => onSelected(i),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            color: selected ? AppColors.pink : Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }
}

class _WalkInHeaderCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Walk-in booking',
            textAlign: TextAlign.center,
            style: GoogleFonts.playfairDisplay(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 10),
          RichText(
            text: TextSpan(
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey.shade700,
              ),
              children: const [
                TextSpan(text: 'Signed in as '),
                TextSpan(
                  text: 'receptionist',
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.dark),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WalkInFormCard extends StatelessWidget {
  const _WalkInFormCard({
    required this.formKey,
    required this.twoColumns,
    required this.loadingRooms,
    required this.saving,
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.adultsController,
    required this.childrenController,
    required this.checkIn,
    required this.checkOut,
    required this.roomId,
    required this.rooms,
    required this.onPickCheckIn,
    required this.onPickCheckOut,
    required this.onRoomChanged,
    required this.onSave,
  });

  final GlobalKey<FormState> formKey;
  final bool twoColumns;
  final bool loadingRooms;
  final bool saving;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController adultsController;
  final TextEditingController childrenController;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final String? roomId;
  final List<Map<String, dynamic>> rooms;
  final VoidCallback onPickCheckIn;
  final VoidCallback onPickCheckOut;
  final ValueChanged<String?> onRoomChanged;
  final VoidCallback onSave;

  static final _dateFormat = DateFormat('dd/MM/yyyy');

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.pink.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'New walk-in stay',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.pink,
                    ),
                  ),
                ),
                Icon(Icons.local_florist, color: AppColors.pink.withValues(alpha: 0.85), size: 22),
              ],
            ),
            const SizedBox(height: 24),
            if (twoColumns) ...[
              _FormRow(
                left: _WalkInField(
                  label: 'Guest full name',
                  child: _WalkInTextField(
                    controller: nameController,
                    hint: 'Full name',
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Enter guest name' : null,
                  ),
                ),
                right: _WalkInField(
                  label: 'Contact email',
                  child: _WalkInTextField(
                    controller: emailController,
                    hint: 'guest@example.com',
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Enter email';
                      if (!v.contains('@')) return 'Enter a valid email';
                      return null;
                    },
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _FormRow(
                left: _WalkInField(
                  label: 'Phone',
                  child: _WalkInTextField(
                    controller: phoneController,
                    hint: '09XXXXXXXXX',
                    keyboardType: TextInputType.phone,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Enter phone number' : null,
                  ),
                ),
                right: _WalkInField(
                  label: 'Check-in date',
                  child: _WalkInDateField(
                    value: checkIn == null ? null : _dateFormat.format(checkIn!),
                    onTap: onPickCheckIn,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _FormRow(
                left: _WalkInField(
                  label: 'Check-out date',
                  child: _WalkInDateField(
                    value: checkOut == null ? null : _dateFormat.format(checkOut!),
                    onTap: onPickCheckOut,
                  ),
                ),
                right: _WalkInField(
                  label: 'Room type',
                  child: _WalkInRoomDropdown(
                    loading: loadingRooms,
                    roomId: roomId,
                    rooms: rooms,
                    onChanged: onRoomChanged,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _FormRow(
                left: _WalkInField(
                  label: 'Adults',
                  child: _WalkInTextField(
                    controller: adultsController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n < 1) return 'At least 1 adult';
                      return null;
                    },
                  ),
                ),
                right: _WalkInField(
                  label: 'Children',
                  child: _WalkInTextField(
                    controller: childrenController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n < 0) return 'Enter a valid number';
                      return null;
                    },
                  ),
                ),
              ),
            ] else ...[
              _WalkInField(
                label: 'Guest full name',
                child: _WalkInTextField(
                  controller: nameController,
                  hint: 'Full name',
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter guest name' : null,
                ),
              ),
              const SizedBox(height: 18),
              _WalkInField(
                label: 'Contact email',
                child: _WalkInTextField(
                  controller: emailController,
                  hint: 'guest@example.com',
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Enter email';
                    if (!v.contains('@')) return 'Enter a valid email';
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 18),
              _WalkInField(
                label: 'Phone',
                child: _WalkInTextField(
                  controller: phoneController,
                  hint: '09XXXXXXXXX',
                  keyboardType: TextInputType.phone,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter phone number' : null,
                ),
              ),
              const SizedBox(height: 18),
              _WalkInField(
                label: 'Check-in date',
                child: _WalkInDateField(
                  value: checkIn == null ? null : _dateFormat.format(checkIn!),
                  onTap: onPickCheckIn,
                ),
              ),
              const SizedBox(height: 18),
              _WalkInField(
                label: 'Check-out date',
                child: _WalkInDateField(
                  value: checkOut == null ? null : _dateFormat.format(checkOut!),
                  onTap: onPickCheckOut,
                ),
              ),
              const SizedBox(height: 18),
              _WalkInField(
                label: 'Room type',
                child: _WalkInRoomDropdown(
                  loading: loadingRooms,
                  roomId: roomId,
                  rooms: rooms,
                  onChanged: onRoomChanged,
                ),
              ),
              const SizedBox(height: 18),
              _WalkInField(
                label: 'Adults',
                child: _WalkInTextField(
                  controller: adultsController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    if (n == null || n < 1) return 'At least 1 adult';
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 18),
              _WalkInField(
                label: 'Children',
                child: _WalkInTextField(
                  controller: childrenController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    if (n == null || n < 0) return 'Enter a valid number';
                    return null;
                  },
                ),
              ),
            ],
            const SizedBox(height: 28),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: saving ? null : onSave,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.pink,
                  minimumSize: const Size(140, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Save walk-in',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormRow extends StatelessWidget {
  const _FormRow({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 24),
        Expanded(child: right),
      ],
    );
  }
}

class _WalkInField extends StatelessWidget {
  const _WalkInField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _WalkInTextField extends StatelessWidget {
  const _WalkInTextField({
    required this.controller,
    this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
  });

  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      style: GoogleFonts.poppins(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.poppins(color: Colors.grey.shade400, fontSize: 14),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.pink, width: 1.5),
        ),
      ),
    );
  }
}

class _WalkInDateField extends StatelessWidget {
  const _WalkInDateField({required this.value, required this.onTap});

  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          hintText: 'dd/mm/yyyy',
          hintStyle: GoogleFonts.poppins(color: Colors.grey.shade400, fontSize: 14),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          suffixIcon: Icon(Icons.calendar_today_outlined, size: 18, color: Colors.grey.shade500),
        ),
        child: Text(
          value ?? '',
          style: GoogleFonts.poppins(
            fontSize: 14,
            color: value == null ? Colors.grey.shade400 : AppColors.dark,
          ),
        ),
      ),
    );
  }
}

class _WalkInRoomDropdown extends StatelessWidget {
  const _WalkInRoomDropdown({
    required this.loading,
    required this.roomId,
    required this.rooms,
    required this.onChanged,
  });

  final bool loading;
  final String? roomId;
  final List<Map<String, dynamic>> rooms;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const SizedBox(
        height: 48,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    return DropdownButtonFormField<String>(
      value: roomId,
      hint: Text(
        'Select room',
        style: GoogleFonts.poppins(color: Colors.grey.shade400, fontSize: 14),
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.pink, width: 1.5),
        ),
      ),
      icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade600),
      items: rooms
          .map(
            (room) => DropdownMenuItem<String>(
              value: room['id'] as String,
              child: Text(
                room['name'] as String? ?? 'Room',
                style: GoogleFonts.poppins(fontSize: 14),
              ),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}

class _ReceptionFooter extends StatelessWidget {
  const _ReceptionFooter();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.dark,
      padding: const EdgeInsets.symmetric(vertical: 16),
      alignment: Alignment.center,
      child: Text(
        'Copyright ${DateTime.now().year} Elenest Resort. All rights reserved.',
        style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12),
      ),
    );
  }
}

class _ReceptionPageTitle extends StatelessWidget {
  const _ReceptionPageTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE8F5E9)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: GoogleFonts.playfairDisplay(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: AppColors.dark,
        ),
      ),
    );
  }
}

class _ReceptionPanelCard extends StatelessWidget {
  const _ReceptionPanelCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.pink.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ReceptionPinkButton extends StatelessWidget {
  const _ReceptionPinkButton({
    required this.label,
    required this.onPressed,
    this.enabled = true,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool enabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.pink,
        disabledBackgroundColor: AppColors.pink.withValues(alpha: 0.45),
        minimumSize: Size(compact ? 72 : 120, 36),
        padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: compact ? 12 : 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _CheckInPanel extends StatelessWidget {
  const _CheckInPanel({
    required this.loading,
    required this.pendingCount,
    required this.approvedCount,
    required this.cancelledCount,
    required this.filter,
    required this.bookings,
    required this.submittedFormat,
    required this.onFilterChanged,
    required this.onRefresh,
    required this.onApprove,
    required this.onCancel,
    required this.onView,
    required this.onCheckIn,
  });

  final bool loading;
  final int pendingCount;
  final int approvedCount;
  final int cancelledCount;
  final String filter;
  final List<Map<String, dynamic>> bookings;
  final DateFormat submittedFormat;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onRefresh;
  final ValueChanged<String> onApprove;
  final ValueChanged<String> onCancel;
  final ValueChanged<Map<String, dynamic>> onView;
  final ValueChanged<String> onCheckIn;

  @override
  Widget build(BuildContext context) {
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          decoration: BoxDecoration(
            color: const Color(0xFFF4FAF4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE8F5E9)),
          ),
          child: twoColumns
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildSummary()),
                    _buildControls(),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSummary(),
                    const SizedBox(height: 16),
                    _buildControls(),
                  ],
                ),
        ),
        const SizedBox(height: 24),
        _ReceptionPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Spacer(),
                  Icon(Icons.local_florist, color: AppColors.pink.withValues(alpha: 0.85), size: 22),
                ],
              ),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (bookings.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'No bookings match this filter.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(color: Colors.grey.shade600),
                  ),
                )
              else
                ...bookings.map(
                  (booking) => _ReceptionBookingCard(
                    booking: booking,
                    submittedFormat: submittedFormat,
                    onApprove: () => onApprove(booking['id'] as String),
                    onCancel: () => onCancel(booking['id'] as String),
                    onView: () => onView(booking),
                    onCheckIn: () => onCheckIn(booking['id'] as String),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummary() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Check-in',
          style: GoogleFonts.playfairDisplay(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppColors.dark,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '$pendingCount Pending approval • $approvedCount Approved (awaiting check-in) • $cancelledCount Cancelled',
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
        ),
      ],
    );
  }

  Widget _buildControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'Show',
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: filter,
              items: const [
                DropdownMenuItem(value: 'All', child: Text('All')),
                DropdownMenuItem(value: 'Pending', child: Text('Pending')),
                DropdownMenuItem(value: 'Approved', child: Text('Approved')),
                DropdownMenuItem(value: 'Confirmed', child: Text('Confirmed')),
              ],
              onChanged: (value) {
                if (value != null) onFilterChanged(value);
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        _ReceptionPinkButton(label: 'Refresh', onPressed: onRefresh),
      ],
    );
  }
}

class _CheckOutPanel extends StatelessWidget {
  const _CheckOutPanel({
    required this.loading,
    required this.bookings,
    required this.submittedFormat,
    required this.onRefresh,
    required this.onView,
    required this.onCheckOut,
  });

  final bool loading;
  final List<Map<String, dynamic>> bookings;
  final DateFormat submittedFormat;
  final VoidCallback onRefresh;
  final ValueChanged<Map<String, dynamic>> onView;
  final ValueChanged<String> onCheckOut;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _ReceptionPageTitle(title: 'Check-out'),
        const SizedBox(height: 24),
        _ReceptionPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: _ReceptionPinkButton(label: 'Refresh', onPressed: onRefresh),
              ),
              const SizedBox(height: 16),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (bookings.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'No in-house guests ready for check-out.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(color: Colors.grey.shade600),
                  ),
                )
              else
                ...bookings.map(
                  (booking) => _ReceptionBookingCard(
                    booking: booking,
                    submittedFormat: submittedFormat,
                    showInHouseBadge: true,
                    onView: () => onView(booking),
                    onCheckOut: () => onCheckOut(booking['id'] as String),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomerRecordPanel extends StatelessWidget {
  const _CustomerRecordPanel({
    required this.loading,
    required this.searchController,
    required this.checkedIn,
    required this.checkedOut,
    required this.submittedFormat,
    required this.onSearchChanged,
    required this.onView,
  });

  final bool loading;
  final TextEditingController searchController;
  final List<Map<String, dynamic>> checkedIn;
  final List<Map<String, dynamic>> checkedOut;
  final DateFormat submittedFormat;
  final VoidCallback onSearchChanged;
  final ValueChanged<Map<String, dynamic>> onView;

  @override
  Widget build(BuildContext context) {
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _ReceptionPageTitle(title: 'Customer record'),
        const SizedBox(height: 24),
        _ReceptionPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Spacer(),
                  Icon(Icons.local_florist, color: AppColors.pink.withValues(alpha: 0.85), size: 22),
                ],
              ),
              Text(
                'Search',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: searchController,
                onChanged: (_) => onSearchChanged(),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (twoColumns)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildColumn('Approved — checked in', checkedIn)),
                    const SizedBox(width: 24),
                    Expanded(child: _buildColumn('Check-out', checkedOut)),
                  ],
                )
              else ...[
                _buildColumn('Approved — checked in', checkedIn),
                const SizedBox(height: 24),
                _buildColumn('Check-out', checkedOut),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildColumn(String title, List<Map<String, dynamic>> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: GoogleFonts.playfairDisplay(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.green,
          ),
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          Text(
            title.startsWith('Check-out')
                ? 'No completed check-outs.'
                : 'No checked-in guests.',
            style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 13),
          )
        else
          ...rows.map(
            (booking) => _ReceptionBookingCard(
              booking: booking,
              submittedFormat: submittedFormat,
              compact: true,
              onView: () => onView(booking),
            ),
          ),
      ],
    );
  }
}

class _ReceptionBookingCard extends StatelessWidget {
  const _ReceptionBookingCard({
    required this.booking,
    required this.submittedFormat,
    this.onApprove,
    this.onCancel,
    this.onView,
    this.onCheckIn,
    this.onCheckOut,
    this.showInHouseBadge = false,
    this.compact = false,
  });

  final Map<String, dynamic> booking;
  final DateFormat submittedFormat;
  final VoidCallback? onApprove;
  final VoidCallback? onCancel;
  final VoidCallback? onView;
  final VoidCallback? onCheckIn;
  final VoidCallback? onCheckOut;
  final bool showInHouseBadge;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final workflow = booking['workflow'] as String? ?? 'pending';
    final badge = ReceptionBookingUi.badgeColors(workflow);
    final created = DateTime.tryParse(booking['created_at'] as String? ?? '');
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet && !compact;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F9F0),
        borderRadius: BorderRadius.circular(10),
        border: const Border(
          top: BorderSide(color: Color(0xFF8BC34A), width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ArrivalTimerBanner(booking: booking, compact: true),
          twoColumns
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _buildInfo(badge, workflow, created)),
                    _buildActions(workflow),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildInfo(badge, workflow, created),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _actionButtons(workflow),
                    ),
                  ],
                ),
        ],
      ),
    );
  }

  Widget _buildInfo((Color, Color) badge, String workflow, DateTime? created) {
    final primaryLabel = showInHouseBadge
        ? 'CONFIRMED / PAYMENT VERIFIED'
        : ReceptionBookingUi.workflowLabel(workflow);
    final primaryBadge = showInHouseBadge
        ? ReceptionBookingUi.badgeColors('confirmed')
        : badge;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _StatusBadge(
              label: primaryLabel,
              background: primaryBadge.$1,
              foreground: primaryBadge.$2,
            ),
            if (showInHouseBadge)
              _StatusBadge(
                label: 'IN-HOUSE',
                background: const Color(0xFFE8F5E9),
                foreground: AppColors.green,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          booking['guest_name'] as String? ?? 'Guest',
          style: GoogleFonts.playfairDisplay(
            fontSize: compact ? 22 : 26,
            fontWeight: FontWeight.w700,
            color: AppColors.dark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Record key: ${booking['record_key'] ?? '—'}'
          '${created != null ? ' • Submitted ${submittedFormat.format(created)}' : ''}',
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700),
        ),
      ],
    );
  }

  Widget _buildActions(String workflow) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      children: _actionButtons(workflow),
    );
  }

  List<Widget> _actionButtons(String workflow) {
    final buttons = <Widget>[];

    switch (workflow) {
      case 'pending_payment':
        buttons.add(
          _ReceptionPinkButton(
            label: 'Awaiting reception verification',
            enabled: false,
            onPressed: null,
          ),
        );
        if (onCancel != null) {
          buttons.add(_ReceptionPinkButton(label: 'Cancel booking', onPressed: onCancel));
        }
        break;
      case 'verified_by_receptionist':
        buttons.add(
          _ReceptionPinkButton(
            label: 'Awaiting manager/admin approval',
            enabled: false,
            onPressed: null,
          ),
        );
        if (onCancel != null) {
          buttons.add(_ReceptionPinkButton(label: 'Cancel booking', onPressed: onCancel));
        }
        break;
      case 'payment_rejected':
        buttons.add(
          _ReceptionPinkButton(
            label: 'Payment rejected — hold until timer',
            enabled: false,
            onPressed: null,
          ),
        );
        break;
      case 'pending':
        if (onApprove != null) {
          buttons.add(_ReceptionPinkButton(label: 'Approve', onPressed: onApprove));
        }
        if (onCancel != null) {
          buttons.add(_ReceptionPinkButton(label: 'Cancel booking', onPressed: onCancel));
        }
        break;
      case 'approved':
      case 'confirmed':
        if (onCheckIn != null) {
          buttons.add(_ReceptionPinkButton(label: 'Check in guest', onPressed: onCheckIn));
        }
        if (onCancel != null) {
          buttons.add(_ReceptionPinkButton(label: 'Cancel booking', onPressed: onCancel));
        }
        break;
      case 'checked_in':
        if (onCheckOut != null) {
          buttons.add(_ReceptionPinkButton(label: 'Check out guest', onPressed: onCheckOut));
        }
        break;
    }

    if (onView != null) {
      buttons.add(_ReceptionPinkButton(label: 'View', compact: true, onPressed: onView));
    }

    return buttons;
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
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
