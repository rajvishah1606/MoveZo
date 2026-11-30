import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/screens/completed_trip_details_screen.dart';

void main() {
  testWidgets(
    'completed trip details render dynamic API data without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(402, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const order = ShipmentOrder(
        tripId: 81,
        id: 'TRIP-81',
        driverName: 'Mahesh Y.',
        driverAvatar: '',
        rating: 4.8,
        totalTrips: 240,
        vehicleInfoKey: '2 Wheeler',
        status: OrderStatus.delivered,
        pickupLocationKey: 'Ahmedabad Warehouse',
        dropoffLocationKey: 'Mumbai Delivery Hub',
        timestamp: '8/10/2026 • 4:18 PM',
        price: '₹ 1,420',
      );

      int? downloadedTripId;
      await tester.pumpWidget(
        MaterialApp(
          home: CompletedTripDetailsScreen(
            order: order,
            downloadInvoice:
                (
                  context, {
                  required tripId,
                  fallbackOrder,
                  fallbackDetails,
                }) async => downloadedTripId = tripId,
            details: const {
              'driver': {'fullName': 'Mahesh Y.'},
              'vehicle': {
                'vehicleClass': '2 Wheeler',
                'registrationNumber': 'GJ-01-JR-5096',
              },
              'route': {
                'pickup': {
                  'contactName': 'Rajvi Shah',
                  'contactPhone': '9974933705',
                  'address': 'Ahmedabad Warehouse',
                },
                'drop': {
                  'contactName': 'Parthi H.B.K',
                  'contactPhone': '8401388658',
                  'address': 'Mumbai Delivery Hub',
                },
              },
              'pricing': {'total': 1420, 'serviceTax': 0},
            },
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('completed-trip-details-screen')),
        findsOneWidget,
      );
      // Tests run without easy_localization, so `.tr()` returns the key.
      expect(find.text('badge_completed'), findsOneWidget);
      expect(find.text('Mahesh Y.'), findsOneWidget);
      expect(find.text('mail_invoice'), findsNothing);
      expect(
        find.byKey(const ValueKey('completed-trip-download-invoice')),
        findsOneWidget,
      );
      expect(find.text('download_invoice'), findsOneWidget);
      expect(find.text('book_again'), findsOneWidget);
      expect(find.byKey(const ValueKey('completed-trip-epod')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.byKey(const ValueKey('completed-trip-download-invoice')),
      );
      await tester.pumpAndSettle();
      expect(downloadedTripId, order.tripId);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('completed trip details list every intermediate stop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const order = ShipmentOrder(
      tripId: 82,
      id: 'TRIP-82',
      driverName: 'Mahesh Y.',
      driverAvatar: '',
      rating: 4.8,
      totalTrips: 240,
      vehicleInfoKey: '2 Wheeler',
      status: OrderStatus.delivered,
      pickupLocationKey: 'Pickup',
      dropoffLocationKey: 'Drop',
      timestamp: '',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: CompletedTripDetailsScreen(
          order: order,
          details: {
            'route': {
              'pickup': {'address': 'Ahmedabad Warehouse'},
              'stops': [
                {'address': 'Stop Address One', 'contactName': 'Asha'},
                'Stop Address Two',
              ],
              'drop': {'address': 'Mumbai Delivery Hub'},
            },
          },
        ),
      ),
    );

    expect(find.text('Ahmedabad Warehouse'), findsOneWidget);
    expect(find.text('Stop Address One'), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Stop Address Two'), findsOneWidget);
    expect(find.text('Mumbai Delivery Hub'), findsOneWidget);
  });

  testWidgets('cancelled trip shows Cancelled and no invoice or ePOD', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const order = ShipmentOrder(
      tripId: 82,
      id: 'TRIP-82',
      driverName: 'Mahesh Y.',
      driverAvatar: '',
      rating: 4.8,
      totalTrips: 240,
      vehicleInfoKey: '2 Wheeler',
      status: OrderStatus.cancelled,
      pickupLocationKey: 'Ahmedabad Warehouse',
      dropoffLocationKey: 'Mumbai Delivery Hub',
      timestamp: '8/10/2026 • 4:18 PM',
      price: '₹ 1,420',
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: CompletedTripDetailsScreen(order: order, details: {}),
      ),
    );

    expect(find.text('cancelled'), findsOneWidget);
    expect(find.text('badge_completed'), findsNothing);
    expect(
      find.byKey(const ValueKey('completed-trip-download-invoice')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('completed-trip-epod')), findsNothing);
  });
}
