import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/customer_notification.dart';
import '../models/payment_workflow.dart';
import '../models/user_role.dart';
import '../core/config/bookings_table_columns.dart';
import 'realtime_sync_service.dart';
import 'supabase_service.dart';

/// Calendar availability buckets for guest date picking.
class DateAvailabilitySnapshot {
  const DateAvailabilitySnapshot({
    required this.blocked,
    required this.fullyBooked,
    required this.partiallyBooked,
    required this.holdDates,
  });

  final Set<DateTime> blocked;
  final Set<DateTime> fullyBooked;
  final Set<DateTime> partiallyBooked;
  final Set<DateTime> holdDates;

  /// Dates that cannot be chosen before a facility is selected.
  Set<DateTime> get globallyUnavailable => {...blocked, ...fullyBooked};
}

/// Data layer â€” all reads and writes go through Supabase.
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  static const String _userKey = 'elenest_user';

  Map<String, dynamic>? _currentUser;

  Map<String, dynamic>? get currentUser => _currentUser;

  bool get _isStaffSession {
    final role = UserRole.fromString(_currentUser?['role'] as String?);
    return role == UserRole.admin ||
        role == UserRole.receptionist ||
        role == UserRole.manager;
  }

  bool get isLoggedIn {
    if (_currentUser == null) return false;
    return SupabaseService.isReady &&
        _db.currentAuthUser != null &&
        _db.auth.currentSession != null;
  }

  SupabaseService get _db => SupabaseService.instance;

  void _ensureConnected() {
    if (!SupabaseService.isReady) {
      throw Exception(
        'Supabase is not connected. Restart the app and check your network.',
      );
    }
  }

  Future<void> _saveSession(Map<String, dynamic> user) async {
    _currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user));
  }

  Future<bool> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_userKey);
    if (raw != null) {
      try {
        final user = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        if (user['_devSession'] == true) {
          await prefs.remove(_userKey);
          _currentUser = null;
          return false;
        }
      } catch (_) {}
    }

    if (!SupabaseService.isReady) return false;

    final authUser = _db.currentAuthUser;
    if (authUser == null) return false;

    final userRow = await _db.fetchUser(authUser.id);
    if (userRow == null) {
      _currentUser = null;
      return false;
    }

    final user = _db.userToAppUser(userRow, email: authUser.email ?? '');
    if (UserRole.fromString(user['role'] as String?) == null) {
      _currentUser = null;
      return false;
    }

    await _saveSession(user);
    return true;
  }

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    required String phone,
  }) async {
    _ensureConnected();
    final user = await _db.signUp(
      fullName: fullName,
      email: email,
      password: password,
      phone: phone,
    );
    if (_db.auth.currentSession != null) {
      await _saveSession(user);
    }
    return user;
  }

  Future<Map<String, dynamic>> registerAdmin({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _ensureConnected();
    final user = await _db.signUp(
      fullName: fullName,
      email: email,
      password: password,
      role: UserRole.admin,
    );
    if (_db.auth.currentSession != null) {
      await _saveSession(user);
    }
    return user;
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    _ensureConnected();
    final user = await _db.signIn(
      email: email,
      password: password,
      expectedRole: expectedRole,
    );
    await _saveSession(user);
    return user;
  }

  bool get isFacebookOAuthEnabled => _db.isFacebookOAuthEnabled;

  Future<void> refreshOAuthProviders() async {
    if (SupabaseService.isReady) {
      await _db.refreshOAuthProviders();
    }
  }

  Future<void> startFacebookOAuth() async {
    _ensureConnected();
    await _db.startFacebookOAuth();
  }

  Future<Map<String, dynamic>> finalizeOAuthLogin({
    required UserRole expectedRole,
  }) async {
    _ensureConnected();
    final user = await _db.finalizeOAuthLogin(expectedRole: expectedRole);
    await _saveSession(user);
    return user;
  }

  Future<void> logout() async {
    _currentUser = null;
    if (SupabaseService.isReady) {
      await _db.signOut();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
  }

  Future<void> verifyPassword({required String password}) async {
    _ensureConnected();
    final email = _currentUser?['email'] as String?;
    if (email == null || email.isEmpty) {
      throw Exception('Not signed in');
    }

    await _db.verifyPassword(email: email, password: password);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _ensureConnected();
    await _db.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<Map<String, dynamic>> getResortInfo() async {
    _ensureConnected();
    return _db.fetchResortInfo();
  }

  List<Map<String, dynamic>> _defaultDevRooms() {
    final units = <Map<String, dynamic>>[];

    for (var i = 1; i <= 8; i++) {
      units.add({
        'id': 'small-room-$i',
        'name': 'Small Room $i',
        'description': 'Cozy room ideal for couples or solo guests.',
        'category': 'rooms',
        'subcategory': 'Small Rooms',
        'facility_type': 'Room',
        'price': 2500,
        'price_unit': 'night',
        'capacity': 2,
        'rating': 4.7,
      });
    }
    for (var i = 1; i <= 2; i++) {
      units.add({
        'id': 'big-room-$i',
        'name': 'Big Room $i',
        'description': 'Spacious room with lounge area for families.',
        'category': 'rooms',
        'subcategory': 'Big Rooms',
        'facility_type': 'Room',
        'price': 7500,
        'price_unit': 'night',
        'capacity': 6,
        'rating': 4.8,
      });
    }
    for (var i = 1; i <= 10; i++) {
      units.add({
        'id': 'cottage-$i',
        'name': 'Cottage $i',
        'description': 'Shaded open-air cottage near the pool area.',
        'category': 'cottages',
        'subcategory': null,
        'facility_type': 'Cottage',
        'price': 1000,
        'price_unit': 'day',
        'capacity': 8,
        'rating': 4.6,
      });
    }
    for (var i = 1; i <= 4; i++) {
      units.add({
        'id': 'event-hall-$i',
        'name': 'Event Hall $i',
        'description': 'Elegant hall for celebrations and gatherings.',
        'category': 'halls',
        'subcategory': null,
        'facility_type': 'Event Hall',
        'price': 10000,
        'price_unit': 'event',
        'capacity': 80,
        'rating': 4.9,
      });
    }

    return units;
  }

  Map<String, dynamic> _normalizeRoomRow(Map<String, dynamic> row) {
    final name = row['name'] as String? ?? '';
    final lower = name.toLowerCase();
    String category = row['category'] as String? ?? 'rooms';
    String? subcategory = row['subcategory'] as String?;
    String priceUnit = row['price_unit'] as String? ?? 'night';
    String facilityType = row['facility_type'] as String? ?? 'Room';

    if (row['category'] == null && row['type'] == null) {
      if (lower.contains('cottage')) {
        category = 'cottages';
        priceUnit = 'day';
        facilityType = 'Cottage';
      } else if (lower.contains('event hall') || lower.contains('hall')) {
        category = 'halls';
        priceUnit = 'event';
        facilityType = 'Event Hall';
      } else if (lower.contains('big')) {
        category = 'rooms';
        subcategory = 'Big Rooms';
      } else {
        category = 'rooms';
        subcategory = subcategory ?? 'Small Rooms';
      }
    }

    return {
      ...row,
      'category': category,
      'subcategory': subcategory,
      'price_unit': priceUnit,
      'facility_type': facilityType,
    };
  }

  /// Room IDs that cannot be booked on [date] (blocked or already reserved).
  Future<Set<String>> getUnavailableRoomIdsForDate(DateTime date) async {
    final normalized = _dateOnly(date);
    final today = _dateOnly(DateTime.now());
    if (normalized.isBefore(today)) return {};

    try {
      final blocked = await getManagerBlockedDates();
      final rooms = await getRooms();
      final roomIds =
          rooms.map((r) => r['id']?.toString()).whereType<String>().toSet();
      if (roomIds.isEmpty) return {};

      if (blocked.contains(normalized)) return roomIds;

      final bookings = await getAllAdminBookings();
      final unavailable = <String>{};

      for (final booking in bookings) {
        if (!_bookingBlocksAvailability(booking)) continue;

        final roomId = booking['room_id']?.toString();
        if (roomId == null || !roomIds.contains(roomId)) continue;

        final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
        final checkOut =
            DateTime.tryParse(booking['check_out'] as String? ?? '');
        if (checkIn == null || checkOut == null) continue;

        var day = _dateOnly(checkIn);
        final lastNight = _dateOnly(checkOut).subtract(const Duration(days: 1));
        while (!day.isAfter(lastNight)) {
          if (day == normalized) {
            unavailable.add(roomId);
            break;
          }
          day = day.add(const Duration(days: 1));
        }
      }

      return unavailable;
    } catch (_) {
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> getRooms() async {
    if (!SupabaseService.isReady) return _defaultDevRooms();

    try {
      _ensureConnected();
      await _db.seedDefaultFacilitiesIfEmpty();
      final rows = await _db.fetchRooms().timeout(const Duration(seconds: 12));
      return rows.map(_normalizeRoomRow).toList();
    } catch (_) {
      // Connected to Supabase — never fall back to hardcoded defaults; that
      // would show facilities already removed from room_catalog.
      return [];
    }
  }

  /// Keeps Content Management facilities in sync with the guest booking catalog.
  static List<Map<String, dynamic>> mergeBookingCatalogFacilities(
    List<Map<String, dynamic>> contentCards,
    List<Map<String, dynamic>> bookingCatalog,
  ) {
    final nonFacility = contentCards
        .where((c) => c['section'] != 'facilities')
        .toList();
    final facilityCards =
        bookingCatalog.map(roomRowToContentCard).toList(growable: false);
    return [...nonFacility, ...facilityCards];
  }

  /// Maps a booking catalog row to a Content Management facility card.
  static Map<String, dynamic> roomRowToContentCard(Map<String, dynamic> room) {
    final priceUnit = room['price_unit'] as String? ?? 'night';
    final subcategory = room['subcategory'] as String?;
    var roomSize = 'Standard';
    if (subcategory == 'Big Rooms') {
      roomSize = 'Large';
    } else if (subcategory == 'Couple Rooms') {
      roomSize = 'Couple';
    }

    return {
      'id': room['id']?.toString(),
      'section': 'facilities',
      'type': 'facility',
      'facility_type': room['facility_type'] ?? 'Room',
      'title': room['name'] ?? '',
      'rate_type': priceUnit == 'day'
          ? 'Per day'
          : priceUnit == 'event'
              ? 'Per event'
              : 'Per night',
      'room_size': roomSize,
      'price': (room['price'] as num?)?.toString() ?? '0',
      'body': room['description'] ?? '',
      'image_path': room['image'] ?? '',
    };
  }

  static const _devReservationsKey = 'elenest_dev_reservations';
  static const _bookingProofsKey = 'elenest_booking_proofs';
  static const _deviceAppointmentsKey = 'elenest_device_appointments';
  static const _workflowTag = '__workflow__:';

  static const _blockingWorkflows = {
    'pending',
    'pending_payment',
    'verified_by_receptionist',
    'approved',
    'confirmed',
    'checked_in',
  };

  void _notifyReservationsChanged() =>
      RealtimeSyncService.instance.notifyReservationsChanged();

  void _notifyBlockedDatesChanged() =>
      RealtimeSyncService.instance.notifyBlockedDatesChanged();

  void _notifyRoomCatalogChanged() =>
      RealtimeSyncService.instance.notifyRoomCatalogChanged();

  void _notifyContentChanged() =>
      RealtimeSyncService.instance.notifyContentChanged();

  /// Whether a booking workflow still holds the room/dates.
  bool _workflowBlocksAvailability(String workflow) =>
      _blockingWorkflows.contains(workflow);

  double? _parseBookingAmount(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return double.tryParse(value.toString());
  }

  DateTime? _parseHoldExpires(Map<String, dynamic> booking) =>
      PaymentWorkflow.parseHoldExpires(booking);

  bool _holdStillActive(Map<String, dynamic> booking) =>
      PaymentWorkflow.holdStillActive(booking);

  /// Whether this booking should block calendar availability.
  bool _bookingBlocksAvailability(Map<String, dynamic> booking) {
    final workflow = booking['workflow'] as String? ??
        _readWorkflow(booking, booking['notes'] as String? ?? '');
    if (workflow == PaymentWorkflow.paymentRejected) {
      return PaymentWorkflow.isDownPayment(booking) && _holdStillActive(booking);
    }
    return _workflowBlocksAvailability(workflow);
  }

  Map<String, String> _readMetaTags(String notes) {
    final meta = <String, String>{};
    for (final line in notes.split('\n')) {
      final match = RegExp(r'^__(\w+)__:(.+)$').firstMatch(line.trim());
      if (match != null) {
        meta[match.group(1)!] = match.group(2)!;
      }
    }
    return meta;
  }

  String _notesWithMeta(String? notes, Map<String, String> updates) {
    final merged = {..._readMetaTags(notes ?? ''), ...updates};
    final base = (notes ?? '')
        .split('\n')
        .where((line) => !RegExp(r'^__\w+__:').hasMatch(line.trim()))
        .join('\n')
        .trim();
    final tags =
        merged.entries.map((entry) => '__${entry.key}__:${entry.value}').join('\n');
    if (base.isEmpty) return tags;
    if (tags.isEmpty) return base;
    return '$base\n$tags';
  }

  Future<Map<String, dynamic>> createBooking({
    required String roomId,
    required String roomName,
    required DateTime checkIn,
    required DateTime checkOut,
    required int adults,
    required int children,
    required double totalPrice,
    String? notes,
    String workflow = 'pending',
    String? guestName,
    String? guestPhone,
    String? guestEmail,
    String? paymentMethod,
    String? paymentType,
    double? payNowAmount,
    String? arrivalTime,
    String? departureTime,
    String? proofFileName,
    Uint8List? proofBytes,
  }) async {
    final available = await isRoomAvailable(
      roomId: roomId,
      checkIn: checkIn,
      checkOut: checkOut,
    );
    if (!available) {
      throw Exception(
        'Selected dates are no longer available for this room. Please choose different dates.',
      );
    }

    if (!isLoggedIn) {
      throw Exception(
        'Please sign in to your account before submitting a booking.',
      );
    }

    final hasProof = proofBytes != null &&
        proofFileName != null &&
        proofFileName.isNotEmpty;
    final effectiveWorkflow =
        hasProof ? PaymentWorkflow.pendingPayment : workflow;
    // Full payment has no hold timer. Down payment timer starts after approval.

    final corePayload = {
      'room_id': roomId,
      'room_name': roomName,
      'check_in': checkIn.toIso8601String(),
      'check_out': checkOut.toIso8601String(),
      'adults': adults,
      'children': children,
      'total_price': totalPrice,
      'notes': notes,
      'user_id': _db.currentAuthUser?.id ?? _currentUser?['id'],
      'status': _dbStatusForWorkflow(effectiveWorkflow),
      'workflow': effectiveWorkflow,
      'created_at': DateTime.now().toIso8601String(),
    };

    final bookingMeta = {
      'guest_name': guestName ?? _currentUser?['fullName'],
      'guest_phone': guestPhone ?? _currentUser?['phone'],
      'guest_email': guestEmail ?? _currentUser?['email'],
      'payment_method': paymentMethod,
      'payment_type': paymentType,
      'pay_now_amount': payNowAmount,
      'arrival_time': arrivalTime,
      'departure_time': departureTime,
      'proof_file_name': proofFileName,
      if (effectiveWorkflow == PaymentWorkflow.pendingPayment)
        'payment_status': PaymentWorkflow.statusPendingVerification,
    };

    Map<String, dynamic> booking;
    _ensureConnected();
    final guestEmailValue =
        (bookingMeta['guest_email'] ?? _currentUser?['email'])?.toString().trim() ?? '';
    if (guestEmailValue.isEmpty) {
      throw Exception('A guest email is required to create a booking.');
    }

    final bookingId = BookingsTableColumns.newBookingId();
    String? proofStoragePath;
    if (hasProof) {
      proofStoragePath = await _db.uploadPaymentProof(
        bookingId: bookingId,
        fileName: proofFileName,
        bytes: proofBytes,
      );
    }

    final metaNotes = effectiveWorkflow == PaymentWorkflow.pendingPayment
        ? _notesWithMeta(notes, {
            'payment_status': PaymentWorkflow.statusPendingVerification,
            if (payNowAmount != null) 'pay_now_amount': payNowAmount.toString(),
            if (paymentMethod != null) 'payment_method': paymentMethod,
            if (paymentType != null) 'payment_type': paymentType,
          })
        : notes;
    final row = await _db.insertReservation({
      ...corePayload,
      'id': bookingId,
      'workflow': effectiveWorkflow,
      'guest_name': bookingMeta['guest_name'],
      'guest_phone': bookingMeta['guest_phone'],
      'guest_email': guestEmailValue,
      'payment_status': bookingMeta['payment_status'],
      'payment_method': bookingMeta['payment_method'],
      'payment_type': bookingMeta['payment_type'],
      'pay_now_amount': bookingMeta['pay_now_amount'],
      'notes': _notesWithWorkflow(metaNotes, effectiveWorkflow),
      if (proofStoragePath != null) 'proof_storage_path': proofStoragePath,
      if (proofStoragePath == null &&
          hasProof &&
          proofBytes.length <= 90000)
        'proof_base64': base64Encode(proofBytes),
      if (proofFileName != null && proofFileName.isNotEmpty)
        'proof_file_name': proofFileName,
    });
    booking = _enrichReceptionBooking({...row, ...bookingMeta});
    _notifyReservationsChanged();

    if (proofBytes != null &&
        proofFileName != null &&
        proofFileName.isNotEmpty &&
        booking['id'] != null) {
      try {
        await _saveBookingProof(
          booking['id'] as String,
          proofFileName,
          proofBytes,
        );
        booking['proof_base64'] = base64Encode(proofBytes);
      } catch (_) {
        // Receipt storage failed â€” still show the booking in appointments.
      }
      booking['proof_file_name'] = proofFileName;
    }

    await saveDeviceAppointment(booking);
    return booking;
  }

  Future<Map<String, dynamic>> createWalkInBooking({
    required String guestName,
    required String email,
    required String phone,
    required String roomId,
    required String roomName,
    required DateTime checkIn,
    required DateTime checkOut,
    required int adults,
    required int children,
    required double totalPrice,
  }) {
    return createBooking(
      roomId: roomId,
      roomName: roomName,
      checkIn: checkIn,
      checkOut: checkOut,
      adults: adults,
      children: children,
      totalPrice: totalPrice,
      guestName: guestName,
      guestEmail: email,
      guestPhone: phone,
      notes: 'Walk-in guest',
      workflow: 'confirmed',
    );
  }

  Future<List<Map<String, dynamic>>> getBookingHistory() async {
    final userId = _currentUser?['id'] as String?;
    if (userId == null) return [];

    _ensureConnected();
    final dbRows = await _db.fetchReservationsForUser(userId);
    final rows = dbRows.map(_enrichReceptionBooking).toList();

    return _attachBookingProofs(rows);
  }

  /// Bookings saved on this device (shown in the booking wizard).
  Future<List<Map<String, dynamic>>> getDeviceAppointments() async {
    await expireStalePaymentHolds();

    final rows = await _loadDeviceAppointments();
    List<Map<String, dynamic>> remoteRows = [];
    if (isLoggedIn && SupabaseService.isReady) {
      try {
        remoteRows = await getBookingHistory();
      } catch (_) {}
    }

    final devRows = await _loadDevReservations();
    final devById = {
      for (final row in devRows)
        if (row['id'] != null) row['id'] as String: row,
    };

    final remoteById = {
      for (final row in remoteRows)
        if (row['id'] != null) row['id'] as String: row,
    };

    final allIds = <String>{
      ...rows.map((row) => row['id'] as String?).whereType<String>(),
      ...remoteById.keys,
    };

    if (allIds.isEmpty) return [];

    final merged = <Map<String, dynamic>>[];
    for (final id in allIds) {
      Map<String, dynamic>? local;
      for (final row in rows) {
        if (row['id'] == id) {
          local = row;
          break;
        }
      }

      final remote = remoteById[id];
      final dev = devById[id];
      final combined = <String, dynamic>{
        if (local != null) ...local,
        if (dev != null) ...dev,
        if (remote != null) ...remote,
      };
      if (combined.isEmpty) continue;

      final enriched = _enrichReceptionBooking(combined);
      merged.add(enriched);
      if (remote != null) {
        unawaited(saveDeviceAppointment(enriched));
      }
    }

    merged.sort((a, b) {
      final aCreated = DateTime.tryParse(a['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final bCreated = DateTime.tryParse(b['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return bCreated.compareTo(aCreated);
    });

    return _attachBookingProofs(merged);
  }

  Future<void> saveDeviceAppointment(Map<String, dynamic> booking) async {
    final id = booking['id'] as String?;
    if (id == null || id.isEmpty) return;

    final stored = <String, dynamic>{
      'id': id,
      'guest_name': booking['guest_name'],
      'guest_phone': booking['guest_phone'],
      'guest_email': booking['guest_email'],
      'room_id': booking['room_id'],
      'room_name': booking['room_name'],
      'check_in': booking['check_in']?.toString(),
      'check_out': booking['check_out']?.toString(),
      'adults': booking['adults'],
      'children': booking['children'],
      'total_price': booking['total_price'],
      'workflow': booking['workflow'],
      'status': booking['status'],
      'notes': booking['notes'],
      'payment_method': booking['payment_method'],
      'payment_type': booking['payment_type'],
      'pay_now_amount': booking['pay_now_amount'],
      'payment_status': booking['payment_status'],
      'hold_expires_at': booking['hold_expires_at']?.toString(),
      'verified_by': booking['verified_by'],
      'verified_at': booking['verified_at']?.toString(),
      'arrival_time': booking['arrival_time'],
      'departure_time': booking['departure_time'],
      'proof_file_name': booking['proof_file_name'],
      'created_at': booking['created_at']?.toString(),
    };

    try {
      final rows = await _loadDeviceAppointments();
      rows.removeWhere((row) => row['id'] == id);
      rows.insert(0, stored);
      await _saveDeviceAppointments(rows);
    } catch (_) {
      // Storage can fail on web â€” caller still shows the in-memory booking.
    }
  }

  Future<void> removeDeviceAppointment(String bookingId) async {
    final rows = await _loadDeviceAppointments();
    rows.removeWhere((row) => row['id'] == bookingId);
    await _saveDeviceAppointments(rows);
    await deleteBookingProof(bookingId);
  }

  Future<Map<String, int>> getAdminDashboardStats() async {
    final bookings = await getAllAdminBookings();
    final reviews = await getReviews();
    var pending = 0;
    var confirmed = 0;
    var cancelled = 0;

    for (final booking in bookings) {
      switch (booking['status'] as String? ?? '') {
        case 'pending':
          pending++;
        case 'confirmed':
          confirmed++;
        case 'cancelled':
          cancelled++;
      }
    }

    return {
      'pending': pending,
      'confirmed': confirmed,
      'cancelled': cancelled,
      'totalReviews': reviews.length,
    };
  }

  Future<List<Map<String, dynamic>>> getAllAdminBookings() async {
    await expireStalePaymentHolds();

    if (!SupabaseService.isReady) return [];

    _ensureConnected();
    final rows = _isStaffSession
        ? await _db.fetchStaffBookings()
        : await _db.fetchAllReservations();
    return _attachBookingProofs(rows.map(_enrichReceptionBooking).toList());
  }

  Future<List<Map<String, dynamic>>> getReceptionBookings() => getAllAdminBookings();

  Future<void> updateReceptionWorkflow({
    required String bookingId,
    required String workflow,
  }) async {
    String? paymentStatus;
    switch (workflow) {
      case 'cancelled':
        paymentStatus = PaymentWorkflow.statusRejected;
      case 'approved':
      case 'confirmed':
      case 'checked_in':
      case 'checked_out':
        paymentStatus = PaymentWorkflow.statusApproved;
    }
    await _updateBookingState(
      bookingId: bookingId,
      workflow: workflow,
      paymentStatus: paymentStatus,
    );
  }

  Future<void> _updateBookingState({
    required String bookingId,
    required String workflow,
    String? paymentStatus,
    String? verifiedBy,
    DateTime? verifiedAt,
    bool clearVerification = false,
  }) async {
    _ensureConnected();

    final exists = await _db.fetchReservationById(bookingId);
    if (exists == null) {
      throw Exception('Booking not found');
    }

    final actor = _currentUser?['email'] as String? ??
        _currentUser?['fullName'] as String? ??
        'staff';
    final now = DateTime.now().toIso8601String();

    final updates = <String, dynamic>{
      'status': _dbStatusForWorkflow(workflow),
      'workflow': workflow,
    };

    if (paymentStatus != null) {
      updates['payment_status'] = paymentStatus;
    }

    if (clearVerification) {
      updates['payment_verified_by'] = '';
      updates['payment_verified_at'] = null;
    } else if (verifiedBy != null || verifiedAt != null) {
      updates['payment_verified_by'] = verifiedBy ?? actor;
      updates['payment_verified_at'] = verifiedAt?.toIso8601String() ?? now;
    }

    if (workflow == PaymentWorkflow.confirmed || workflow == 'approved') {
      updates['manager_approved_by'] = actor;
      updates['manager_approved_at'] = now;
      updates['payment_status'] =
          paymentStatus ?? PaymentWorkflow.statusApproved;
      updates['status'] = 'confirmed';
    }

    if (workflow == PaymentWorkflow.cancelled) {
      updates['payment_status'] =
          paymentStatus ?? PaymentWorkflow.statusRejected;
      updates['status'] = 'cancelled';
    }

    if (workflow == PaymentWorkflow.paymentRejected) {
      updates['payment_status'] =
          paymentStatus ?? PaymentWorkflow.statusRejected;
    }

    final enrichedExists = _enrichReceptionBooking(exists);
    if (PaymentWorkflow.isDownPayment(enrichedExists)) {
      if (workflow == PaymentWorkflow.confirmed || workflow == 'approved') {
        final expiresAt =
            DateTime.now().add(PaymentWorkflow.holdDuration).toIso8601String();
        updates['hold_expires_at'] = expiresAt;
        final existingNotes =
            enrichedExists['notes'] as String? ?? exists['notes'] as String? ?? '';
        final metaUpdates = <String, String>{'hold_expires_at': expiresAt};
        final paymentType = enrichedExists['payment_type']?.toString();
        if (paymentType != null && paymentType.isNotEmpty) {
          metaUpdates['payment_type'] = paymentType;
        }
        updates['notes'] = _notesWithMeta(existingNotes, metaUpdates);
      } else if (workflow == 'checked_in' ||
          workflow == 'checked_out' ||
          workflow == PaymentWorkflow.cancelled) {
        updates['hold_expires_at'] = '';
      }
    } else if (workflow == PaymentWorkflow.confirmed ||
        workflow == 'approved') {
      updates['hold_expires_at'] = '';
    }

    await _db.updateReservation(bookingId, updates);
    _notifyReservationsChanged();

    final updatedBooking = _enrichReceptionBooking({
      ...enrichedExists,
      ...updates,
      'id': bookingId,
      'workflow': workflow,
    });
    unawaited(_syncDeviceAppointment(updatedBooking));

    if (_isStaffSession) {
      final previousWorkflow = exists['workflow'] as String? ?? '';
      await _notifyCustomerFromStaffAction(
        booking: exists,
        bookingId: bookingId,
        previousWorkflow: previousWorkflow,
        newWorkflow: workflow,
      );
    }
  }

  Future<void> _syncDeviceAppointment(Map<String, dynamic> booking) async {
    final id = booking['id'] as String?;
    if (id == null) return;
    try {
      await saveDeviceAppointment(booking);
    } catch (_) {}
  }

  /// Auto-cancel down-payment bookings when the 3-hour arrival window expires.
  Future<void> expireStalePaymentHolds() async {
    if (!SupabaseService.isReady) return;

    try {
      final cancelled = await _db.expireStalePaymentHolds();
      if (cancelled > 0) {
        _notifyReservationsChanged();
      }
      return;
    } catch (_) {}

    if (!_isStaffSession) return;

    final now = DateTime.now();
    try {
      _ensureConnected();
      final remote = await _db.fetchStaffBookings();
      for (final row in remote) {
        final booking = _enrichReceptionBooking(row);
        if (!_shouldAutoCancelForHoldExpiry(booking, now)) continue;
        await _updateBookingState(
          bookingId: booking['id'] as String,
          workflow: PaymentWorkflow.cancelled,
          paymentStatus: PaymentWorkflow.statusRejected,
        );
      }
    } catch (_) {}
  }

  bool _shouldAutoCancelForHoldExpiry(
    Map<String, dynamic> booking,
    DateTime now,
  ) {
    if (!PaymentWorkflow.isDownPayment(booking)) return false;
    final expires = _parseHoldExpires(booking);
    if (expires == null || now.isBefore(expires)) return false;

    final workflow = booking['workflow'] as String? ?? '';
    return PaymentWorkflow.isAwaitingArrival(booking) ||
        workflow == PaymentWorkflow.paymentRejected;
  }

  Future<void> verifyPaymentByReceptionist(String bookingId) async {
    await _updateBookingState(
      bookingId: bookingId,
      workflow: PaymentWorkflow.verifiedByReceptionist,
      paymentStatus: PaymentWorkflow.statusApprovedByReceptionist,
      verifiedBy: _currentUser?['email'] as String? ??
          _currentUser?['fullName'] as String? ??
          'receptionist',
      verifiedAt: DateTime.now(),
    );
  }

  Future<void> approvePaymentFinal(String bookingId) async {
    await _updateBookingState(
      bookingId: bookingId,
      workflow: PaymentWorkflow.confirmed,
      paymentStatus: PaymentWorkflow.statusApproved,
    );
  }

  Future<void> requestPaymentReVerification(String bookingId) async {
    await _updateBookingState(
      bookingId: bookingId,
      workflow: PaymentWorkflow.pendingPayment,
      paymentStatus: PaymentWorkflow.statusPendingVerification,
      clearVerification: true,
    );
  }

  Future<void> rejectPayment(String bookingId) async {
    await _updateBookingState(
      bookingId: bookingId,
      workflow: PaymentWorkflow.cancelled,
      paymentStatus: PaymentWorkflow.statusRejected,
    );
    await deleteBookingProof(bookingId);
  }

  Future<void> approveReceptionBooking(String bookingId) =>
      updateReceptionWorkflow(bookingId: bookingId, workflow: 'approved');

  Future<void> cancelReceptionBooking(String bookingId) async {
    await deleteBookingProof(bookingId);
    return updateReceptionWorkflow(bookingId: bookingId, workflow: 'cancelled');
  }

  /// Active booking that blocks [roomId] on [date], if any.
  Future<Map<String, dynamic>?> findBookingBlockingRoomOnDate({
    required String roomId,
    required DateTime date,
  }) async {
    final normalized = _dateOnly(date);
    final bookings = await getAllAdminBookings();
    for (final booking in bookings) {
      if (!_bookingBlocksAvailability(booking)) continue;
      if (booking['room_id']?.toString() != roomId) continue;

      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      final checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
      if (checkIn == null || checkOut == null) continue;

      final start = _dateOnly(checkIn);
      final end = _dateOnly(checkOut);
      if (!normalized.isBefore(start) && normalized.isBefore(end)) {
        return booking;
      }
    }
    return null;
  }

  /// Cancels the reservation occupying [roomId] on [date] so it becomes bookable again.
  Future<void> cancelFacilityBookingOnDate({
    required String roomId,
    required DateTime date,
  }) async {
    final booking = await findBookingBlockingRoomOnDate(
      roomId: roomId,
      date: date,
    );
    if (booking == null) {
      throw Exception(
        'No active booking found for this facility on the selected date.',
      );
    }
    final bookingId = booking['id']?.toString();
    if (bookingId == null || bookingId.isEmpty) {
      throw Exception('Could not cancel: missing booking id');
    }
    await cancelReceptionBooking(bookingId);
  }

  Future<void> checkInReceptionGuest(String bookingId) =>
      updateReceptionWorkflow(bookingId: bookingId, workflow: 'checked_in');

  Future<void> checkOutReceptionGuest(String bookingId) =>
      updateReceptionWorkflow(bookingId: bookingId, workflow: 'checked_out');

  Future<void> approvePayment(String bookingId) => approvePaymentFinal(bookingId);

  Future<List<Map<String, dynamic>>> getPendingPaymentBookings() async {
    final bookings = await getAllAdminBookings();
    return bookings.where(_isInPaymentQueue).toList();
  }

  Future<List<Map<String, dynamic>>> getReceptionistPaymentQueue() async {
    final bookings = await getAllAdminBookings();
    return bookings
        .where((b) => _paymentWorkflow(b) == PaymentWorkflow.pendingPayment)
        .toList();
  }

  Future<List<Map<String, dynamic>>> getManagerPaymentApprovalQueue() async {
    final bookings = await getAllAdminBookings();
    return bookings
        .where((b) => _paymentWorkflow(b) == PaymentWorkflow.verifiedByReceptionist)
        .toList();
  }

  bool _isInPaymentQueue(Map<String, dynamic> booking) {
    final workflow = _paymentWorkflow(booking);
    if (workflow == PaymentWorkflow.pendingPayment ||
        workflow == PaymentWorkflow.verifiedByReceptionist ||
        workflow == PaymentWorkflow.paymentRejected) {
      return true;
    }

    final ps = (booking['payment_status'] as String? ?? '').toLowerCase();
    if (ps == PaymentWorkflow.statusPendingVerification ||
        ps.contains('pending_verification') ||
        ps == PaymentWorkflow.statusForApproval ||
        ps == PaymentWorkflow.statusApprovedByReceptionist) {
      return true;
    }

    if (_hasPaymentProof(booking) &&
        (booking['status'] as String? ?? '').toLowerCase() == 'pending') {
      return true;
    }

    return false;
  }

  bool _hasPaymentProof(Map<String, dynamic> booking) {
    final b64 = booking['proof_base64'] as String?;
    if (b64 != null && b64.isNotEmpty) return true;
    final name = booking['proof_file_name'] as String?;
    if (name != null && name.isNotEmpty) return true;
    final path = booking['proof_storage_path'] as String?;
    return path != null && path.isNotEmpty;
  }

  String _paymentWorkflow(Map<String, dynamic> booking) {
    return _readWorkflow(booking, booking['notes'] as String? ?? '');
  }

  Future<List<Map<String, dynamic>>> getAdminPaymentQueue() async {
    final bookings = await getAllAdminBookings();
    return bookings.where(_isInPaymentQueue).toList();
  }

  Future<List<Map<String, dynamic>>> getActivePaymentHolds() async {
    final bookings = await getAllAdminBookings();
    return bookings
        .where(PaymentWorkflow.shouldShowArrivalTimer)
        .toList();
  }

  Future<List<Map<String, dynamic>>> getPaymentMethods({
    bool activeOnly = false,
  }) async {
    _ensureConnected();
    try {
      return await _db.fetchPaymentMethods(activeOnly: activeOnly);
    } catch (_) {
      return [];
    }
  }

  Future<void> savePaymentMethod({
    String? id,
    required String provider,
    required String accountName,
    required String accountNumber,
    String instructions = '',
    String qrImage = '',
    bool active = true,
    int sortOrder = 0,
  }) async {
    _ensureConnected();
    await _db.upsertPaymentMethod(
      id: id,
      provider: provider,
      accountName: accountName,
      accountNumber: accountNumber,
      instructions: instructions,
      qrImage: qrImage,
      active: active,
      sortOrder: sortOrder,
    );
  }

  Future<void> setPaymentMethodActive({
    required String id,
    required bool active,
  }) async {
    _ensureConnected();
    await _db.setPaymentMethodActive(id: id, active: active);
  }

  Future<void> deletePaymentMethod(String id) async {
    _ensureConnected();
    await _db.deletePaymentMethod(id);
  }

  String paymentStatusLabel(Map<String, dynamic> booking) =>
      PaymentWorkflow.statusLabel(booking['payment_status'] as String?);

  String holdCountdown(Map<String, dynamic> booking) =>
      PaymentWorkflow.arrivalTimerLabel(booking);

  Future<List<Map<String, dynamic>>> getPaymentHistoryBookings() async {
    final bookings = await getAllAdminBookings();
    return bookings.where((b) {
      final w = _paymentWorkflow(b);
      final ps = (b['payment_status'] as String? ?? '').toLowerCase();
      return w == 'confirmed' ||
          w == 'checked_in' ||
          w == 'checked_out' ||
          w == 'approved' ||
          ps == 'approved';
    }).toList();
  }

  List<Map<String, dynamic>> _defaultDevReservations() {
    return [
      {
        'id': 'dev-booking-1',
        'guest_name': 'Joan Briones',
        'record_key': 'admin@gmail.com',
        'room_id': 'room-deluxe',
        'room_name': 'Deluxe Pool View',
        'check_in': DateTime(2028, 4, 5).toIso8601String(),
        'check_out': DateTime(2028, 4, 7).toIso8601String(),
        'adults': 2,
        'children': 0,
        'total_price': 9000.0,
        'status': 'pending',
        'workflow': 'pending',
        'notes': '',
        'created_at': DateTime(2028, 4, 3, 0, 17).toIso8601String(),
      },
      {
        'id': 'dev-booking-2',
        'guest_name': 'Joan Briones',
        'record_key': 'joan@gmail.com',
        'room_id': 'room-family',
        'room_name': 'Family Suite',
        'check_in': DateTime(2026, 6, 24).toIso8601String(),
        'check_out': DateTime(2026, 6, 26).toIso8601String(),
        'adults': 2,
        'children': 1,
        'total_price': 15000.0,
        'status': 'pending',
        'workflow': 'pending_payment',
        'notes': '',
        'created_at': DateTime(2026, 6, 22, 21, 19).toIso8601String(),
      },
      {
        'id': 'dev-booking-3',
        'guest_name': 'Ashley Ann',
        'record_key': 'ashley@gmail.com',
        'room_id': 'room-garden',
        'room_name': 'Garden Cottage',
        'check_in': DateTime(2026, 6, 25).toIso8601String(),
        'check_out': DateTime(2026, 6, 27).toIso8601String(),
        'adults': 2,
        'children': 0,
        'total_price': 11000.0,
        'status': 'pending',
        'workflow': 'pending',
        'notes': '',
        'created_at': DateTime(2026, 6, 22, 21, 19).toIso8601String(),
      },
      {
        'id': 'dev-booking-4',
        'guest_name': 'Joan Briones',
        'record_key': 'admin@gmail.com',
        'room_id': 'room-deluxe',
        'room_name': 'Deluxe Pool View',
        'check_in': DateTime(2026, 6, 28).toIso8601String(),
        'check_out': DateTime(2026, 6, 30).toIso8601String(),
        'adults': 2,
        'children': 0,
        'total_price': 9000.0,
        'status': 'confirmed',
        'workflow': 'approved',
        'notes': '',
        'created_at': DateTime(2026, 6, 20, 14, 10).toIso8601String(),
      },
      {
        'id': 'dev-booking-5',
        'guest_name': 'Joan Briones',
        'record_key': 'admin@gmail.com',
        'room_id': 'room-family',
        'room_name': 'Family Suite',
        'check_in': DateTime(2026, 6, 29).toIso8601String(),
        'check_out': DateTime(2026, 7, 1).toIso8601String(),
        'adults': 2,
        'children': 0,
        'total_price': 15000.0,
        'status': 'confirmed',
        'workflow': 'confirmed',
        'notes': '',
        'created_at': DateTime(2026, 6, 21, 9, 45).toIso8601String(),
      },
      {
        'id': 'dev-booking-6',
        'guest_name': 'Ariana Grande',
        'record_key': 'ariana_grande@gmail.com',
        'room_id': 'room-deluxe',
        'room_name': 'Deluxe Pool View',
        'check_in': DateTime(2026, 6, 27).toIso8601String(),
        'check_out': DateTime(2026, 6, 29).toIso8601String(),
        'adults': 2,
        'children': 0,
        'total_price': 9000.0,
        'status': 'confirmed',
        'workflow': 'checked_in',
        'notes': '',
        'created_at': DateTime(2026, 6, 27, 10, 2).toIso8601String(),
      },
    ];
  }

  Future<List<Map<String, dynamic>>> _loadDevReservations() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_devReservationsKey);
    if (raw == null) {
      final defaults = _defaultDevReservations();
      await _saveDevReservations(defaults);
      return defaults;
    }
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      final defaults = _defaultDevReservations();
      await _saveDevReservations(defaults);
      return defaults;
    }
  }

  Future<void> _saveDevReservations(List<Map<String, dynamic>> rows) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_devReservationsKey, jsonEncode(rows));
  }

  Future<Map<String, dynamic>> _loadDevProofStore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_bookingProofsKey);
    if (raw == null) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveDevProofStore(Map<String, dynamic> store) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_bookingProofsKey, jsonEncode(store));
  }

  Future<List<Map<String, dynamic>>> _loadDeviceAppointments() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_deviceAppointmentsKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveDeviceAppointments(List<Map<String, dynamic>> rows) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deviceAppointmentsKey, jsonEncode(rows));
  }

  Future<void> _saveBookingProof(
    String bookingId,
    String fileName,
    Uint8List bytes,
  ) async {
    final store = await _loadDevProofStore();
    store[bookingId] = {
      'file_name': fileName,
      'base64': base64Encode(bytes),
    };
    await _saveDevProofStore(store);
  }

  Future<void> deleteBookingProof(String bookingId) async {
    final store = await _loadDevProofStore();
    if (!store.containsKey(bookingId)) return;
    store.remove(bookingId);
    await _saveDevProofStore(store);
  }

  Future<List<Map<String, dynamic>>> _attachBookingProofs(
    List<Map<String, dynamic>> bookings,
  ) async {
    final store = await _loadDevProofStore();
    final attached = <Map<String, dynamic>>[];

    for (final booking in bookings) {
      var row = booking;
      final fromRow = booking['proof_base64'] as String?;
      if (fromRow != null && fromRow.isNotEmpty) {
        attached.add(row);
        continue;
      }

      final storagePath = booking['proof_storage_path'] as String?;
      if (storagePath != null && storagePath.isNotEmpty) {
        try {
          final bytes = await _db.downloadPaymentProof(storagePath);
          if (bytes != null && bytes.isNotEmpty) {
            row = {...row, 'proof_base64': base64Encode(bytes)};
          }
        } catch (_) {}
      }

      final id = row['id'] as String?;
      if (id != null) {
        final proof = store[id];
        if (proof is Map && row['proof_base64'] == null) {
          row = {
            ...row,
            'proof_file_name': proof['file_name'] ?? row['proof_file_name'],
            'proof_base64': proof['base64'],
          };
        }
      }

      attached.add(row);
    }

    return attached;
  }

  Map<String, dynamic> _enrichReceptionBooking(Map<String, dynamic> booking) {
    final notes = booking['notes'] as String? ?? '';
    final walkIn = _parseWalkInNotes(notes);
    final meta = _readMetaTags(notes);
    final workflow = _readWorkflow(booking, notes);
    final parsedNotes = _parseBookingDetailNotes(notes);

    return {
      ...booking,
      'guest_name': booking['guest_name'] ?? walkIn?['guest_name'] ?? 'Guest',
      'guest_phone': booking['guest_phone'] ?? parsedNotes['guest_phone'],
      'guest_email':
          booking['guest_email'] ?? walkIn?['record_key'] ?? parsedNotes['guest_email'],
      'record_key':
          booking['record_key'] ?? walkIn?['record_key'] ?? booking['user_id'] ?? '',
      'workflow': workflow,
      'payment_status': booking['payment_status'] ??
          meta['payment_status'] ??
          (workflow == PaymentWorkflow.pendingPayment
              ? PaymentWorkflow.statusPendingVerification
              : null),
      'hold_expires_at': () {
        final raw = booking['hold_expires_at'] ?? meta['hold_expires_at'];
        if (raw == null) return null;
        final text = raw.toString();
        return text.isEmpty ? null : text;
      }(),
      'pay_now_amount': _parseBookingAmount(booking['pay_now_amount']) ??
          (meta['pay_now_amount'] != null
              ? double.tryParse(meta['pay_now_amount']!)
              : null),
      'payment_method':
          booking['payment_method'] ?? meta['payment_method'] ?? parsedNotes['payment_method'],
      'payment_type':
          booking['payment_type'] ?? meta['payment_type'] ?? parsedNotes['payment_type'],
      'verified_by': booking['verified_by'] ?? meta['verified_by'],
      'verified_at': booking['verified_at'] ?? meta['verified_at'],
      'created_at':
          booking['created_at']?.toString() ?? DateTime.now().toIso8601String(),
      'arrival_time': booking['arrival_time'] ?? parsedNotes['arrival_time'],
      'departure_time': booking['departure_time'] ?? parsedNotes['departure_time'],
      'proof_file_name': booking['proof_file_name'] ?? parsedNotes['proof_file_name'],
      'proof_storage_path': booking['proof_storage_path'],
      'proof_base64': booking['proof_base64'],
    };
  }

  Map<String, String> _parseBookingDetailNotes(String notes) {
    final parsed = <String, String>{};
    for (final part in notes.split(' | ')) {
      if (part.startsWith('Payment: ')) {
        parsed['payment_type'] = part.substring('Payment: '.length);
      } else if (part.startsWith('Method: ')) {
        parsed['payment_method'] = part.substring('Method: '.length);
      } else if (part.startsWith('Proof: ')) {
        parsed['proof_file_name'] = part.substring('Proof: '.length);
      } else if (part.startsWith('Arrival: ')) {
        parsed['arrival_time'] = part.substring('Arrival: '.length);
      } else if (part.startsWith('Departure: ')) {
        parsed['departure_time'] = part.substring('Departure: '.length);
      }
    }
    return parsed;
  }

  Map<String, String>? _parseWalkInNotes(String? notes) {
    if (notes == null || !notes.contains('Walk-in guest:')) return null;
    final match = RegExp(
      r'Walk-in guest:\s*([^|]+)\|\s*([^|]+)',
    ).firstMatch(notes);
    if (match == null) return null;
    return {
      'guest_name': match.group(1)!.trim(),
      'record_key': match.group(2)!.trim(),
    };
  }

  String _readWorkflow(Map<String, dynamic> booking, String notes) {
    final explicit = booking['workflow'] as String?;
    if (explicit != null &&
        explicit.isNotEmpty &&
        explicit != 'pending') {
      return explicit;
    }

    final paymentStatus =
        (booking['payment_status'] as String? ?? '').toLowerCase();
    if (paymentStatus == 'pending_verification' ||
        (paymentStatus.contains('pending') && paymentStatus.contains('verif'))) {
      return PaymentWorkflow.pendingPayment;
    }
    if (paymentStatus.contains('approval') ||
        paymentStatus == 'approved_by_receptionist') {
      return PaymentWorkflow.verifiedByReceptionist;
    }
    if (paymentStatus == 'rejected') {
      return PaymentWorkflow.paymentRejected;
    }

    if (_hasPaymentProof(booking) &&
        (booking['status'] as String? ?? '').toLowerCase() == 'pending') {
      return PaymentWorkflow.pendingPayment;
    }

    final payNow = (booking['pay_now_amount'] as num?)?.toDouble() ?? 0;
    final method = booking['payment_method'] as String? ?? '';
    final status = (booking['status'] as String? ?? '').toLowerCase();
    if (payNow > 0 && method.isNotEmpty && status == 'pending') {
      return PaymentWorkflow.pendingPayment;
    }

    final match = RegExp('$_workflowTag(\\w+)').firstMatch(notes);
    if (match != null) return match.group(1)!;

    switch (status) {
      case 'confirmed':
        return 'approved';
      case 'cancelled':
        return 'cancelled';
      default:
        return explicit ?? 'pending';
    }
  }

  String _dbStatusForWorkflow(String workflow) {
    switch (workflow) {
      case 'cancelled':
        return 'cancelled';
      case 'pending':
      case 'pending_payment':
      case 'verified_by_receptionist':
      case 'payment_rejected':
        return 'pending';
      default:
        return 'confirmed';
    }
  }

  String? _notesWithWorkflow(String? notes, String workflow) {
    final base = (notes ?? '').replaceAll(RegExp('$_workflowTag\\w+'), '').trim();
    final tag = '$_workflowTag$workflow';
    if (base.isEmpty) return tag;
    return '$base\n$tag';
  }

  Future<Set<DateTime>> getAdminBookedDates({String? roomId}) async {
    final bookings = await getAllAdminBookings();
    return _bookedDatesFromBookings(bookings, roomId: roomId);
  }

  Set<DateTime> _bookedDatesFromBookings(
    List<Map<String, dynamic>> bookings, {
    String? roomId,
  }) {
    final booked = <DateTime>{};

    for (final booking in bookings) {
      if (!_bookingBlocksAvailability(booking)) continue;

      if (roomId != null && booking['room_id']?.toString() != roomId) continue;

      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      final checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
      if (checkIn == null || checkOut == null) continue;

      var day = _dateOnly(checkIn);
      final lastNight = _dateOnly(checkOut).subtract(const Duration(days: 1));

      while (!day.isAfter(lastNight)) {
        booked.add(day);
        day = day.add(const Duration(days: 1));
      }
    }

    return booked;
  }

  void _accumulateBookingDays({
    required Map<String, dynamic> booking,
    required Set<String> roomIds,
    required Map<DateTime, Set<String>> bookedByDate,
    required Set<DateTime> holdDates,
  }) {
    if (!_bookingBlocksAvailability(booking)) return;

    final id = booking['room_id']?.toString();
    if (id == null || !roomIds.contains(id)) return;

    final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
    final checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
    if (checkIn == null || checkOut == null) return;

    final workflow = booking['workflow'] as String? ??
        _readWorkflow(booking, booking['notes'] as String? ?? '');
    final isHold = workflow == PaymentWorkflow.paymentRejected &&
        PaymentWorkflow.isDownPayment(booking) &&
        _holdStillActive(booking);

    var day = _dateOnly(checkIn);
    final lastNight = _dateOnly(checkOut).subtract(const Duration(days: 1));
    while (!day.isAfter(lastNight)) {
      bookedByDate.putIfAbsent(day, () => {}).add(id);
      if (isHold) holdDates.add(day);
      day = day.add(const Duration(days: 1));
    }
  }

  /// Resolves calendar buckets: blocked, fully booked, partially booked, holds.
  Future<DateAvailabilitySnapshot> getDateAvailabilitySnapshot() async {
    try {
      final blocked = await getManagerBlockedDates();
      final bookings = await getAllAdminBookings();
      final rooms = await getRooms();
      if (rooms.isEmpty) {
        return DateAvailabilitySnapshot(
          blocked: blocked,
          fullyBooked: const {},
          partiallyBooked: const {},
          holdDates: const {},
        );
      }

      final roomIds =
          rooms.map((r) => r['id']?.toString()).whereType<String>().toSet();
      final bookedByDate = <DateTime, Set<String>>{};
      final holdDates = <DateTime>{};

      for (final booking in bookings) {
        _accumulateBookingDays(
          booking: booking,
          roomIds: roomIds,
          bookedByDate: bookedByDate,
          holdDates: holdDates,
        );
      }

      final fullyBooked = bookedByDate.entries
          .where((e) => e.value.length >= roomIds.length)
          .map((e) => e.key)
          .toSet();
      final partiallyBooked = bookedByDate.entries
          .where((e) =>
              e.value.isNotEmpty && e.value.length < roomIds.length)
          .map((e) => e.key)
          .toSet();

      return DateAvailabilitySnapshot(
        blocked: blocked,
        fullyBooked: fullyBooked,
        partiallyBooked: partiallyBooked.difference(fullyBooked),
        holdDates: holdDates.difference(fullyBooked).difference(blocked),
      );
    } catch (_) {
      return const DateAvailabilitySnapshot(
        blocked: {},
        fullyBooked: {},
        partiallyBooked: {},
        holdDates: {},
      );
    }
  }

  /// Dates that cannot be selected: past, blocked, or fully booked.
  Future<Set<DateTime>> getUnavailableDates({String? roomId}) async {
    try {
      final blocked = await getManagerBlockedDates();
      final bookings = await getAllAdminBookings();

      if (roomId != null) {
        return {...blocked, ..._bookedDatesFromBookings(bookings, roomId: roomId)};
      }

      final snapshot = await getDateAvailabilitySnapshot();
      return snapshot.globallyUnavailable;
    } catch (_) {
      return {};
    }
  }

  /// Checks whether every night in [checkIn, checkOut) is free for [roomId].
  Future<bool> isRoomAvailable({
    required String roomId,
    required DateTime checkIn,
    required DateTime checkOut,
    String? excludeBookingId,
  }) async {
    if (!checkOut.isAfter(checkIn)) return false;

    final blocked = await getManagerBlockedDates();
    var day = _dateOnly(checkIn);
    final lastNight = _dateOnly(checkOut).subtract(const Duration(days: 1));
    while (!day.isAfter(lastNight)) {
      if (blocked.contains(day)) return false;
      day = day.add(const Duration(days: 1));
    }

    final bookings = await getAllAdminBookings();
    for (final booking in bookings) {
      if (excludeBookingId != null && booking['id'] == excludeBookingId) {
        continue;
      }
      if (booking['room_id']?.toString() != roomId) continue;

      if (!_bookingBlocksAvailability(booking)) continue;

      final bIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      final bOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
      if (bIn == null || bOut == null) continue;

      if (_rangesOverlap(checkIn, checkOut, bIn, bOut)) return false;
    }

    return true;
  }

  bool _rangesOverlap(
    DateTime in1,
    DateTime out1,
    DateTime in2,
    DateTime out2,
  ) {
    return _dateOnly(in1).isBefore(_dateOnly(out2)) &&
        _dateOnly(out1).isAfter(_dateOnly(in2));
  }

  Future<List<Map<String, dynamic>>> getReviews() async {
    _ensureConnected();
    return _db.fetchReviews();
  }

  /// Loads all rows from `public.guest_feedback`.
  Future<List<Map<String, dynamic>>> getGuestFeedback() => getReviews();

  Future<void> submitReview({
    required double rating,
    required String comment,
    Uint8List? imageBytes,
    String? imageFileName,
  }) async {
    _ensureConnected();
    String? photoUrl;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      final userId = _currentUser?['id'] as String? ?? 'guest';
      photoUrl = await _db.uploadFeedbackPhoto(
        userId: userId,
        fileName: imageFileName ?? 'photo.jpg',
        bytes: imageBytes,
      );
      if (photoUrl == null || photoUrl.isEmpty) {
        throw Exception('Could not upload your photo. Please try again.');
      }
    }
    await _db.insertReview(
      userId: _currentUser?['id'] as String?,
      userName: _currentUser?['fullName'] as String? ?? 'Guest',
      userEmail: _currentUser?['email'] as String?,
      rating: rating,
      comment: comment,
      photoUrl: photoUrl,
    );
  }

  /// Saves feedback from the Feedback tab to `public.guest_feedback`.
  Future<void> submitGuestFeedback({
    required double rating,
    required String comment,
    Uint8List? imageBytes,
    String? imageFileName,
  }) {
    if (!isLoggedIn) {
      throw Exception('Sign in to submit feedback.');
    }
    return submitReview(
      rating: rating,
      comment: comment,
      imageBytes: imageBytes,
      imageFileName: imageFileName,
    );
  }

  /// Saves required logout feedback to `public.guest_feedback` before sign-out.
  Future<void> submitLogoutFeedback({
    required double rating,
    required String comment,
    Uint8List? imageBytes,
    String? imageFileName,
  }) async {
    _ensureConnected();
    String? photoUrl;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      final userId = _currentUser?['id'] as String? ?? 'guest';
      photoUrl = await _db.uploadFeedbackPhoto(
        userId: userId,
        fileName: imageFileName ?? 'photo.jpg',
        bytes: imageBytes,
      );
      if (photoUrl == null || photoUrl.isEmpty) {
        throw Exception('Could not upload your photo. Please try again.');
      }
    }
    await _db.insertGuestFeedback(
      userId: _currentUser?['id'] as String?,
      userName: _currentUser?['fullName'] as String? ?? 'Guest',
      userEmail: _currentUser?['email'] as String?,
      rating: rating,
      comment: comment,
      photoUrl: photoUrl,
    );
  }

  Future<Map<String, dynamic>> getManagerDashboardStats() async {
    final bookings = await getAllAdminBookings();
    var pending = 0;
    var approved = 0;
    var cancelled = 0;
    double netIncome = 0;

    for (final booking in bookings) {
      switch (booking['status'] as String? ?? '') {
        case 'pending':
          pending++;
        case 'confirmed':
          approved++;
          netIncome += (booking['total_price'] as num?)?.toDouble() ?? 0;
        case 'cancelled':
          cancelled++;
      }
    }

    return {
      'pending': pending,
      'approved': approved,
      'cancelled': cancelled,
      'totalReservations': pending + approved + cancelled,
      'netIncome': netIncome,
      'monthlyBookings': _monthlyCounts(bookings),
      'monthlyIncome': _monthlyIncome(bookings),
    };
  }

  List<int> _monthlyCounts(List<Map<String, dynamic>> bookings) {
    final counts = List<int>.filled(12, 0);
    for (final booking in bookings) {
      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      if (checkIn == null) continue;
      counts[checkIn.month - 1]++;
    }
    return counts;
  }

  List<double> _monthlyIncome(List<Map<String, dynamic>> bookings) {
    final income = List<double>.filled(12, 0);
    for (final booking in bookings) {
      if (booking['status'] != 'confirmed') continue;
      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      if (checkIn == null) continue;
      income[checkIn.month - 1] += (booking['total_price'] as num?)?.toDouble() ?? 0;
    }
    return income;
  }

  Future<List<Map<String, dynamic>>> getManagerReviews() async {
    _ensureConnected();
    return _db.fetchReviews();
  }

  Future<List<Map<String, dynamic>>> getCustomerMessages() async {
    _ensureConnected();
    return _db.fetchCustomerMessages();
  }

  Future<void> saveCustomerMessageReply({
    required String messageId,
    required String reply,
  }) async {
    _ensureConnected();
    await _db.saveMessageReply(messageId: messageId, reply: reply);
  }

  Future<void> updateManagerReservation({
    required String bookingId,
    String? guestName,
    String? roomName,
    DateTime? checkIn,
    DateTime? checkOut,
    String? notes,
    int? cottages,
    bool? eventHall,
  }) async {
    _ensureConnected();
    final existing = await _db.fetchReservationById(bookingId);
    if (existing == null) throw Exception('Booking not found');

    final updates = <String, dynamic>{};
    if (guestName != null) updates['guest_name'] = guestName;
    if (roomName != null) updates['room_name'] = roomName;
    if (checkIn != null) updates['check_in'] = checkIn.toIso8601String();
    if (checkOut != null) updates['check_out'] = checkOut.toIso8601String();
    if (notes != null) updates['notes'] = notes;
    await _db.updateReservation(bookingId, updates);
    _notifyReservationsChanged();

    if (_isStaffSession && updates.isNotEmpty) {
      await _notifyCustomerFromStaffAction(
        booking: existing,
        bookingId: bookingId,
        previousWorkflow: existing['workflow'] as String? ?? '',
        newWorkflow: existing['workflow'] as String? ?? 'updated',
      );
    }
  }

  Future<Set<DateTime>> getManagerBlockedDates() async {
    _ensureConnected();
    return _db.fetchBlockedDates();
  }

  Future<void> blockManagerDate(DateTime date) async {
    _ensureConnected();
    await _db.insertBlockedDate(_dateOnly(date));
    _notifyBlockedDatesChanged();
  }

  Future<void> unblockManagerDate(DateTime date) async {
    _ensureConnected();
    await _db.deleteBlockedDate(_dateOnly(date));
    _notifyBlockedDatesChanged();
  }

  DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  Future<List<Map<String, dynamic>>> getContentCards() async {
    final bookingCatalog = await getRooms();
    if (!SupabaseService.isReady) {
      return bookingCatalog.map(roomRowToContentCard).toList();
    }
    _ensureConnected();
    try {
      final cards = await _db.fetchContentCards();
      return mergeBookingCatalogFacilities(cards, bookingCatalog);
    } catch (_) {
      return bookingCatalog.map(roomRowToContentCard).toList();
    }
  }

  Future<void> addContentCard({
    required String section,
    required String type,
    required String title,
    required String body,
    String imagePath = '',
    Map<String, dynamic>? extra,
  }) async {
    _ensureConnected();
    await _db.saveContentCard(
      {
        'section': section,
        'type': type,
        'title': title,
        'body': body,
        'image_path': imagePath,
        if (extra != null) ...extra,
      },
      isNew: true,
    );
    if (section == 'facilities') {
      _notifyRoomCatalogChanged();
    } else {
      _notifyContentChanged();
    }
  }

  Future<void> updateContentCard({
    required String id,
    required String section,
    required String type,
    required String title,
    required String body,
    String imagePath = '',
    Map<String, dynamic>? extra,
  }) async {
    _ensureConnected();
    await _db.saveContentCard(
      {
        'id': id,
        'section': section,
        'type': type,
        'title': title,
        'body': body,
        'image_path': imagePath,
        if (extra != null) ...extra,
      },
      isNew: false,
    );
    if (section == 'facilities') {
      _notifyRoomCatalogChanged();
    } else {
      _notifyContentChanged();
    }
  }

  Future<void> saveContentCard(Map<String, dynamic> card, {required bool isNew}) async {
    _ensureConnected();
    await _db.saveContentCard(card, isNew: isNew);
    if (card['section'] == 'facilities') {
      _notifyRoomCatalogChanged();
    } else {
      _notifyContentChanged();
    }
  }

  String? _lastContentImageUploadError;

  String? get lastContentImageUploadError => _lastContentImageUploadError;

  Future<String?> uploadContentImage({
    required String fileName,
    required Uint8List bytes,
  }) async {
    _ensureConnected();
    _lastContentImageUploadError = null;
    final url = await _db.uploadContentImage(fileName: fileName, bytes: bytes);
    if (url == null) {
      _lastContentImageUploadError = _db.lastContentImageUploadError ??
          'Upload failed. Confirm the content-images bucket exists and you are signed in as staff.';
    }
    return url;
  }

  Future<void> deleteContentCard(String id, {String? section}) async {
    _ensureConnected();
    final requestedSection = section?.trim();
    var resolved = requestedSection;
    if (resolved == null || resolved.isEmpty) {
      resolved = await _resolveContentCardSection(id);
    }
    if (resolved == null || resolved.isEmpty) {
      if (requestedSection == 'facilities') {
        _notifyRoomCatalogChanged();
        return;
      }
      throw Exception('Content card not found');
    }
    if (resolved == 'facilities') {
      if (await _db.roomCatalogHasId(id)) {
        await _db.deleteContentCard(id, resolved);
      }
      _notifyRoomCatalogChanged();
      return;
    }
    await _db.deleteContentCard(id, resolved);
    _notifyContentChanged();
  }

  Future<String?> _resolveContentCardSection(String id) async {
    if (id.isEmpty) return null;

    try {
      if (await _db.roomCatalogHasId(id)) {
        return 'facilities';
      }
    } catch (_) {}

    final rooms = await getRooms();
    if (rooms.any((r) => r['id']?.toString() == id)) {
      return 'facilities';
    }

    try {
      final cards = await _db.fetchContentCards();
      for (final card in cards) {
        if (card['id']?.toString() == id) {
          return card['section'] as String?;
        }
      }
    } catch (_) {}

    return null;
  }

  Future<List<Map<String, dynamic>>> getStaffUsers() async {
    _ensureConnected();
    return _db.fetchStaffUsers();
  }

  Future<void> createStaffUser({
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    _ensureConnected();
    await _db.createStaffUser(
      fullName: fullName,
      email: email,
      password: password,
      role: role,
    );
  }

  Future<Map<String, dynamic>?> getBookingById(String bookingId) async {
    _ensureConnected();
    final row = await _db.fetchReservationById(bookingId);
    if (row == null) return null;
    return _enrichReceptionBooking(row);
  }

  Future<List<Map<String, dynamic>>> getCustomerNotifications() async {
    if (!isLoggedIn) return [];

    final userId = _currentUser?['id'] as String?;
    final email = _currentUser?['email'] as String? ?? '';
    if (userId == null && email.isEmpty) return [];

    _ensureConnected();
    final stored = await _db.fetchCustomerNotifications(
      userId: userId,
      email: email,
    );
    final merged = [
      ...stored.map(_normalizeNotificationRow),
      ...await _computedCustomerNotifications(userId: userId, email: email),
    ];
    merged.sort((a, b) {
      final aDate = DateTime.tryParse(a['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = DateTime.tryParse(b['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
    return merged;
  }

  Future<int> getUnreadNotificationCount() async {
    final items = await getCustomerNotifications();
    return items.where((n) => n['read_at'] == null).length;
  }

  Future<void> markCustomerNotificationRead(String notificationId) async {
    if (!isLoggedIn || notificationId.startsWith('local-')) return;
    _ensureConnected();
    await _db.markCustomerNotificationRead(notificationId);
    RealtimeSyncService.instance.notifyNotificationsChanged();
  }

  Map<String, dynamic> _normalizeNotificationRow(Map<String, dynamic> row) {
    return {
      'id': row['id']?.toString() ?? '',
      'type': row['type']?.toString() ?? CustomerNotificationType.bookingUpdated,
      'title': row['title']?.toString() ?? 'Notification',
      'body': row['body']?.toString() ?? '',
      'booking_id': row['booking_id']?.toString(),
      'read_at': row['read_at']?.toString(),
      'staff_role': row['staff_role']?.toString(),
      'staff_name': row['staff_name']?.toString(),
      'created_at': row['created_at']?.toString() ?? DateTime.now().toIso8601String(),
    };
  }

  Future<List<Map<String, dynamic>>> _computedCustomerNotifications({
    required String? userId,
    required String email,
  }) async {
    final bookings = await getBookingHistory();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final computed = <Map<String, dynamic>>[];

    for (final booking in bookings) {
      final id = booking['id']?.toString() ?? '';
      if (id.isEmpty) continue;

      final checkIn = DateTime.tryParse(booking['check_in'] as String? ?? '');
      final checkOut = DateTime.tryParse(booking['check_out'] as String? ?? '');
      final workflow = booking['workflow'] as String? ?? booking['status'] as String? ?? '';
      final isConfirmed = workflow == PaymentWorkflow.confirmed ||
          workflow == 'approved' ||
          workflow == 'checked_in' ||
          (booking['status'] as String? ?? '').toLowerCase() == 'confirmed';

      if (isConfirmed && checkIn != null) {
        final checkInDay = DateTime(checkIn.year, checkIn.month, checkIn.day);
        final daysUntil = checkInDay.difference(today).inDays;
        if (daysUntil >= 0 && daysUntil <= 7) {
          final dateLabel =
              '${checkIn.month}/${checkIn.day}/${checkIn.year}';
          computed.add({
            'id': 'local-reminder-$id',
            'type': CustomerNotificationType.bookingReminder,
            'title': 'Booking Reminder',
            'body': "Don't forget! Your booking is coming up on $dateLabel.",
            'booking_id': id,
            'read_at': null,
            'created_at': checkIn.subtract(const Duration(days: 1)).toIso8601String(),
          });
        }
      }

      if (workflow == 'checked_out' && checkOut != null) {
        final checkoutDay = DateTime(checkOut.year, checkOut.month, checkOut.day);
        if (!today.isBefore(checkoutDay)) {
          computed.add({
            'id': 'local-review-$id',
            'type': CustomerNotificationType.reviewRequest,
            'title': 'Review Request',
            'body': "We'd love to hear your review on your recent stay.",
            'booking_id': id,
            'read_at': null,
            'created_at': checkOut.toIso8601String(),
          });
        }
      }
    }

    try {
      final cards = await getContentCards();
      for (final card in cards) {
        final type = (card['type'] as String? ?? '').toLowerCase();
        final section = (card['section'] as String? ?? '').toLowerCase();
        if (type.contains('offer') ||
            section.contains('offer') ||
            section.contains('promo')) {
          computed.add({
            'id': 'local-offer-${card['id']}',
            'type': CustomerNotificationType.specialOffer,
            'title': card['title']?.toString() ?? 'Special Offers',
            'body': card['body']?.toString() ??
                'Check out our latest offers and discounts!',
            'read_at': null,
            'created_at': card['updated_at']?.toString() ??
                card['created_at']?.toString() ??
                DateTime.now().toIso8601String(),
          });
        }
      }
    } catch (_) {}

    return computed;
  }

  Future<void> _notifyCustomerFromStaffAction({
    required Map<String, dynamic> booking,
    required String bookingId,
    required String previousWorkflow,
    required String newWorkflow,
  }) async {
    if (previousWorkflow == newWorkflow) return;

    final userId = booking['user_id'] as String? ?? booking['userId'] as String?;
    final userEmail = booking['guest_email'] as String? ??
        booking['user_email'] as String? ??
        '';
    if ((userId == null || userId.isEmpty) && userEmail.isEmpty) return;

    final role = UserRole.fromString(_currentUser?['role'] as String?);
    final staffRole = role?.name ?? 'staff';
    final staffName = _currentUser?['fullName'] as String? ??
        _currentUser?['email'] as String? ??
        staffRole;

    late String type;
    late String title;
    late String body;

    switch (newWorkflow) {
      case PaymentWorkflow.confirmed:
      case 'approved':
        type = CustomerNotificationType.bookingConfirmed;
        title = 'Booking Confirmed';
        body = 'Your reservation has been successfully confirmed.';
      case 'checked_out':
        type = CustomerNotificationType.reviewRequest;
        title = 'Review Request';
        body = "We'd love to hear your review on your recent stay.";
      case PaymentWorkflow.cancelled:
        type = CustomerNotificationType.bookingUpdated;
        title = 'Booking Updated';
        body = 'Your reservation has been cancelled by our team.';
      case PaymentWorkflow.paymentRejected:
        type = CustomerNotificationType.bookingUpdated;
        title = 'Booking Updated';
        body =
            'Your payment needs attention. Please review your reservation details.';
      default:
        type = CustomerNotificationType.bookingUpdated;
        title = 'Booking Updated';
        body = 'Your reservation details have been updated by ${_staffTeamLabel(staffRole)}.';
    }

    try {
      await _db.insertCustomerNotification(
        userId: userId,
        userEmail: userEmail,
        bookingId: bookingId,
        type: type,
        title: title,
        body: body,
        staffRole: staffRole,
        staffName: staffName,
        metadata: {
          'previous_workflow': previousWorkflow,
          'new_workflow': newWorkflow,
        },
      );
      RealtimeSyncService.instance.notifyNotificationsChanged();
    } catch (_) {}
  }

  String _staffTeamLabel(String staffRole) {
    switch (staffRole) {
      case 'admin':
        return 'our admin team';
      case 'manager':
        return 'our manager';
      case 'receptionist':
        return 'our reception team';
      default:
        return 'resort staff';
    }
  }

  Future<void> updateProfile({
    required String fullName,
    required String phone,
    String? avatarUrl,
  }) async {
    if (_currentUser == null) return;

    _currentUser = {
      ..._currentUser!,
      'fullName': fullName,
      'phone': phone,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
    };

    _ensureConnected();
    await _db.updateUserRow(
      userId: _currentUser!['id'] as String,
      fullName: fullName,
      phone: phone,
      avatarUrl: avatarUrl,
    );
    await _saveSession(_currentUser!);
  }
}
