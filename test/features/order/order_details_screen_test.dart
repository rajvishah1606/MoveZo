import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/widgets/route_timeline.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/order/screens/order_details_screen.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('shows pickup, stop and drop in the route design with the '
      'booked contacts', (tester) async {
    tester.view.physicalSize = const Size(402, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final socket = FindingDriverProvider();
    addTearDown(socket.dispose);
    socket.prepareBooking(
      PricingEstimateResponse.fromApi({
        'data': {
          'estimateId': 'e1',
          'route': {
            'pickup': {'address': 'Pickup street', 'lat': 23, 'lng': 72},
            'drop': {'address': 'Drop street', 'lat': 24, 'lng': 73},
            'stops': [
              {'address': 'Stop street', 'lat': 23.5, 'lng': 72.5},
            ],
          },
          'options': {},
          'vehicles': [],
        },
      }),
      senderName: 'Asha',
      senderPhone: '9000000001',
      receiverName: 'Ravi',
      receiverPhone: '9000000002',
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: socket,
        child: const MaterialApp(
          home: OrderDetailsScreen(orderLabel: '#1', statusLabel: 'Searching'),
        ),
      ),
    );
    await tester.pump();

    final route = find.byType(RouteTimeline);
    expect(route, findsOneWidget);
    for (final text in [
      'Asha · 9000000001',
      'Pickup street',
      'Stop street',
      'Ravi · 9000000002',
      'Drop street',
    ]) {
      expect(
        find.descendant(of: route, matching: find.text(text)),
        findsOneWidget,
      );
    }
    // The contacts are not repeated in their own sections.
    expect(find.text('order_details_sender'), findsNothing);
    expect(find.text('order_details_receiver'), findsNothing);
  });
}
