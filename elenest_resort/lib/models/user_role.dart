/// Application user roles with route and permission metadata.
enum UserRole {
  customer,
  receptionist,
  manager,
  admin;

  String get label {
    switch (this) {
      case UserRole.customer:
        return 'Customer';
      case UserRole.receptionist:
        return 'Receptionist';
      case UserRole.manager:
        return 'Manager';
      case UserRole.admin:
        return 'Admin';
    }
  }

  String get loginRoute {
    switch (this) {
      case UserRole.customer:
        return AppRoleRoutes.customerLogin;
      case UserRole.receptionist:
        return AppRoleRoutes.receptionistLogin;
      case UserRole.manager:
        return AppRoleRoutes.managerLogin;
      case UserRole.admin:
        return AppRoleRoutes.adminLogin;
    }
  }

  String get homeRoute {
    switch (this) {
      case UserRole.customer:
        return AppRoleRoutes.customerHome;
      case UserRole.receptionist:
        return AppRoleRoutes.receptionistHome;
      case UserRole.manager:
        return AppRoleRoutes.managerHome;
      case UserRole.admin:
        return AppRoleRoutes.adminHome;
    }
  }

  /// Guest/customer role stored in Supabase `public.profiles.role` (same as website).
  String get dbValue {
    switch (this) {
      case UserRole.customer:
        return 'guest';
      case UserRole.receptionist:
        return 'receptionist';
      case UserRole.manager:
        return 'manager';
      case UserRole.admin:
        return 'admin';
    }
  }

  /// Stable app/session role key (always enum name).
  String get appKey => name;

  static UserRole? fromString(String? value) {
    switch (value?.toLowerCase().trim()) {
      case 'customer':
      case 'guest':
        return UserRole.customer;
      case 'receptionist':
        return UserRole.receptionist;
      case 'manager':
        return UserRole.manager;
      case 'admin':
        return UserRole.admin;
      default:
        return null;
    }
  }

  static String toDbValue(UserRole role) => role.dbValue;

  static bool matchesDbRole(String? dbValue, UserRole expected) {
    return fromString(dbValue) == expected;
  }
}

/// Named routes for role-based navigation.
abstract final class AppRoleRoutes {
  static const landing = '/landing';
  static const customerLogin = '/login/customer';
  static const receptionistLogin = '/login/receptionist';
  static const managerLogin = '/login/manager';
  static const adminLogin = '/login/admin';
  static const adminSignUp = '/signup/admin';
  static const customerHome = '/customer';
  static const receptionistHome = '/receptionist';
  static const managerHome = '/manager';
  static const adminHome = '/admin';
  static const customerSignUp = '/signup/customer';
}
