import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/utils/responsive.dart';
import '../../models/user_role.dart';
import '../../services/api_service.dart';
import '../../services/realtime_sync_service.dart';
import '../../utils/constants.dart';
import '../realtime_availability_date_picker.dart';
import '../resort_image.dart';
import 'appointments_section.dart';
import 'down_payment_rules_dialog.dart';
import 'facility_picker_dialog.dart';

/// Four-step booking wizard — guest details, dates/room, payment, confirmation.
class BookingWizard extends StatefulWidget {
  const BookingWizard({super.key});

  @override
  State<BookingWizard> createState() => _BookingWizardState();
}

class _BookingWizardState extends State<BookingWizard> {
  static const _poolPrice = 250.0;
  static const _stepLabels = [
    'Guest details',
    'Booking details',
    'Payment',
    'Confirmation',
  ];

  static const _poolOptionNotNeeded = 'Not needed';
  static const _poolOptionDayTour = 'Day tour — ₱250 (8 AM to 10 PM only)';
  static const _poolOptionOvernight = 'Swimming — overnight stay';

  static const _poolOptions = [
    _poolOptionNotNeeded,
    _poolOptionDayTour,
    _poolOptionOvernight,
  ];

  static const _dayTourArrival = '8:00 AM';
  static const _dayTourDeparture = '10:00 PM';

  static const _eventTypes = [
    'Birthday',
    'Wedding',
    'Reunion',
    'Swimming',
    'Other — describe below',
  ];

  static const _overnightTimeSlots = [
    '8:00 AM',
    '9:00 AM',
    '10:00 AM',
    '11:00 AM',
    '12:00 PM',
    '1:00 PM',
    '2:00 PM',
    '3:00 PM',
    '4:00 PM',
    '5:00 PM',
    '6:00 PM',
    '7:00 PM',
    '8:00 PM',
    '9:00 PM',
    '10:00 PM',
  ];

  static const _defaultPaymentMethods = [
    ('GCash', 'Elenest Resort Events', '09171234567'),
    ('LandBank', 'Elenest Resort Inc.', '1234-5678-90'),
    ('BDO', 'Elenest Resort', '001234567890'),
  ];

  List<(String, String, String)> _paymentMethods =
      List<(String, String, String)>.from(_defaultPaymentMethods);

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _adultsController = TextEditingController();
  final _childrenController = TextEditingController(text: '0');
  final _requestsController = TextEditingController();
  final _scrollController = ScrollController();
  final _appointmentsKey = GlobalKey();

  int _step = 0;
  String? _poolOption;
  String? _eventType;
  String? _arrivalTime;
  String? _departureTime;
  bool _fullPayment = true;
  bool _downPaymentRulesAccepted = false;
  int _paymentMethod = 0;
  String? _proofFileName;
  Uint8List? _proofBytes;
  bool _submitting = false;

  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> _appointments = [];
  Map<String, dynamic>? _selectedRoom;
  DateTime? _checkIn;
  DateTime? _checkOut;
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  Set<DateTime> _fullyUnavailableDates = {};
  Set<DateTime> _partiallyBookedDates = {};
  Set<DateTime> _holdDates = {};
  Set<DateTime> _roomUnavailableDates = {};
  bool _loading = true;

  StreamSubscription<void>? _availabilitySub;
  StreamSubscription<void>? _reservationsSub;

  final _displayDate = DateFormat('EEE, d MMM yyyy');

