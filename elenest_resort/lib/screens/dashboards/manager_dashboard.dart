import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/utils/responsive.dart';
import '../../models/user_role.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../services/realtime_sync_service.dart';
import '../../utils/constants.dart';
import '../../widgets/payment/payment_ecosystem_panel.dart';
import '../../widgets/resort_logo.dart';

/// Manager console — matches the original Elenest Event Center web dashboard layout.
class ManagerDashboard extends StatefulWidget {
  const ManagerDashboard({super.key});

  @override
  State<ManagerDashboard> createState() => _ManagerDashboardState();
}

class _ManagerDashboardState extends State<ManagerDashboard> {
  static const _navItems = [
    'DASHBOARD',
    'CONTENT MANAGEMENT',
    'RESERVATION INFORMATION',
    'CALENDAR',
    'ANALYTICS',
    'RECOMMENDATION',
    'SETTINGS',
  ];

  static const _settingsNavIndex = 6;

  int _activeNav = 0;
  bool _loading = true;
  bool _showAllFeedback = false;

  int _pending = 0;
  int _approved = 0;
  int _cancelled = 0;
  int _totalReservations = 0;
  double _netIncome = 0;
  List<int> _monthlyBookings = [];
  List<double> _monthlyIncome = [];
  List<Map<String, dynamic>> _reviews = [];
  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _contentCards = [];
  Set<DateTime> _fullyBookedDates = {};
  Set<DateTime> _partiallyBookedDates = {};
  Set<DateTime> _blockedDates = {};
  List<Map<String, dynamic>> _facilities = [];
  Set<String> _unavailableFacilityIds = {};
  DateTime _calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedCalendarDate;
  Map<String, dynamic>? _pendingContentFacilityEdit;
  bool _openContentFacilitiesTab = false;

  final _searchController = TextEditingController();
  final Map<String, TextEditingController> _replyControllers = {};
  StreamSubscription<void>? _realtimeSub;

  @override
  void initState() {
    super.initState();
    _loadData();
    _realtimeSub =
        RealtimeSyncService.instance.subscribeAvailability(_loadData);
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    _searchController.dispose();
    for (final controller in _replyControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadData({bool showLoading = true}) async {
    if (showLoading) setState(() => _loading = true);
    final stats = await ApiService.instance.getManagerDashboardStats();
    final reviews = await ApiService.instance.getManagerReviews();
    final messages = await ApiService.instance.getCustomerMessages();
    final bookings = await ApiService.instance.getAllAdminBookings();
    // Load booking catalog first — seeds room_catalog when empty.
    final facilities = await ApiService.instance.getRooms();
    final contentCards = await ApiService.instance.getContentCards();
    final snapshot = await ApiService.instance.getDateAvailabilitySnapshot();
    if (!mounted) return;

    for (final message in messages) {
      final id = message['id'] as String;
      _replyControllers.putIfAbsent(
        id,
        () => TextEditingController(text: message['reply'] as String? ?? ''),
      );
    }

    setState(() {
      _pending = stats['pending'] as int? ?? 0;
      _approved = stats['approved'] as int? ?? 0;
      _cancelled = stats['cancelled'] as int? ?? 0;
      _totalReservations = stats['totalReservations'] as int? ?? 0;
      _netIncome = (stats['netIncome'] as num?)?.toDouble() ?? 0;
      _monthlyBookings = List<int>.from(stats['monthlyBookings'] as List? ?? []);
      _monthlyIncome = List<double>.from(stats['monthlyIncome'] as List? ?? []);
      _reviews = reviews;
      _messages = messages;
      _bookings = bookings;
      _contentCards = contentCards;
      _facilities = facilities;
      _fullyBookedDates = snapshot.fullyBooked;
      _partiallyBookedDates = snapshot.partiallyBooked;
      _blockedDates = snapshot.blocked;
      if (showLoading) _loading = false;
    });

    final selected = _selectedCalendarDate;
    if (selected != null) {
      await _refreshFacilityAvailabilityForDate(selected);
    }
  }

  Future<void> _refreshFacilityAvailabilityForDate(DateTime date) async {
    final ids =
        await ApiService.instance.getUnavailableRoomIdsForDate(_dateOnly(date));
    if (!mounted) return;
    setState(() => _unavailableFacilityIds = ids);
  }

  void _editFacility(Map<String, dynamic> facility) {
    setState(() {
      _activeNav = 1;
      _openContentFacilitiesTab = true;
      _pendingContentFacilityEdit =
          ApiService.roomRowToContentCard(facility);
    });
  }

  void _addFacility() {
    setState(() {
      _activeNav = 1;
      _openContentFacilitiesTab = true;
      _pendingContentFacilityEdit = null;
    });
  }

  List<Map<String, dynamic>> get _facilitiesBookedOnSelectedDate {
    if (_selectedCalendarDate == null) return [];
    return _facilities.where((facility) {
      final id = facility['id']?.toString() ?? '';
      return id.isNotEmpty && _unavailableFacilityIds.contains(id);
    }).toList();
  }

  Future<void> _deleteFacility(String id, String name) async {
    final selected = _selectedCalendarDate;
    if (selected == null) {
      _showCalendarSnack('Select a date on the calendar first.');
      return;
    }
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not cancel: missing facility id')),
      );
      return;
    }
    if (!_unavailableFacilityIds.contains(id)) {
      _showCalendarSnack('"$name" is not booked on the selected date.');
      return;
    }

    final dateLabel = DateFormat('EEE, d MMM yyyy').format(_dateOnly(selected));
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: Text(
          'Cancel the reservation for "$name" on $dateLabel? '
          'The facility will become available for new bookings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await ApiService.instance.cancelFacilityBookingOnDate(
        roomId: id,
        date: selected,
      );
      await _loadData();
      await _refreshFacilityAvailabilityForDate(_dateOnly(selected));
      if (!mounted) return;
      _showCalendarSnack('Booking cancelled — "$name" is available again.');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not cancel booking: $error')),
      );
    }
  }

  void _consumePendingContentFacilityEdit() {
    if (_pendingContentFacilityEdit != null || _openContentFacilitiesTab) {
      setState(() {
        _pendingContentFacilityEdit = null;
        _openContentFacilitiesTab = false;
      });
    }
  }

  Future<void> _selectCalendarDate(DateTime date) async {
    final normalized = _dateOnly(date);
    setState(() => _selectedCalendarDate = normalized);
    await _refreshFacilityAvailabilityForDate(normalized);
  }

  DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  List<Map<String, dynamic>> _appointmentsForDate(DateTime date) {
    final target = _dateOnly(date);
    return _bookings.where((booking) {
      final workflow = booking['workflow'] as String? ?? 'pending';
      if (workflow == 'cancelled' || workflow == 'checked_out') return false;
      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      final checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
      if (checkIn == null || checkOut == null) return false;
      final start = _dateOnly(checkIn);
      final end = _dateOnly(checkOut);
      return !target.isBefore(start) && target.isBefore(end);
    }).toList();
  }

  Future<void> _blockSelectedDate() async {
    final selected = _selectedCalendarDate;
    if (selected == null) return;
    final normalized = _dateOnly(selected);
    final today = _dateOnly(DateTime.now());
    if (normalized.isBefore(today)) {
      _showCalendarSnack('Past dates cannot be blocked.');
      return;
    }
    if (_fullyBookedDates.contains(normalized)) {
      _showCalendarSnack('Booked dates cannot be blocked here.');
      return;
    }
    await ApiService.instance.blockManagerDate(normalized);
    if (!mounted) return;
    setState(() => _blockedDates = {..._blockedDates, normalized});
    _showCalendarSnack('Date blocked.');
  }

  Future<void> _unblockSelectedDate() async {
    final selected = _selectedCalendarDate;
    if (selected == null) return;
    final normalized = _dateOnly(selected);
    if (!_blockedDates.contains(normalized)) {
      _showCalendarSnack('This date is not blocked.');
      return;
    }
    await ApiService.instance.unblockManagerDate(normalized);
    if (!mounted) return;
    setState(() {
      _blockedDates = {..._blockedDates}..remove(normalized);
    });
    _showCalendarSnack('Date unblocked.');
  }

  void _clearSelectedDate() {
    setState(() => _selectedCalendarDate = null);
  }

  void _showCalendarSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveReply(String messageId) async {
    final reply = _replyControllers[messageId]?.text.trim() ?? '';
    await ApiService.instance.saveCustomerMessageReply(
      messageId: messageId,
      reply: reply,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Reply saved')),
    );
  }

  void _clearReply(String messageId) {
    _replyControllers[messageId]?.clear();
  }

  List<Map<String, dynamic>> get _filteredBookings {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _bookings;
    return _bookings.where((booking) {
      final haystack = [
        booking['guest_name'],
        booking['record_key'],
        booking['id'],
        booking['room_name'],
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  Future<void> _editReservation(Map<String, dynamic> booking) async {
    final guestCtrl = TextEditingController(
      text: booking['guest_name'] as String? ?? '',
    );
    final roomCtrl = TextEditingController(
      text: booking['room_name'] as String? ?? '',
    );
    final notesCtrl = TextEditingController(
      text: booking['notes'] as String? ?? '',
    );
    final cottagesCtrl = TextEditingController(
      text: '${booking['cottages'] ?? 0}',
    );
    var checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
    var checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
    var eventHall = booking['event_hall'] as bool? ?? false;
    final dateFormat = DateFormat('EEE, d MMM yyyy');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            'Edit reservation',
            style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: guestCtrl,
                    decoration: const InputDecoration(labelText: 'Guest name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: roomCtrl,
                    decoration: const InputDecoration(labelText: 'Room type'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: checkIn ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setDialogState(() => checkIn = picked);
                            }
                          },
                          child: Text(
                            checkIn == null
                                ? 'Check-in'
                                : dateFormat.format(checkIn!),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: checkOut ??
                                  checkIn?.add(const Duration(days: 1)) ??
                                  DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setDialogState(() => checkOut = picked);
                            }
                          },
                          child: Text(
                            checkOut == null
                                ? 'Check-out'
                                : dateFormat.format(checkOut!),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: cottagesCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Cottages'),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Event hall'),
                    value: eventHall,
                    activeThumbColor: AppColors.pink,
                    onChanged: (value) => setDialogState(() => eventHall = value),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesCtrl,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.pink),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved != true) {
      guestCtrl.dispose();
      roomCtrl.dispose();
      notesCtrl.dispose();
      cottagesCtrl.dispose();
      return;
    }

    await ApiService.instance.updateManagerReservation(
      bookingId: booking['id'] as String,
      guestName: guestCtrl.text.trim(),
      roomName: roomCtrl.text.trim(),
      checkIn: checkIn,
      checkOut: checkOut,
      notes: notesCtrl.text.trim(),
      cottages: int.tryParse(cottagesCtrl.text.trim()) ?? 0,
      eventHall: eventHall,
    );

    guestCtrl.dispose();
    roomCtrl.dispose();
    notesCtrl.dispose();
    cottagesCtrl.dispose();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Reservation updated')),
    );
    await _loadData();
  }

  Future<void> _openManagerProfile() async {
    final user = ApiService.instance.currentUser;
    final nameCtrl = TextEditingController(text: user?['fullName'] as String? ?? '');
    final phoneCtrl = TextEditingController(text: user?['phone'] as String? ?? '');
    final email = user?['email'] as String? ?? '';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Manager profile',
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

  void _shiftMonth(int delta) {
    setState(() {
      _calendarMonth = DateTime(_calendarMonth.year, _calendarMonth.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pagePadding = context.responsive(mobile: 16.0, tablet: 28.0, desktop: 40.0);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ManagerTopNav(
            items: _navItems,
            activeIndex: _activeNav,
            settingsIndex: _settingsNavIndex,
            onSelected: (index) => setState(() => _activeNav = index),
            onOpenProfile: _openManagerProfile,
            onLogout: () => AuthService.instance.logout(redirectRole: UserRole.manager),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(pagePadding, 28, pagePadding, 32),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1320),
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
        return _DashboardPanel(
          loading: _loading,
          pending: _pending,
          approved: _approved,
          cancelled: _cancelled,
          totalReservations: _totalReservations,
          netIncome: _netIncome,
          monthlyBookings: _monthlyBookings,
          monthlyIncome: _monthlyIncome,
          reviews: _reviews,
          messages: _messages,
          replyControllers: _replyControllers,
          showAllFeedback: _showAllFeedback,
          onToggleFeedback: () => setState(() => _showAllFeedback = !_showAllFeedback),
          onRefresh: _loadData,
          onSaveReply: _saveReply,
          onClearReply: _clearReply,
        );
      case 1:
        return _ContentManagementPanel(
          loading: _loading,
          cards: _contentCards,
          bookingCatalog: _facilities,
          initialTab: _openContentFacilitiesTab ? 3 : null,
          pendingFacilityEdit: _pendingContentFacilityEdit,
          onPendingFacilityEditConsumed: _consumePendingContentFacilityEdit,
          onRefresh: _loadData,
          onSave: (card, isNew) async {
            await ApiService.instance.saveContentCard(card, isNew: isNew);
            await _loadData(showLoading: false);
          },
          onAdd: (section, type, title, body, imagePath) async {
            await ApiService.instance.addContentCard(
              section: section,
              type: type,
              title: title,
              body: body,
              imagePath: imagePath,
            );
            await _loadData(showLoading: false);
          },
          onUpdate: (id, section, type, title, body, imagePath) async {
            await ApiService.instance.updateContentCard(
              id: id,
              section: section,
              type: type,
              title: title,
              body: body,
              imagePath: imagePath,
            );
            await _loadData(showLoading: false);
          },
          onDelete: (id, {String? section}) async {
            await ApiService.instance.deleteContentCard(id, section: section);
            await _loadData(showLoading: false);
          },
        );
      case 2:
        return _ReservationInformationPanel(
          loading: _loading,
          searchController: _searchController,
          bookings: _filteredBookings,
          onRefresh: _loadData,
          onEdit: _editReservation,
          onSearchChanged: () => setState(() {}),
        );
      case 3:
        return _ManagerCalendarPanel(
          loading: _loading,
          month: _calendarMonth,
          fullyBookedDates: _fullyBookedDates,
          partiallyBookedDates: _partiallyBookedDates,
          blockedDates: _blockedDates,
          facilities: _facilitiesBookedOnSelectedDate,
          unavailableFacilityIds: _unavailableFacilityIds,
          selectedDate: _selectedCalendarDate,
          appointments: _selectedCalendarDate == null
              ? const []
              : _appointmentsForDate(_selectedCalendarDate!),
          onRefresh: _loadData,
          onSelectDate: _selectCalendarDate,
          onBlock: _blockSelectedDate,
          onUnblock: _unblockSelectedDate,
          onClear: _clearSelectedDate,
          onPreviousMonth: () => _shiftMonth(-1),
          onNextMonth: () => _shiftMonth(1),
          onEditFacility: _editFacility,
          onDeleteFacility: _deleteFacility,
          onAddFacility: _addFacility,
        );
      case 4:
        return _AnalyticsPanel(
          loading: _loading,
          pending: _pending,
          approved: _approved,
          cancelled: _cancelled,
          totalReservations: _totalReservations,
          netIncome: _netIncome,
          bookings: _bookings,
          monthlyBookings: _monthlyBookings,
          monthlyIncome: _monthlyIncome,
          onRefresh: _loadData,
          onNavigate: (index) => setState(() => _activeNav = index),
        );
      case 5:
        return _RecommendationPanel(
          onNavigate: (index) => setState(() => _activeNav = index),
        );
      case _settingsNavIndex:
        return _ManagerSettingsPanel(onEditProfile: _openManagerProfile);
      default:
        return const SizedBox.shrink();
    }
  }
}

class _ManagerTopNav extends StatelessWidget {
  const _ManagerTopNav({
    required this.items,
    required this.activeIndex,
    required this.settingsIndex,
    required this.onSelected,
    required this.onOpenProfile,
    required this.onLogout,
  });

  final List<String> items;
  final int activeIndex;
  final int settingsIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onOpenProfile;
  final VoidCallback onLogout;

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
                flex: 5,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        if (i == settingsIndex)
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
                              } else if (value == 'settings') {
                                onSelected(settingsIndex);
                              } else if (value == 'logout') {
                                onLogout();
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'profile',
                                child: Text('Manager profile'),
                              ),
                              const PopupMenuItem(
                                value: 'settings',
                                child: Text('Settings page'),
                              ),
                              const PopupMenuItem(
                                value: 'logout',
                                child: Text('Logout'),
                              ),
                            ],
                            child: _NavLink(
                              label: items[i],
                              selected: i == activeIndex,
                              onTap: () => onSelected(i),
                            ),
                          )
                        else
                          _NavLink(
                            label: items[i],
                            selected: i == activeIndex,
                            onTap: () => onSelected(i),
                          ),
                      ],
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Logout',
                        onPressed: onLogout,
                        icon: const Icon(Icons.logout, color: Colors.white, size: 20),
                      ),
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            color: selected ? AppColors.pink : Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

