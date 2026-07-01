import 'dart:convert';

import 'package:uuid/uuid.dart';

/// Shared website + mobile booking table (`public.bookings`).
class BookingsTableColumns {
  BookingsTableColumns._();

  static const _uuid = Uuid();

  static String newBookingId() => _uuid.v4();

  static const table = 'bookings';

  // Website columns
  static const id = 'id';
  static const userEmail = 'user_email';
  static const userId = 'user_id';
  static const payload = 'payload';
  static const status = 'status';
  static const paymentStatus = 'payment_status';
  static const checkIn = 'check_in';
  static const checkOut = 'check_out';
  static const fullName = 'full_name';
  static const phone = 'phone';
  static const roomType = 'room_type';
  static const totalEstimate = 'total_estimate';
  static const amountDown = 'amount_down';
  static const paymentMethod = 'payment_method';
  static const submittedAt = 'submitted_at';
  static const managerApprovedAt = 'manager_approved_at';
  static const managerApprovedBy = 'manager_approved_by';
  static const paymentVerifiedAt = 'payment_verified_at';
  static const paymentVerifiedBy = 'payment_verified_by';
  static const createdAt = 'created_at';
  static const updatedAt = 'updated_at';

  // App-only keys (stored in [payload] JSON)
  static const roomId = 'room_id';
  static const roomName = 'room_name';
  static const totalPrice = 'total_price';
  static const notes = 'notes';
  static const adults = 'adults';
  static const children = 'children';
  static const workflow = 'workflow';
  static const guestName = 'guest_name';
  static const guestPhone = 'guest_phone';
  static const guestEmail = 'guest_email';
  static const verifiedAt = 'verified_at';
  static const verifiedBy = 'verified_by';

  static const _updateColumns = {
    status,
    paymentStatus,
    checkIn,
    checkOut,
    fullName,
    phone,
    roomType,
    totalEstimate,
    amountDown,
    paymentMethod,
    payload,
    paymentVerifiedAt,
    paymentVerifiedBy,
    managerApprovedAt,
    managerApprovedBy,
  };

  static const _payloadFields = {
    roomId,
    roomName,
    totalPrice,
    notes,
    adults,
    children,
    workflow,
    guestName,
    guestPhone,
    guestEmail,
    verifiedAt,
    verifiedBy,
    'arrival_time',
    'departure_time',
    'proof_file_name',
    'payment_type',
    'hold_expires_at',
    'pay_now_amount',
    'roomCatalogId',
    'paymentProof',
    'proof_storage_path',
    'awaiting_payment_review',
  };

  static String toDbStatus(String? appStatus) {
    switch (appStatus?.toLowerCase()) {
      case 'confirmed':
        return 'Confirmed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Pending';
    }
  }

  static String toAppStatus(String? dbStatus) {
    switch (dbStatus?.toLowerCase()) {
      case 'confirmed':
        return 'confirmed';
      case 'cancelled':
        return 'cancelled';
      default:
        return 'pending';
    }
  }

  static String? _formatDate(dynamic value) {
    if (value == null) return null;
    final str = value.toString();
    if (str.length >= 10 && RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(str)) {
      return str.substring(0, 10);
    }
    final parsed = DateTime.tryParse(str);
    if (parsed == null) return str;
    final y = parsed.year.toString().padLeft(4, '0');
    final m = parsed.month.toString().padLeft(2, '0');
    final d = parsed.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Supabase JSON payload fields may arrive as strings (e.g. `"20"`).
  static int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return int.tryParse(value.toString());
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return double.tryParse(value.toString());
  }

