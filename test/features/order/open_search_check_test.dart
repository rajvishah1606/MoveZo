import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:movezo/features/order/rebook/open_search_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api extends ApiService {
  _Api(this.status);

  final String? status;
  final urls = <String>[];

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    urls.add(url);
    if (status == null) throw Exception('offline');
    return {
      'data': {'id': '168', 'status': status},
    };
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.setRecentBookings(
      '[{"loadId": "168"}, {"vehicleClass": "tata_ace"}]',
    );
  });

  test('a booking still searching is found', () async {
    final api = _Api('searching_driver');
    expect(await hasOpenDriverSearch(apiService: api), isTrue);
    expect(api.urls, hasLength(1));
  });

  test('finished bookings and failed checks never block', () async {
    expect(await hasOpenDriverSearch(apiService: _Api('cancelled')), isFalse);
    expect(await hasOpenDriverSearch(apiService: _Api(null)), isFalse);
  });

  test('nothing is asked before the first booking', () async {
    SharedPreferences.setMockInitialValues({});
    final api = _Api('searching_driver');
    expect(await hasOpenDriverSearch(apiService: api), isFalse);
    expect(api.urls, isEmpty);
  });
}
