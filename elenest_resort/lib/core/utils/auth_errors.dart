import 'dart:convert';

/// User-friendly auth error text (parses Supabase JSON error bodies).
String formatAuthError(Object error) {
  var message = error.toString().replaceFirst('Exception: ', '');
  message = unwrapJsonMessage(message);
  return message;
}

enum AuthAlertKind { success, error, warning, info }

class AuthAlertInfo {
  const AuthAlertInfo({
    required this.kind,
    required this.title,
    required this.message,
  });

  final AuthAlertKind kind;
  final String title;
  final String message;
}

/// Maps login failures to popup title, message, and alert type.
AuthAlertInfo resolveAuthAlert(Object error) {
  final raw = formatAuthError(error);
  final lower = raw.toLowerCase();

  if (lower.contains('not connected') ||
      lower.contains('network') ||
      lower.contains('timeout') ||
      lower.contains('something went wrong')) {
    return const AuthAlertInfo(
      kind: AuthAlertKind.error,
      title: 'System Error',
      message: 'Something went wrong. Please try again later.',
    );
  }

  if (lower.contains('not authorized') ||
      lower.contains('login page') ||
      lower.contains('access denied') ||
      lower.contains('permission')) {
    return AuthAlertInfo(
      kind: AuthAlertKind.error,
      title: 'Access Denied',
      message: raw,
    );
  }

  if (lower.contains('invalid email or password') ||
      lower.contains('incorrect password') ||
      lower.contains('invalid login credentials') ||
      lower.contains('wrong password')) {
    return const AuthAlertInfo(
      kind: AuthAlertKind.error,
      title: 'Login Failed',
      message: 'Incorrect password. Please try again.',
    );
  }

  if (lower.contains('not found') ||
      lower.contains('no profile') ||
      lower.contains('does not exist') ||
      lower.contains('user not found')) {
    return const AuthAlertInfo(
      kind: AuthAlertKind.error,
      title: 'Account Not Found',
      message: 'The username or email you entered does not exist.',
    );
  }

  if (lower.contains('provider is not enabled') ||
      lower.contains('unsupported provider') ||
      (lower.contains('facebook') && lower.contains('provider'))) {
    return const AuthAlertInfo(
      kind: AuthAlertKind.warning,
      title: 'Facebook Not Enabled',
      message:
          'Facebook Login is not enabled yet. In Supabase Dashboard go to '
          'Authentication → Providers → Facebook, turn it on, add your Meta App ID '
          'and App Secret, then try again.',
    );
  }

  return AuthAlertInfo(
    kind: AuthAlertKind.error,
    title: 'Login Failed',
    message: raw,
  );
}

String unwrapJsonMessage(String raw) {
  final trimmed = raw.trim();
  if (!trimmed.startsWith('{')) return raw;
  try {
    final map = jsonDecode(trimmed) as Map<String, dynamic>;
    return map['msg']?.toString() ??
        map['message']?.toString() ??
        map['error_description']?.toString() ??
        raw;
  } catch (_) {
    return raw;
  }
}
