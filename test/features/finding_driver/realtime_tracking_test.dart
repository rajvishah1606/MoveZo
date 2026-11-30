import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';

/// Payloads copied from "Movezo Customer V2 Live Tracking — Frontend
/// Handoff" (20 Nov 2026).
class _SnapshotApi extends ApiService {
  final gets = <String>[];

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    gets.add(url);
    return {
      'status': true,
      'statusCode': 200,
      'data': {
        'tripId': 81,
        'status': 'in_transit',
        'startedAt': '2026-11-20T10:10:00.000Z',
        'pickupArrivedAt': '2026-11-20T10:05:00.000Z',
        'destinationArrivedAt': null,
        'completedAt': null,
        'cancelledAt': null,
        'location': {
          'latitude': 23.241819,
          'longitude': 72.492972,
          'heading': 86,
          'speedKph': 28.4,
          'accuracyMeters': 9,
        },
        'etaMinutes': 12,
        'estimatedArrivalAt': null,
        'updatedAt': '2026-11-20T10:20:00.000Z',
      },
      'meta': {},
    };
  }
}

Map<String, dynamic> _location({
  int tripId = 81,
  double latitude = 23.241819,
  String recordedAt = '2026-11-20T10:20:00.000Z',
}) => {
  'data': {
    'tripId': tripId,
    'latitude': latitude,
    'longitude': 72.492972,
    'heading': 86,
    'speedKph': 28.4,
    'etaMinutes': 12,
    'accuracyMeters': 9,
    'recordedAt': recordedAt,
  },
  'meta': {'emittedAt': '2026-11-20T10:20:00.010Z'},
};

FindingDriverProvider _trackingTrip81() {
  final provider = FindingDriverProvider(apiService: ApiService());
  provider.handleServerEvent('driver:assigned', {
    'data': {
      'tripId': 81,
      'status': 'assigned',
      'uiStatus': 'assigned',
      'driver': {'id': 1},
      'vehicle': {'id': 2},
    },
  });
  return provider;
}

void main() {
  test('endpoints follow the handoff', () {
    expect(ApiEndpoints.realtimeSocket, 'https://api.movezo.in/realtime');
    expect(
      ApiEndpoints.trackingSnapshot(81),
      'https://api.movezo.in/api/v2/tracking/81',
    );
  });

  test('/realtime trip:location moves the driver and sets the ETA', () {
    final provider = _trackingTrip81();
    addTearDown(provider.dispose);
    provider.handleRealtimeEvent('trip:location', _location());
    expect(provider.driverLatitude, 23.241819);
    expect(provider.driverLongitude, 72.492972);
    expect(provider.driverHeading, 86);
    expect(provider.etaMinutes, 12);
  });

  test('updates for another of the customer\'s trips are ignored', () {
    final provider = _trackingTrip81();
    addTearDown(provider.dispose);
    provider.handleRealtimeEvent('trip:location', _location(tripId: 99));
    expect(provider.driverLatitude, isNull);
  });

  test('an older ping (recordedAt) never replaces a newer one', () {
    final provider = _trackingTrip81();
    addTearDown(provider.dispose);
    provider.handleRealtimeEvent(
      'trip:location',
      _location(latitude: 23.30, recordedAt: '2026-11-20T10:21:00.000Z'),
    );
    provider.handleRealtimeEvent(
      'trip:location',
      _location(latitude: 23.10, recordedAt: '2026-11-20T10:20:00.000Z'),
    );
    expect(provider.driverLatitude, 23.30);
  });

  test('eta:update sets the ETA', () {
    final provider = _trackingTrip81();
    addTearDown(provider.dispose);
    provider.handleRealtimeEvent('eta:update', {
      'data': {
        'tripId': 81,
        'etaMinutes': 7,
        'estimatedArrivalAt': null,
        'updatedAt': '2026-11-20T10:25:00.000Z',
      },
    });
    expect(provider.etaMinutes, 7);
  });

  test('trip:status reached_destination is In Transit with drop OTP', () {
    final provider = _trackingTrip81();
    addTearDown(provider.dispose);
    provider.handleRealtimeEvent('trip:status', {
      'data': {
        'tripId': 81,
        'status': 'reached_destination',
        'uiStatus': 'in_transit',
        'step': 3,
        'pickupOtpRequired': false,
        'deliveryOtpRequired': true,
      },
    });
    expect(provider.bookingStage, CustomerBookingStage.inTransit);
    expect(provider.deliveryOtpRequired, isTrue);
    expect(provider.statusLabel, 'Driver arrived at drop location');
  });

  test('GET /api/v2/tracking/{tripId} snapshot positions the driver', () async {
    final api = _SnapshotApi();
    final provider = FindingDriverProvider(apiService: api);
    addTearDown(provider.dispose);
    expect(await provider.refreshTrackingSnapshot(81), isTrue);
    expect(api.gets.single, 'https://api.movezo.in/api/v2/tracking/81');
    expect(provider.driverLatitude, 23.241819);
    expect(provider.tripId, 81);
    expect(provider.etaMinutes, 12);
    expect(provider.bookingStage, CustomerBookingStage.inTransit);
  });
}