class _ManagerPinkButton extends StatelessWidget {
  const _ManagerPinkButton({
    required this.label,
    required this.onPressed,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.pink,
        disabledBackgroundColor: AppColors.pink.withValues(alpha: 0.45),
        minimumSize: Size(compact ? 72 : 88, 36),
        padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _FlowerPanel extends StatelessWidget {
  const _FlowerPanel({
    required this.child,
    this.borderColor,
    this.padding,
  });

  final Widget child;
  final Color? borderColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final border = borderColor ?? AppColors.pink.withValues(alpha: 0.28);

    return Container(
      padding: padding ?? const EdgeInsets.fromLTRB(24, 22, 24, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: 1.5),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Icon(
                      Icons.local_florist,
                      size: 16,
                      color: AppColors.pink.withValues(alpha: 0.45),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    child: Icon(
                      Icons.local_florist,
                      size: 16,
                      color: AppColors.pink.withValues(alpha: 0.45),
                    ),
                  ),
                ],
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _DashboardPanel extends StatelessWidget {
  const _DashboardPanel({
    required this.loading,
    required this.pending,
    required this.approved,
    required this.cancelled,
    required this.totalReservations,
    required this.netIncome,
    required this.monthlyBookings,
    required this.monthlyIncome,
    required this.reviews,
    required this.messages,
    required this.replyControllers,
    required this.showAllFeedback,
    required this.onToggleFeedback,
    required this.onRefresh,
    required this.onSaveReply,
    required this.onClearReply,
  });

  final bool loading;
  final int pending;
  final int approved;
  final int cancelled;
  final int totalReservations;
  final double netIncome;
  final List<int> monthlyBookings;
  final List<double> monthlyIncome;
  final List<Map<String, dynamic>> reviews;
  final List<Map<String, dynamic>> messages;
  final Map<String, TextEditingController> replyControllers;
  final bool showAllFeedback;
  final VoidCallback onToggleFeedback;
  final VoidCallback onRefresh;
  final Future<void> Function(String) onSaveReply;
  final void Function(String) onClearReply;

  @override
  Widget build(BuildContext context) {
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet;
    final incomeLabel = netIncome <= 0 ? '₱0' : formatPhp(netIncome);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 20.0;
            final cardWidth = twoColumns
                ? (constraints.maxWidth - gap) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _FlowerStatCard(
                  width: cardWidth,
                  value: incomeLabel,
                  label: 'Total net income (approved)',
                ),
                _FlowerStatCard(
                  width: cardWidth,
                  value: '$totalReservations',
                  label: 'Total reservations',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 20.0;
            final cardWidth = twoColumns
                ? (constraints.maxWidth - gap) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: _FlowerPanel(
                    child: _StatusBreakdownChart(
                      pending: pending,
                      approved: approved,
                      cancelled: cancelled,
                    ),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _FlowerPanel(
                    child: _ReservationTrendChart(
                      bookings: monthlyBookings,
                      income: monthlyIncome,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _FlowerPanel(
          child: _GuestFeedbackSection(
            reviews: reviews,
            showAll: showAllFeedback,
            onToggleShowAll: onToggleFeedback,
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'Customer messages',
          textAlign: TextAlign.center,
          style: GoogleFonts.playfairDisplay(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppColors.green,
          ),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: _ManagerPinkButton(label: 'Refresh', onPressed: loading ? null : onRefresh),
        ),
        const SizedBox(height: 16),
        for (final message in messages) ...[
          _CustomerMessageCard(
            message: message,
            replyController: replyControllers[message['id'] as String]!,
            onSave: () => onSaveReply(message['id'] as String),
            onClear: () => onClearReply(message['id'] as String),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class _FlowerStatCard extends StatelessWidget {
  const _FlowerStatCard({
    required this.width,
    required this.value,
    required this.label,
  });

  final double width;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: _FlowerPanel(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 48,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: AppColors.pink,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 13,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: AppColors.green,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBreakdownChart extends StatelessWidget {
  const _StatusBreakdownChart({
    required this.pending,
    required this.approved,
    required this.cancelled,
  });

  final int pending;
  final int approved;
  final int cancelled;

  @override
  Widget build(BuildContext context) {
    final total = pending + approved + cancelled;
    final maxValue = [pending, approved, cancelled, 1].reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Reservation status breakdown',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.green,
          ),
        ),
        const SizedBox(height: 28),
        if (total == 0)
          Text(
            'No data yet',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade500),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _BarColumn(
                label: 'Pending',
                value: pending,
                maxValue: maxValue,
                color: const Color(0xFFFFC107),
              ),
              _BarColumn(
                label: 'Approved',
                value: approved,
                maxValue: maxValue,
                color: const Color(0xFF4CAF50),
              ),
              _BarColumn(
                label: 'Cancelled',
                value: cancelled,
                maxValue: maxValue,
                color: Colors.grey.shade400,
              ),
            ],
          ),
      ],
    );
  }
}

class _BarColumn extends StatelessWidget {
  const _BarColumn({
    required this.label,
    required this.value,
    required this.maxValue,
    required this.color,
  });

  final String label;
  final int value;
  final int maxValue;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const maxBarHeight = 120.0;
    final barHeight = value == 0 ? 0.0 : (value / maxValue) * maxBarHeight;

    return Column(
      children: [
        Text(
          '$value',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.dark,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 56,
          height: maxBarHeight,
          alignment: Alignment.bottomCenter,
          child: Container(
            width: 48,
            height: barHeight,
            decoration: BoxDecoration(
              color: value == 0 ? Colors.transparent : color,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700),
        ),
      ],
    );
  }
}

class _ReservationTrendChart extends StatelessWidget {
  const _ReservationTrendChart({
    required this.bookings,
    required this.income,
  });

  final List<int> bookings;
  final List<double> income;

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'];

  @override
  Widget build(BuildContext context) {
    final bookingValues = bookings.length >= 6
        ? bookings.take(6).toList()
        : List<int>.filled(6, 0);
    final incomeValues = income.length >= 6
        ? income.take(6).map((v) => v.round()).toList()
        : List<int>.filled(6, 0);
    final maxBooking = bookingValues.isEmpty
        ? 1
        : bookingValues.reduce((a, b) => a > b ? a : b).clamp(1, 999);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Reservation trend',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.green,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Bars: bookings   Line: approved income',
          style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 6; i++)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (bookingValues[i] > 0)
                        Container(
                          width: 28,
                          height: (bookingValues[i] / maxBooking) * 90,
                          decoration: const BoxDecoration(
                            color: Color(0xFF4CAF50),
                            borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        _months[i],
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        CustomPaint(
          size: const Size(double.infinity, 12),
          painter: _TrendLinePainter(
            values: incomeValues,
            maxValue: incomeValues.reduce((a, b) => a > b ? a : b).clamp(1, 999),
          ),
        ),
      ],
    );
  }
}

class _TrendLinePainter extends CustomPainter {
  _TrendLinePainter({required this.values, required this.maxValue});

  final List<int> values;
  final int maxValue;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.dark
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = AppColors.dark
      ..style = PaintingStyle.fill;

    final step = size.width / (values.length - 1);
    final path = Path();

    for (var i = 0; i < values.length; i++) {
      final x = i * step;
      final y = size.height - (values[i] / maxValue) * (size.height - 4);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 3, dotPaint);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TrendLinePainter oldDelegate) =>
      oldDelegate.values != values;
}

class _GuestFeedbackSection extends StatelessWidget {
  const _GuestFeedbackSection({
    required this.reviews,
    required this.showAll,
    required this.onToggleShowAll,
  });

  final List<Map<String, dynamic>> reviews;
  final bool showAll;
  final VoidCallback onToggleShowAll;

  static final _dateFormat = DateFormat('d MMM yyyy, HH:mm');

  @override
  Widget build(BuildContext context) {
    final visible = showAll ? reviews : reviews.take(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Guest feedback',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.green,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Recent customer feedback (stars + comment).',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            if (reviews.length > 1)
              TextButton(
                onPressed: onToggleShowAll,
                child: Text(showAll ? 'Show less' : 'View all'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (reviews.isEmpty)
          Text(
            'No reviews yet.',
            style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600),
          )
        else
          for (final review in visible)
            _ReviewCard(review: review, dateFormat: _dateFormat),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.dateFormat,
  });

  final Map<String, dynamic> review;
  final DateFormat dateFormat;

  @override
  Widget build(BuildContext context) {
    final name = review['user_name'] as String? ?? 'Guest';
    final rating = (review['rating'] as num?)?.toDouble() ?? 0;
    final comment = review['comment'] as String? ?? '';
    final createdAt = DateTime.tryParse(review['created_at'] as String? ?? '');
    final imageUrl = review['image_url'] as String? ?? AppNetworkImages.about;

    return InkWell(
      onTap: () {
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(name, style: GoogleFonts.playfairDisplay()),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: List.generate(
                    5,
                    (index) => Icon(
                      Icons.star,
                      size: 18,
                      color: index < rating.round()
                          ? AppColors.dark
                          : Colors.grey.shade300,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('"$comment"'),
                if (createdAt != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    dateFormat.format(createdAt),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          ),
        );
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F9F0),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF8BC34A)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 88,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.network(
                      imageUrl,
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 72,
                        height: 72,
                        color: Colors.grey.shade200,
                        child: Icon(Icons.image, color: Colors.grey.shade400),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: List.generate(
                      5,
                      (index) => Icon(
                        Icons.star,
                        size: 16,
                        color: index < rating.round()
                            ? AppColors.dark
                            : Colors.grey.shade300,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '"$comment"',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  if (createdAt != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      dateFormat.format(createdAt),
                      style: GoogleFonts.poppins(
                        fontSize: 11,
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
    );
  }
}

class _CustomerMessageCard extends StatelessWidget {
  const _CustomerMessageCard({
    required this.message,
    required this.replyController,
    required this.onSave,
    required this.onClear,
  });

  final Map<String, dynamic> message;
  final TextEditingController replyController;
  final VoidCallback onSave;
  final VoidCallback onClear;

  static final _dateFormat = DateFormat('d MMM yyyy, HH:mm');

  @override
  Widget build(BuildContext context) {
    final name = message['name'] as String? ?? 'Guest';
    final email = message['email'] as String? ?? '';
    final body = message['message'] as String? ?? message['body'] as String? ?? '';
    final createdAt = DateTime.tryParse(message['created_at'] as String? ?? '');

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F9F0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF8BC34A), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            name,
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$email${createdAt != null ? ' • ${_dateFormat.format(createdAt)}' : ''}',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: GoogleFonts.poppins(fontSize: 14, color: AppColors.dark),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: replyController,
            minLines: 3,
            maxLines: 5,
            style: GoogleFonts.poppins(fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Write a reply..',
              hintStyle: GoogleFonts.poppins(
                color: Colors.grey.shade400,
                fontSize: 14,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(14),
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
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _ManagerPinkButton(label: 'Save reply', onPressed: onSave),
              const SizedBox(width: 10),
              _ManagerPinkButton(label: 'Clear', onPressed: onClear, compact: true),
            ],
          ),
        ],
      ),
    );
  }
}

class _ContentManagementPanel extends StatefulWidget {
  const _ContentManagementPanel({
    required this.loading,
    required this.cards,
    required this.onRefresh,
    required this.onSave,
    required this.onAdd,
    required this.onUpdate,
    required this.onDelete,
    this.bookingCatalog,
    this.initialTab,
    this.pendingFacilityEdit,
    this.onPendingFacilityEditConsumed,
  });

  final bool loading;
  final List<Map<String, dynamic>> cards;
  final List<Map<String, dynamic>>? bookingCatalog;
  final VoidCallback onRefresh;
  final Future<void> Function(Map<String, dynamic> card, bool isNew) onSave;
  final Future<void> Function(
    String section,
    String type,
    String title,
    String body,
    String imagePath,
  ) onAdd;
  final Future<void> Function(
    String id,
    String section,
    String type,
    String title,
    String body,
    String imagePath,
  ) onUpdate;
  final Future<void> Function(String id, {String? section}) onDelete;
  final int? initialTab;
  final Map<String, dynamic>? pendingFacilityEdit;
  final VoidCallback? onPendingFacilityEditConsumed;

  @override
  State<_ContentManagementPanel> createState() => _ContentManagementPanelState();
}

class _ContentManagementPanelState extends State<_ContentManagementPanel> {
  static const _tabs = [
    'About Us',
    'FAQs',
    'Activities & events',
    'Facilities',
    'Policies',
  ];

  static const _tabKeys = ['about', 'faqs', 'activities', 'facilities', 'policies'];

  int _activeTab = 0;
  String? _editingId;

  final _aboutFormKey = GlobalKey();
  final _aboutTitleFocus = FocusNode();

  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _imageCtrl = TextEditingController();
  String _cardType = 'story';

  // FAQ fields
  final _faqSortCtrl = TextEditingController();
  final _faqButtonLabelCtrl = TextEditingController();
  final _faqButtonLinkCtrl = TextEditingController();

  // Activity fields
  String _actCategory = 'Promotion / upcoming event';
  final _actEventTypeCtrl = TextEditingController();
  final _actDateCtrl = TextEditingController();
  final _actBadgeCtrl = TextEditingController();
  final _actImageAltCtrl = TextEditingController();
  bool _actNotifyGuests = false;

  // Facility fields
  String _facType = 'Room';
  String _facRateType = 'Per night';
  String _facRoomSize = 'Select size';
  final _facPriceCtrl = TextEditingController();

  static const _facRoomSizeOptions = [
    'Select size',
    'Standard',
    'Couple',
    'Large',
  ];

  static const _facRateTypeOptions = [
    'Per night',
    'Per day',
    'Per event',
  ];

  String _normalizeFacRoomSize(String? value) {
    if (value == null || value.isEmpty || value == 'Select size') {
      return 'Select size';
    }
    final lower = value.toLowerCase();
    if (lower.contains('large') || lower == 'big') return 'Large';
    if (lower.contains('couple')) return 'Couple';
    if (lower.contains('small') ||
        lower.contains('medium') ||
        lower.contains('standard')) {
      return 'Standard';
    }
    return _facRoomSizeOptions.contains(value) ? value : 'Standard';
  }

  String _normalizeFacRateType(String? value) {
    final raw = value ?? 'Per night';
    final lower = raw.toLowerCase();
    if (lower.contains('day')) return 'Per day';
    if (lower.contains('event')) return 'Per event';
    return 'Per night';
  }

  // Policy fields
  String _policyType = 'General policy';

  Uint8List? _pickedImageBytes;
  String? _pickedImageFileName;

  // Quick notice fields (activities tab)
  final _promoTitleCtrl = TextEditingController();
  final _promoDetailsCtrl = TextEditingController();
  final _eventNoticeTitleCtrl = TextEditingController();
  final _eventNoticeDateCtrl = TextEditingController();
  final _eventNoticeDescCtrl = TextEditingController();
  String? _editingQuickType;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _applyPendingFacilityEdit();
  }

  @override
  void didUpdateWidget(covariant _ContentManagementPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab ||
        widget.pendingFacilityEdit != oldWidget.pendingFacilityEdit) {
      _applyPendingFacilityEdit();
    }
  }

  void _applyPendingFacilityEdit() {
    if (widget.initialTab != null) {
      _activeTab = widget.initialTab!;
    }
    final pending = widget.pendingFacilityEdit;
    if (pending == null && widget.initialTab != 3) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _resetForm();
        if (pending != null) {
          _populateFromCard(pending);
        }
      });
      widget.onPendingFacilityEditConsumed?.call();
    });
  }

  @override
  void dispose() {
    _aboutTitleFocus.dispose();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _imageCtrl.dispose();
    _faqSortCtrl.dispose();
    _faqButtonLabelCtrl.dispose();
    _faqButtonLinkCtrl.dispose();
    _actEventTypeCtrl.dispose();
    _actDateCtrl.dispose();
    _actBadgeCtrl.dispose();
    _actImageAltCtrl.dispose();
    _facPriceCtrl.dispose();
    _promoTitleCtrl.dispose();
    _promoDetailsCtrl.dispose();
    _eventNoticeTitleCtrl.dispose();
    _eventNoticeDateCtrl.dispose();
    _eventNoticeDescCtrl.dispose();
    super.dispose();
  }

  String get _section => _tabKeys[_activeTab];

  List<Map<String, dynamic>> get _sectionCards =>
      widget.cards.where((card) => card['section'] == _section).toList();

  List<Map<String, dynamic>> get _storyCards =>
      _sectionCards.where((c) => c['type'] != 'credential').toList();

  List<Map<String, dynamic>> get _credentialCards =>
      _sectionCards.where((c) => c['type'] == 'credential').toList();

  List<Map<String, dynamic>> get _faqCards =>
      _sectionCards.where((c) => c['type'] == 'faq').toList()
        ..sort((a, b) =>
            ((a['sort_order'] as num?)?.toInt() ?? 0).compareTo(
              (b['sort_order'] as num?)?.toInt() ?? 0,
            ));

  List<Map<String, dynamic>> get _activityCards =>
      _sectionCards.where((c) => c['type'] == 'activity').toList();

  List<Map<String, dynamic>> get _quickPromotionCards =>
      _sectionCards.where((c) => c['type'] == 'quick_promotion').toList();

  List<Map<String, dynamic>> get _quickEventCards =>
      _sectionCards.where((c) => c['type'] == 'quick_event').toList();

  List<Map<String, dynamic>> get _facilityCards {
    final catalog = widget.bookingCatalog;
    if (catalog != null) {
      return catalog.map(ApiService.roomRowToContentCard).toList();
    }
    return _sectionCards.where((c) => c['type'] == 'facility').toList();
  }

  List<Map<String, dynamic>> get _policyCards =>
      _sectionCards.where((c) => c['type'] == 'policy').toList();

  void _resetForm() {
    _editingId = null;
    _editingQuickType = null;
    _titleCtrl.clear();
    _bodyCtrl.clear();
    _imageCtrl.clear();
    _cardType = 'story';
    _faqSortCtrl.clear();
    _faqButtonLabelCtrl.clear();
    _faqButtonLinkCtrl.clear();
    _actCategory = 'Promotion / upcoming event';
    _actEventTypeCtrl.clear();
    _actDateCtrl.clear();
    _actBadgeCtrl.clear();
    _actImageAltCtrl.clear();
    _actNotifyGuests = false;
    _facType = 'Room';
    _facRateType = 'Per night';
    _facRoomSize = 'Select size';
    _facPriceCtrl.clear();
    _policyType = 'General policy';
    _pickedImageBytes = null;
    _pickedImageFileName = null;
    _promoTitleCtrl.clear();
    _promoDetailsCtrl.clear();
    _eventNoticeTitleCtrl.clear();
    _eventNoticeDateCtrl.clear();
    _eventNoticeDescCtrl.clear();
  }

  void _startAdd() {
    setState(_resetForm);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final formContext = _aboutFormKey.currentContext;
      if (formContext != null) {
        Scrollable.ensureVisible(
          formContext,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          alignment: 0.05,
        );
      }
      _aboutTitleFocus.requestFocus();
    });
  }

  void _populateFromCard(Map<String, dynamic> card) {
    _editingId = card['id'] as String;
    _titleCtrl.text = card['title'] as String? ?? '';
    _bodyCtrl.text = card['body'] as String? ?? '';
    _imageCtrl.text = card['image_path'] as String? ?? '';
    _cardType = card['type'] as String? ?? 'story';
    _faqSortCtrl.text = '${card['sort_order'] ?? ''}';
    _faqButtonLabelCtrl.text = card['button_label'] as String? ?? '';
    _faqButtonLinkCtrl.text = card['button_link'] as String? ?? '';
    _actCategory = card['category'] as String? ?? 'Promotion / upcoming event';
    _actEventTypeCtrl.text = card['event_type'] as String? ?? '';
    _actDateCtrl.text = card['date_label'] as String? ?? '';
    _actBadgeCtrl.text = card['badge_label'] as String? ?? '';
    _actImageAltCtrl.text = card['image_alt'] as String? ?? '';
    _actNotifyGuests = card['notify_guests'] as bool? ?? false;
    _facType = card['facility_type'] as String? ?? 'Room';
    _facRateType = _normalizeFacRateType(card['rate_type'] as String?);
    _facRoomSize = _normalizeFacRoomSize(card['room_size'] as String?);
    _facPriceCtrl.text = card['price'] as String? ?? '';
    _policyType = card['policy_type'] as String? ?? 'General policy';
    _pickedImageBytes = null;
    _pickedImageFileName = null;
  }

  Future<void> _pickContentImage() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      allowMultiple: false,
      withData: true,
    );

