import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/current_location_service.dart';
import 'package:movezo/features/home/provider/home_provider.dart';

void main() {
  test('setDropLocation updates the final Home drop-location state', () {
    final provider = HomeProvider();
    addTearDown(provider.dispose);

    provider.setDropLocation(
      address: 'Ahmedabad Airport',
      latitude: 23.0734,
      longitude: 72.6266,
      pin: '380003',
    );

    expect(provider.dropLocationController.text, 'Ahmedabad Airport');
    expect(provider.dropLatitude, 23.0734);
    expect(provider.dropLongitude, 72.6266);
    expect(provider.dropPin, '380003');
    expect(provider.hasManualDropLocation, isTrue);
  });

  test('route stops can be added, selected, reordered, and removed', () {
    final provider = HomeProvider();
    addTearDown(provider.dispose);

    provider.prepareStopEditor();
    expect(provider.routeStops, hasLength(2));

    final firstId = provider.routeStops.first.id;
    provider.updateRouteStop(
      firstId,
      address: 'Navrangpura, Ahmedabad',
      latitude: 23.0365,
      longitude: 72.5611,
      pin: '380009',
    );
    for (var i = 0; i < 5; i++) {
      provider.addRouteStop();
    }

    // Pickup + 4 stops (the API limit) + drop: a further add is ignored.
    expect(HomeProvider.maximumStops, 5);
    expect(provider.routeStops, hasLength(HomeProvider.maximumStops));
    expect(provider.routeStops.first.address, 'Navrangpura, Ahmedabad');

    provider.reorderRouteStops(0, 2);
    expect(provider.routeStops[2].id, firstId);

    provider.removeRouteStop(firstId);
    expect(provider.routeStops, hasLength(4));
    expect(provider.routeStops.any((stop) => stop.id == firstId), isFalse);
  });

  test(
    'current location populates pickup without requiring geocoder state',
    () async {
      final provider = HomeProvider(
        currentLocationService: _FakeCurrentLocationService(
          data: const CurrentLocationData(
            latitude: 23.0225,
            longitude: 72.5714,
            address: 'Current location (23.022500, 72.571400)',
            city: 'Ahmedabad',
            pin: '380009',
          ),
        ),
      );
      addTearDown(provider.dispose);

      expect(await provider.getCurrentLocation(), isTrue);
      expect(
        provider.pickupLocationController.text,
        'Current location (23.022500, 72.571400)',
      );
      expect(provider.pickupLatitude, 23.0225);
      expect(provider.pickupLongitude, 72.5714);
      expect(provider.pickupCity, 'Ahmedabad');
      expect(provider.pickupPin, '380009');
      expect(provider.currentLocationError, isNull);
      expect(provider.isLocatingPickup, isFalse);
    },
  );

  test(
    'current location exposes permission failures to the From field',
    () async {
      final provider = HomeProvider(
        currentLocationService: _FakeCurrentLocationService(
          error: const CurrentLocationException('Location permission denied.'),
        ),
      );
      addTearDown(provider.dispose);

      expect(await provider.getCurrentLocation(), isFalse);
      expect(provider.currentLocationError, 'Location permission denied.');
      expect(provider.isLocatingPickup, isFalse);
    },
  );

  test(
    'GPS button opens Location Settings when location services are off',
    () async {
      final service = _FakeCurrentLocationService(
        error: const CurrentLocationException(
          'Location services are turned off.',
          issue: CurrentLocationIssue.serviceOff,
        ),
      );
      final provider = HomeProvider(currentLocationService: service);
      addTearDown(provider.dispose);

      expect(await provider.useCurrentLocation(), isFalse);
      expect(provider.currentLocationIssue, CurrentLocationIssue.serviceOff);
      expect(service.openedSettings, [CurrentLocationIssue.serviceOff]);
    },
  );

  test(
    'GPS button replaces a hand-picked pickup with current location',
    () async {
      final provider = HomeProvider(
        currentLocationService: _FakeCurrentLocationService(
          data: const CurrentLocationData(
            latitude: 23.0225,
            longitude: 72.5714,
            address: 'Navrangpura, Ahmedabad',
          ),
        ),
      );
      addTearDown(provider.dispose);
      provider.setPickupLocation(
        address: 'Airport',
        latitude: 23.07,
        longitude: 72.62,
      );

      expect(await provider.useCurrentLocation(), isTrue);
      expect(provider.pickupLocationController.text, 'Navrangpura, Ahmedabad');
      expect(provider.hasManualPickupLocation, isFalse);
    },
  );

  test('resume never re-requests a permanently denied permission', () async {
    final service = _FakeCurrentLocationService(
      error: const CurrentLocationException(
        'Location permission is permanently denied.',
        issue: CurrentLocationIssue.permissionDeniedForever,
      ),
    )..ready = false;
    final provider = HomeProvider(currentLocationService: service);
    addTearDown(provider.dispose);

    expect(await provider.getCurrentLocation(), isFalse);
    expect(service.resolveCalls, 1);

    // Each resume (e.g. caused by the permission request itself) must not
    // start another lookup while nothing has changed.
    for (var i = 0; i < 3; i++) {
      await provider.retryCurrentLocationIfNeeded();
    }
    expect(service.resolveCalls, 1);
    expect(
      provider.currentLocationIssue,
      CurrentLocationIssue.permissionDeniedForever,
    );
  });

  test('resume retry recovers once location services are enabled', () async {
    final service = _FakeCurrentLocationService(
      error: const CurrentLocationException(
        'Location services are turned off.',
        issue: CurrentLocationIssue.serviceOff,
      ),
    );
    final provider = HomeProvider(currentLocationService: service);
    addTearDown(provider.dispose);

    expect(await provider.getCurrentLocation(), isFalse);

    service
      ..error = null
      ..data = const CurrentLocationData(
        latitude: 23.0225,
        longitude: 72.5714,
        address: 'Navrangpura, Ahmedabad',
      );
    await provider.retryCurrentLocationIfNeeded();

    expect(provider.currentLocationError, isNull);
    expect(provider.currentLocationIssue, isNull);
    expect(provider.pickupLocationController.text, 'Navrangpura, Ahmedabad');
  });
}

class _FakeCurrentLocationService extends CurrentLocationService {
  _FakeCurrentLocationService({this.data, this.error});

  CurrentLocationData? data;
  CurrentLocationException? error;
  final openedSettings = <CurrentLocationIssue>[];
  var ready = true;
  var resolveCalls = 0;

  @override
  Future<bool> isReady() async => ready;

  @override
  Future<bool> openSettingsFor(CurrentLocationIssue issue) async {
    openedSettings.add(issue);
    return true;
  }

  @override
  Future<CurrentLocationData> resolve() async {
    resolveCalls++;
    if (error != null) throw error!;
    return data!;
  }
}
