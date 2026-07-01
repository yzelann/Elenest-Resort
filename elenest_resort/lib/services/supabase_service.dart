import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'dart:typed_data';

import '../core/utils/auth_errors.dart';
import '../core/config/bookings_table_columns.dart';
import '../core/config/guest_feedback_table_columns.dart';
import '../core/config/oauth_config.dart';
import '../core/config/profiles_table_columns.dart';
import '../core/config/supabase_config.dart';
import '../models/user_role.dart';
import '../utils/constants.dart';

import 'website_content_service.dart';

/// Supabase auth + public.profiles access for all role logins.
class SupabaseService {
  SupabaseService._();

  static const _uuid = Uuid();

  static SupabaseService? _instance;

  static SupabaseService get instance {
    final service = _instance;
    if (service == null) {
      throw StateError('SupabaseService is not initialized.');
    }
    return service;
  }

  static bool get isReady => _instance != null;

  static Future<void> initialize() async {
    if (_instance != null) return;

    await Supabase.initialize(
      url: SupabaseConfig.projectUrl,
      publishableKey: SupabaseConfig.publishableKey,
      debug: kDebugMode,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    _instance = SupabaseService._();
    await _instance!.refreshOAuthProviders();
  }

  bool _facebookOAuthEnabled = false;

  /// Whether Facebook OAuth is enabled on the Supabase project.
  bool get isFacebookOAuthEnabled => _facebookOAuthEnabled;

  /// Loads enabled auth providers from Supabase (public settings endpoint).
  Future<void> refreshOAuthProviders() async {
    try {
      final uri = Uri.parse('${SupabaseConfig.projectUrl}/auth/v1/settings');
      final response = await http.get(
        uri,
        headers: {'apikey': SupabaseConfig.publishableKey},
      );
      if (response.statusCode != 200) return;

      final map = jsonDecode(response.body) as Map<String, dynamic>;
      final external = map['external'];
      if (external is Map<String, dynamic>) {
        _facebookOAuthEnabled = external['facebook'] == true;
      }
    } catch (error) {
      debugPrint('Could not load OAuth provider settings: $error');
    }
  }

  SupabaseClient get client => Supabase.instance.client;
  GoTrueClient get auth => client.auth;

  WebsiteContentService get _content => WebsiteContentService(client);

  User? get currentAuthUser => auth.currentUser;

  Future<Map<String, dynamic>?> fetchUser(
    String userId, {
    bool allowSync = true,
  }) async {
    return resolveUserProfile(userId, allowMetadataFallback: allowSync);
  }

  bool _isPermissionDenied(PostgrestException error) {
    return error.code == '42501' ||
        error.message.toLowerCase().contains('permission denied');
  }

  Map<String, dynamic> _profileFromAuthUser(User authUser) {
    final metadata = authUser.userMetadata ?? {};
    final name = metadata['name']?.toString() ??
        metadata['full_name']?.toString() ??
        metadata['fullname']?.toString() ??
        authUser.email?.split('@').first ??
        '';
    final role =
        metadata['role']?.toString() ?? UserRole.customer.dbValue;

    return {
      ProfilesTableColumns.id: authUser.id,
      ProfilesTableColumns.email: authUser.email ?? '',
      ProfilesTableColumns.name: name,
      ProfilesTableColumns.role: role,
      ProfilesTableColumns.phone: metadata['phone']?.toString() ?? '',
      ProfilesTableColumns.gender: metadata['gender']?.toString() ?? '',
    };
  }

  /// Loads profile from public.profiles, falling back to auth metadata when RLS blocks reads.
  Future<Map<String, dynamic>?> resolveUserProfile(
    String userId, {
    bool allowMetadataFallback = true,
  }) async {
    final authUser = currentAuthUser;

    try {
      final row = await client
          .from(ProfilesTableColumns.table)
          .select()
          .eq(ProfilesTableColumns.id, userId)
          .maybeSingle();

      if (row != null) return Map<String, dynamic>.from(row);
    } on PostgrestException catch (error) {
      if (!_isPermissionDenied(error)) {
        throw Exception(_postgrestMessage(error));
      }
    }

    if (!allowMetadataFallback || authUser == null || authUser.id != userId) {
      return null;
    }

    return _profileFromAuthUser(authUser);
  }

  Future<Map<String, dynamic>?> fetchUserByEmail(String email) async {
    try {
      final row = await client
          .from(ProfilesTableColumns.table)
          .select()
          .eq(ProfilesTableColumns.email, email.trim())
          .maybeSingle();
      return row == null ? null : Map<String, dynamic>.from(row);
    } on PostgrestException catch (error) {
      if (_isPermissionDenied(error)) return null;
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<Map<String, dynamic>?> _waitForUserRow(String userId) async {
    for (var attempt = 0; attempt < 4; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(Duration(milliseconds: 250 * attempt));
      }
      final row = await resolveUserProfile(userId);
      if (row != null) return row;
    }
    return null;
  }

  Map<String, dynamic> userToAppUser(
    Map<String, dynamic> user, {
    required String email,
  }) {
    final dbRole = ProfilesTableColumns.readRole(user);
    final appRole =
        UserRole.fromString(dbRole)?.appKey ?? UserRole.customer.appKey;

    return {
      'id': user[ProfilesTableColumns.id] ?? user['id'],
      'fullName': ProfilesTableColumns.readFullName(user),
      'email': user[ProfilesTableColumns.email] ?? user['email'] ?? email,
      'phone': user[ProfilesTableColumns.phone]?.toString() ?? '',
      'role': appRole,
      'avatarUrl': user['avatar_url'] ?? user['avatarUrl'] ?? '',
    };
  }

  Future<Map<String, dynamic>> signUp({
    required String fullName,
    required String email,
    required String password,
    String phone = '',
    UserRole role = UserRole.customer,
  }) async {
    try {
      final response = await auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'name': fullName,
          'full_name': fullName,
          'role': role.dbValue,
          if (phone.isNotEmpty) 'phone': phone,
        },
      );

      final authUser = response.user;
      if (authUser == null) {
        throw Exception(
          'Registration failed. If email confirmation is enabled, check your inbox.',
        );
      }

      if (auth.currentSession == null) {
        throw Exception(
          'Account created! Please check your email to confirm, then sign in.',
        );
      }

      final row = await _waitForUserRow(authUser.id);
      if (row == null) {
        throw Exception(
          'Account created but profile could not be loaded. Try signing in with the same email.',
        );
      }

      if (phone.isNotEmpty) {
        await updateUserRow(
          userId: authUser.id,
          fullName: fullName,
          phone: phone,
        );
      }

      final refreshed = phone.isNotEmpty
          ? await resolveUserProfile(authUser.id)
          : row;
      return userToAppUser(refreshed ?? row, email: email.trim());
    } on AuthException catch (error) {
      throw Exception(_authErrorMessage(error));
    } on PostgrestException catch (error) {
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<Map<String, dynamic>> signIn({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    try {
      final response = await auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final authUser = response.user;
      if (authUser == null) {
        throw Exception('Invalid email or password');
      }

      final row = await resolveUserProfile(authUser.id);
      if (row == null) {
        await auth.signOut();
        throw Exception(
          'No profile found for this account. Sign up on the app or website first, then try again.',
        );
      }

      final dbRole = ProfilesTableColumns.readRole(row);
      if (!UserRole.matchesDbRole(dbRole, expectedRole)) {
        await auth.signOut();
        final actual = UserRole.fromString(dbRole);
        throw Exception(
          actual == null
              ? 'This account is not authorized as ${expectedRole.label}'
              : 'This account is a ${actual.label} account. Use the ${actual.label} login page.',
        );
      }

      return userToAppUser(
        row,
        email: authUser.email ?? email.trim(),
      );
    } on AuthException catch (error) {
      throw Exception(_authErrorMessage(error));
    } on PostgrestException catch (error) {
      throw Exception(_postgrestMessage(error));
    }
  }

  /// Opens Facebook in the browser — Supabase handles the rest (no app-side Meta keys).
  Future<void> startFacebookOAuth() async {
    if (!_facebookOAuthEnabled) {
      throw Exception('Unsupported provider: provider is not enabled');
    }
    try {
      final launched = await auth.signInWithOAuth(
        OAuthProvider.facebook,
        redirectTo: OAuthConfig.redirectUrl,
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw Exception(
          'Could not open Facebook sign-in. Enable Facebook under '
          'Supabase → Authentication → Providers.',
        );
      }
    } on AuthException catch (error) {
      throw Exception(_authErrorMessage(error));
    }
  }

  /// After OAuth redirect, validate role and link Facebook to the app profile.
  Future<Map<String, dynamic>> finalizeOAuthLogin({
    required UserRole expectedRole,
  }) async {
    try {
      final authUser = currentAuthUser;
      if (authUser == null) {
        throw Exception('Facebook sign-in did not complete. Please try again.');
      }

      UserIdentity? facebookIdentity;
      for (final identity in authUser.identities ?? const <UserIdentity>[]) {
        if (identity.provider == 'facebook') {
          facebookIdentity = identity;
          break;
        }
      }

      final metadata = authUser.userMetadata ?? {};
      final displayName = metadata['full_name']?.toString() ??
          metadata['name']?.toString() ??
          authUser.email?.split('@').first ??
          'Guest';

      await auth.updateUser(
        UserAttributes(
          data: {
            'auth_provider': 'facebook',
            'name': displayName,
            'full_name': displayName,
            'role': expectedRole.dbValue,
            if (facebookIdentity?.id != null)
              'facebook_id': facebookIdentity!.id,
          },
        ),
      );

      var row = await _waitForUserRow(authUser.id);
      row ??= _profileFromAuthUser(authUser);

      final dbRole = ProfilesTableColumns.readRole(row);
      if (!UserRole.matchesDbRole(dbRole, expectedRole)) {
        await auth.signOut();
        final actual = UserRole.fromString(dbRole);
        throw Exception(
          actual == null
              ? 'This account is not authorized as ${expectedRole.label}'
              : 'This account is a ${actual.label} account. Use the ${actual.label} login page.',
        );
      }

      return userToAppUser(
        row,
        email: authUser.email ?? '',
      );
    } on AuthException catch (error) {
      throw Exception(_authErrorMessage(error));
    } on PostgrestException catch (error) {
      throw Exception(_postgrestMessage(error));
    }
  }

  String _authErrorMessage(AuthException error) {
    final message = unwrapJsonMessage(error.message);
    final lower = message.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Invalid email or password';
    }
    if (lower.contains('email not confirmed')) {
      return 'Please confirm your email before signing in.';
    }
    if (lower.contains('database error saving new user') ||
        lower.contains('unexpected_failure')) {
      return 'Could not save your account. Check that your Supabase profiles table matches the website schema, then try again.';
    }
    if (lower.contains('user already registered')) {
      return 'This email is already registered. Try signing in instead.';
    }
    if (lower.contains('provider is not enabled') ||
        lower.contains('unsupported provider')) {
      return 'Facebook Login is not enabled in Supabase yet. Enable it under '
          'Authentication → Providers → Facebook, then try again.';
    }
    return message;
  }

  String _postgrestMessage(PostgrestException error) {
    if (error.code == 'PGRST205') {
      return 'Database table was not found in Supabase. Check that the app schema matches the website.';
    }
    if (error.code == 'PGRST204') {
      return 'Database column mismatch (${error.message}). The app must use the same columns as your guest_feedback table.';
    }
    if (error.code == '23502') {
      return 'Missing required field (${error.message}).';
    }
    if (error.code == '23503') {
      return 'Invalid reference. Make sure you are signed in with a valid account.';
    }
    if (error.code == '42501' || error.message.contains('row-level security')) {
      return 'Permission denied. Check Supabase row-level security policies for this table.';
    }
    return error.message;
  }

  Future<Map<String, dynamic>> fetchResortInfo() async {
    try {
      final row = await client
          .from('content_about')
          .select()
          .eq('id', 'profile')
          .maybeSingle();
      if (row != null) {
        return {
          'name': row['name'] ?? AppStrings.appName,
          'location': row['location'] ?? AppStrings.location,
          'tagline': row['tagline'] ?? '',
          'description': row['body'] ?? '',
          'phone': row['phone'] ?? AppStrings.phone,
          'email': row['email'] ?? AppStrings.email,
          'image': row['image'] ?? '',
        };
      }
    } catch (_) {}

    return {
      'name': AppStrings.appName,
      'location': AppStrings.location,
      'tagline': 'Where happiness checks in and stress checks out.',
      'description':
          'Elenest Resort is a serene getaway in Batangas featuring pools, '
          'event facilities, and warm hospitality for families and groups.',
      'phone': AppStrings.phone,
      'email': AppStrings.email,
    };
  }

  Future<void> signOut() => auth.signOut();

  Future<List<Map<String, dynamic>>> fetchRooms() async {
    final rows = await client
        .from('room_catalog')
        .select()
        .eq('active', true)
        .order('sort_order')
        .order('name');
    return List<Map<String, dynamic>>.from(rows as List)
        .map(_mapRoomCatalog)
        .toList();
  }

  Map<String, dynamic> _mapRoomCatalog(Map<String, dynamic> row) {
    final type = row['type'] as String? ?? 'room';
    String category;
    String facilityType;
    String? subcategory;

    switch (type) {
      case 'cottage':
        category = 'cottages';
        facilityType = 'Cottage';
      case 'hall':
        category = 'halls';
        facilityType = 'Event Hall';
      default:
        category = 'rooms';
        facilityType = 'Room';
        switch (row['room_kind'] as String?) {
          case 'big':
            subcategory = 'Big Rooms';
          case 'couple':
            subcategory = 'Couple Rooms';
          default:
            subcategory = 'Small Rooms';
        }
    }

    return {
      'id': row['id']?.toString() ?? '',
      'name': row['name'] ?? '',
      'description': row['description'] ?? '',
      'price': (row['price'] as num?)?.toDouble() ?? 0,
      'price_unit': row['price_unit'] ?? 'night',
      'category': category,
      'subcategory': subcategory,
      'facility_type': facilityType,
      'capacity': type == 'hall' ? 80 : (type == 'cottage' ? 8 : 2),
      'rating': 4.8,
      'image': row['image'] ?? '',
    };
  }

  Future<Map<String, dynamic>> insertReservation(
    Map<String, dynamic> payload,
  ) async {
    final authUser = auth.currentUser;
    if (authUser != null) {
      payload = {
        ...payload,
        if (payload[BookingsTableColumns.userId] == null)
          BookingsTableColumns.userId: authUser.id,
        if (payload[BookingsTableColumns.guestEmail] == null &&
            payload[BookingsTableColumns.userEmail] == null)
          BookingsTableColumns.guestEmail: authUser.email,
      };
    }

    final dbPayload = BookingsTableColumns.toInsertPayload(payload);
    final email = dbPayload[BookingsTableColumns.userEmail]?.toString() ?? '';
    if (email.isEmpty) {
      throw Exception('Email is required to create a booking.');
    }

    try {
      final row = await client
          .from(BookingsTableColumns.table)
          .insert(dbPayload)
          .select()
          .single();
      return BookingsTableColumns.toAppBookingMap(row);
    } on PostgrestException catch (error) {
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<List<Map<String, dynamic>>> fetchReservationsForUser(String userId) async {
    final rows = await client
        .from(BookingsTableColumns.table)
        .select()
        .eq(BookingsTableColumns.userId, userId)
        .order(BookingsTableColumns.checkIn, ascending: false);
    return List<Map<String, dynamic>>.from(rows as List)
        .map(BookingsTableColumns.toAppBookingMap)
        .toList();
  }

  Future<Map<String, dynamic>?> fetchReservationById(String bookingId) async {
    final row = await client
        .from(BookingsTableColumns.table)
        .select()
        .eq(BookingsTableColumns.id, bookingId)
        .maybeSingle();
    if (row == null) return null;
    return BookingsTableColumns.toAppBookingMap(row);
  }

  Future<List<Map<String, dynamic>>> fetchAllReservations() async {
    try {
      final rows = await client
          .from(BookingsTableColumns.table)
          .select()
          .order(BookingsTableColumns.submittedAt, ascending: false);
      return List<Map<String, dynamic>>.from(rows as List)
          .map(BookingsTableColumns.toAppBookingMap)
          .toList();
    } on PostgrestException catch (error) {
      throw Exception(_postgrestMessage(error));
    }
  }

  /// Staff-only list via security-definer RPC (falls back to table select).
  Future<List<Map<String, dynamic>>> fetchStaffBookings() async {
    try {
      final rows = await client.rpc('get_staff_bookings');
      return List<Map<String, dynamic>>.from(rows as List)
          .map(BookingsTableColumns.toAppBookingMap)
          .toList();
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202' ||
          error.message.contains('get_staff_bookings') ||
          error.message.contains('Could not find the function')) {
        return fetchAllReservations();
      }
      throw Exception(_postgrestMessage(error));
    }
  }

  static const _paymentProofsBucket = 'payment-proofs';
  static const _feedbackPhotosBucket = 'guest-feedback-photos';
  static const _contentImagesBucket = 'content-images';

  String? _lastContentImageUploadError;

  String? get lastContentImageUploadError => _lastContentImageUploadError;

  static String _contentTypeFor(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return 'application/octet-stream';
  }

  Future<String?> uploadContentImage({
    required String fileName,
    required Uint8List bytes,
  }) async {
    _lastContentImageUploadError = null;
    final safeName = fileName.replaceAll(RegExp(r'[^\w.\-]+'), '_');
    final path = '${_uuid.v4()}/$safeName';
    try {
      await client.storage.from(_contentImagesBucket).uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: _contentTypeFor(safeName),
            ),
          );
      return client.storage.from(_contentImagesBucket).getPublicUrl(path);
    } on StorageException catch (error) {
      _lastContentImageUploadError = error.message;
      return null;
    } catch (error) {
      _lastContentImageUploadError = error.toString();
      return null;
    }
  }

  Future<String?> uploadFeedbackPhoto({
    required String userId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    final safeName = fileName.replaceAll(RegExp(r'[^\w.\-]+'), '_');
    final path = '$userId/${_uuid.v4()}/$safeName';
    try {
      await client.storage.from(_feedbackPhotosBucket).uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(upsert: true),
          );
      return client.storage.from(_feedbackPhotosBucket).getPublicUrl(path);
    } on StorageException catch (_) {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> uploadPaymentProof({
    required String bookingId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    final safeName = fileName.replaceAll(RegExp(r'[^\w.\-]+'), '_');
    final path = '$bookingId/$safeName';
    try {
      await client.storage.from(_paymentProofsBucket).uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(upsert: true),
          );
      return path;
    } on StorageException catch (_) {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> downloadPaymentProof(String storagePath) async {
    try {
      return await client.storage.from(_paymentProofsBucket).download(storagePath);
    } catch (_) {
      return null;
    }
  }

  Future<void> updateReservation(
    String reservationId,
    Map<String, dynamic> updates,
  ) async {
    final dbUpdates = BookingsTableColumns.toUpdatePayload(updates);
    if (dbUpdates.isEmpty) return;

    final payloadPatch = dbUpdates[BookingsTableColumns.payload];
    if (payloadPatch is Map<String, dynamic>) {
      final existing = await client
          .from(BookingsTableColumns.table)
          .select(BookingsTableColumns.payload)
          .eq(BookingsTableColumns.id, reservationId)
          .maybeSingle();
      final current = existing?[BookingsTableColumns.payload];
      Map<String, dynamic>? mergedCurrent;
      if (current is Map) {
        mergedCurrent = Map<String, dynamic>.from(current);
      } else if (current is String && current.isNotEmpty) {
        try {
          final decoded = jsonDecode(current);
          if (decoded is Map) {
            mergedCurrent = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }
      if (mergedCurrent != null) {
        dbUpdates[BookingsTableColumns.payload] = {
          ...mergedCurrent,
          ...payloadPatch,
        };
      }
    }

    dbUpdates[BookingsTableColumns.updatedAt] =
        DateTime.now().toIso8601String();

    try {
      await client
          .from(BookingsTableColumns.table)
          .update(dbUpdates)
          .eq(BookingsTableColumns.id, reservationId);
    } on PostgrestException catch (error) {
      if (!_shouldRetryStaffBookingUpdate(error)) {
        throw Exception(_postgrestMessage(error));
      }
      await _updateStaffBookingViaRpc(reservationId, dbUpdates);
    }
  }

  bool _shouldRetryStaffBookingUpdate(PostgrestException error) {
    if (error.code == 'PGRST202') return true;
    final message = error.message.toLowerCase();
    return message.contains('permission denied') ||
        message.contains('update_staff_booking') ||
        message.contains('could not find the function');
  }

  Future<void> _updateStaffBookingViaRpc(
    String reservationId,
    Map<String, dynamic> dbUpdates,
  ) async {
    try {
      await client.rpc(
        'update_staff_booking',
        params: {
          'p_booking_id': reservationId,
          'p_updates': dbUpdates,
        },
      );
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202' ||
          error.message.contains('update_staff_booking') ||
          error.message.contains('Could not find the function')) {
        throw Exception(
          'Staff cannot update bookings yet. Run supabase/fix_bookings_payment_queue.sql '
          'in Supabase SQL Editor, then sign in again.',
        );
      }
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<List<Map<String, dynamic>>> fetchPaymentMethods({
    bool activeOnly = false,
  }) async {
    var query = client.from('payment_methods').select();
    if (activeOnly) {
      query = query.eq('active', true);
    }
    final rows = await query.order('sort_order').order('provider');
    return List<Map<String, dynamic>>.from(rows as List).map((row) => {
          'id': row['id']?.toString() ?? '',
          'provider': row['provider'] ?? '',
          'account_name': row['account_name'] ?? '',
          'account_number': row['account_number'] ?? '',
          'instructions': row['instructions'] ?? '',
          'qr_image': row['qr_image'] ?? '',
          'active': row['active'] ?? true,
          'sort_order': row['sort_order'] ?? 0,
        }).toList();
  }

  Future<Map<String, dynamic>> upsertPaymentMethod({
    String? id,
    required String provider,
    required String accountName,
    required String accountNumber,
    String instructions = '',
    String qrImage = '',
    bool active = true,
    int sortOrder = 0,
  }) async {
    final row = {
      'id': id ?? _uuid.v4(),
      'provider': provider.trim(),
      'account_name': accountName.trim(),
      'account_number': accountNumber.trim(),
      'instructions': instructions.trim(),
      'qr_image': qrImage.trim(),
      'active': active,
      'sort_order': sortOrder,
      'updated_at': DateTime.now().toIso8601String(),
    };
    final saved = await client
        .from('payment_methods')
        .upsert(row)
        .select()
        .single();
    return Map<String, dynamic>.from(saved);
  }

  Future<void> setPaymentMethodActive({
    required String id,
    required bool active,
  }) async {
    await client.from('payment_methods').update({
      'active': active,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }

  Future<void> deletePaymentMethod(String id) async {
    await client.from('payment_methods').delete().eq('id', id);
  }

  Future<List<Map<String, dynamic>>> fetchContentCards() =>
      _content.fetchContentCards();

  Future<void> seedDefaultFacilitiesIfEmpty() =>
      _content.seedDefaultFacilitiesIfEmpty();

  Future<void> saveContentCard(
    Map<String, dynamic> card, {
    required bool isNew,
  }) =>
      _content.saveContentCard(card, isNew: isNew);

  Future<void> deleteContentCard(String id, String section) =>
      _content.deleteContentCard(id, section);

  Future<bool> roomCatalogHasId(String id) => _content.roomCatalogHasId(id);

  Future<Set<DateTime>> fetchBlockedDates() async {
    try {
      final rows =
          await client.from('manager_blocked_dates').select('blocked_date');
      return (rows as List)
          .map((row) => DateTime.tryParse(row['blocked_date'] as String? ?? ''))
          .whereType<DateTime>()
          .map((d) => DateTime(d.year, d.month, d.day))
          .toSet();
    } on PostgrestException catch (error) {
      if (error.code == '42P01') return {};
      rethrow;
    }
  }

  Future<void> insertBlockedDate(DateTime date) async {
    final day = DateTime(date.year, date.month, date.day);
    final authUserId = auth.currentUser?.id;
    await client.from('manager_blocked_dates').upsert({
      'blocked_date': day.toIso8601String().split('T').first,
      if (authUserId != null) 'created_by': authUserId,
    });
  }

  Future<void> deleteBlockedDate(DateTime date) async {
    final day = DateTime(date.year, date.month, date.day);
    await client
        .from('manager_blocked_dates')
        .delete()
        .eq('blocked_date', day.toIso8601String().split('T').first);
  }

  Future<List<Map<String, dynamic>>> fetchReviews() async {
    try {
      return await _fetchGuestFeedback(GuestFeedbackTableColumns.createdAt);
    } on PostgrestException catch (error) {
      if (error.code != 'PGRST204') {
        throw Exception(_postgrestMessage(error));
      }
      try {
        return await _fetchGuestFeedback(GuestFeedbackTableColumns.id);
      } on PostgrestException catch (retryError) {
        throw Exception(_postgrestMessage(retryError));
      }
    }
  }

  Future<List<Map<String, dynamic>>> _fetchGuestFeedback(String orderColumn) async {
    final rows = await client
        .from(GuestFeedbackTableColumns.table)
        .select()
        .order(orderColumn, ascending: false);
    return List<Map<String, dynamic>>.from(rows as List)
        .map(GuestFeedbackTableColumns.toAppReviewMap)
        .toList();
  }

  Future<void> insertGuestFeedback({
    required String? userId,
    required String userName,
    required String? userEmail,
    required double rating,
    required String comment,
    String? photoUrl,
  }) async {
    try {
      await client.from(GuestFeedbackTableColumns.table).insert(
            GuestFeedbackTableColumns.toInsertPayload(
              userId: userId,
              userName: userName,
              userEmail: userEmail,
              rating: rating,
              comment: comment,
              photoUrl: photoUrl,
            ),
          );
    } on PostgrestException catch (error) {
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<void> insertReview({
    required String? userId,
    required String userName,
    required String? userEmail,
    required double rating,
    required String comment,
    String? photoUrl,
  }) {
    return insertGuestFeedback(
      userId: userId,
      userName: userName,
      userEmail: userEmail,
      rating: rating,
      comment: comment,
      photoUrl: photoUrl,
    );
  }

  Future<List<Map<String, dynamic>>> fetchCustomerMessages() async {
    final rows = await client
        .from('contact_messages')
        .select()
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List).map((row) => {
          'id': row['id']?.toString(),
          'name': row['name'] ?? '',
          'email': row['email'] ?? '',
          'message': row['message'] ?? '',
          'status': row['status'] ?? 'new',
          'reply': row['reply'] ?? '',
          'replied_at': row['replied_at']?.toString(),
          'created_at': row['created_at']?.toString(),
        }).toList();
  }

  Future<void> saveMessageReply({
    required String messageId,
    required String reply,
  }) async {
    final authUserId = auth.currentUser?.id;
    await client.from('contact_messages').update({
      'reply': reply,
      'status': 'replied',
      'replied_at': DateTime.now().toIso8601String(),
      if (authUserId != null) 'replied_by': authUserId,
    }).eq('id', messageId);
  }

  Future<List<Map<String, dynamic>>> fetchStaffUsers() async {
    try {
      final rows = await client
          .from(ProfilesTableColumns.table)
          .select()
          .inFilter(ProfilesTableColumns.role, [
            UserRole.admin.dbValue,
            UserRole.receptionist.dbValue,
            UserRole.manager.dbValue,
          ])
          .order(ProfilesTableColumns.name);
      return List<Map<String, dynamic>>.from(rows as List);
    } on PostgrestException catch (error) {
      if (_isPermissionDenied(error)) {
        throw Exception(
          'Staff list is blocked by database permissions. '
          'Ensure staff RLS policies are enabled on public.profiles.',
        );
      }
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<void> createStaffUser({
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    if (role != UserRole.receptionist && role != UserRole.manager) {
      throw Exception('Only Receptionist or Manager accounts can be created here');
    }
    if (password.length < 6) {
      throw Exception('Password must be at least 6 characters');
    }

    final adminSession = auth.currentSession;
    final adminAccess = adminSession?.accessToken;
    final adminRefresh = adminSession?.refreshToken;

    try {
      final response = await auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'name': fullName,
          'full_name': fullName,
          'role': role.dbValue,
        },
      );

      if (response.user == null) {
        throw Exception(
          'Account could not be created. If email confirmation is enabled, '
          'disable it in Supabase Auth settings for staff accounts.',
        );
      }
    } on AuthException catch (error) {
      throw Exception(_authErrorMessage(error));
    } finally {
      if (adminAccess != null && adminRefresh != null) {
        await auth.signOut();
        await auth.setSession(adminRefresh, accessToken: adminAccess);
      }
    }
  }

  Future<void> updateUserRow({
    required String userId,
    required String fullName,
    required String phone,
    String? avatarUrl,
  }) async {
    try {
      await client
          .from(ProfilesTableColumns.table)
          .update(
            ProfilesTableColumns.profileUpdatePayload(
              fullName: fullName,
              phone: phone,
            ),
          )
          .eq(ProfilesTableColumns.id, userId);

      if (avatarUrl != null && avatarUrl.isNotEmpty) {
        await auth.updateUser(UserAttributes(data: {'avatar_url': avatarUrl}));
      }
    } on PostgrestException catch (error) {
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<void> verifyPassword({
    required String email,
    required String password,
  }) async {
    try {
      await auth.signInWithPassword(email: email, password: password);
    } on AuthException {
      throw Exception('Incorrect password');
    }
  }

  static const _notificationsTable = 'customer_notifications';

  Future<List<Map<String, dynamic>>> fetchCustomerNotifications({
    required String? userId,
    required String email,
  }) async {
    if (userId == null && email.isEmpty) return [];

    try {
      var query = client.from(_notificationsTable).select();
      if (userId != null && email.isNotEmpty) {
        query = query.or(
          'user_id.eq.$userId,user_email.ilike.${email.trim()}',
        );
      } else if (userId != null) {
        query = query.eq('user_id', userId);
      } else {
        query = query.ilike('user_email', email.trim());
      }

      final rows = await query.order('created_at', ascending: false).limit(50);
      return List<Map<String, dynamic>>.from(rows as List);
    } on PostgrestException catch (error) {
      if (error.code == '42P01' ||
          error.message.contains('customer_notifications')) {
        return [];
      }
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<void> insertCustomerNotification({
    String? userId,
    required String userEmail,
    String? bookingId,
    required String type,
    required String title,
    required String body,
    String? staffRole,
    String? staffName,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      await client.from(_notificationsTable).insert({
        if (userId != null) 'user_id': userId,
        'user_email': userEmail.trim(),
        if (bookingId != null) 'booking_id': bookingId,
        'type': type,
        'title': title,
        'body': body,
        if (staffRole != null) 'staff_role': staffRole,
        if (staffName != null) 'staff_name': staffName,
        if (metadata != null) 'metadata': metadata,
      });
    } on PostgrestException catch (error) {
      if (error.code == '42P01' ||
          error.message.contains('customer_notifications')) {
        return;
      }
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<int> expireStalePaymentHolds() async {
    try {
      final result = await client.rpc('expire_stale_payment_holds');
      if (result is int) return result;
      if (result is num) return result.toInt();
      return 0;
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202' ||
          error.message.contains('expire_stale_payment_holds') ||
          error.message.contains('Could not find the function')) {
        throw Exception('rpc_unavailable');
      }
      rethrow;
    }
  }

  Future<void> markCustomerNotificationRead(String notificationId) async {
    try {
      await client.from(_notificationsTable).update({
        'read_at': DateTime.now().toIso8601String(),
      }).eq('id', notificationId);
    } on PostgrestException catch (error) {
      if (error.code == '42P01' ||
          error.message.contains('customer_notifications')) {
        return;
      }
      throw Exception(_postgrestMessage(error));
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw Exception('New password must be at least 6 characters');
    }

    final authUser = currentAuthUser;
    final email = authUser?.email;
    if (authUser == null || email == null || email.isEmpty) {
      throw Exception('Not signed in');
    }

    if (currentPassword == newPassword) {
      throw Exception('New password must be different from the current password');
    }

    try {
      await auth.signInWithPassword(email: email, password: currentPassword);
    } on AuthException {
      throw Exception('Current password is incorrect');
    }

    try {
      final response = await auth.updateUser(
        UserAttributes(password: newPassword),
      );
      if (response.user == null) {
        throw Exception('Password update failed. Please try again.');
      }
    } on AuthException catch (error) {
      throw Exception(_authErrorMessage(error));
    }
  }
}

