import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/current_location_service.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';

class _FakeApiService extends ApiService {
  String? postedUrl;
  Map<String, dynamic>? postedBody;
  bool? requiredAuthentication;

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    postedUrl = url;
    postedBody = body;
    requiredAuthentication = requiresAuth;
    return {'success': true};
  }
}

class _FakeLocationService extends CurrentLocationService {
  const _FakeLocationService();

  @override
  Future<CurrentLocationData> resolve() async => const CurrentLocationData(
    latitude: 19.076,
    longitude: 72.8777,
    address: 'Highway',
  );
}

void main() {
  test(
    'posts the chosen SOS category for the active trip with coordinates',
    () async {
      final api = _FakeApiService();
      final provider = FindingDriverProvider(
        apiService: api,
        currentLocationService: const _FakeLocationService(),
      );
      addTearDown(provider.dispose);
      provider.handleServerEvent('trip:status', {
        'data': {'tripId': 81, 'status': 'in_transit'},
      });

      final sent = await provider.sendSos(category: 'accident');

      expect(sent, isTrue);
      expect(api.postedUrl, ApiEndpoints.tripSos(81));
      expect(api.requiredAuthentication, isTrue);
      expect(api.postedBody, {
        'category': 'accident',
        'latitude': 19.076,
        'longitude': 72.8777,
      });
      expect(provider.isSendingSos, isFalse);
      expect(provider.sosError, isNull);
    },
  );

  test('does not send SOS without an active trip', () async {
    final api = _FakeApiService();
    final provider = FindingDriverProvider(
      apiService: api,
      currentLocationService: const _FakeLocationService(),
    );
    addTearDown(provider.dispose);

    final sent = await provider.sendSos(category: 'safety');

    expect(sent, isFalse);
    expect(api.postedUrl, isNull);
    expect(provider.sosError, contains('No active trip'));
  });
}
