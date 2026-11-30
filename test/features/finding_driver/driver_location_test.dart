import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';

FindingDriverProvider _provider() =>
    FindingDriverProvider(apiService: ApiService());

void main() {
  group('driverPositionFrom', () {
    test('reads latitude/longitude and lat/lng', () {
      expect(
        FindingDriverProvider.driverPositionFrom({
          'latitude': 23.03,
          'longitude': 72.57,
          'heading': 90,
        }),
        {'latitude': 23.03, 'longitude': 72.57, 'heading': 90.0},
      );
      expect(
        FindingDriverProvider.driverPositionFrom({
          'lat': '23.03',
          'lng': 72.57,
        }),
        {'latitude': 23.03, 'longitude': 72.57},
      );
    });

    test('reads nested location and GeoJSON coordinates', () {
      expect(
        FindingDriverProvider.driverPositionFrom({
          'location': {'lat': 23.03, 'lng': 72.57},
        }),
        {'latitude': 23.03, 'longitude': 72.57},
      );
      expect(
        FindingDriverProvider.driverPositionFrom({
          'currentLocation': {
            'type': 'Point',
            'coordinates': [72.57, 23.03],
          },
        }),
        {'latitude': 23.03, 'longitude': 72.57},
      );
    });

    test('ignores missing, null-island and out-of-range positions', () {
      expect(
        FindingDriverProvider.driverPositionFrom({'location': null}),
        isNull,
      );
      expect(
        FindingDriverProvider.driverPositionFrom({
          'latitude': 0,
          'longitude': 0,
        }),
        isNull,
      );
      expect(
        FindingDriverProvider.driverPositionFrom({'lat': 123, 'lng': 72}),
        isNull,
      );
    });
  });

  test('trip:location with lat/lng nested under location moves the driver', () {
    final provider = _provider();
    addTearDown(provider.dispose);
    provider.handleServerEvent('trip:location', {
      'data': {
        'tripId': 3,
        'location': {'lat': 23.031, 'lng': 72.575},
        'etaMinutes': 7,
      },
    });
    expect(provider.driverLatitude, 23.031);
    expect(provider.driverLongitude, 72.575);
  });

  group('applyTripSnapshot (GET /trips/{id} polling)', () {
    Map<String, dynamic> trip({
      Object? location,
      String status = 'assigned',
      int id = 3,
    }) => {
      'data': {
        'id': id,
        'status': status,
        'uiStatus': status,
        'location': location,
        'etaMinutes': 9,
      },
    };

    test('sets the driver position when the socket is quiet', () {
      final provider = _provider();
      addTearDown(provider.dispose);
      provider.applyTripSnapshot(
        trip(location: {'latitude': 23.02, 'longitude': 72.55}),
      );
      expect(provider.driverLatitude, 23.02);
      expect(provider.driverLongitude, 72.55);
      expect(provider.tripId, 3);
    });

    test('a fresh socket position wins over the snapshot', () {
      final provider = _provider();
      addTearDown(provider.dispose);
      provider.handleServerEvent('trip:location', {
        'data': {'tripId': 3, 'latitude': 23.05, 'longitude': 72.60},
      });
      provider.applyTripSnapshot(
        trip(location: {'latitude': 23.02, 'longitude': 72.55}),
      );
      expect(provider.driverLatitude, 23.05);
    });

    test('moves the status forward to In Transit, never backwards', () {
      final provider = _provider();
      addTearDown(provider.dispose);
      provider.applyTripSnapshot(trip(status: 'in_transit'));
      expect(provider.bookingStage, CustomerBookingStage.inTransit);
      provider.applyTripSnapshot(trip(status: 'assigned'));
      expect(provider.bookingStage, CustomerBookingStage.inTransit);
    });

    test('ignores a snapshot for another trip', () {
      final provider = _provider();
      addTearDown(provider.dispose);
      provider.applyTripSnapshot(
        trip(location: {'latitude': 23.02, 'longitude': 72.55}),
      );
      provider.applyTripSnapshot(
        trip(id: 99, location: {'latitude': 10, 'longitude': 10}),
      );
      expect(provider.driverLatitude, 23.02);
      expect(provider.tripId, 3);
    });

    test('null location keeps the last known position', () {
      final provider = _provider();
      addTearDown(provider.dispose);
      provider.applyTripSnapshot(
        trip(location: {'latitude': 23.02, 'longitude': 72.55}),
      );
      provider.applyTripSnapshot(trip());
      expect(provider.driverLatitude, 23.02);
    });
  });
}
