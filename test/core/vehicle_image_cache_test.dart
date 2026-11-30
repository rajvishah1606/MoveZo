import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/vehicle_image_cache.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/screens/completed_trip_details_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _url =
    'https://movezo-s3-live.s3.ap-south-1.amazonaws.com/vehicle-types/bike111/primary/eae41eb3-307f-414a-886d-9af5017a6e3b.webp';

const _order = ShipmentOrder(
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
);

const _details = {
  'vehicle': {
    'vehicleClass': 'two_wheeler_scooter',
    'registrationNumber': 'KA18S0914',
  },
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    VehicleImageCache.resetForTest();
  });

  test('remembers artwork per vehicle class and persists it', () async {
    await VehicleImageCache.rememberAll({
      'Two_Wheeler_Scooter': _url,
      'truck_14ft': '',
    });
    expect(VehicleImageCache.urlFor('two_wheeler_scooter'), _url);
    expect(VehicleImageCache.urlFor('truck_14ft'), isEmpty);
    expect(VehicleImageCache.urlFor(null), isEmpty);

    VehicleImageCache.resetForTest();
    expect(VehicleImageCache.urlFor('two_wheeler_scooter'), isEmpty);
    await VehicleImageCache.ensureLoaded();
    expect(VehicleImageCache.urlFor('two_wheeler_scooter'), _url);
  });

  Future<void> pump(WidgetTester tester, Map<String, dynamic> details) =>
      tester.pumpWidget(
        MaterialApp(
          home: CompletedTripDetailsScreen(order: _order, details: details),
        ),
      );

  testWidgets('trip details show no generic vehicle icon', (tester) async {
    await pump(tester, _details);
    await tester.pump();
    expect(find.byIcon(Icons.two_wheeler), findsNothing);
    expect(find.byIcon(Icons.local_shipping_outlined), findsNothing);
    expect(
      find.byKey(const ValueKey('completed-trip-vehicle-image')),
      findsNothing,
    );
  });

  testWidgets('trip details show the remembered vehicle image', (tester) async {
    await VehicleImageCache.rememberAll({'two_wheeler_scooter': _url});
    await pump(tester, _details);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('completed-trip-vehicle-image')),
      findsOneWidget,
    );
    final image = tester.widget<Image>(find.byType(Image).first);
    expect((image.image as NetworkImage).url, _url);
  });

  testWidgets('trip API imageUrl wins over the remembered one', (tester) async {
    await VehicleImageCache.rememberAll({'two_wheeler_scooter': _url});
    await pump(tester, {
      'vehicle': {
        'vehicleClass': 'two_wheeler_scooter',
        'imageUrl': 'vehicle-types/scooter/primary/a.webp',
      },
    });
    await tester.pump();
    final image = tester.widget<Image>(find.byType(Image).first);
    expect(
      (image.image as NetworkImage).url,
      endsWith('vehicle-types/scooter/primary/a.webp'),
    );
  });
}
