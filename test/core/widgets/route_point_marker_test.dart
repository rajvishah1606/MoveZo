import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/route_point_marker.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/widgets/active_tracking_card.dart';

Color _fill(WidgetTester tester, Finder marker) =>
    ((tester
                .widget<Container>(
                  find.descendant(of: marker, matching: find.byType(Container)),
                )
                .decoration!)
            as BoxDecoration)
        .color!;

void main() {
  testWidgets('pickup is a blue dot, drop red, stop amber', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            RoutePointMarker.pickup(key: ValueKey('p')),
            RoutePointMarker.stop(2, key: ValueKey('s')),
            RoutePointMarker.drop(key: ValueKey('d')),
          ],
        ),
      ),
    );
    expect(
      _fill(tester, find.byKey(const ValueKey('p'))),
      RoutePointMarker.pickupColor,
    );
    expect(
      _fill(tester, find.byKey(const ValueKey('d'))),
      RoutePointMarker.dropColor,
    );
    expect(
      _fill(tester, find.byKey(const ValueKey('s'))),
      RoutePointMarker.stopColor,
    );
    // Dots only: no arrows or numbers.
    expect(find.byType(Icon), findsNothing);
    expect(find.text('2'), findsNothing);
    // A 10 px dot centred in the 24 px slot keeps rows aligned.
    expect(tester.getSize(find.byKey(const ValueKey('p'))), const Size(24, 24));
    expect(
      tester.getSize(
        find.descendant(
          of: find.byKey(const ValueKey('p')),
          matching: find.byType(Container),
        ),
      ),
      const Size(10, 10),
    );
  });

  testWidgets('My Orders active card uses the pickup / stop / drop markers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final previousOnError = FlutterError.onError;
    // Test fonts are wider than real text; overflow is not what this checks.
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('RenderFlex overflowed')) return;
      previousOnError?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ActiveTrackingCard(
              order: ShipmentOrder(
                tripId: 9,
                id: 'TRIP-9',
                driverName: 'Bharat Soni',
                driverAvatar: '',
                rating: 4.5,
                totalTrips: 10,
                vehicleInfoKey: 'Scooter',
                status: OrderStatus.inTransit,
                pickupLocationKey: 'Ganesh Glory 11, Gota',
                dropoffLocationKey: 'Gota bridge, Chandlodiya',
                stopLocations: ['Vastrapur'],
                timestamp: '',
              ),
            ),
          ),
        ),
      ),
    );
    // The vehicle line is shown once, not under the driver name as well.
    expect(find.textContaining('Scooter'), findsOneWidget);
    final markers = tester
        .widgetList<RoutePointMarker>(find.byType(RoutePointMarker))
        .toList();
    expect(markers.map((marker) => marker.color), [
      RoutePointMarker.pickupColor,
      RoutePointMarker.stopColor,
      RoutePointMarker.dropColor,
    ]);
  });
}
