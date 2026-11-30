import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/widgets/active_tracking_card.dart';
import 'package:movezo/features/order/widgets/completed_invoice_card.dart';

ShipmentOrder _order({required double rating, required OrderStatus status}) =>
    ShipmentOrder(
      tripId: 3,
      id: 'ORD-65',
      driverName: 'suresh patel',
      driverAvatar: '',
      rating: rating,
      totalTrips: 0,
      vehicleInfoKey: 'Two Wheeler • KA18S0914',
      status: status,
      pickupLocationKey: 'Pickup',
      dropoffLocationKey: 'Drop',
      timestamp: '',
      price: '₹ 131',
    );

void main() {
  Future<void> pump(WidgetTester tester, Widget card) async {
    tester.view.physicalSize = const Size(402, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final previousOnError = FlutterError.onError;
    // Rating visibility only; test fonts overflow real layouts.
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('RenderFlex overflowed')) return;
      previousOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: card)),
      ),
    );
  }

  final star = find.byKey(const ValueKey('order-card-driver-rating'));

  for (final (name, build) in <(String, Widget Function(ShipmentOrder))>[
    ('active', (order) => ActiveTrackingCard(order: order)),
    ('completed', (order) => CompletedInvoiceCard(order: order)),
  ]) {
    final status = name == 'active'
        ? OrderStatus.inTransit
        : OrderStatus.delivered;

    testWidgets('$name card hides ★ 0.0 when the driver has no rating', (
      tester,
    ) async {
      await pump(tester, build(_order(rating: 0, status: status)));
      expect(star, findsNothing);
      expect(find.text('0.0'), findsNothing);
      expect(find.text('suresh patel'), findsOneWidget);
    });

    testWidgets('$name card shows the rating to one decimal', (tester) async {
      await pump(tester, build(_order(rating: 4.567, status: status)));
      expect(star, findsOneWidget);
      expect(find.text('4.6'), findsOneWidget);
    });
  }
}