  DateTime get _today => DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      );

  double get _roomTotal {
    if (_selectedRoom == null || _checkIn == null) return 0;
    final price = (_selectedRoom!['price'] as num).toDouble();
    final unit = _selectedRoom!['price_unit'] as String? ?? 'night';
    if (_isDayTour) {
      if (unit == 'event') return price;
      return price;
    }
    if (_checkOut == null) return 0;
    final nights = _checkOut!.difference(_checkIn!).inDays;
    if (nights <= 0) return 0;
    if (unit == 'event') return price;
    return price * nights;
  }

  String get _selectedRoomPriceLabel {
    if (_selectedRoom == null) return '';
    final price = formatPhp((_selectedRoom!['price'] as num?) ?? 0);
    switch (_selectedRoom!['price_unit'] as String? ?? 'night') {
      case 'day':
        return '$price / day';
      case 'event':
        return '$price / event';
      default:
        return '$price / night';
    }
  }

  double get _poolTotal =>
      (_poolOption == _poolOptionDayTour) ? _poolPrice : 0;

  bool get _isDayTour => _poolOption == _poolOptionDayTour;

  String get _bookingTypeLabel =>
      _isDayTour ? 'Day Tour' : 'Overnight';

  String get _durationLabel {
    if (_isDayTour) return '1 day · $_dayTourArrival – $_dayTourDeparture';
    if (_checkIn == null || _checkOut == null) return '—';
    final nights = _nights;
    if (nights <= 0) return '—';
    final nightLabel = nights == 1 ? '1 night' : '$nights nights';
    if (_arrivalTime != null && _departureTime != null) {
      return '$nightLabel · $_arrivalTime check-in · $_departureTime check-out';
    }
    return nightLabel;
  }

  bool get _canContinueStep2 {
    if (_checkIn == null || _selectedRoom == null) return false;
    if (_isDayTour) return true;
    if (_checkOut == null || !_checkOut!.isAfter(_checkIn!)) return false;
    return _arrivalTime != null && _departureTime != null;
  }

  void _onPoolOptionChanged(String? value) {
    setState(() {
      _poolOption = value;
      if (_isDayTour) {
        _arrivalTime = _dayTourArrival;
        _departureTime = _dayTourDeparture;
        _checkOut = null;
      } else {
        _arrivalTime = null;
        _departureTime = null;
      }
    });
  }

  double get _estimatedTotal => _roomTotal + _poolTotal;

  double get _payNow => _fullPayment ? _estimatedTotal : _estimatedTotal * 0.2;

  int get _nights {
    if (_checkIn == null || _checkOut == null) return 0;
    return _checkOut!.difference(_checkIn!).inDays;
  }

  void _scrollToWizardTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
  }

  void _setStep(int step) {
    setState(() => _step = step);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToWizardTop());
  }

  void _continueFromStep2() {
    if (!_canContinueStep2) {
      final message = _isDayTour
          ? 'Tap a date on the calendar and confirm a facility.'
          : _checkIn == null || _selectedRoom == null
              ? 'Tap a date on the calendar and confirm a facility.'
              : _checkOut == null || !_checkOut!.isAfter(_checkIn!)
                  ? 'Tap a later date on the calendar for check-out.'
                  : 'Select both check-in and check-out times.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      return;
    }

    if (_isDayTour) {
      _arrivalTime = _dayTourArrival;
      _departureTime = _dayTourDeparture;
      _checkOut = _checkIn!.add(const Duration(days: 1));
    }

    _setStep(2);
  }

  bool get _canSubmitPayment =>
      _proofFileName != null && _proofBytes != null && !_submitting;

  @override
  void initState() {
    super.initState();
    _prefillUser();
    _loadAll();
    _availabilitySub =
        RealtimeSyncService.instance.subscribeAvailability(_loadAvailability);
    _reservationsSub =
        RealtimeSyncService.instance.subscribeReservations(_loadAppointments);
  }

  @override
  void dispose() {
    _availabilitySub?.cancel();
    _reservationsSub?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _adultsController.dispose();
    _childrenController.dispose();
    _requestsController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _prefillUser() {
    final user = ApiService.instance.currentUser;
    _nameController.text = user?['fullName'] as String? ?? '';
    _phoneController.text = user?['phone'] as String? ?? '';
    _emailController.text = user?['email'] as String? ?? '';
  }

  Future<void> _loadAll() async {
    List<Map<String, dynamic>> rooms = [];
    try {
      rooms = await ApiService.instance.getRooms();
    } catch (_) {}

    try {
      final methods =
          await ApiService.instance.getPaymentMethods(activeOnly: true);
      if (methods.isNotEmpty && mounted) {
        _paymentMethods = methods
            .map(
              (row) => (
                row['provider'] as String? ?? '',
                row['account_name'] as String? ?? '',
                row['account_number'] as String? ?? '',
              ),
            )
            .where((row) => row.$1.isNotEmpty)
            .toList();
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _rooms = rooms;
      _loading = false;
    });

    unawaited(_loadAvailability());
    unawaited(_loadAppointments());
  }

  Future<void> _loadAvailability() async {
    try {
      final rooms = await ApiService.instance.getRooms();
      if (mounted) {
        setState(() {
          _rooms = rooms;
          if (_selectedRoom != null) {
            final selectedId = _selectedRoom!['id']?.toString();
            _selectedRoom = rooms.cast<Map<String, dynamic>?>().firstWhere(
                  (room) => room?['id']?.toString() == selectedId,
                  orElse: () => null,
                );
          }
        });
      }
    } catch (_) {}

    final snapshot = await ApiService.instance.getDateAvailabilitySnapshot();
    Set<DateTime> roomUnavailable = {};
    final roomId = _selectedRoom?['id'] as String?;
    if (roomId != null) {
      roomUnavailable =
          await ApiService.instance.getUnavailableDates(roomId: roomId);
    }
    if (!mounted) return;
    setState(() {
      _fullyUnavailableDates = snapshot.globallyUnavailable;
      _partiallyBookedDates = snapshot.partiallyBooked;
      _holdDates = snapshot.holdDates;
      _roomUnavailableDates = roomUnavailable;
      if (_checkIn != null && _isRoomDateUnavailable(_checkIn!)) {
        _checkIn = null;
        _checkOut = null;
        _selectedRoom = null;
      } else if (_checkOut != null && _isRoomDateUnavailable(_checkOut!)) {
        _checkOut = null;
      }
    });
  }

  Future<void> _loadAppointments() async {
    final history = await ApiService.instance.getDeviceAppointments();
    if (!mounted) return;

    final previous = {
      for (final booking in _appointments)
        if (booking['id'] != null) booking['id'] as String: booking,
    };

    setState(() {
      if (history.isEmpty) {
        if (_appointments.isNotEmpty) return;
        _appointments = [];
        return;
      }

      _appointments = history.map((stored) {
        final id = stored['id'] as String?;
        final existing = id != null ? previous[id] : null;
        if (existing == null) return stored;
        return {
          ...stored,
          if (existing['proof_base64'] != null && stored['proof_base64'] == null)
            'proof_base64': existing['proof_base64'],
          if (existing['guest_name'] != null && (stored['guest_name'] == null || stored['guest_name'] == 'Guest'))
            'guest_name': existing['guest_name'],
          if (existing['room_name'] != null && stored['room_name'] == null)
            'room_name': existing['room_name'],
        };
      }).toList();

      for (final entry in previous.entries) {
        if (!_appointments.any((b) => b['id'] == entry.key)) {
          _appointments.insert(0, entry.value);
        }
      }
    });
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  bool get _isSelectingCheckOut =>
      !_isDayTour &&
      _checkIn != null &&
      _checkOut == null &&
      _selectedRoom != null;

  bool _isRoomDateUnavailable(DateTime date) {
    final day = _dateOnly(date);
    return day.isBefore(_today) || _roomUnavailableDates.contains(day);
  }

  bool _isGloballyUnavailable(DateTime date) {
    final day = _dateOnly(date);
    return day.isBefore(_today) || _fullyUnavailableDates.contains(day);
  }

  bool _isCalendarDayBlocked(DateTime date) {
    if (_isSelectingCheckOut) {
      final day = _dateOnly(date);
      if (!day.isAfter(_checkIn!)) return true;
      return _isRoomDateUnavailable(day);
    }
    return _isGloballyUnavailable(date);
  }

  Future<void> _onDayTap(DateTime day) async {
    final normalized = _dateOnly(day);
    if (_isCalendarDayBlocked(normalized)) return;

    if (_isDayTour) {
      await _pickCheckInAndFacility(normalized);
      if (!mounted) return;
      setState(() {
        _checkOut = null;
        _arrivalTime = _dayTourArrival;
        _departureTime = _dayTourDeparture;
      });
      return;
    }

    if (_checkIn != null &&
        _checkOut == null &&
        normalized.isAfter(_checkIn!)) {
      setState(() => _checkOut = normalized);
      return;
    }

    await _pickCheckInAndFacility(normalized);
  }

  Future<void> _pickCheckInAndFacility(DateTime date) async {
    var facilities = _rooms;
    if (facilities.isEmpty) {
      facilities = await ApiService.instance.getRooms();
      if (mounted) setState(() => _rooms = facilities);
    }

    final unavailableIds =
        await ApiService.instance.getUnavailableRoomIdsForDate(date);
    if (!mounted) return;

    final selected = await FacilityPickerDialog.show(
      context: context,
      checkIn: date,
      facilities: facilities,
      unavailableIds: unavailableIds,
      initialSelection: _selectedRoom,
    );
    if (!mounted || selected == null) return;

    setState(() {
      _checkIn = date;
      _checkOut = null;
      _selectedRoom = selected;
    });
    await _loadAvailability();
  }

  bool _validateStep1() {
    if (!_formKey.currentState!.validate()) return false;
    if (_eventType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an event type')),
      );
      return false;
    }
    return true;
  }

  void _nextStep() {
    if (_step == 0 && !_validateStep1()) return;
    if (_step == 1) {
      _continueFromStep2();
      return;
    }
    if (_step < 3) _setStep(_step + 1);
  }

  void _prevStep() {
    if (_step > 0) _setStep(_step - 1);
  }

  void _scrollToAppointments() {
    final ctx = _appointmentsKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _pickProof() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
      allowMultiple: false,
      withData: true,
    );

    if (!mounted || result == null || result.files.isEmpty) return;

    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read the selected file. Try again.')),
      );
      return;
    }

    setState(() {
      _proofFileName = file.name;
      _proofBytes = bytes;
    });
  }

  void _clearProof() {
    setState(() {
      _proofFileName = null;
      _proofBytes = null;
    });
  }

  bool get _proofIsImage {
    final name = _proofFileName?.toLowerCase() ?? '';
    return name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png') ||
        name.endsWith('.webp');
  }

  Future<void> _selectDownPayment() async {
    final agreed = await DownPaymentRulesDialog.show(context);
    if (!mounted) return;
    if (agreed) {
      setState(() {
        _fullPayment = false;
        _downPaymentRulesAccepted = true;
      });
    }
  }

  Future<void> _submitPayment() async {
    if (!_canSubmitPayment) return;
    if (!ApiService.instance.isLoggedIn) {
      final signIn = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sign in required'),
          content: const Text(
            'You must be signed in to submit a booking and upload a payment receipt.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sign in'),
            ),
          ],
        ),
      );
      if (!mounted || signIn != true) return;
      await Navigator.pushNamed(context, AppRoleRoutes.customerLogin);
      if (!mounted || !ApiService.instance.isLoggedIn) return;
    }
    if (!_fullPayment && !_downPaymentRulesAccepted) {
      final agreed = await DownPaymentRulesDialog.show(context);
      if (!mounted || !agreed) return;
      setState(() => _downPaymentRulesAccepted = true);
    }
    setState(() => _submitting = true);
    try {
      final adults = int.parse(_adultsController.text.trim());
      final children = int.tryParse(_childrenController.text.trim()) ?? 0;
      final notes = [
        if (_requestsController.text.trim().isNotEmpty)
          _requestsController.text.trim(),
        if (_poolOption != null) 'Pool/day tour: $_poolOption',
        'Booking type: $_bookingTypeLabel',
        if (_eventType != null) 'Event: $_eventType',
        'Payment: ${_fullPayment ? 'Full' : 'Down payment (20%)'}',
        'Method: ${_paymentMethods[_paymentMethod].$1}',
        'Proof: $_proofFileName',
        if (_arrivalTime != null) 'Arrival: $_arrivalTime',
        if (_departureTime != null) 'Departure: $_departureTime',
      ].join(' | ');

      final booking = await ApiService.instance.createBooking(
        roomId: _selectedRoom!['id'] as String,
        roomName: _selectedRoom!['name'] as String,
        checkIn: _checkIn!,
        checkOut: _checkOut!,
        adults: adults,
        children: children,
        totalPrice: _estimatedTotal,
        notes: notes,
        workflow: 'pending_payment',
        guestName: _nameController.text.trim(),
        guestPhone: _phoneController.text.trim(),
        guestEmail: _emailController.text.trim(),
        paymentMethod: _paymentMethods[_paymentMethod].$1,
        paymentType: _fullPayment ? 'Full Payment' : 'Down Payment (20%)',
        payNowAmount: _payNow,
        arrivalTime: _arrivalTime,
        departureTime: _departureTime,
        proofFileName: _proofFileName,
        proofBytes: _proofBytes,
      );

      if (!mounted) return;
      setState(() {
        _appointments = [
          Map<String, dynamic>.from(booking),
          ..._appointments.where((a) => a['id'] != booking['id']),
        ];
      });
      await _showPaymentSubmittedDialog();
      if (!mounted) return;
      _setStep(3);
      _scrollToAppointments();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Booking failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showPaymentSubmittedDialog() {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 36, 32, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.green,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 32),
              ),
              const SizedBox(height: 20),
              Text(
                'Payment submitted',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Your proof of payment was received and stored. Reception will verify it first, '
                'then Manager/Admin will approve. Your booking status updates live — no refresh needed.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 14, height: 1.5, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: 160,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.pink,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text('Continue', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _startNewBooking() {
    setState(() {
      _step = 0;
      _poolOption = null;
      _eventType = null;
      _arrivalTime = null;
      _departureTime = null;
      _fullPayment = true;
      _downPaymentRulesAccepted = false;
      _paymentMethod = 0;
      _proofFileName = null;
      _proofBytes = null;
      _selectedRoom = null;
      _checkIn = null;
      _checkOut = null;
      _requestsController.clear();
      _adultsController.clear();
      _childrenController.text = '0';
    });
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
  }

  Future<void> _deleteAppointment(String id) async {
    await ApiService.instance.removeDeviceAppointment(id);
    await _loadAppointments();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Booking removed'),
          backgroundColor: AppColors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SizedBox.expand(
        child: Center(
          child: CircularProgressIndicator(color: AppColors.pink),
        ),
      );
    }

    return SingleChildScrollView(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(16, 16, 16, context.bottomNavPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildMainCard(context),
          const SizedBox(height: 20),
          AppointmentsSection(
            key: ValueKey(
              _appointments.isEmpty
                  ? 'no-appointments'
                  : _appointments.map((b) => b['id']).join(','),
            ),
            scrollKey: _appointmentsKey,
            bookings: _appointments,
            onDelete: _deleteAppointment,
          ),
        ],
      ),
    );
  }

  Widget _buildMainCard(BuildContext context) {
    final isWide = !context.isMobile;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.pink.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: AppColors.pink.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BookingStepper(currentStep: _step, labels: _stepLabels),
          const SizedBox(height: 28),
          if (_step == 0) _buildStep1(isWide),
          if (_step == 1) _buildStep2(isWide),
          if (_step == 2) _buildStep3(isWide),
          if (_step == 3) _buildStep4(),
        ],
      ),
    );
  }

  Widget _buildStep1(bool isWide) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stepTitle('Step 1 — Guest and booking details'),
          const SizedBox(height: 6),
          Text(
            '* Required. Name, phone, and email come from your account and can be edited here.',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 20),
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _field('Full name *', _nameController, required: true)),
                const SizedBox(width: 16),
                Expanded(child: _field('Phone number *', _phoneController, required: true, phone: true)),
              ],
            )
          else ...[
            _field('Full name *', _nameController, required: true),
            const SizedBox(height: 14),
            _field('Phone number *', _phoneController, required: true, phone: true),
          ],
          const SizedBox(height: 14),
          _field('Email *', _emailController, required: true, email: true),
          const SizedBox(height: 14),
          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _field('Adults *', _adultsController, required: true, number: true, hint: 'Number of adults')),
                const SizedBox(width: 16),
                Expanded(child: _field('Children', _childrenController, number: true, hint: 'Number of children')),
              ],
            )
          else ...[
            _field('Adults *', _adultsController, required: true, number: true, hint: 'Number of adults'),
            const SizedBox(height: 14),
            _field('Children', _childrenController, number: true, hint: 'Number of children'),
          ],
          const SizedBox(height: 14),
          _dropdown(
            'Swimming pool / day tour',
            _poolOption,
            _poolOptions,
            'Select pool / day tour option',
            _onPoolOptionChanged,
          ),
          const SizedBox(height: 14),
          if (isWide)
            Row(
              children: [
                Expanded(child: _dropdown('Event *', _eventType, _eventTypes, 'Select event type', (v) => setState(() => _eventType = v))),
                const SizedBox(width: 16),
                const Expanded(child: SizedBox()),
              ],
            )
          else
            _dropdown('Event *', _eventType, _eventTypes, 'Select event type', (v) => setState(() => _eventType = v)),
          const SizedBox(height: 14),
          _label('Special requests'),
          TextFormField(
            controller: _requestsController,
            maxLines: 4,
            decoration: _inputDecoration('Dietary needs, accessibility, surprise setup...'),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _isDayTour
                  ? 'Day Tour selected — on the next step you will pick one date only. '
                      'Your schedule is fixed at 8:00 AM – 10:00 PM and cannot be changed.'
                  : _poolOption == _poolOptionOvernight
                      ? 'Overnight swimming stay — on the next step choose check-in and check-out dates, '
                          'then select arrival and departure times for each.'
                      : 'On the next step, choose your check-in and check-out dates, then select from available rooms, cottages, and event halls.',
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700, height: 1.45),
            ),
          ),
          const SizedBox(height: 24),
          _pinkButton('Continue', _nextStep),
        ],
      ),
    );
  }

  Widget _buildStep2(bool isWide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepTitle('Step 2 — Booking details'),
        const SizedBox(height: 6),
        Text(
          _isDayTour
              ? 'Day Tour — tap one date on the calendar, then confirm your facility. '
                  'Time is fixed at 8:00 AM – 10:00 PM.'
              : 'Overnight — tap a check-in date and facility, then tap a later date for check-out.',
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.green.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.green.withValues(alpha: 0.25)),
          ),
          child: Text(
            'Booking type: $_bookingTypeLabel',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.green,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _InlineCalendar(
          focusedMonth: _focusedMonth,
          checkIn: _checkIn,
          checkOut: _checkOut,
          fullyUnavailableDates: _fullyUnavailableDates,
          partiallyBookedDates: _partiallyBookedDates,
          holdDates: _holdDates,
          roomUnavailableDates: _roomUnavailableDates,
          selectingCheckOut: _isSelectingCheckOut,
          today: _today,
          onMonthChanged: (m) => setState(() => _focusedMonth = m),
          onDayTap: (d) => unawaited(_onDayTap(d)),
          onOpenPicker: () async {
            final picked = await RealtimeAvailabilityDatePicker.show(
              context: context,
              title: _isSelectingCheckOut ? 'Select check-out' : 'Select date',
              initialDate: _checkIn ?? _today,
              firstDate: _today,
              lastDate: _today.add(const Duration(days: 365)),
              unavailableDates: _isSelectingCheckOut
                  ? _roomUnavailableDates
                  : _fullyUnavailableDates,
              roomId: _isSelectingCheckOut
                  ? (_selectedRoom?['id'] as String?)
                  : null,
            );
            if (picked != null) await _onDayTap(picked);
          },
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            _legendDot(AppColors.green.withValues(alpha: 0.55), 'Available'),
            _legendDot(Colors.orange.shade400, '3-hour hold'),
            _legendDot(Colors.amber.shade600, 'Partially booked'),
            _legendDot(Colors.red.shade400, 'Fully booked'),
            _legendDot(Colors.grey.shade400, 'Closed'),
          ],
        ),
        const SizedBox(height: 12),
        if (_checkIn != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.pink.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _isDayTour
                  ? _checkIn == null
                      ? 'Select your Day Tour date on the calendar.'
                      : 'Day Tour date: ${_displayDate.format(_checkIn!)} · '
                          'Fixed schedule: $_dayTourArrival – $_dayTourDeparture'
                  : _checkOut == null
                      ? 'Check-in date: ${_displayDate.format(_checkIn!)} — tap a later date on the calendar for check-out.'
                      : 'Stay: ${_displayDate.format(_checkIn!)} — ${_displayDate.format(_checkOut!)} '
                          '($_nights night${_nights == 1 ? '' : 's'})',
              style: GoogleFonts.poppins(fontSize: 13, color: AppColors.pink, height: 1.4),
            ),
          ),
        const SizedBox(height: 16),
        if (_selectedRoom != null)
          _selectedFacilityCard()
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Tap an available date on the calendar to choose your facility.',
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700, height: 1.45),
            ),
          ),
        const SizedBox(height: 16),
        if (_isDayTour)
          _fixedDayTourSchedule()
        else if (isWide)
          Row(
            children: [
              Expanded(
                child: _timeDropdown(
                  'Arrival time (day of check-in) *',
                  _arrivalTime,
                  (v) => setState(() => _arrivalTime = v),
                  hint: 'Select arrival time',
                  slots: _overnightTimeSlots,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _timeDropdown(
                  'Departure time (day of check-out) *',
                  _departureTime,
                  (v) => setState(() => _departureTime = v),
                  hint: 'Select departure time',
                  slots: _overnightTimeSlots,
                ),
              ),
            ],
          )
        else ...[
          _timeDropdown(
            'Arrival time (day of check-in) *',
            _arrivalTime,
            (v) => setState(() => _arrivalTime = v),
            hint: 'Select arrival time',
            slots: _overnightTimeSlots,
          ),
          const SizedBox(height: 14),
          _timeDropdown(
            'Departure time (day of check-out) *',
            _departureTime,
            (v) => setState(() => _departureTime = v),
            hint: 'Select departure time',
            slots: _overnightTimeSlots,
          ),
        ],
        if (!_isDayTour) ...[
          const SizedBox(height: 6),
          Text(
            'Times use 12-hour AM/PM format.',
            style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade500),
          ),
        ],
        if (_checkIn != null && _selectedRoom != null) ...[
          const SizedBox(height: 20),
          _liveBookingSummary(),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            _pinkButton('Back', _prevStep, compact: true),
            const SizedBox(width: 12),
            _pinkButton(
              'Continue — Payment',
              _canContinueStep2 ? _continueFromStep2 : null,
              enabled: _canContinueStep2,
            ),
          ],
        ),
      ],
    );
  }

  Widget _fixedDayTourSchedule() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
        color: Colors.grey.shade50,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fixed schedule (not editable)',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.schedule, size: 18, color: AppColors.green),
              const SizedBox(width: 8),
              Text(
                '$_dayTourArrival – $_dayTourDeparture',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Day Tour bookings use a single date with pool access from 8:00 AM to 10:00 PM.',
            style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade600, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _liveBookingSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.green.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Booking summary',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 8),
          _summaryRow('Booking type', _bookingTypeLabel),
          if (_isDayTour) ...[
            _summaryRow('Selected date', _displayDate.format(_checkIn!)),
            _summaryRow('Schedule', '$_dayTourArrival – $_dayTourDeparture'),
          ] else ...[
            if (_checkIn != null)
              _summaryRow(
                'Check-in',
                '${_displayDate.format(_checkIn!)}${_arrivalTime != null ? ' · $_arrivalTime' : ''}',
              ),
            if (_checkOut != null)
              _summaryRow(
                'Check-out',
                '${_displayDate.format(_checkOut!)}${_departureTime != null ? ' · $_departureTime' : ''}',
              ),
            _summaryRow('Duration', _durationLabel),
          ],
          if (_selectedRoom != null)
            _summaryRow(
              _selectedRoom!['name'] as String,
              '₱${_roomTotal.toStringAsFixed(0)}',
            ),
          if (_poolTotal > 0)
            _summaryRow('Pool / day tour', '₱${_poolTotal.toStringAsFixed(0)}'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(color: AppColors.green.withValues(alpha: 0.3), height: 1),
          ),
          _summaryRow('Estimated total', '₱${_estimatedTotal.toStringAsFixed(0)}', bold: true),
        ],
      ),
    );
  }

  Widget _selectedFacilityCard() {
    final room = _selectedRoom!;
    final imageUrl = room['image_url'] as String? ??
        'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=200&q=80';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.pink.withValues(alpha: 0.35)),
        color: AppColors.pink.withValues(alpha: 0.06),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 72,
              height: 72,
              child: ResortImage(
                assetPath: AppAssets.room1,
                networkUrl: imageUrl,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room['name'] as String,
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                ),
                Text(
                  _selectedRoomPriceLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.pink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: _checkIn == null
                        ? null
                        : () => _pickCheckInAndFacility(_checkIn!),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.pink,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    child: Text(
                      'Change selection',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3(bool isWide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepTitle('Step 3 — Payment'),
        const SizedBox(height: 6),
        Text(
          'Choose how you want to pay, scan a QR code (GCash, Maya, or bank transfer), then upload your receipt.',
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600, height: 1.45),
        ),
        const SizedBox(height: 20),
        Text('Payment option', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 10),
        _paymentOptionTile(
          selected: _fullPayment,
          title: 'Full Payment',
          subtitle:
              'Pay 100% now. After admin verification your booking is confirmed, non-refundable, and your slot is locked.',
          onTap: () => setState(() {
            _fullPayment = true;
            _downPaymentRulesAccepted = false;
          }),
        ),
        const SizedBox(height: 10),
        _paymentOptionTile(
          selected: !_fullPayment,
          title: 'Down Payment (20%)',
          subtitle:
              'Temporary 3-hour hold after verification. You must arrive within 3 hours or the reservation is cancelled.',
          onTap: () => unawaited(_selectDownPayment()),
        ),
        const SizedBox(height: 20),
        _summaryBox(),
        const SizedBox(height: 20),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < _paymentMethods.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: _paymentMethodCard(i)),
              ],
            ],
          )
        else
          Column(
            children: [
              for (var i = 0; i < _paymentMethods.length; i++) ...[
                _paymentMethodCard(i),
                if (i < _paymentMethods.length - 1) const SizedBox(height: 10),
              ],
            ],
          ),
        const SizedBox(height: 20),
        _proofUploadSection(),
        const SizedBox(height: 24),
        Row(
          children: [
            _pinkButton('Back', _prevStep, compact: true),
            const SizedBox(width: 12),
            _pinkButton(
              'Submit payment & confirm',
              _canSubmitPayment ? _submitPayment : null,
              enabled: _canSubmitPayment,
              loading: _submitting,
            ),
          ],
        ),
        if (!_canSubmitPayment && !_submitting) ...[
          const SizedBox(height: 10),
          Text(
            'Upload your proof of payment above to enable submit.',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ],
    );
  }

  Widget _proofUploadSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Proof of payment *'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
            color: Colors.white,
          ),
          child: Row(
            children: [
              OutlinedButton(
                onPressed: _pickProof,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black87,
                  side: BorderSide(color: Colors.grey.shade400),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: Text(
                  'Choose file',
                  style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _proofFileName ?? 'No file chosen',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: _proofFileName != null ? Colors.black87 : Colors.grey.shade500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_proofFileName != null)
                TextButton(
                  onPressed: _clearProof,
                  child: Text(
                    'Remove',
                    style: GoogleFonts.poppins(fontSize: 12, color: AppColors.pink),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Upload a screenshot or photo of your successful transfer receipt.',
          style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade500),
        ),
        if (_proofBytes != null) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _proofFileName ?? 'Receipt',
                  style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                if (_proofIsImage)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      _proofBytes!,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.contain,
                    ),
                  )
                else
                  Row(
                    children: [
                      Icon(Icons.picture_as_pdf, color: Colors.red.shade400, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'PDF receipt selected',
                          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStep4() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepTitle('Step 4 — All set'),
        const SizedBox(height: 12),
        RichText(
          text: TextSpan(
            style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade800, height: 1.5),
            children: const [
              TextSpan(text: 'Booking saved. Your status is '),
              TextSpan(
                text: 'For Verification',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.green),
              ),
              TextSpan(text: ' until the Owner confirms your payment. View it in '),
              TextSpan(
                text: 'Your appointments',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.green),
              ),
              TextSpan(text: ' below.'),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: _pinkButton('Go to appointments', _scrollToAppointments),
        ),
        const SizedBox(height: 16),
        _pinkButton('Start a new booking', _startNewBooking, compact: true),
      ],
    );
  }

  Widget _summaryBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.green.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          _summaryRow('Booking type', _bookingTypeLabel),
          _summaryRow('Payment option', _fullPayment ? 'Full Payment' : 'Down Payment (20%)'),
          if (_isDayTour) ...[
            if (_checkIn != null)
              _summaryRow('Selected date', _displayDate.format(_checkIn!)),
            _summaryRow('Schedule', '$_dayTourArrival – $_dayTourDeparture'),
          ] else ...[
            if (_checkIn != null)
              _summaryRow(
                'Check-in',
                '${_displayDate.format(_checkIn!)}${_arrivalTime != null ? ' · $_arrivalTime' : ''}',
              ),
            if (_checkOut != null)
              _summaryRow(
                'Check-out',
                '${_displayDate.format(_checkOut!)}${_departureTime != null ? ' · $_departureTime' : ''}',
              ),
            _summaryRow('Duration', _durationLabel),
          ],
          if (_selectedRoom != null)
            _summaryRow(
              _selectedRoom!['name'] as String,
              '₱${_roomTotal.toStringAsFixed(0)}',
            ),
          if (_poolTotal > 0)
            _summaryRow('Pool / day tour', '₱${_poolTotal.toStringAsFixed(0)}'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(color: AppColors.green.withValues(alpha: 0.3), height: 1),
          ),
          _summaryRow('Estimated total', '₱${_estimatedTotal.toStringAsFixed(0)}', bold: true),
          _summaryRow(
            _fullPayment ? 'Pay now (full amount)' : 'Pay now (20% down)',
            '₱${_payNow.toStringAsFixed(0)}',
            bold: true,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _fullPayment
                    ? 'Confirmed · Fully Paid · Non-refundable'
                    : 'After verification · 3-hour hold',
                style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey.shade600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentOptionTile({
    required bool selected,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.green : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppColors.green : Colors.grey.shade500,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700, height: 1.4)),
                  ],
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _paymentMethodCard(int index) {
    final (name, accountName, accountNo) = _paymentMethods[index];
    final selected = _paymentMethod == index;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => setState(() => _paymentMethod = index),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.green : Colors.grey.shade300,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 10),
              Container(
                height: 80,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Center(
                  child: Icon(Icons.qr_code_2, size: 48, color: Colors.grey.shade500),
                ),
              ),
              const SizedBox(height: 10),
              Text('Account name: $accountName', style: GoogleFonts.poppins(fontSize: 11)),
              Text('Account number: $accountNo', style: GoogleFonts.poppins(fontSize: 11)),
              const SizedBox(height: 8),
              Text(
                'Scan the QR or transfer ₱${_payNow.toStringAsFixed(0)} using your full name as reference.',
                style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey.shade600, height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepTitle(String text) {
    return Text(
      text,
      style: GoogleFonts.playfairDisplay(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: AppColors.green,
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool required = false,
    bool phone = false,
    bool email = false,
    bool number = false,
    String? hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        TextFormField(
          controller: controller,
          keyboardType: number
              ? TextInputType.number
              : phone
                  ? TextInputType.phone
                  : email
                      ? TextInputType.emailAddress
                      : TextInputType.text,
          decoration: _inputDecoration(hint),
          validator: required
              ? (v) {
                  if (v == null || v.trim().isEmpty) return 'Required';
                  if (number) {
                    final n = int.tryParse(v);
                    if (n == null || n < 0) return 'Enter a valid number';
                    if (label.contains('Adults') && n < 1) return 'Min 1 adult';
                  }
                  if (email && !v.contains('@')) return 'Enter a valid email';
                  return null;
                }
              : null,
        ),
      ],
    );
  }

  Widget _dropdown(
    String label,
    String? value,
    List<String> items,
    String hint,
    ValueChanged<String?> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        DropdownButtonFormField<String>(
          initialValue: value,
          decoration: _inputDecoration(hint),
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _timeDropdown(
    String label,
    String? value,
    ValueChanged<String?> onChanged, {
    String hint = 'Select time',
    List<String> slots = _overnightTimeSlots,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        DropdownButtonFormField<String>(
          initialValue: value,
          decoration: _inputDecoration(hint),
          items: slots.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String? hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.pink, width: 1.5),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(label, style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade700)),
      ],
    );
  }

  Widget _pinkButton(
    String label,
    VoidCallback? onPressed, {
    bool compact = false,
    bool enabled = true,
    bool loading = false,
  }) {
    return FilledButton(
      onPressed: (enabled && !loading) ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.pink,
        disabledBackgroundColor: AppColors.pink.withValues(alpha: 0.35),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 20 : 28,
          vertical: compact ? 12 : 14,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: loading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: compact ? 13 : 14)),
    );
  }
}

