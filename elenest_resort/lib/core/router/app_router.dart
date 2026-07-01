import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../../screens/auth/admin_login_screen.dart';
import '../../screens/auth/admin_sign_up_screen.dart';
import '../../screens/auth/role_login_screen.dart';
import '../../screens/dashboards/admin_dashboard.dart';
import '../../screens/dashboards/manager_dashboard.dart';
import '../../screens/dashboards/receptionist_dashboard.dart';
import '../../screens/landing_page.dart';
import '../../screens/main_shell.dart';
import '../../screens/sign_up.dart';
import '../../services/auth_service.dart';

/// Route table with role-based guards.
class AppRouter {
  AppRouter._();

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final name = settings.name ?? AppRoleRoutes.landing;
    final auth = AuthService.instance;

    switch (name) {
      case AppRoleRoutes.landing:
        return _page(const LandingPage(), settings);

      case AppRoleRoutes.customerLogin:
        return _page(
          RoleLoginScreen(role: UserRole.customer),
          settings,
        );

      case AppRoleRoutes.receptionistLogin:
        return _page(
          RoleLoginScreen(role: UserRole.receptionist),
          settings,
        );

      case AppRoleRoutes.managerLogin:
        return _page(
          RoleLoginScreen(role: UserRole.manager),
          settings,
        );

      case AppRoleRoutes.adminLogin:
        return _page(
          const AdminLoginScreen(),
          settings,
        );

      case AppRoleRoutes.adminSignUp:
        return _page(
          const AdminSignUpScreen(),
          settings,
        );

      case AppRoleRoutes.customerSignUp:
        return _page(
          const SignUpScreen(),
          settings,
        );

      case AppRoleRoutes.customerHome:
        if (!auth.hasRole(UserRole.customer)) {
          return _redirect(auth, UserRole.customer);
        }
        return _page(const CustomerShell(), settings);

      case AppRoleRoutes.receptionistHome:
        if (!auth.hasRole(UserRole.receptionist)) {
          return _redirect(auth, UserRole.receptionist);
        }
        return _page(const ReceptionistDashboard(), settings);

      case AppRoleRoutes.managerHome:
        if (!auth.hasRole(UserRole.manager)) {
          return _redirect(auth, UserRole.manager);
        }
        return _page(const ManagerDashboard(), settings);

      case AppRoleRoutes.adminHome:
        if (!auth.hasRole(UserRole.admin)) {
          return _redirect(auth, UserRole.admin);
        }
        return _page(const AdminDashboard(), settings);

      default:
        return _page(const LandingPage(), settings);
    }
  }

  static MaterialPageRoute<void> _page(Widget child, RouteSettings settings) {
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => child,
    );
  }

  static MaterialPageRoute<void> _redirect(AuthService auth, UserRole role) {
    final target = auth.isLoggedIn
        ? (auth.currentRole?.loginRoute ?? AppRoleRoutes.landing)
        : role.loginRoute;
    return MaterialPageRoute<void>(
      settings: RouteSettings(name: target),
      builder: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final nav = auth.navigatorKey.currentState;
          if (nav == null) return;
          nav.pushNamedAndRemoveUntil(target, (route) => false);
        });
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}

/// Customer app shell alias for clarity in routing.
typedef CustomerShell = MainShell;
