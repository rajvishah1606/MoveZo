import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/order/model/order_details.dart';
import 'package:movezo/features/order/model/trip_times.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/screens/completed_trip_details_screen.dart';

void main() {
  test('actual pickup/drop times win and are labelled', () {
    final times = TripTimes.fromTrip({
      'scheduledAt': '2026-11-19T10:00:00.000Z',
      'startedAt': '2026-11-19T12:51:41.877Z',
      'completedAt': '2026-11-19T13:30:00.000Z',
      'estimatedArrivalAt': '2026-11-19T13:20:00.000Z',
    });
    expect(times.pickup, DateTime.parse('2026-11-19T12:51:41.877Z').toLocal());
    expect(times.pickupLabelKey, 'trip_time_picked_up');
    expect(times.drop, DateTime.parse('2026-11-19T13:30:00.000Z').toLocal());
    expect(times.dropLabelKey, 'trip_time_delivered');
  });

  test('falls back to scheduled pickup and expected drop', () {
    final times = TripTimes.fromTrip({
      'scheduledAt': '2026-11-20T04:30:00.000Z',
      'startedAt': null,
      'completedAt': null,
      'estimatedArrivalAt': '2026-11-20T05:10:00.000Z',
    });
    expect(times.pickupLabelKey, 'trip_time_scheduled');
    expect(times.dropLabelKey, 'trip_time_expected');
  });

  test('destinationArrivedAt counts as the drop time', () {
    final times = TripTimes.fromTrip({
      'destinationArrivedAt': '2026-11-19T13:25:00.000Z',
    });
    expect(times.dropLabelKey, 'trip_time_delivered');
  });

  test('an assigned trip with no times shows nothing', () {
    final times = TripTimes.fromTrip({
      'status': 'assigned',
      'scheduledAt': null,
      'startedAt': null,
      'completedAt': null,
      'destinationArrivedAt': null,
      'estimatedArrivalAt': null,
    });
    expect(times.pickup, isNull);
    expect(times.drop, isNull);
  });

  test('Order details carries the times and their labels', () {
    final details = OrderDetails.from(
      orderLabel: 'ORD-65',
      statusLabel: 'Completed',
      trip: {
        'data': {
          'startedAt': '2026-11-19T12:51:41.877Z',
          'completedAt': '2026-11-19T13:30:00.000Z',
        },
      },
    );
    expect(details.pickupTime, isNotNull);
    expect(details.pickupTimeLabelKey, 'trip_time_picked_up');
    expect(details.dropTime, isNotNull);
    expect(details.dropTimeLabelKey, 'trip_time_delivered');
  });

  testWidgets('Completed trip details shows pickup and drop times', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: CompletedTripDetailsScreen(
          order: ShipmentOrder(
            tripId: 3,
            id: 'ORD-65',
            driverName: 'suresh patel',
            driverAvatar: '',
            rating: 0,
            totalTrips: 0,
            vehicleInfoKey: '2 Wheeler',
            status: OrderStatus.delivered,
            pickupLocationKey: 'Pickup',
            dropoffLocationKey: 'Drop',
            timestamp: '',
          ),
          details: {
            'pickup': {'address': 'Titanium City Center'},
            'drop': {'address': 'Thaltej Rd'},
            'startedAt': '2026-11-19T12:51:41.877Z',
            'completedAt': '2026-11-19T13:30:00.000Z',
          },
        ),
      ),
    );

    final pickup = tester.widget<Text>(
      find.byKey(const ValueKey('completed-trip-time-pickup')),
    );
    final drop = tester.widget<Text>(
      find.byKey(const ValueKey('completed-trip-time-drop')),
    );
    // Tests run without easy_localization, so `.tr()` returns the key.
    expect(pickup.data, startsWith('trip_time_picked_up · 19 Nov, '));
    expect(drop.data, startsWith('trip_time_delivered · 19 Nov, '));
    expect(tester.takeException(), isNull);
  });
}
