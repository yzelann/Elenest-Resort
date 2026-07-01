import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Sends OTP via iProg SMS before customer registration.
/// Calls Supabase RPC so the browser never hits iprogsms.com directly (CORS).
class IprogSmsService {
  IprogSmsService._();
  static final IprogSmsService instance = IprogSmsService._();

  /// Normalizes to `09XXXXXXXXX` (Philippine mobile).
  static String normalizePhone(String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 11 && digits.startsWith('09')) return digits;
    if (digits.length == 12 && digits.startsWith('639')) {
      return '0${digits.substring(2)}';
    }
    if (digits.length == 10 && digits.startsWith('9')) return '0$digits';
    throw FormatException(
      'Enter a valid Philippine mobile number (09XXXXXXXXX).',
    );
  }

  static bool isValidPhone(String input) {
    try {
      normalizePhone(input);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> sendOtp(String phoneNumber) async {
    final phone = normalizePhone(phoneNumber);
    _ensureConnected();

    try {
      final requestId = await SupabaseService.instance.client.rpc(
        'queue_send_registration_otp',
        params: {'p_phone_number': phone},
      );
      await SupabaseService.instance.client.rpc(
        'finish_send_registration_otp',
        params: {'p_request_id': requestId},
      );
    } on PostgrestException catch (error) {
      if (_pgNetFalseNegativeSuccess(error, successHint: 'OTP sent successfully')) {
        return;
      }
      throw Exception(
        _rpcMessage(error, fallback: 'Could not send verification code.'),
      );
    }
  }

  Future<void> verifyOtp({
    required String phoneNumber,
    required String otp,
  }) async {
    final phone = normalizePhone(phoneNumber);
    final code = otp.trim();
    if (code.isEmpty) {
      throw Exception('Enter the verification code from your SMS.');
    }

    _ensureConnected();

    try {
      final requestId = await SupabaseService.instance.client.rpc(
        'queue_verify_registration_otp',
        params: {
          'p_phone_number': phone,
          'p_otp_code': code,
        },
      );
      await SupabaseService.instance.client.rpc(
        'finish_verify_registration_otp',
        params: {'p_request_id': requestId},
      );
    } on PostgrestException catch (error) {
      if (_pgNetFalseNegativeSuccess(error, successHint: 'OTP verified successfully')) {
        return;
      }
      throw Exception(
        _rpcMessage(error, fallback: 'Invalid or expired verification code.'),
      );
    }
  }

  void _ensureConnected() {
    if (!SupabaseService.isReady) {
      throw Exception(
        'Supabase is not connected. Restart the app and check your network.',
      );
    }
  }

  /// Older Supabase pg_net builds throw on `_http_collect_response` even when
  /// the HTTP call succeeded. The success JSON is embedded in the error text.
  bool _pgNetFalseNegativeSuccess(
    PostgrestException error, {
    required String successHint,
  }) {
    final message = error.message;
    if (!message.contains('request_status')) return false;
    return message.contains('"status":"success"') ||
        message.contains(successHint);
  }

  String _rpcMessage(PostgrestException error, {required String fallback}) {
    if (error.code == 'PGRST202' ||
        error.message.contains('Could not find the function') ||
        error.message.contains('Could not find the procedure')) {
      return 'OTP service is not configured. Run supabase/otp_proxy.sql '
          'in Supabase SQL Editor (creates queue_send_registration_otp and '
          'related functions), then try again.';
    }

    final message = error.message.trim();
    if (message.toLowerCase().contains('statement timeout') ||
        message.toLowerCase().contains('timeout while waiting')) {
      return 'The SMS service took too long to respond. Please try again.';
    }
    if (message.isNotEmpty &&
        !message.toLowerCase().contains('could not find the function')) {
      return message;
    }

    final details = error.details?.toString().trim();
    if (details != null && details.isNotEmpty) {
      return details;
    }

    return fallback;
  }
}