class _BookingStepper extends StatelessWidget {
  const _BookingStepper({required this.currentStep, required this.labels});

  final int currentStep;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                color: i <= currentStep
                    ? AppColors.green
                    : Colors.grey.shade300,
              ),
            ),
          _StepCircle(
            index: i,
            label: labels[i],
            isComplete: i < currentStep,
            isActive: i == currentStep,
          ),
          if (i < labels.length - 1)
            Expanded(
              child: Container(
                height: 2,
                color: i < currentStep
                    ? AppColors.green
                    : Colors.grey.shade300,
              ),
            ),
        ],
      ],
    );
  }
}

class _StepCircle extends StatelessWidget {
  const _StepCircle({
    required this.index,
    required this.label,
    required this.isComplete,
    required this.isActive,
  });

  final int index;
  final String label;
  final bool isComplete;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = isComplete || isActive ? (isActive ? AppColors.pink : AppColors.green) : Colors.grey.shade400;

    return Column(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isComplete || isActive ? color : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2),
          ),
          child: Center(
            child: isComplete
                ? const Icon(Icons.check, color: Colors.white, size: 18)
                : Text(
                    '${index + 1}',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      color: isActive ? Colors.white : color,
                      fontSize: 13,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 72,
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              color: isActive ? AppColors.pink : (isComplete ? AppColors.green : Colors.grey.shade600),
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineCalendar extends StatelessWidget {
  const _InlineCalendar({
    required this.focusedMonth,
    required this.checkIn,
    required this.checkOut,
    required this.fullyUnavailableDates,
    required this.partiallyBookedDates,
    required this.holdDates,
    required this.roomUnavailableDates,
    required this.selectingCheckOut,
    required this.today,
    required this.onMonthChanged,
    required this.onDayTap,
    required this.onOpenPicker,
  });

  final DateTime focusedMonth;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final Set<DateTime> fullyUnavailableDates;
  final Set<DateTime> partiallyBookedDates;
  final Set<DateTime> holdDates;
  final Set<DateTime> roomUnavailableDates;
  final bool selectingCheckOut;
  final DateTime today;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDayTap;
  final VoidCallback onOpenPicker;

  static const _weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  @override
  Widget build(BuildContext context) {
    final monthLabel = DateFormat('MMMM yyyy').format(focusedMonth);
    final firstDay = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final daysInMonth = DateTime(focusedMonth.year, focusedMonth.month + 1, 0).day;
    final startWeekday = firstDay.weekday % 7;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  onMonthChanged(DateTime(focusedMonth.year, focusedMonth.month - 1));
                },
              ),
              Expanded(
                child: Text(
                  monthLabel,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.greatVibes(fontSize: 26, color: AppColors.pink),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () {
                  onMonthChanged(DateTime(focusedMonth.year, focusedMonth.month + 1));
                },
              ),
              IconButton(
                icon: const Icon(Icons.calendar_month_outlined, color: AppColors.pink),
                tooltip: 'Open full calendar',
                onPressed: onOpenPicker,
              ),
            ],
          ),
          Row(
            children: _weekdays
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade600),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemCount: startWeekday + daysInMonth,
            itemBuilder: (context, index) {
              if (index < startWeekday) return const SizedBox.shrink();
              final day = index - startWeekday + 1;
              final date = DateTime(focusedMonth.year, focusedMonth.month, day);
              final normalized = DateTime(date.year, date.month, date.day);
              final isPast = normalized.isBefore(today);
              final isFullyUnavailable = fullyUnavailableDates.contains(normalized);
              final isRoomUnavailable =
                  selectingCheckOut && roomUnavailableDates.contains(normalized);
              final isBlocked = isPast ||
                  isFullyUnavailable ||
                  isRoomUnavailable ||
                  (selectingCheckOut &&
                      checkIn != null &&
                      !normalized.isAfter(checkIn!));
              final isPartial =
                  !selectingCheckOut && partiallyBookedDates.contains(normalized);
              final isHold = !selectingCheckOut && holdDates.contains(normalized);
              final isCheckIn = checkIn != null &&
                  normalized.year == checkIn!.year &&
                  normalized.month == checkIn!.month &&
                  normalized.day == checkIn!.day;
              final isCheckOut = checkOut != null &&
                  normalized.year == checkOut!.year &&
                  normalized.month == checkOut!.month &&
                  normalized.day == checkOut!.day;
              final inRange = checkIn != null &&
                  checkOut != null &&
                  normalized.isAfter(checkIn!) &&
                  normalized.isBefore(checkOut!);

              Color bg = AppColors.green.withValues(alpha: 0.12);
              Color fg = Colors.black87;
              if (isPast) {
                bg = Colors.white;
                fg = Colors.grey.shade400;
              } else if (isBlocked) {
                bg = Colors.red.shade50;
                fg = Colors.red.shade400;
              } else if (isCheckIn || isCheckOut) {
                bg = AppColors.pink;
                fg = Colors.white;
              } else if (inRange) {
                bg = AppColors.pink.withValues(alpha: 0.15);
              } else if (isHold) {
                bg = Colors.orange.shade50;
                fg = Colors.orange.shade800;
              } else if (isPartial) {
                bg = Colors.amber.shade50;
                fg = Colors.amber.shade900;
              }

              return Material(
                color: bg,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: isBlocked ? null : () => onDayTap(normalized),
                  borderRadius: BorderRadius.circular(6),
                  child: Center(
                    child: Text(
                      '$day',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: (isCheckIn || isCheckOut) ? FontWeight.w700 : FontWeight.w400,
                        color: fg,
                        decoration: (isFullyUnavailable || isRoomUnavailable) && !isPast
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
