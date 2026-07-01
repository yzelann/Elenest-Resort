import 'package:flutter_test/flutter_test.dart';

import 'package:elenest_resort/services/api_service.dart';

void main() {
  test('Sample rooms are available for demo mode', () {
    expect(ApiService.sampleRooms.length, greaterThan(0));
    expect(ApiService.sampleRooms.first['name'], isNotEmpty);
  });
}
