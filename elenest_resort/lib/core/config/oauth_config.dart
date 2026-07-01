import 'package:flutter/foundation.dart';

import 'supabase_config.dart';

/// OAuth redirect URLs for Supabase social login (no Meta SDK keys in the app).
class OAuthConfig {
  OAuthConfig._();

  static const mobileRedirect = 'com.elenest.elenest_resort://login-callback/';

  static String get redirectUrl {
    if (kIsWeb) {
      return Uri.base.origin;
    }
    return mobileRedirect;
  }

  static String get supabaseCallback => '${SupabaseConfig.projectUrl}/auth/v1/callback';
}
