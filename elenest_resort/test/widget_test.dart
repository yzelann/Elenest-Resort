import 'package:flutter_test/flutter_test.dart';

import 'package:elenest_resort/core/config/supabase_config.dart';

void main() {
  test('Supabase project URL is configured', () {
    expect(SupabaseConfig.projectUrl, contains('wstgqfcdpfifkqyrclkx'));
    expect(SupabaseConfig.restUrl, endsWith('/rest/v1'));
    expect(SupabaseConfig.publishableKey, isNotEmpty);
  });
}
