import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_role.dart';
import 'api_service.dart';
import 'supabase_service.dart';

/// Central authentication — session, role checks, and secure logout redirects.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  UserRole? _pendingOAuthRole;
  bool _pendingOAuthConnectOnly = false;
  StreamSubscription<AuthState>? _oauthSubscription;
  void Function(Object error)? onOAuthError;
  void Function(String email)? onOAuthEmailConnected;
  VoidCallback? onOAuthFlowEnded;

  UserRole? get currentRole =>
      UserRole.fromString(ApiService.instance.currentUser?['role'] as String?);

  bool get isLoggedIn => ApiService.instance.isLoggedIn;

  bool hasRole(UserRole role) => isLoggedIn && currentRole == role;

  bool hasAnyRole(Iterable<UserRole> roles) =>
      isLoggedIn && currentRole != null && roles.contains(currentRole);

  Future<bool> loadSession() => ApiService.instance.loadSession();

  Future<void> refreshOAuthProviders() =>
      ApiService.instance.refreshOAuthProviders();

  /// Listens for Facebook OAuth returning from the browser.
  void initializeOAuthListener() {
    if (!SupabaseService.isReady) return;
    _oauthSubscription?.cancel();
    _oauthSubscription =
        SupabaseService.instance.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedIn && _pendingOAuthRole != null) {
        unawaited(_completeOAuthSignIn());
      }
    });
  }

  Future<void> _completeOAuthSignIn() async {
    final role = _pendingOAuthRole;
    final connectOnly = _pendingOAuthConnectOnly;
    if (role == null) return;

    _pendingOAuthRole = null;
    _pendingOAuthConnectOnly = false;
    try {
      if (connectOnly) {
        final authUser = SupabaseService.instance.currentAuthUser;
        final email = authUser?.email?.trim();
        if (email == null || email.isEmpty) {
          throw Exception(
            'Could not get your email from Facebook. Sign in with email and password instead.',
          );
        }
        await ApiService.instance.logout();
        onOAuthEmailConnected?.call(email);
      } else {
        await ApiService.instance.finalizeOAuthLogin(expectedRole: role);
        navigateToRoleHome(role);
      }
    } catch (error) {
      if (!connectOnly) {
        await ApiService.instance.logout();
      }
      onOAuthError?.call(error);
    } finally {
      onOAuthFlowEnded?.call();
    }
  }

  /// Opens Facebook OAuth, then returns to the login form with email filled in.
  /// The user must still enter their password and tap Sign In.
  Future<void> connectFacebookForLogin({required UserRole expectedRole}) async {
    _pendingOAuthRole = expectedRole;
    _pendingOAuthConnectOnly = true;
    await ApiService.instance.startFacebookOAuth();
  }

  Future<void> loginWithFacebook({required UserRole expectedRole}) async {
    _pendingOAuthRole = expectedRole;
    _pendingOAuthConnectOnly = false;
    await ApiService.instance.startFacebookOAuth();
  }

  void cancelPendingOAuth() {
    _pendingOAuthRole = null;
    _pendingOAuthConnectOnly = false;
    onOAuthFlowEnded?.call();
  }

  Future<Map<String, dynamic>> login({
    required UserRole expectedRole,
    required String email,
    required String password,
  }) {
    return ApiService.instance.login(
      email: email,
      password: password,
      expectedRole: expectedRole,
    );
  }

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    required String phone,
  }) {
    return ApiService.instance.register(
      fullName: fullName,
      email: email,
      password: password,
      phone: phone,
    );
  }

  Future<Map<String, dynamic>> registerAdmin({
    required String fullName,
    required String email,
    required String password,
  }) {
    return ApiService.instance.registerAdmin(
      fullName: fullName,
      email: email,
      password: password,
    );
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return ApiService.instance.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> verifyPassword({required String password}) {
    return ApiService.instance.verifyPassword(password: password);
  }

  /// Clears all local auth data and resets navigation to the role login page.
  Future<void> logout({UserRole? redirectRole}) async {
    final role = redirectRole ?? currentRole ?? UserRole.customer;
    await ApiService.instance.logout();
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    nav.pushNamedAndRemoveUntil(role.loginRoute, (route) => false);
  }

  void navigateToRoleHome(UserRole role) {
    navigatorKey.currentState?.pushNamedAndRemoveUntil(
      role.homeRoute,
      (route) => false,
    );
  }

  void navigateToLanding() {
    navigatorKey.currentState?.pushNamedAndRemoveUntil(
      AppRoleRoutes.landing,
      (route) => false,
    );
  }

  /// Redirect if user lacks permission for [requiredRole].
  bool guardRoute(UserRole requiredRole) {
    if (!hasRole(requiredRole)) {
      final target = isLoggedIn ? (currentRole?.loginRoute ?? AppRoleRoutes.landing) : requiredRole.loginRoute;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        navigatorKey.currentState?.pushNamedAndRemoveUntil(target, (route) => false);
      });
      return false;
    }
    return true;
  }
}