    if (!mounted || result == null || result.files.isEmpty) return;

    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read the selected image. Try again.')),
      );
      return;
    }

    setState(() {
      _pickedImageFileName = file.name;
      _pickedImageBytes = bytes;
    });
  }

  bool _isNetworkImage(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  Future<String?> _resolveImagePath({bool allowSkipFailedUpload = false}) async {
    if (_pickedImageBytes != null && _pickedImageFileName != null) {
      final url = await ApiService.instance.uploadContentImage(
        fileName: _pickedImageFileName!,
        bytes: _pickedImageBytes!,
      );
      if (url == null || url.isEmpty) {
        if (mounted) {
          final detail = ApiService.instance.lastContentImageUploadError;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                detail == null || detail.isEmpty
                    ? 'Could not upload image. Try again.'
                    : 'Could not upload image: $detail',
              ),
            ),
          );
        }
        if (allowSkipFailedUpload) {
          return _imageCtrl.text.trim();
        }
        return null;
      }
      return url;
    }
    return _imageCtrl.text.trim();
  }

  Widget _buildImagePicker({String label = 'Image (optional)'}) {
    final existingPath = _imageCtrl.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _pickContentImage,
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(
            _pickedImageFileName ??
                (existingPath.isNotEmpty ? 'Change image' : 'Choose image'),
            style: GoogleFonts.poppins(fontSize: 13),
          ),
        ),
        if (_pickedImageBytes != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              _pickedImageBytes!,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          if (_pickedImageFileName != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _pickedImageFileName!,
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
              ),
            ),
        ] else if (existingPath.isNotEmpty && _isNetworkImage(existingPath)) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              existingPath,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ],
      ],
    );
  }

  void _startEdit(Map<String, dynamic> card) {
    setState(() {
      _resetForm();
      _populateFromCard(card);
    });
  }

  void _startEditQuick(Map<String, dynamic> card) {
    setState(() {
      _resetForm();
      _editingId = card['id'] as String;
      _editingQuickType = card['type'] as String?;
      if (_editingQuickType == 'quick_promotion') {
        _promoTitleCtrl.text = card['title'] as String? ?? '';
        _promoDetailsCtrl.text = card['body'] as String? ?? '';
      } else {
        _eventNoticeTitleCtrl.text = card['title'] as String? ?? '';
        _eventNoticeDateCtrl.text = card['date_label'] as String? ?? '';
        _eventNoticeDescCtrl.text = card['body'] as String? ?? '';
      }
    });
  }

  Future<void> _submitAboutForm() async {
    if (_submitting) return;

    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title and body are required')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final imagePath =
          await _resolveImagePath(allowSkipFailedUpload: true) ?? '';
      final isNew = _editingId == null;
      await widget.onSave({
        if (!isNew) 'id': _editingId,
        'section': 'about',
        'type': _cardType,
        'title': title,
        'body': body,
        'image_path': imagePath,
      }, isNew);
      if (!mounted) return;
      _resetForm();
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isNew ? 'Card added' : 'Card updated')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save card: $error')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _saveCard(Map<String, dynamic> card, {required bool isNew}) async {
    await widget.onSave(card, isNew);
    if (!mounted) return;
    _resetForm();
    setState(() {});
  }

  Future<void> _submitFaq() async {
    final question = _titleCtrl.text.trim();
    final answer = _bodyCtrl.text.trim();
    if (question.isEmpty || answer.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Question and answer are required')),
      );
      return;
    }
    final isNew = _editingId == null;
    await _saveCard({
      if (!isNew) 'id': _editingId,
      'section': 'faqs',
      'type': 'faq',
      'title': question,
      'body': answer,
      'sort_order': int.tryParse(_faqSortCtrl.text.trim()) ?? 0,
      'button_label': _faqButtonLabelCtrl.text.trim(),
      'button_link': _faqButtonLinkCtrl.text.trim(),
      'image_path': '',
    }, isNew: isNew);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(isNew ? 'FAQ added' : 'FAQ updated')),
    );
  }

  Future<void> _submitActivity() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title and description are required')),
      );
      return;
    }
    final isNew = _editingId == null;
    final imagePath = await _resolveImagePath();
    if (imagePath == null) return;
    await _saveCard({
      if (!isNew) 'id': _editingId,
      'section': 'activities',
      'type': 'activity',
      'category': _actCategory,
      'event_type': _actEventTypeCtrl.text.trim(),
      'title': title,
      'date_label': _actDateCtrl.text.trim(),
      'body': body,
      'badge_label': _actBadgeCtrl.text.trim(),
      'image_path': imagePath,
      'image_alt': _actImageAltCtrl.text.trim(),
      'notify_guests': _actNotifyGuests,
    }, isNew: isNew);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(isNew ? 'Activity added' : 'Activity updated')),
    );
  }

  Future<void> _submitFacility() async {
    final name = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Facility name is required')),
      );
      return;
    }
    final isNew = _editingId == null;
    final imagePath = await _resolveImagePath(allowSkipFailedUpload: true);
    if (imagePath == null) return;
    await _saveCard({
      if (!isNew) 'id': _editingId,
      'section': 'facilities',
      'type': 'facility',
      'facility_type': _facType,
      'title': name,
      'rate_type': _facRateType,
      'room_size': _facRoomSize,
      'price': _facPriceCtrl.text.trim(),
      'body': body,
      'image_path': imagePath,
    }, isNew: isNew);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(isNew ? 'Facility added' : 'Facility updated')),
    );
  }

  Future<void> _submitPolicy() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Policy title and description are required')),
      );
      return;
    }
    final isNew = _editingId == null;
    final imagePath = await _resolveImagePath();
    if (imagePath == null) return;
    await _saveCard({
      if (!isNew) 'id': _editingId,
      'section': 'policies',
      'type': 'policy',
      'policy_type': _policyType,
      'title': title,
      'body': body,
      'image_path': imagePath,
    }, isNew: isNew);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(isNew ? 'Policy added' : 'Policy updated')),
    );
  }

  Future<void> _submitQuickPromotion() async {
    final title = _promoTitleCtrl.text.trim();
    final details = _promoDetailsCtrl.text.trim();
    if (title.isEmpty || details.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title and details are required')),
      );
      return;
    }
    final isNew = _editingQuickType != 'quick_promotion' || _editingId == null;
    await _saveCard({
      if (!isNew) 'id': _editingId,
      'section': 'activities',
      'type': 'quick_promotion',
      'title': title,
      'body': details,
      'image_path': '',
    }, isNew: isNew);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Promotion notice saved')),
    );
  }

  Future<void> _submitQuickEvent() async {
    final title = _eventNoticeTitleCtrl.text.trim();
    final desc = _eventNoticeDescCtrl.text.trim();
    if (title.isEmpty || desc.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Event title and description are required')),
      );
      return;
    }
    final isNew = _editingQuickType != 'quick_event' || _editingId == null;
    await _saveCard({
      if (!isNew) 'id': _editingId,
      'section': 'activities',
      'type': 'quick_event',
      'title': title,
      'date_label': _eventNoticeDateCtrl.text.trim(),
      'body': desc,
      'image_path': '',
    }, isNew: isNew);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Event notice saved')),
    );
  }

  Future<void> _deleteCard(String id, String label) async {
    if (id.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete $label: missing id')),
      );
      return;
    }

    if (label == 'Facility') {
      var name = 'this facility';
      for (final card in _facilityCards) {
        if (card['id']?.toString() == id) {
          name = card['title'] as String? ?? name;
          break;
        }
      }
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete facility?'),
          content: Text(
            'Remove "$name" from the booking catalog? '
            'Guests will no longer be able to book this unit.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }

    try {
      await widget.onDelete(
        id,
        section: label == 'Facility' ? 'facilities' : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$label deleted')),
      );
      setState(_resetForm);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete $label: $error')),
      );
    }
  }

  Widget _sectionHint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: _FlowerPanel(
        borderColor: const Color(0xFFC8E6C9),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Text(
          text,
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
        ),
      ),
    );
  }

  Widget _twoColumn({required Widget left, required Widget right}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 20.0;
        final twoCol = constraints.maxWidth >= 900;
        final width = twoCol ? (constraints.maxWidth - gap) / 2 : constraints.maxWidth;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(width: width, child: left),
            SizedBox(width: width, child: right),
          ],
        );
      },
    );
  }

  Widget _listHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.green,
      ),
    );
  }

  Widget _formHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.dark,
      ),
    );
  }

  Widget _buildAboutEmptyHint() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(
            'No cards yet for About Us.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 13),
          ),
          const SizedBox(height: 14),
          _ManagerPinkButton(label: 'Add card', onPressed: _startAdd),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Or use the ',
                style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 13),
              ),
              TextButton(
                onPressed: _startAdd,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: AppColors.pink,
                ),
                child: Text(
                  'Add',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                ' form on the left.',
                style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAboutContent() {
    return _twoColumn(
      left: _FlowerPanel(
        child: Column(
          key: _aboutFormKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _formHeader('Add / edit card'),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _cardType,
              decoration: const InputDecoration(labelText: 'Card type'),
              items: const [
                DropdownMenuItem(value: 'story', child: Text('Story / mission / vision')),
                DropdownMenuItem(value: 'credential', child: Text('Credential card')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _cardType = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              focusNode: _aboutTitleFocus,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bodyCtrl,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Body',
                alignLabelWithHint: true,
              ),
            ),
            if (_cardType == 'credential') ...[
              const SizedBox(height: 12),
              _buildImagePicker(label: 'Credential image (optional)'),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _ManagerPinkButton(
                  label: _editingId == null ? 'Add card' : 'Save changes',
                  onPressed: _submitting ? null : _submitAboutForm,
                ),
                _ManagerPinkButton(
                  label: 'Cancel',
                  compact: true,
                  onPressed: () => setState(_resetForm),
                ),
              ],
            ),
          ],
        ),
      ),
      right: _FlowerPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _listHeader('Story / credential cards'),
            const SizedBox(height: 16),
            if (_sectionCards.isEmpty)
              _buildAboutEmptyHint()
            else ...[
              for (final card in _storyCards)
                _ContentCardTile(
                  card: card,
                  onEdit: () => _startEdit(card),
                  onDelete: () => _deleteCard(card['id'] as String, 'Card'),
                ),
              if (_credentialCards.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Credential cards',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dark,
                  ),
                ),
                const SizedBox(height: 12),
                for (final card in _credentialCards)
                  _ContentCardTile(
                    card: card,
                    onEdit: () => _startEdit(card),
                    onDelete: () => _deleteCard(card['id'] as String, 'Card'),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFaqsContent() {
    return _twoColumn(
      left: _FlowerPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _formHeader('Add / edit FAQ'),
            const SizedBox(height: 16),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Question'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bodyCtrl,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Answer',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _faqSortCtrl,
              decoration: const InputDecoration(labelText: 'Sort order'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _faqButtonLabelCtrl,
              decoration: const InputDecoration(labelText: 'Optional button label'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _faqButtonLinkCtrl,
              decoration: const InputDecoration(
                labelText: 'Optional button link',
                hintText: 'book.html',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _ManagerPinkButton(
                  label: _editingId == null ? 'Add FAQ' : 'Save FAQ',
                  onPressed: widget.loading ? null : _submitFaq,
                ),
                const SizedBox(width: 10),
                _ManagerPinkButton(
                  label: 'Cancel',
                  compact: true,
                  onPressed: () => setState(_resetForm),
                ),
              ],
            ),
          ],
        ),
      ),
      right: _FlowerPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _listHeader('Current FAQs'),
            const SizedBox(height: 16),
            if (_faqCards.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'No FAQs yet.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(color: Colors.grey.shade600),
                ),
              )
            else
              for (final card in _faqCards)
                _ContentCardTile(
                  card: card,
                  subtitle: card['button_label'] != null &&
                          (card['button_label'] as String).isNotEmpty
                      ? 'Button: ${card['button_label']}'
                      : null,
                  onEdit: () => _startEdit(card),
                  onDelete: () => _deleteCard(card['id'] as String, 'FAQ'),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivitiesContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _twoColumn(
          left: _FlowerPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _formHeader('Add / edit activity or event'),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _actCategory,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(
                      value: 'Promotion / upcoming event',
                      child: Text('Promotion / upcoming event'),
                    ),
                    DropdownMenuItem(
                      value: 'Past celebration',
                      child: Text('Past celebration'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _actCategory = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _actEventTypeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Event type',
                    hintText: 'Wedding, Birthday, Corporate',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _actDateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Date / validity label',
                    hintText: 'March 2025 or Promo - valid through Dec 2025',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bodyCtrl,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _actBadgeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Badge label',
                    hintText: 'Promotion or Past event',
                  ),
                ),
                const SizedBox(height: 12),
                _buildImagePicker(),
                const SizedBox(height: 12),
                TextField(
                  controller: _actImageAltCtrl,
                  decoration: const InputDecoration(labelText: 'Image alt text'),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Notify all guests when saving a promotion',
                    style: GoogleFonts.poppins(fontSize: 13),
                  ),
                  value: _actNotifyGuests,
                  activeColor: AppColors.pink,
                  onChanged: (v) => setState(() => _actNotifyGuests = v ?? false),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _ManagerPinkButton(
                      label: _editingId == null ? 'Add activity' : 'Save activity',
                      onPressed: widget.loading ? null : _submitActivity,
                    ),
                    const SizedBox(width: 10),
                    _ManagerPinkButton(
                      label: 'Cancel',
                      compact: true,
                      onPressed: () => setState(_resetForm),
                    ),
                  ],
                ),
              ],
            ),
          ),
          right: _FlowerPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _listHeader('Activities showcase'),
                const SizedBox(height: 16),
                if (_activityCards.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No activities yet.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(color: Colors.grey.shade600),
                    ),
                  )
                else
                  for (final card in _activityCards)
                    _ContentCardTile(
                      card: card,
                      subtitle: [
                        card['category'],
                        card['event_type'],
                        card['date_label'],
                      ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                      onEdit: () => _startEdit(card),
                      onDelete: () => _deleteCard(card['id'] as String, 'Activity'),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _twoColumn(
          left: _FlowerPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _listHeader('Quick promotion notice'),
                const SizedBox(height: 6),
                Text(
                  'Send a short promotion alert to all guests (no showcase card).',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _promoTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Title *',
                    hintText: 'e.g. Summer stay discount',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _promoDetailsCtrl,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Details *',
                    hintText: 'Describe the offer...',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _ManagerPinkButton(
                      label: 'Save promotion',
                      onPressed: widget.loading ? null : _submitQuickPromotion,
                    ),
                    const SizedBox(width: 10),
                    _ManagerPinkButton(
                      label: 'Cancel',
                      compact: true,
                      onPressed: () => setState(() {
                        _promoTitleCtrl.clear();
                        _promoDetailsCtrl.clear();
                        if (_editingQuickType == 'quick_promotion') {
                          _editingId = null;
                          _editingQuickType = null;
                        }
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _QuickNoticeList(
                  cards: _quickPromotionCards,
                  emptyLabel: 'None yet.',
                  onEdit: _startEditQuick,
                  onDelete: (id) => _deleteCard(id, 'Promotion notice'),
                ),
              ],
            ),
          ),
          right: _FlowerPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _listHeader('Quick event notice'),
                const SizedBox(height: 6),
                Text(
                  'Notify guests about an upcoming event (no showcase card).',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _eventNoticeTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Event title *',
                    hintText: 'e.g. Pool party weekend',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _eventNoticeDateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Event date',
                    hintText: 'dd/mm/yyyy',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _eventNoticeDescCtrl,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Description *',
                    hintText: 'What guests should know...',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _ManagerPinkButton(
                      label: 'Save event',
                      onPressed: widget.loading ? null : _submitQuickEvent,
                    ),
                    const SizedBox(width: 10),
                    _ManagerPinkButton(
                      label: 'Cancel',
                      compact: true,
                      onPressed: () => setState(() {
                        _eventNoticeTitleCtrl.clear();
                        _eventNoticeDateCtrl.clear();
                        _eventNoticeDescCtrl.clear();
                        if (_editingQuickType == 'quick_event') {
                          _editingId = null;
                          _editingQuickType = null;
                        }
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _QuickNoticeList(
                  cards: _quickEventCards,
                  emptyLabel: 'None yet.',
                  onEdit: _startEditQuick,
                  onDelete: (id) => _deleteCard(id, 'Event notice'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFacilitiesContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHint(
          'Manage the same rooms, cottages, and event halls that guests pick when booking. '
          'Changes here update the booking catalog immediately.',
        ),
        _twoColumn(
          left: _FlowerPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _formHeader('Add / edit facility'),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _facType,
                  decoration: const InputDecoration(labelText: 'Facility type'),
                  items: const [
                    DropdownMenuItem(value: 'Room', child: Text('Room')),
                    DropdownMenuItem(value: 'Cottage', child: Text('Cottage')),
                    DropdownMenuItem(value: 'Event Hall', child: Text('Event Hall')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _facType = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleCtrl,
                  decoration: InputDecoration(
                    labelText: _facType == 'Room' ? 'Room name' : 'Facility name',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _facRateType,
                  decoration: const InputDecoration(labelText: 'Rate type'),
                  items: [
                    for (final option in _facRateTypeOptions)
                      DropdownMenuItem(value: option, child: Text(option)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _facRateType = v);
                  },
                ),
                if (_facType == 'Room') ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _facRoomSize,
                    decoration: const InputDecoration(labelText: 'Room size (for rooms)'),
                    items: [
                      for (final option in _facRoomSizeOptions)
                        DropdownMenuItem(value: option, child: Text(option)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _facRoomSize = v);
                    },
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _facPriceCtrl,
                  decoration: const InputDecoration(labelText: 'Price (PHP)'),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                _buildImagePicker(),
                const SizedBox(height: 12),
                TextField(
                  controller: _bodyCtrl,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Short room description.',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _ManagerPinkButton(
                      label: _editingId == null ? 'Add facility to catalog' : 'Save facility',
                      onPressed: widget.loading ? null : _submitFacility,
                    ),
                    const SizedBox(width: 10),
                    _ManagerPinkButton(
                      label: 'Cancel',
                      compact: true,
                      onPressed: () => setState(_resetForm),
                    ),
                  ],
                ),
              ],
            ),
          ),
          right: _FlowerPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _listHeader('Facilities catalog'),
                const SizedBox(height: 16),
                if (_facilityCards.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No bookable facilities yet. Add rooms, cottages, or event halls — '
                      'they will appear here and in guest booking.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(color: Colors.grey.shade600),
                    ),
                  )
                else
                  for (final card in _facilityCards)
                    _ContentCardTile(
                      card: card,
                      subtitle: [
                        card['facility_type'],
                        card['rate_type'],
                        card['price'] != null && (card['price'] as String).isNotEmpty
                            ? '₱${card['price']}'
                            : null,
                      ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                      onEdit: () => _startEdit(card),
                      onDelete: () => _deleteCard(
                        card['id']?.toString() ?? '',
                        'Facility',
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPoliciesContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHint('Add and manage policy cards shown on the customer Policies page.'),
        _twoColumn(
          left: _FlowerPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _formHeader('Add / edit policy'),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _policyType,
                  decoration: const InputDecoration(labelText: 'Policy type'),
                  items: const [
                    DropdownMenuItem(value: 'General policy', child: Text('General policy')),
                    DropdownMenuItem(value: 'House rules', child: Text('House rules')),
                    DropdownMenuItem(value: 'Safety', child: Text('Safety')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _policyType = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(labelText: 'Policy title'),
                ),
                const SizedBox(height: 12),
                _buildImagePicker(),
                const SizedBox(height: 12),
                TextField(
                  controller: _bodyCtrl,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Policy description',
                    hintText: 'Policy details',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _ManagerPinkButton(
                      label: _editingId == null ? 'Add policy' : 'Save policy',
                      onPressed: widget.loading ? null : _submitPolicy,
                    ),
                    const SizedBox(width: 10),
                    _ManagerPinkButton(
                      label: 'Cancel',
                      compact: true,
                      onPressed: () => setState(_resetForm),
                    ),
                  ],
                ),
              ],
            ),
          ),
          right: _FlowerPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _listHeader('Current policies'),
                const SizedBox(height: 16),
                if (_policyCards.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No policy entries yet.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(color: Colors.grey.shade600),
                    ),
                  )
                else
                  for (final card in _policyCards)
                    _ContentCardTile(
                      card: card,
                      subtitle: card['policy_type'] as String?,
                      onEdit: () => _startEdit(card),
                      onDelete: () => _deleteCard(card['id'] as String, 'Policy'),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FlowerPanel(
          borderColor: const Color(0xFFC8E6C9),
          child: Column(
            children: [
              Text(
                'Content management',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Manage About Us, FAQs, activities, facilities, and policies in one place. Each section updates independently on the public website.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              _ManagerTabChip(
                label: _tabs[i],
                selected: i == _activeTab,
                onTap: () => setState(() {
                  _activeTab = i;
                  _resetForm();
                }),
              ),
          ],
        ),
        const SizedBox(height: 20),
        switch (_activeTab) {
          0 => _buildAboutContent(),
          1 => _buildFaqsContent(),
          2 => _buildActivitiesContent(),
          3 => _buildFacilitiesContent(),
          4 => _buildPoliciesContent(),
          _ => _buildAboutContent(),
        },
      ],
    );
  }
}

class _QuickNoticeList extends StatelessWidget {
  const _QuickNoticeList({
    required this.cards,
    required this.emptyLabel,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Map<String, dynamic>> cards;
  final String emptyLabel;
  final void Function(Map<String, dynamic> card) onEdit;
  final void Function(String id) onDelete;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300, style: BorderStyle.solid),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          emptyLabel,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade500),
        ),
      );
    }

    return Column(
      children: [
        for (final card in cards)
          _ContentCardTile(
            card: card,
            subtitle: card['date_label'] as String?,
            onEdit: () => onEdit(card),
            onDelete: () => onDelete(card['id'] as String),
          ),
      ],
    );
  }
}

class _ManagerTabChip extends StatelessWidget {
  const _ManagerTabChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.pink : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.pink),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.pink,
          ),
        ),
      ),
    );
  }
}

