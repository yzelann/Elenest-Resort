/// Maps app user fields to the shared website `public.profiles` table.
library;

import '../../models/user_role.dart';

class ProfilesTableColumns {
  ProfilesTableColumns._();

  static const table = 'profiles';
  static const id = 'id';
  static const email = 'email';
  static const name = 'name';
  static const phone = 'phone';
  static const role = 'role';
  static const gender = 'gender';
  static const createdAt = 'created_at';
  static const updatedAt = 'updated_at';

  static String readFullName(Map<String, dynamic> row) {
    return (row[name] ??
            row['fullName'] ??
            row['full_name'] ??
            row['fullname'] ??
            row['username'] ??
            '')
        .toString();
  }

  static String readRole(Map<String, dynamic> row) {
    final value = row[role] ?? row['user_role'] ?? row['type'];
    return value?.toString() ?? UserRole.customer.dbValue;
  }

  static String writeRole(String appRole) {
    final parsed = UserRole.fromString(appRole);
    if (parsed != null) return parsed.dbValue;
    return appRole;
  }

  static Map<String, dynamic> profileUpdatePayload({
    required String fullName,
    required String phone,
    String gender = '',
  }) {
    return {
      name: fullName,
      if (phone.isNotEmpty) ProfilesTableColumns.phone: phone,
      if (gender.isNotEmpty) ProfilesTableColumns.gender: gender,
      updatedAt: DateTime.now().toIso8601String(),
    };
  }
}
