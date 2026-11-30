import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/support/widgets/dispute_trip_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await initializeDateFormatting('en');
  });

  testWidgets('shows the live trip: driver, route, status and amount', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final order = ShipmentOrder.fromJson({
      'tripId': 458921,
      'status': 'completed',
      'completedAt': '2026-11-25T10:15:00.000Z',
      'driver': {
        'fullName': 'mahesh y.',
        'rating': 4.8,
        'totalTrips': 240,
        'phone': '+919876543210',
      },
      'vehicle': {'vehicleClass': 'pickup_8ft'},
      'route': {
        'pickup': {'address': 'Ahmedabad Warehouse'},
        'drop': {'address': 'Mumbai Delivery Hub'},
      },
      'fareDetails': {'totalFare': 1207},
    });

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DisputeTripCard(tripId: 458921, order: order),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mahesh Y.'), findsOneWidget);
    expect(find.text('Ahmedabad Warehouse'), findsOneWidget);
    expect(find.text('Mumbai Delivery Hub'), findsOneWidget);
    expect(find.text('₹1,207'), findsOneWidget);
    expect(find.byKey(const ValueKey('order-card-call')), findsNothing);
    expect(find.byKey(const ValueKey('order-card-chat')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
