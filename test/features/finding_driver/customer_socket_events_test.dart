import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';

void main() {
  test('payment.collected marks its trip paid, once', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    provider.handleServerEvent('driver:assigned', {
      'data': {'loadId': '101', 'tripId': 81, 'status': 'assigned'},
    });
    var updates = 0;
    provider.addListener(() => updates++);

    provider.handleServerEvent('payment.collected', {'data': {}});
    expect(provider.isPaymentCollected(81), isFalse);
    expect(updates, 0);

    provider.handleServerEvent('payment.collected', {
      'data': {'tripId': 81},
    });
    provider.handleRealtimeEvent('payment.collected', {'tripId': 81});
    expect(provider.isPaymentCollected(81), isTrue);
    expect(provider.paymentStatus, 'paid');
    expect(updates, 1);

    // Another trip is remembered without changing the current one.
    provider.handleRealtimeEvent('payment.collected', {
      'trip': {'id': '90'},
      'paymentStatus': 'collected',
    });
    expect(provider.isPaymentCollected(90), isTrue);
    expect(provider.tripId, 81);
    expect(provider.paymentStatus, 'paid');
  });

  test('payment.collected with only the load id uses the current trip', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    provider.handleServerEvent('driver:assigned', {
      'data': {'loadId': '101', 'tripId': 81, 'status': 'assigned'},
    });
    provider.handleServerEvent('payment.collected', {'loadId': '999'});
    expect(provider.isPaymentCollected(81), isFalse);
    provider.handleServerEvent('payment.collected', {'loadId': '101'});
    expect(provider.isPaymentCollected(81), isTrue);
  });

  test('maps documented customer socket events into lifecycle state', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);

    provider.handleServerEvent('booking:status', {
      'data': {
        'loadId': '101',
        'status': 'searching_driver',
        'uiStatus': 'booked',
        'step': 1,
        'progress': {'booked': true},
      },
    });
    expect(provider.bookingStage, CustomerBookingStage.booked);
    expect(provider.loadId, '101');
    expect(provider.isSearching, isTrue);

    provider.handleServerEvent('driver:assigned', {
      'data': {
        'loadId': '101',
        'tripId': 81,
        'status': 'assigned',
        'uiStatus': 'assigned',
        'step': 2,
        'driver': {'id': 21, 'fullName': 'Test Driver'},
        'vehicle': {'id': 8, 'vehicleClass': 'pickup_8ft'},
      },
    });
    expect(provider.bookingStage, CustomerBookingStage.assigned);
    expect(provider.tripId, 81);
    expect(provider.assignedDriver?['id'], 21);
    expect(provider.isSearching, isFalse);

    provider.handleServerEvent('trip:status', {
      'data': {
        'tripId': 81,
        'status': 'in_transit',
        'uiStatus': 'in_transit',
        'step': 3,
        'pickupOtpRequired': true,
        'deliveryOtpRequired': 'false',
      },
    });
    expect(provider.bookingStage, CustomerBookingStage.inTransit);
    expect(provider.pickupOtpRequired, isTrue);
    expect(provider.deliveryOtpRequired, isFalse);

    provider.handleServerEvent('trip:location', {
      'data': {
        'tripId': 81,
        'latitude': 23.031,
        'longitude': 72.575,
        'heading': 90,
        'etaMinutes': 14,
      },
    });
    expect(provider.driverLatitude, 23.031);
    expect(provider.driverLongitude, 72.575);
    expect(provider.driverHeading, 90);
    expect(provider.etaMinutes, 14);
    expect(provider.timeLeft, '14 min left');
    expect(provider.etaTime, isNot('--'));

    provider.handleServerEvent('trip:status', {
      'data': {
        'tripId': 81,
        'status': 'completed',
        'uiStatus': 'delivered',
        'step': 4,
      },
    });
    expect(provider.bookingStage, CustomerBookingStage.delivered);
  });

  test('uses estimate, Google route and socket metrics dynamically', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    final estimate = PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'estimate-1',
        'distanceKm': 4.5,
        'route': {
          'pickup': {'address': 'Pickup', 'lat': 23.01, 'lng': 72.50},
          'drop': {'address': 'Drop', 'lat': 23.03, 'lng': 72.52},
          'stops': [],
          'estimatedDistanceKm': 4.5,
        },
        'shipment': {},
        'options': {},
        'vehicles': [],
      },
    });

    provider.prepareBooking(estimate);
    expect(provider.distanceLeft, '4.5 KM');
    expect(provider.timeLeft, '9 min left');
    expect(provider.etaTime, isNot('--'));

    provider.updateRouteMetrics(
      distanceKm: 4.46,
      duration: const Duration(minutes: 11),
    );
    expect(provider.distanceLeft, '4.46 KM');
    expect(provider.timeLeft, '11 min left');
    expect(provider.etaMinutes, 11);

    provider.handleServerEvent('trip:location', {
      'data': {'remainingDistanceMeters': 1500, 'etaMinutes': 4},
    });
    expect(provider.distanceLeft, '1.5 KM');
    expect(provider.timeLeft, '4 min left');
  });

  test('accepts alternate socket ETA duration fields', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);

    provider.handleServerEvent('trip:location', {
      'data': {'tripId': 81, 'durationSeconds': 330},
    });

    expect(provider.etaMinutes, 6);
    expect(provider.timeLeft, '6 min left');
    expect(provider.etaTime, isNot('--'));
  });

  test('raw completed trip status maps to delivered without uiStatus', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);

    provider.handleServerEvent('trip:status', {
      'data': {'tripId': 190, 'status': 'completed', 'step': 4},
    });

    expect(provider.tripId, 190);
    expect(provider.bookingStage, CustomerBookingStage.delivered);
  });

  test('completed uiStatus is normalized case-insensitively', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);

    provider.handleServerEvent('trip:status', {
      'data': {
        'tripId': 190,
        'status': 'COMPLETED',
        'uiStatus': 'Delivered',
        'step': 4,
      },
    });

    expect(provider.bookingStatus, 'completed');
    expect(provider.bookingStage, CustomerBookingStage.delivered);
  });

  test('maps documented Home Shifting customer socket data', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    provider.prepareShiftingBooking('15', 'home');

    provider.handleServerEvent('home-shifting:driver_assigned', {
      'data': {
        'bookingId': '15',
        'status': 'driver_assigned',
        'assignedDriverId': 8,
        'assignedVehicleId': 12,
      },
      'meta': {},
    });

    expect(provider.shiftingBookingId, '15');
    expect(provider.shiftingMoveType, 'home');
    expect(provider.bookingStage, CustomerBookingStage.assigned);
    expect(provider.assignedDriver?['id'], 8);
    expect(provider.assignedDriver?['fullName'], 'Driver #8');
    expect(provider.assignedVehicle?['id'], 12);

    provider.handleServerEvent('home-shifting:status', {
      'data': {'bookingId': '15', 'status': 'in_transit'},
    });
    expect(provider.bookingStage, CustomerBookingStage.inTransit);

    provider.handleServerEvent('home-shifting:status', {
      'data': {'bookingId': '15', 'status': 'completed'},
    });
    expect(provider.bookingStage, CustomerBookingStage.delivered);
  });

  test('retains shifting route and maps pickup/drop lifecycle labels', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    provider.prepareShiftingBooking(
      '15',
      'home',
      route: const PricingRoute(
        pickup: PricingLocation(
          address: 'Pickup address',
          pin: '380015',
          lat: 23.02,
          lng: 72.54,
        ),
        stops: [],
        drop: PricingLocation(
          address: 'Drop address',
          pin: '380015',
          lat: 23.01,
          lng: 72.51,
        ),
        estimatedDistanceKm: 4.2,
      ),
    );

    expect(provider.pickupAddress, 'Pickup address');
    expect(provider.dropAddress, 'Drop address');

    provider.handleServerEvent('home-shifting:status', {
      'data': {'bookingId': '15', 'status': 'arrived'},
    });
    expect(provider.statusLabel, 'Driver arrived at pickup');
    expect(provider.step, 2);

    provider.handleServerEvent('home-shifting:status', {
      'data': {'bookingId': '15', 'status': 'arrived_at_drop'},
    });
    expect(provider.statusLabel, 'Driver arrived at drop location');
    expect(provider.step, 3);
  });

  test('maps Office booking refresh to trip, route, and completed status', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    provider.prepareShiftingBooking('42', 'office');

    provider.applyShiftingSnapshot({
      'data': {
        'bookingId': '42',
        'status': 'completed',
        'tripId': 190,
        'pickup': {'address': 'Office A', 'lat': 23.02, 'lng': 72.54},
        'drop': {'address': 'Office B', 'lat': 23.03, 'lng': 72.58},
      },
    });

    expect(provider.tripId, 190);
    expect(provider.pickupAddress, 'Office A');
    expect(provider.dropAddress, 'Office B');
    expect(provider.bookingStage, CustomerBookingStage.delivered);
    expect(provider.step, 4);
  });

  test('maps Office Shifting assignment and ignores another booking', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    provider.prepareShiftingBooking('42', 'office');

    provider.handleServerEvent('shifting:driver_assigned', {
      'data': {'bookingId': '99', 'status': 'assigned', 'assignedDriverId': 99},
    });
    expect(provider.assignedDriver, isNull);

    provider.handleServerEvent('shifting:driver_assigned', {
      'data': {
        'bookingId': '42',
        'status': 'assigned',
        'assignedDriverId': 18,
        'assignedVehicleId': 22,
        'driver': {'id': 18, 'fullName': 'Socket Driver'},
        'vehicle': {'id': 22, 'registrationNumber': 'GJ01AB1234'},
      },
    });
    expect(provider.bookingStage, CustomerBookingStage.assigned);
    expect(provider.assignedDriver?['fullName'], 'Socket Driver');
    expect(provider.assignedVehicle?['registrationNumber'], 'GJ01AB1234');
  });
}
