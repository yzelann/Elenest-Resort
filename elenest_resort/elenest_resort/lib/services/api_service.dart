import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Central API layer for the Elenest Resort Mobile Reservation System.
/// Calls the backend when available; falls back to sample data for emulator testing.
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  static const String baseUrl = 'https://api.elenestresort.com/v1';
  static const String _tokenKey = 'elenest_auth_token';
  static const String _userKey = 'elenest_user';

  // ── Sample data used when the API is offline ──────────────────────────────

  static const List<Map<String, dynamic>> sampleRooms = [
    {
      'id': 'r1',
      'name': 'Deluxe Pool View',
      'description': 'Spacious room with balcony overlooking the resort pool.',
      'price': 4500,
      'capacity': 2,
      'rating': 4.8,
    },
    {
      'id': 'r2',
      'name': 'Family Suite',
      'description': 'Two bedrooms and living area — ideal for families.',
      'price': 7500,
      'capacity': 6,
      'rating': 4.6,
    },
    {
      'id': 'r3',
      'name': 'Garden Cottage',
      'description': 'Cozy standalone cottage surrounded by tropical greenery.',
      'price': 5500,
      'capacity': 4,
      'rating': 4.9,
    },
  ];

  static const Map<String, String> _demoAccounts = {
    'guest@elenest.com': 'guest123',
    'admin@elenest.com': 'admin123',
  };

  Map<String, dynamic>? _currentUser;

  Map<String, dynamic>? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;

  // ── Auth persistence ───────────────────────────────────────────────────────

  Future<void> _saveSession(Map<String, dynamic> user) async {
    _currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, 'token_${user['id']}');
    await prefs.setString(_userKey, jsonEncode(user));
  }

  /// Restore session on app launch.
  Future<bool> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString(_userKey);
    if (userJson != null) {
      _currentUser = jsonDecode(userJson) as Map<String, dynamic>;
      return true;
    }
    return false;
  }

  /// POST /auth/login
  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>;
        await _saveSession(user);
        return user;
      }
      throw Exception('Invalid credentials');
    } catch (_) {
      // Demo fallback for emulator / offline development
      if (_demoAccounts[email.toLowerCase()] == password) {
        final user = {
          'id': 'u1',
          'fullName': email.startsWith('admin') ? 'Admin User' : 'Maria Santos',
          'email': email,
          'phone': '09171234567',
          'role': email.startsWith('admin') ? 'admin' : 'guest',
        };
        await _saveSession(user);
        return user;
      }
      throw Exception('Invalid email or password');
    }
  }

  /// POST /auth/logout
  Future<void> logout() async {
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }

  // ── Resort & rooms ─────────────────────────────────────────────────────────

  /// GET /resort/info
  Future<Map<String, dynamic>> getResortInfo() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/resort/info'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return {
      'name': 'Elenest Resort',
      'location': 'Mataasnakahay, Batangas',
      'tagline': 'Where happiness checks in and stress checks out.',
      'description':
          'Elenest Resort is a serene getaway in Batangas featuring pools, '
          'event facilities, and warm hospitality for families and groups.',
      'phone': '+63 912 345 6789',
      'email': 'info@elenestresort.com',
    };
  }

  /// GET /rooms
  Future<List<Map<String, dynamic>>> getRooms() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/rooms'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return List<Map<String, dynamic>>.from(data['data'] as List);
      }
    } catch (_) {}
    return List<Map<String, dynamic>>.from(sampleRooms);
  }

  // ── Bookings ───────────────────────────────────────────────────────────────

  /// POST /reservations
  Future<Map<String, dynamic>> createBooking({
    required String roomId,
    required String roomName,
    required DateTime checkIn,
    required DateTime checkOut,
    required int adults,
    required int children,
    required double totalPrice,
    String? notes,
  }) async {
    final body = {
      'room_id': roomId,
      'room_name': roomName,
      'check_in': checkIn.toIso8601String(),
      'check_out': checkOut.toIso8601String(),
      'adults': adults,
      'children': children,
      'total_price': totalPrice,
      'notes': notes,
      'user_id': _currentUser?['id'],
    };

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/reservations'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}

    // Demo confirmation
    return {
      'id': 'BK${DateTime.now().millisecondsSinceEpoch}',
      'status': 'pending',
      ...body,
    };
  }

  /// GET /reservations — booking history for current user
  Future<List<Map<String, dynamic>>> getBookingHistory() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/reservations'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return List<Map<String, dynamic>>.from(data['data'] as List);
      }
    } catch (_) {}
    return [
      {
        'id': 'BK001',
        'room_name': 'Deluxe Pool View',
        'check_in': DateTime.now().add(const Duration(days: 7)).toIso8601String(),
        'check_out': DateTime.now().add(const Duration(days: 9)).toIso8601String(),
        'total_price': 9000,
        'status': 'confirmed',
      },
    ];
  }

  // ── Feedback ───────────────────────────────────────────────────────────────

  /// GET /reviews
  Future<List<Map<String, dynamic>>> getReviews() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/reviews'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return List<Map<String, dynamic>>.from(data['data'] as List);
      }
    } catch (_) {}
    return [
      {
        'user_name': 'Juan Dela Cruz',
        'rating': 5.0,
        'comment': 'Beautiful resort! The pool at sunset is magical.',
      },
      {
        'user_name': 'Ana Reyes',
        'rating': 4.5,
        'comment': 'Great family getaway. Kids loved the activities.',
      },
    ];
  }

  /// POST /reviews
  Future<void> submitReview({
    required double rating,
    required String comment,
  }) async {
    final body = {
      'user_id': _currentUser?['id'],
      'user_name': _currentUser?['fullName'] ?? 'Guest',
      'rating': rating,
      'comment': comment,
    };

    try {
      await http
          .post(
            Uri.parse('$baseUrl/reviews'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Silently succeed in demo mode
    }
  }

  /// PUT /auth/profile
  Future<void> updateProfile({
    required String fullName,
    required String phone,
  }) async {
    if (_currentUser == null) return;
    _currentUser = {
      ..._currentUser!,
      'fullName': fullName,
      'phone': phone,
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(_currentUser));
  }
}