  static Map<String, dynamic>? _readPayload(Map<String, dynamic> row) {
    final raw = row[payload];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  static Map<String, dynamic> _buildPayload(Map<String, dynamic> appPayload) {
    final stored = <String, dynamic>{};

    void put(String key, dynamic value) {
      if (value == null) return;
      if (value is String && value.isEmpty) return;
      stored[key] = value;
    }

    final roomIdValue = appPayload[roomId]?.toString();
    put(roomId, roomIdValue);
    put('roomCatalogId', roomIdValue);
    put(roomName, appPayload[roomName]);
    put(totalPrice, appPayload[totalPrice]);
    put(adults, appPayload[adults]);
    put(children, appPayload[children]);
    put(notes, appPayload[notes]);
    put(workflow, appPayload[workflow]);
    put(guestName, appPayload[guestName]);
    put(guestPhone, appPayload[guestPhone]);
    put(guestEmail, appPayload[guestEmail]);
    put(verifiedAt, appPayload[verifiedAt]);
    put(verifiedBy, appPayload[verifiedBy]);
    put('arrival_time', appPayload['arrival_time']);
    put('departure_time', appPayload['departure_time']);
    put('proof_file_name', appPayload['proof_file_name']);
    put('payment_type', appPayload['payment_type']);
    put('hold_expires_at', appPayload['hold_expires_at']);
    put(
      'pay_now_amount',
      appPayload['pay_now_amount'] ?? appPayload['amount_down'],
    );
    if (appPayload['proof_file_name'] != null ||
        appPayload['proof_base64'] != null ||
        appPayload['proof_storage_path'] != null) {
      put('paymentProof', {
        if (appPayload['proof_file_name'] != null)
          'fileName': appPayload['proof_file_name'],
        if (appPayload['proof_storage_path'] != null)
          'storagePath': appPayload['proof_storage_path'],
        if (appPayload['proof_base64'] != null &&
            (appPayload['proof_base64'] as String).length <= 120000)
          'base64': appPayload['proof_base64'],
      });
      put('awaiting_payment_review', true);
    }
    put('proof_storage_path', appPayload['proof_storage_path']);
    // Keep small inline proofs only; large files should use storagePath.
    final inlineProof = appPayload['proof_base64']?.toString();
    if (inlineProof != null && inlineProof.length <= 120000) {
      put('proof_base64', inlineProof);
    }

    return stored;
  }

  static bool _paymentStatusNeedsReview(String? value) {
    final ps = value?.toLowerCase().trim() ?? '';
    if (ps.isEmpty) return false;
    return ps == 'pending_verification' ||
        ps == 'pending verification' ||
        (ps.contains('pending') && ps.contains('verif')) ||
        ps == 'for_approval' ||
        ps == 'approved_by_receptionist';
  }

  static bool _isGenericWorkflow(String? value) {
    final w = value?.trim().toLowerCase() ?? '';
    return w.isEmpty || w == 'pending';
  }

  static bool _hasPaymentProof(Map<String, dynamic> payloadData) {
    final proof = payloadData['paymentProof'];
    if (proof is Map) {
      final fileName = proof['fileName']?.toString() ?? '';
      final base64 = proof['base64']?.toString() ?? '';
      final storagePath = proof['storagePath']?.toString() ?? '';
      if (fileName.isNotEmpty || base64.isNotEmpty || storagePath.isNotEmpty) {
        return true;
      }
    }
    final fileName = payloadData['proof_file_name']?.toString() ?? '';
    final base64 = payloadData['proof_base64']?.toString() ?? '';
    final storagePath = payloadData['proof_storage_path']?.toString() ?? '';
    return fileName.isNotEmpty || base64.isNotEmpty || storagePath.isNotEmpty;
  }

  static String? _readWorkflow(Map<String, dynamic> row, Map<String, dynamic> payloadData) {
    final fromPayload = payloadData[workflow]?.toString();
    if (fromPayload != null &&
        fromPayload.isNotEmpty &&
        !_isGenericWorkflow(fromPayload)) {
      return fromPayload;
    }

    final ps = row[paymentStatus]?.toString() ?? '';
    if (_paymentStatusNeedsReview(ps)) {
      if (ps.toLowerCase().contains('approval') ||
          ps.toLowerCase().contains('approved_by_receptionist')) {
        return 'verified_by_receptionist';
      }
      return 'pending_payment';
    }

    if (row[paymentVerifiedAt] != null && row[managerApprovedAt] == null) {
      return 'verified_by_receptionist';
    }
    if (row[managerApprovedAt] != null) return 'approved';

    final downPayment = _toDouble(row[amountDown]);
    final method = row[paymentMethod]?.toString() ?? '';
    final dbStatus = row[status]?.toString().toLowerCase() ?? '';
    if (downPayment != null &&
        downPayment > 0 &&
        method.isNotEmpty &&
        dbStatus == 'pending') {
      return 'pending_payment';
    }

    if (_hasPaymentProof(payloadData) && dbStatus == 'pending') {
      return 'pending_payment';
    }

    if (dbStatus == 'cancelled') return 'cancelled';
    if (dbStatus == 'confirmed') return 'confirmed';

    if (ps == 'rejected') return 'payment_rejected';

    return 'pending';
  }

  static void _applyNotesUpdate(
    String noteText,
    Map<String, dynamic> db,
    Map<String, dynamic> payloadUpdates,
  ) {
    final workflowMatch = RegExp(r'__workflow__:(\w+)').firstMatch(noteText);
    if (workflowMatch != null) {
      payloadUpdates[workflow] = workflowMatch.group(1);
    }

    final baseNotes = noteText
        .split('\n')
        .where((line) => !RegExp(r'^__\w+__:').hasMatch(line.trim()))
        .join('\n')
        .replaceAll(RegExp(r'__workflow__:\w+'), '')
        .trim();
    if (baseNotes.isNotEmpty) {
      payloadUpdates[notes] = baseNotes;
    }

    for (final line in noteText.split('\n')) {
      final match = RegExp(r'^__(\w+)__:(.+)$').firstMatch(line.trim());
      if (match == null) continue;

      switch (match.group(1)) {
        case 'payment_status':
          db[paymentStatus] = match.group(2);
        case 'verified_by':
          db[paymentVerifiedBy] = match.group(2);
          payloadUpdates[verifiedBy] = match.group(2);
        case 'verified_at':
          payloadUpdates[verifiedAt] = match.group(2);
        case 'hold_expires_at':
          payloadUpdates['hold_expires_at'] = match.group(2);
        case 'pay_now_amount':
          final amount = double.tryParse(match.group(2)!);
          if (amount != null) db[amountDown] = amount;
          payloadUpdates['pay_now_amount'] = match.group(2);
        case 'payment_method':
          db[paymentMethod] = match.group(2);
        case 'payment_type':
          payloadUpdates['payment_type'] = match.group(2);
      }
    }
  }

  /// Maps app booking payload → website Supabase row.
  static Map<String, dynamic> toInsertPayload(Map<String, dynamic> appPayload) {
    final guestEmailValue =
        appPayload[guestEmail]?.toString() ?? appPayload[userEmail]?.toString() ?? '';
    final guestNameValue =
        appPayload[guestName]?.toString() ?? appPayload[fullName]?.toString() ?? '';
    final guestPhoneValue =
        appPayload[guestPhone]?.toString() ?? appPayload[phone]?.toString() ?? '';
    final roomNameValue =
        appPayload[roomName]?.toString() ?? appPayload[roomType]?.toString() ?? '';
    final totalValue = appPayload[totalPrice] ?? appPayload[totalEstimate];
    final downValue = appPayload['pay_now_amount'] ?? appPayload[amountDown];

    final hasProof = appPayload['proof_file_name'] != null ||
        appPayload['proof_base64'] != null;
    final workflowValue = appPayload[workflow]?.toString() ?? '';
    final needsPaymentReview = workflowValue == 'pending_payment' || hasProof;
    final paymentStatusValue = appPayload[paymentStatus]?.toString() ??
        appPayload['payment_status']?.toString() ??
        (needsPaymentReview ? 'pending_verification' : '');

    final db = <String, dynamic>{
      id: appPayload[id]?.toString().trim().isNotEmpty == true
          ? appPayload[id].toString()
          : _uuid.v4(),
      userEmail: guestEmailValue,
      payload: _buildPayload({
        ...appPayload,
        if (needsPaymentReview && _isGenericWorkflow(workflowValue))
          workflow: 'pending_payment',
      }),
      status: toDbStatus(
        needsPaymentReview ? 'pending' : appPayload[status]?.toString(),
      ),
      paymentStatus: paymentStatusValue,
      checkIn: _formatDate(appPayload[checkIn]),
      checkOut: _formatDate(appPayload[checkOut]),
      fullName: guestNameValue,
      phone: guestPhoneValue,
      roomType: roomNameValue,
      totalEstimate: totalValue,
      amountDown: downValue,
      paymentMethod: appPayload[paymentMethod]?.toString() ?? '',
    };

    if (appPayload[userId] != null) {
      db[userId] = appPayload[userId];
    }

    return db;
  }

  static Map<String, dynamic> toUpdatePayload(Map<String, dynamic> updates) {
    final db = <String, dynamic>{};
    final payloadUpdates = <String, dynamic>{};

    for (final entry in updates.entries) {
      final key = entry.key;
      final value = entry.value;

      if (key == status) {
        db[status] = toDbStatus(value?.toString());
      } else if (key == 'payment_status' || key == paymentStatus) {
        if (value != null) db[paymentStatus] = value;
      } else if (key == workflow) {
        if (value != null) payloadUpdates[workflow] = value;
      } else if (key == roomName) {
        db[roomType] = value;
        payloadUpdates[roomName] = value;
      } else if (key == guestName) {
        db[fullName] = value;
        payloadUpdates[guestName] = value;
      } else if (key == guestPhone) {
        db[phone] = value;
        payloadUpdates[guestPhone] = value;
      } else if (key == guestEmail) {
        db[userEmail] = value;
        payloadUpdates[guestEmail] = value;
      } else if (key == totalPrice) {
        db[totalEstimate] = value;
        payloadUpdates[totalPrice] = value;
      } else if (key == 'pay_now_amount') {
        db[amountDown] = value;
        payloadUpdates['pay_now_amount'] = value;
      } else if (key == paymentVerifiedBy || key == 'payment_verified_by') {
        db[paymentVerifiedBy] = value;
      } else if (key == paymentVerifiedAt || key == 'payment_verified_at') {
        if (value != null) db[paymentVerifiedAt] = value;
      } else if (key == managerApprovedBy || key == 'manager_approved_by') {
        db[managerApprovedBy] = value;
      } else if (key == managerApprovedAt || key == 'manager_approved_at') {
        if (value != null) db[managerApprovedAt] = value;
      } else if (_updateColumns.contains(key)) {
        if (value != null || key == paymentVerifiedBy || key == managerApprovedBy) {
          db[key] = value;
        }
      } else if (_payloadFields.contains(key)) {
        if (value != null) {
          if (key == 'hold_expires_at' && value.toString().isEmpty) {
            payloadUpdates[key] = null;
          } else {
            payloadUpdates[key] = value;
          }
        }
      } else if (key == notes && value is String) {
        _applyNotesUpdate(value, db, payloadUpdates);
      }
    }

    if (payloadUpdates.isNotEmpty) {
      db[payload] = payloadUpdates;
    }

    return db;
  }

  static Map<String, dynamic> toAppBooking(Map<String, dynamic> row) {
    final payloadData = _readPayload(row) ?? const <String, dynamic>{};
    dynamic readPayload(String key) => payloadData[key];

    return {
      id: row[id]?.toString() ?? '',
      roomId: readPayload('roomCatalogId')?.toString() ??
          readPayload(roomId)?.toString(),
      roomName: row[roomType]?.toString() ??
          readPayload(roomName)?.toString() ??
          '',
      checkIn: row[checkIn]?.toString() ?? '',
      checkOut: row[checkOut]?.toString() ?? '',
      adults: _toInt(readPayload(adults)) ?? 0,
      children: _toInt(readPayload(children)) ?? 0,
      totalPrice: _toDouble(row[totalEstimate]) ??
          _toDouble(readPayload(totalPrice)) ??
          0,
      status: toAppStatus(row[status]?.toString()),
      notes: readPayload(notes)?.toString(),
      userId: row[userId]?.toString(),
      createdAt: row[createdAt]?.toString() ?? row[submittedAt]?.toString(),
      workflow: _readWorkflow(row, payloadData),
      paymentStatus: row[paymentStatus]?.toString(),
      paymentMethod: row[paymentMethod]?.toString(),
      'paymentType': readPayload('payment_type')?.toString(),
      'payNowAmount': _toDouble(row[amountDown]) ??
          _toDouble(readPayload('pay_now_amount')),
      'holdExpiresAt': readPayload('hold_expires_at')?.toString(),
      verifiedAt: row[paymentVerifiedAt]?.toString() ??
          readPayload(verifiedAt)?.toString(),
      verifiedBy: row[paymentVerifiedBy] ?? readPayload(verifiedBy),
      guestName: row[fullName]?.toString() ??
          readPayload(guestName)?.toString() ??
          '',
      guestPhone: row[phone]?.toString() ?? readPayload(guestPhone)?.toString(),
      guestEmail: row[userEmail]?.toString() ??
          readPayload(guestEmail)?.toString(),
      'arrival_time': readPayload('arrival_time')?.toString(),
      'departure_time': readPayload('departure_time')?.toString(),
      'proof_file_name': readPayload('proof_file_name')?.toString() ??
          (readPayload('paymentProof') is Map
              ? (readPayload('paymentProof') as Map)['fileName']?.toString()
              : null),
      'proof_storage_path': readPayload('proof_storage_path')?.toString() ??
          (readPayload('paymentProof') is Map
              ? (readPayload('paymentProof') as Map)['storagePath']?.toString()
              : null),
      'proof_base64': readPayload('proof_base64')?.toString() ??
          (readPayload('paymentProof') is Map
              ? (readPayload('paymentProof') as Map)['base64']?.toString()
              : null),
    };
  }

  static Map<String, dynamic> toAppBookingMap(Map<String, dynamic> row) {
    final app = toAppBooking(row);
    return {
      'id': app[id],
      'room_id': app[roomId],
      'room_name': app[roomName],
      'check_in': app[checkIn],
      'check_out': app[checkOut],
      'adults': app[adults],
      'children': app[children],
      'total_price': app[totalPrice],
      'status': app[status],
      'notes': app[notes],
      'user_id': app[userId],
      'user_email': row[userEmail],
      'created_at': app[createdAt],
      'workflow': app[workflow],
      'payment_status': app[paymentStatus],
      'payment_method': app[paymentMethod],
      'payment_type': app['paymentType'],
      'pay_now_amount': app['payNowAmount'],
      'hold_expires_at': app['holdExpiresAt'],
      'verified_at': app[verifiedAt],
      'verified_by': app[verifiedBy],
      'guest_name': app[guestName],
      'guest_phone': app[guestPhone],
      'guest_email': app[guestEmail],
      'arrival_time': app['arrival_time'],
      'departure_time': app['departure_time'],
      'proof_file_name': app['proof_file_name'],
      'proof_storage_path': app['proof_storage_path'],
      'proof_base64': app['proof_base64'],
    };
  }
}