class _ContentCardTile extends StatelessWidget {
  const _ContentCardTile({
    required this.card,
    required this.onEdit,
    required this.onDelete,
    this.subtitle,
  });

  final Map<String, dynamic> card;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final imagePath = card['image_path'] as String? ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            card['title'] as String? ?? '',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
          if ((card['body'] as String? ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              card['body'] as String? ?? '',
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade800),
            ),
          ],
          if (imagePath.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Image: $imagePath',
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ManagerPinkButton(label: 'Edit', compact: true, onPressed: onEdit),
              _ManagerPinkButton(label: 'Delete', compact: true, onPressed: onDelete),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReservationInformationPanel extends StatelessWidget {
  const _ReservationInformationPanel({
    required this.loading,
    required this.searchController,
    required this.bookings,
    required this.onRefresh,
    required this.onEdit,
    required this.onSearchChanged,
  });

  final bool loading;
  final TextEditingController searchController;
  final List<Map<String, dynamic>> bookings;
  final VoidCallback onRefresh;
  final Future<void> Function(Map<String, dynamic>) onEdit;
  final VoidCallback onSearchChanged;

  static final _stayFormat = DateFormat('EEE, d MMM yyyy');

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaymentEcosystemPanel(
          role: PaymentPanelRole.manager,
          onDataChanged: onRefresh,
          compact: true,
        ),
        const SizedBox(height: 24),
        _FlowerPanel(
          child: Column(
            children: [
              Text(
                'Reservation information',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text('Search', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: searchController,
                      onChanged: (_) => onSearchChanged(),
                      decoration: InputDecoration(
                        hintText: 'Name, email, record key, ID',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _ManagerPinkButton(
                    label: 'Refresh',
                    onPressed: loading ? null : onRefresh,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'View and update guest reservations. Use Edit to adjust dates, room type, or notes when needed.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _FlowerPanel(
          child: Column(
            children: [
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (bookings.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No reservations found.',
                    style: GoogleFonts.poppins(color: Colors.grey.shade600),
                  ),
                )
              else
                for (final booking in bookings)
                  _ManagerReservationCard(
                    booking: booking,
                    stayFormat: _stayFormat,
                    onEdit: () => onEdit(booking),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ManagerReservationCard extends StatelessWidget {
  const _ManagerReservationCard({
    required this.booking,
    required this.stayFormat,
    required this.onEdit,
  });

  final Map<String, dynamic> booking;
  final DateFormat stayFormat;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final status = booking['status'] as String? ?? 'pending';
    final isConfirmed = status == 'confirmed';
    final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
    final checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
    final cottages = booking['cottages'] ?? 0;
    final eventHall = booking['event_hall'] as bool? ?? false;

    final stayLabel = checkIn != null && checkOut != null
        ? '${stayFormat.format(checkIn)} – ${stayFormat.format(checkOut)}'
        : '—';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F9F0),
        borderRadius: BorderRadius.circular(10),
        border: const Border(
          top: BorderSide(color: Color(0xFF8BC34A), width: 3),
          bottom: BorderSide(color: Color(0xFF8BC34A), width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isConfirmed
                        ? const Color(0xFFE8F5E9)
                        : const Color(0xFFFFE0B2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isConfirmed ? 'CONFIRMED' : 'PENDING',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isConfirmed ? AppColors.green : const Color(0xFFE65100),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  booking['guest_name'] as String? ?? 'Guest',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'ID: ${booking['id']} • Stay: $stayLabel • Record key: ${booking['record_key'] ?? '—'}',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Room: ${booking['room_name'] ?? '—'} • Cottages: $cottages • Event hall: ${eventHall ? 'Yes' : 'No'}',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
          _ManagerPinkButton(label: 'Edit', compact: true, onPressed: onEdit),
        ],
      ),
    );
  }
}

class _ManagerCalendarPanel extends StatelessWidget {
  const _ManagerCalendarPanel({
    required this.loading,
    required this.month,
    required this.fullyBookedDates,
    required this.partiallyBookedDates,
    required this.blockedDates,
    required this.facilities,
    required this.unavailableFacilityIds,
    required this.selectedDate,
    required this.appointments,
    required this.onRefresh,
    required this.onSelectDate,
    required this.onBlock,
    required this.onUnblock,
    required this.onClear,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onEditFacility,
    required this.onDeleteFacility,
    required this.onAddFacility,
  });

  final bool loading;
  final DateTime month;
  final Set<DateTime> fullyBookedDates;
  final Set<DateTime> partiallyBookedDates;
  final Set<DateTime> blockedDates;
  final List<Map<String, dynamic>> facilities;
  final Set<String> unavailableFacilityIds;
  final DateTime? selectedDate;
  final List<Map<String, dynamic>> appointments;
  final VoidCallback onRefresh;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onBlock;
  final VoidCallback onUnblock;
  final VoidCallback onClear;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<Map<String, dynamic>> onEditFacility;
  final Future<void> Function(String id, String name) onDeleteFacility;
  final VoidCallback onAddFacility;

  static const _weekdays = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];
  static final _dateKeyFormat = DateFormat('yyyy-MM-dd');
  static final _stayFormat = DateFormat('EEE, d MMM yyyy');

  DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  _CalendarDayStatus _statusFor(DateTime date) {
    final normalized = _dateOnly(date);
    final today = _dateOnly(DateTime.now());
    if (normalized.isBefore(today)) return _CalendarDayStatus.past;
    if (blockedDates.contains(normalized)) return _CalendarDayStatus.blocked;
    if (fullyBookedDates.contains(normalized)) return _CalendarDayStatus.booked;
    if (partiallyBookedDates.contains(normalized)) {
      return _CalendarDayStatus.partiallyBooked;
    }
    return _CalendarDayStatus.available;
  }

  String _statusLabel(_CalendarDayStatus status) {
    switch (status) {
      case _CalendarDayStatus.past:
        return 'Past';
      case _CalendarDayStatus.booked:
        return 'Fully booked';
      case _CalendarDayStatus.partiallyBooked:
        return 'Partially booked';
      case _CalendarDayStatus.blocked:
        return 'Blocked';
      case _CalendarDayStatus.available:
        return 'Available';
    }
  }

  String _facilityStatusLabel(String facilityId, DateTime? selected) {
    if (selected == null) return '—';
    final normalized = _dateOnly(selected);
    if (blockedDates.contains(normalized)) return 'Closed';
    if (unavailableFacilityIds.contains(facilityId)) return 'Booked';
    return 'Available';
  }

  String _priceUnitLabel(String? unit) {
    switch (unit) {
      case 'day':
        return 'per day';
      case 'event':
        return 'per event';
      default:
        return 'per night';
    }
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel = DateFormat('MMMM yyyy').format(month);
    final firstDay = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingBlanks = firstDay.weekday % 7;
    final selected = selectedDate == null ? null : _dateOnly(selectedDate!);
    final selectedStatus = selected == null ? null : _statusFor(selected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FlowerPanel(
          child: Column(
            children: [
              Text(
                'Calendar management',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 16),
              _ManagerPinkButton(
                label: 'Refresh',
                onPressed: loading ? null : onRefresh,
              ),
              const SizedBox(height: 12),
              Text(
                'Select a date from the calendar, then use Block / Unblock. '
                'Facility management below is synced with the guest booking catalog.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _FlowerPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _CalendarArrowButton(icon: Icons.chevron_left, onPressed: onPreviousMonth),
                  Expanded(
                    child: Text(
                      monthLabel,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  _CalendarArrowButton(icon: Icons.chevron_right, onPressed: onNextMonth),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                selected == null
                    ? 'Selected: none'
                    : 'Selected: ${_dateKeyFormat.format(selected)}   '
                        'Status: ${_statusLabel(selectedStatus!)}',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ManagerPinkButton(label: 'Block', compact: true, onPressed: onBlock),
                  _ManagerPinkButton(label: 'Unblock', compact: true, onPressed: onUnblock),
                  _ManagerPinkButton(label: 'Clear', compact: true, onPressed: onClear),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.pink.withValues(alpha: 0.25)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      color: AppColors.pink.withValues(alpha: 0.08),
                      child: Row(
                        children: _weekdays
                            .map(
                              (day) => Expanded(
                                child: Text(
                                  day,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.pink,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        childAspectRatio: 1.15,
                      ),
                      itemCount: leadingBlanks + daysInMonth,
                      itemBuilder: (context, index) {
                        if (index < leadingBlanks) return const SizedBox.shrink();
                        final day = index - leadingBlanks + 1;
                        final date = _dateOnly(DateTime(month.year, month.month, day));
                        final status = _statusFor(date);
                        final isSelected = selected != null && selected == date;

                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => onSelectDate(date),
                            child: _CalendarDayCell(
                              day: day,
                              status: status,
                              selected: isSelected,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _CalendarLegendItem(
                label: 'Available',
                color: const Color(0xFF2E7D32),
                description: 'at least one facility is open.',
              ),
              const SizedBox(height: 6),
              _CalendarLegendItem(
                label: 'Partially booked',
                color: const Color(0xFFFFA000),
                description: 'some facilities still open for booking.',
              ),
              const SizedBox(height: 6),
              _CalendarLegendItem(
                label: 'Fully booked',
                color: AppColors.pink,
                description: 'every catalog facility is occupied.',
              ),
              const SizedBox(height: 6),
              _CalendarLegendItem(
                label: 'Blocked',
                color: const Color(0xFF7B1FA2),
                description: 'blocked by Manager (use Unblock).',
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _FlowerPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Facility management',
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                selected == null
                    ? 'Select a date to view facilities with active bookings.'
                    : 'Booked units for ${_dateKeyFormat.format(selected)} — cancel a booking to free the facility.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              Center(
                child: _ManagerPinkButton(
                  label: 'Add facility',
                  compact: true,
                  onPressed: onAddFacility,
                ),
              ),
              const SizedBox(height: 16),
              if (selected == null)
                Text(
                  'Pick a date on the calendar above to see which facilities are booked.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600, height: 1.45),
                )
              else if (facilities.isEmpty)
                Text(
                  'No facilities are booked on ${_dateKeyFormat.format(selected)}.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600, height: 1.45),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '${facilities.length} booked ${facilities.length == 1 ? 'unit' : 'units'} on ${_dateKeyFormat.format(selected)}.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),
                for (final facility in facilities)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F9F0),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF8BC34A).withValues(alpha: 0.6)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    facility['name'] as String? ?? 'Facility',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    [
                                      facility['facility_type'] as String? ?? 'Room',
                                      '₱${facility['price'] ?? 0}',
                                      _priceUnitLabel(facility['price_unit'] as String?),
                                    ].join(' · '),
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _FacilityStatusChip(
                                label: _facilityStatusLabel(
                                  facility['id']?.toString() ?? '',
                                  selected,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.end,
                          children: [
                            _ManagerPinkButton(
                              label: 'Edit',
                              compact: true,
                              onPressed: () => onEditFacility(facility),
                            ),
                            _ManagerPinkButton(
                              label: 'Cancel booking',
                              compact: true,
                              onPressed: () => onDeleteFacility(
                                facility['id']?.toString() ?? '',
                                facility['name'] as String? ?? 'Facility',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        _FlowerPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Appointment schedules',
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(height: 16),
              if (selected == null)
                Text(
                  'Select a date to view appointments.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600),
                )
              else if (appointments.isEmpty)
                Text(
                  'No appointments for this date.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600),
                )
              else
                for (final booking in appointments)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F9F0),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF8BC34A)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking['guest_name'] as String? ?? 'Guest',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${booking['room_name'] ?? 'Room'} • ${booking['status'] ?? 'pending'}',
                          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          () {
                            final checkIn = DateTime.tryParse(
                              booking['check_in'] as String? ?? '',
                            );
                            final checkOut = DateTime.tryParse(
                              booking['check_out'] as String? ?? '',
                            );
                            if (checkIn == null || checkOut == null) {
                              return 'Stay dates unavailable';
                            }
                            return '${_stayFormat.format(checkIn)} – ${_stayFormat.format(checkOut)}';
                          }(),
                          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

enum _CalendarDayStatus { past, available, partiallyBooked, booked, blocked }

class _FacilityStatusChip extends StatelessWidget {
  const _FacilityStatusChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    late Color background;
    late Color foreground;

    switch (label) {
      case 'Available':
        background = const Color(0xFFE8F5E9);
        foreground = const Color(0xFF2E7D32);
      case 'Booked':
        background = AppColors.pink.withValues(alpha: 0.12);
        foreground = AppColors.pink;
      case 'Closed':
        background = const Color(0xFFF3E5F5);
        foreground = const Color(0xFF7B1FA2);
      default:
        background = Colors.grey.shade100;
        foreground = Colors.grey.shade700;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}

class _CalendarArrowButton extends StatelessWidget {
  const _CalendarArrowButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(36, 36),
        padding: EdgeInsets.zero,
        side: BorderSide(color: AppColors.pink.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Icon(icon, size: 18, color: AppColors.pink),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.day,
    required this.status,
    required this.selected,
  });

  final int day;
  final _CalendarDayStatus status;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    late Color background;
    late Color border;
    late Color textColor;

    switch (status) {
      case _CalendarDayStatus.past:
        background = Colors.white;
        border = Colors.grey.shade300;
        textColor = Colors.grey.shade500;
      case _CalendarDayStatus.available:
        background = const Color(0xFFE8F5E9);
        border = const Color(0xFF81C784);
        textColor = AppColors.dark;
      case _CalendarDayStatus.partiallyBooked:
        background = const Color(0xFFFFF8E1);
        border = const Color(0xFFFFCA28);
        textColor = const Color(0xFFFF6F00);
      case _CalendarDayStatus.booked:
        background = AppColors.pink.withValues(alpha: 0.12);
        border = AppColors.pink.withValues(alpha: 0.55);
        textColor = AppColors.pink;
      case _CalendarDayStatus.blocked:
        background = const Color(0xFFF3E5F5);
        border = const Color(0xFFAB47BC);
        textColor = const Color(0xFF7B1FA2);
    }

    if (selected) {
      border = AppColors.pink;
    }

    return Container(
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border, width: selected ? 2 : 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$day',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          if (status == _CalendarDayStatus.past)
            Text(
              'PAST',
              style: GoogleFonts.poppins(
                fontSize: 8,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade500,
              ),
            ),
        ],
      ),
    );
  }
}

class _CalendarLegendItem extends StatelessWidget {
  const _CalendarLegendItem({
    required this.label,
    required this.color,
    required this.description,
  });

  final String label;
  final Color color;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700),
              children: [
                TextSpan(
                  text: '$label ',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.dark),
                ),
                TextSpan(text: '– $description'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AnalyticsPanel extends StatelessWidget {
  const _AnalyticsPanel({
    required this.loading,
    required this.pending,
    required this.approved,
    required this.cancelled,
    required this.totalReservations,
    required this.netIncome,
    required this.bookings,
    required this.monthlyBookings,
    required this.monthlyIncome,
    required this.onRefresh,
    required this.onNavigate,
  });

  final bool loading;
  final int pending;
  final int approved;
  final int cancelled;
  final int totalReservations;
  final double netIncome;
  final List<Map<String, dynamic>> bookings;
  final List<int> monthlyBookings;
  final List<double> monthlyIncome;
  final VoidCallback onRefresh;
  final ValueChanged<int> onNavigate;

  int get _bookingsThisMonth {
    final now = DateTime.now();
    return bookings.where((booking) {
      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      return checkIn != null &&
          checkIn.year == now.year &&
          checkIn.month == now.month;
    }).length;
  }

  int get _approvedThisMonth {
    final now = DateTime.now();
    return bookings.where((booking) {
      if (booking['status'] != 'confirmed') return false;
      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      return checkIn != null &&
          checkIn.year == now.year &&
          checkIn.month == now.month;
    }).length;
  }

  double get _monthlyIncomeApproved {
    final now = DateTime.now();
    var total = 0.0;
    for (final booking in bookings) {
      if (booking['status'] != 'confirmed') continue;
      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      if (checkIn == null) continue;
      if (checkIn.year == now.year && checkIn.month == now.month) {
        total += (booking['total_price'] as num?)?.toDouble() ?? 0;
      }
    }
    return total;
  }

  MapEntry<String, int> get _topRoomType {
    final counts = <String, int>{};
    for (final booking in bookings) {
      final room = booking['room_name'] as String? ?? 'Unknown';
      counts[room] = (counts[room] ?? 0) + 1;
    }
    if (counts.isEmpty) return const MapEntry('None', 0);
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
  }

  Map<String, dynamic> _reportSnapshot() {
    final topRoom = _topRoomType;
    return {
      'title': 'Elenest Resort — Manager Report',
      'generatedAt': DateTime.now().toIso8601String(),
      'totals': {
        'totalBookings': totalReservations,
        'pendingApprovals': pending,
        'approved': approved,
        'cancelled': cancelled,
      },
      'revenueApproved': {
        'thisMonth': _monthlyIncomeApproved.round(),
        'allTime': netIncome.round(),
      },
      'highlights': {
        'topRoomType': '${topRoom.key} (${topRoom.value})',
        'dataSource': 'Supabase database',
      },
      'thisMonth': {
        'bookings': _bookingsThisMonth,
        'approved': _approvedThisMonth,
      },
    };
  }

  Future<void> _copyReportJson(BuildContext context) async {
    final json = const JsonEncoder.withIndent('  ').convert(_reportSnapshot());
    await Clipboard.setData(ClipboardData(text: json));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Report JSON copied to clipboard')),
    );
  }

  Future<void> _showPrintReport(BuildContext context) async {
    final report = _reportSnapshot();
    final generated = DateFormat('dd/MM/yyyy, HH:mm:ss').format(DateTime.now());
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Manager report',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Generated: $generated', style: GoogleFonts.poppins(fontSize: 12)),
                const SizedBox(height: 12),
                _ReportRow(label: 'Total bookings', value: '$totalReservations'),
                _ReportRow(label: 'Pending approvals', value: '$pending'),
                _ReportRow(label: 'Approved', value: '$approved'),
                _ReportRow(label: 'Cancelled', value: '$cancelled'),
                const SizedBox(height: 8),
                _ReportRow(
                  label: 'Monthly income (approved)',
                  value: formatPhp(_monthlyIncomeApproved),
                ),
                _ReportRow(label: 'Total income (approved)', value: formatPhp(netIncome)),
                const SizedBox(height: 8),
                _ReportRow(
                  label: 'Top room type',
                  value: '${_topRoomType.key} (${_topRoomType.value})',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton(
            onPressed: () async {
              final text = report.toString();
              await Clipboard.setData(ClipboardData(text: text));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(backgroundColor: AppColors.pink),
            child: const Text('Copy summary'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet;
    final topRoom = _topRoomType;
    final generated = DateFormat('dd/MM/yyyy, HH:mm:ss').format(DateTime.now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        _FlowerPanel(
          child: Column(
            children: [
              Text(
                'Analytics & Reports',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _ManagerPinkButton(
                    label: 'Refresh',
                    onPressed: loading ? null : onRefresh,
                  ),
                  _ManagerPinkButton(
                    label: 'Print report',
                    onPressed: loading ? null : () => _showPrintReport(context),
                  ),
                  _ManagerPinkButton(
                    label: 'Download JSON report',
                    onPressed: loading ? null : () => _copyReportJson(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Combined analytics and report snapshot derived from reservations stored in this browser.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 20.0;
            final cardWidth = twoColumns
                ? (constraints.maxWidth - gap) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _ClickableFlowerStatCard(
                  width: cardWidth,
                  value: '$_bookingsThisMonth',
                  label: 'Bookings this month',
                  onTap: () => onNavigate(2),
                ),
                _ClickableFlowerStatCard(
                  width: cardWidth,
                  value: '$_approvedThisMonth',
                  label: 'Approved this month',
                  onTap: () => onNavigate(2),
                ),
                _ClickableFlowerStatCard(
                  width: cardWidth,
                  value: formatPhp(_monthlyIncomeApproved),
                  label: 'Monthly income (approved)',
                  onTap: () => _showPrintReport(context),
                ),
                _ClickableFlowerStatCard(
                  width: cardWidth,
                  value: formatPhp(netIncome),
                  label: 'Total income (approved)',
                  onTap: () => _showPrintReport(context),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _FlowerPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Report summary',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Elenest Resort — Manager Report',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Generated: $generated',
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final gap = 12.0;
                  final rowWidth = twoColumns
                      ? (constraints.maxWidth - gap) / 2
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      _ClickableReportTile(
                        width: rowWidth,
                        label: 'Total bookings',
                        value: '$totalReservations',
                        onTap: () => onNavigate(2),
                      ),
                      _ClickableReportTile(
                        width: rowWidth,
                        label: 'Pending approvals',
                        value: '$pending',
                        onTap: () => onNavigate(2),
                      ),
                      _ClickableReportTile(
                        width: rowWidth,
                        label: 'Approved',
                        value: '$approved',
                        onTap: () => onNavigate(2),
                      ),
                      _ClickableReportTile(
                        width: rowWidth,
                        label: 'Cancelled',
                        value: '$cancelled',
                        onTap: () => onNavigate(2),
                      ),
                      _ClickableReportTile(
                        width: rowWidth,
                        label: 'This month',
                        value: formatPhp(_monthlyIncomeApproved),
                        onTap: () => _showPrintReport(context),
                      ),
                      _ClickableReportTile(
                        width: rowWidth,
                        label: 'All time',
                        value: formatPhp(netIncome),
                        onTap: () => _showPrintReport(context),
                      ),
                      _ClickableReportTile(
                        width: rowWidth,
                        label: 'Top room type',
                        value: '${topRoom.key} (${topRoom.value})',
                        onTap: () => onNavigate(2),
                      ),
                      _ClickableReportTile(
                        width: rowWidth,
                        label: 'Data source',
                        value: 'Supabase database',
                        onTap: () => _copyReportJson(context),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _FlowerPanel(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gap = 12.0;
              final rowWidth = twoColumns
                  ? (constraints.maxWidth - gap) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  _ClickableReportTile(
                    width: rowWidth,
                    label: 'Total bookings',
                    value: '$totalReservations',
                    onTap: () => onNavigate(2),
                  ),
                  _ClickableReportTile(
                    width: rowWidth,
                    label: 'Pending approvals',
                    value: '$pending',
                    onTap: () => onNavigate(2),
                  ),
                  _ClickableReportTile(
                    width: rowWidth,
                    label: 'Approved',
                    value: '$approved',
                    onTap: () => onNavigate(2),
                  ),
                  _ClickableReportTile(
                    width: rowWidth,
                    label: 'Cancelled',
                    value: '$cancelled',
                    onTap: () => onNavigate(2),
                  ),
                  SizedBox(
                    width: constraints.maxWidth,
                    child: Text(
                      'Revenue (approved)',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.green,
                      ),
                    ),
                  ),
                  _ClickableReportTile(
                    width: rowWidth,
                    label: 'This month',
                    value: formatPhp(_monthlyIncomeApproved),
                    onTap: () => _showPrintReport(context),
                  ),
                  _ClickableReportTile(
                    width: rowWidth,
                    label: 'All time',
                    value: formatPhp(netIncome),
                    onTap: () => _showPrintReport(context),
                  ),
                  SizedBox(
                    width: constraints.maxWidth,
                    child: Text(
                      'Highlights',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.green,
                      ),
                    ),
                  ),
                  _ClickableReportTile(
                    width: rowWidth,
                    label: 'Top room type',
                    value: '${topRoom.key} (${topRoom.value})',
                    onTap: () => onNavigate(2),
                  ),
                  _ClickableReportTile(
                    width: rowWidth,
                    label: 'Data source',
                    value: 'Supabase database',
                    onTap: () => _copyReportJson(context),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 20.0;
            final cardWidth = twoColumns
                ? (constraints.maxWidth - gap) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: _FlowerPanel(
                    child: _BookingStatusBreakdownChart(
                      pending: pending,
                      approved: approved,
                      cancelled: cancelled,
                    ),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _FlowerPanel(
                    child: _LastSixMonthsTrendChart(
                      bookings: monthlyBookings,
                      income: monthlyIncome,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ClickableFlowerStatCard extends StatelessWidget {
  const _ClickableFlowerStatCard({
    required this.width,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final double width;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: _FlowerStatCard(width: width, value: value, label: label),
        ),
      ),
    );
  }
}

class _ClickableReportTile extends StatelessWidget {
  const _ClickableReportTile({
    required this.width,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final double width;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: _ReportRow(label: label, value: value),
        ),
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingStatusBreakdownChart extends StatelessWidget {
  const _BookingStatusBreakdownChart({
    required this.pending,
    required this.approved,
    required this.cancelled,
  });

  final int pending;
  final int approved;
  final int cancelled;

  @override
  Widget build(BuildContext context) {
    final maxValue = [pending, approved, cancelled, 1].reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Booking status breakdown',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.green,
          ),
        ),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _BarColumn(
              label: 'Pending',
              value: pending,
              maxValue: maxValue,
              color: const Color(0xFFFFC107),
            ),
            _BarColumn(
              label: 'Approved',
              value: approved,
              maxValue: maxValue,
              color: const Color(0xFF4CAF50),
            ),
            _BarColumn(
              label: 'Cancelled',
              value: cancelled,
              maxValue: maxValue,
              color: Colors.grey.shade400,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Pending vs Approved vs Cancelled',
          style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class _LastSixMonthsTrendChart extends StatelessWidget {
  const _LastSixMonthsTrendChart({
    required this.bookings,
    required this.income,
  });

  final List<int> bookings;
  final List<double> income;

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'];

  @override
  Widget build(BuildContext context) {
    final bookingValues = bookings.length >= 6
        ? bookings.take(6).toList()
        : List<int>.filled(6, 0);
    final incomeValues = income.length >= 6
        ? income.take(6).map((v) => v.round()).toList()
        : List<int>.filled(6, 0);
    final maxBooking = bookingValues.isEmpty
        ? 1
        : bookingValues.reduce((a, b) => a > b ? a : b).clamp(1, 999);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Last 6 months trend',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.green,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Bars: bookings   Line: approved income',
          style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 6; i++)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (bookingValues[i] > 0)
                        Container(
                          width: 28,
                          height: (bookingValues[i] / maxBooking) * 90,
                          decoration: const BoxDecoration(
                            color: Color(0xFF4CAF50),
                            borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        _months[i],
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        CustomPaint(
          size: const Size(double.infinity, 12),
          painter: _TrendLinePainter(
            values: incomeValues,
            maxValue: incomeValues.reduce((a, b) => a > b ? a : b).clamp(1, 999),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Bookings and approved income',
          style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class _RecommendationPanel extends StatelessWidget {
  const _RecommendationPanel({required this.onNavigate});

  final ValueChanged<int> onNavigate;

  static const _items = [
    (
      title: 'Guest rooms',
      body:
          'Use a pre-arrival checklist for each room: cooling, linens, toiletries, and odor control. Sign off by shift before guest check-in.',
      navIndex: 2,
    ),
    (
      title: 'Pool operations',
      body:
          'Run pool safety checks every morning and before peak hours. Log water quality, towels, and slip-risk areas in one daily tracker.',
      navIndex: 1,
    ),
    (
      title: 'Event hall readiness',
      body:
          'Confirm hall setup 24 hours before each event, including sound, lighting, seating, and cooling, to avoid same-day delays.',
      navIndex: 3,
    ),
    (
      title: 'Front desk response',
      body:
          'Set target response times for check-in and guest requests, then monitor completion per shift to keep service consistent.',
      navIndex: 0,
    ),
    (
      title: 'Issue follow-up',
      body:
          'Assign one owner per reported issue and require closure notes within 24 hours so recurring concerns are resolved quickly.',
      navIndex: 0,
    ),
  ];

  Future<void> _openRecommendation(
    BuildContext context, {
    required String title,
    required String body,
    required int navIndex,
  }) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
        ),
        content: Text(body, style: GoogleFonts.poppins(fontSize: 14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Close')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.pink),
            child: const Text('Open related section'),
          ),
        ],
      ),
    );
    if (go == true) onNavigate(navIndex);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FlowerPanel(
          child: Text(
            'Recommendations',
            textAlign: TextAlign.center,
            style: GoogleFonts.playfairDisplay(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),
        ),
        const SizedBox(height: 20),
        _FlowerPanel(
          borderColor: AppColors.pink.withValues(alpha: 0.28),
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
          child: Column(
            children: [
              for (final item in _items) ...[
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _openRecommendation(
                      context,
                      title: item.title,
                      body: item.body,
                      navIndex: item.navIndex,
                    ),
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(10),
                        border: const Border(
                          top: BorderSide(color: Color(0xFF2E7D32), width: 2),
                          bottom: BorderSide(color: Color(0xFF2E7D32), width: 2),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.dark,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.body,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppColors.dark,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ManagerSettingsPanel extends StatelessWidget {
  const _ManagerSettingsPanel({required this.onEditProfile});

  final VoidCallback onEditProfile;

  @override
  Widget build(BuildContext context) {
    final user = ApiService.instance.currentUser;

    return _FlowerPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Settings',
            style: GoogleFonts.playfairDisplay(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.green,
            ),
          ),
          const SizedBox(height: 24),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              user?['fullName'] as String? ?? 'Manager',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(user?['email'] as String? ?? ''),
          ),
          const SizedBox(height: 12),
          _ManagerPinkButton(label: 'Edit profile', onPressed: onEditProfile),
        ],
      ),
    );
  }
}
