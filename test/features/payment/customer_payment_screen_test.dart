import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/payment/screens/customer_payment_screen.dart';
import 'package:movezo/features/payment/widgets/upi_qr_code.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('payment.collected closes the pay sheet and opens the ePOD '
      'screen target', (tester) async {
    final socket = FindingDriverProvider();
    addTearDown(socket.dispose);
    const order = ShipmentOrder(
      tripId: 190,
      id: 'TRIP-190',
      driverName: 'Test Driver',
      driverAvatar: '',
      rating: 0,
      totalTrips: 0,
      vehicleInfoKey: 'pickup',
      status: OrderStatus.delivered,
      pickupLocationKey: 'Pickup',
      dropoffLocationKey: 'Drop',
      timestamp: '',
      price: '₹ 1,207',
    );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: socket,
        child: const MaterialApp(
          home: CustomerPaymentScreen(tripId: 190, order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('customer-payment-pay-now')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payment-paid-in-cash')), findsOneWidget);

    // Another trip's payment changes nothing.
    socket.handleServerEvent('payment.collected', {'tripId': 5});
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payment-paid-in-cash')), findsOneWidget);

    socket.handleServerEvent('payment.collected', {'tripId': 190});
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('payment-paid-in-cash')), findsNothing);
    expect(find.text('payment_received'), findsWidgets);
    // The ePOD cannot load in a test, so the screen stays without Pay Now.
    expect(
      find.byKey(const ValueKey('customer-payment-pay-now')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('customer-payment-view-epod')),
      findsOneWidget,
    );
  });

  testWidgets('shows final total and no Razorpay selector', (tester) async {
    final socket = FindingDriverProvider();
    addTearDown(socket.dispose);
    const order = ShipmentOrder(
      tripId: 190,
      id: 'TRIP-190',
      driverName: 'Test Driver',
      driverAvatar: '',
      rating: 0,
      totalTrips: 0,
      vehicleInfoKey: 'pickup',
      status: OrderStatus.delivered,
      pickupLocationKey: 'Pickup',
      dropoffLocationKey: 'Drop',
      timestamp: '',
      price: '₹ 1,207',
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: socket,
        child: const MaterialApp(
          home: CustomerPaymentScreen(tripId: 190, order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('₹1,207'), findsWidgets);
    expect(
      find.byKey(const ValueKey('customer-payment-pay-now')),
      findsOneWidget,
    );
    expect(find.text('Razorpay'), findsNothing);
    expect(find.text('razorpay'), findsNothing);
  });

  testWidgets('shows fare details from completed trip API without estimate', (
    tester,
  ) async {
    final socket = FindingDriverProvider();
    addTearDown(socket.dispose);
    const order = ShipmentOrder(
      tripId: 5,
      id: 'ORD-82',
      driverName: 'Rajvi Shah',
      driverAvatar: '',
      rating: 0,
      totalTrips: 0,
      vehicleInfoKey: 'bike • MH01AB1232',
      status: OrderStatus.delivered,
      pickupLocationKey: 'Pickup',
      dropoffLocationKey: 'Drop',
      timestamp: '',
      raw: {
        'pricing': {
          'fareBreakdown': {
            'baseFare': 1250,
            'fuelCharge': 180,
            'tollCharge': 120,
            'platformFee': 45,
            'gstAmount': 85,
            'discounts': {'smartReturnDiscount': 260},
          },
          'payableAmount': 1420,
        },
      },
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: socket,
        child: const MaterialApp(
          home: CustomerPaymentScreen(tripId: 5, order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('₹1,420'), findsWidgets);
    expect(find.text('₹1,250'), findsOneWidget);
    expect(find.text('₹180'), findsOneWidget);
    expect(find.text('₹120'), findsOneWidget);
    expect(find.text('₹45'), findsOneWidget);
    expect(find.text('₹85'), findsOneWidget);
    expect(find.text('-₹260'), findsOneWidget);
  });

  testWidgets('final trip fare overrides retained booking estimate', (
    tester,
  ) async {
    final socket = FindingDriverProvider();
    addTearDown(socket.dispose);
    socket.prepareBooking(
      PricingEstimateResponse.fromApi({
        'data': {
          'estimateId': 'estimate-543',
          'route': {
            'pickup': {'address': 'Pickup', 'lat': 23.01, 'lng': 72.50},
            'drop': {'address': 'Drop', 'lat': 23.02, 'lng': 72.51},
          },
          'options': {},
          'vehicles': [
            {
              'vehicleClass': 'pickup_8ft',
              'selected': true,
              'total': 543,
              'breakdown': {'baseFare': 290, 'distanceFare': 165.60},
            },
          ],
        },
      }),
    );
    const order = ShipmentOrder(
      tripId: 8,
      id: 'ORD-90',
      driverName: 'Rajat Patel',
      driverAvatar: '',
      rating: 0,
      totalTrips: 0,
      vehicleInfoKey: 'pickup',
      status: OrderStatus.delivered,
      pickupLocationKey: 'Pickup',
      dropoffLocationKey: 'Drop',
      timestamp: '',
      raw: {
        'fareDetails': {
          'status': 'final',
          'tripFare': 113.74,
          'fareWithoutTax': 118.20,
          'movezoFee': 4.46,
          'tax': {'amount': 0.80, 'ratePercent': 18},
          'totalFare': 119,
        },
      },
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: socket,
        child: const MaterialApp(
          home: CustomerPaymentScreen(tripId: 8, order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('₹119'), findsWidgets);
    expect(find.text('₹113.74'), findsOneWidget);
    expect(find.text('₹4.46'), findsOneWidget);
    expect(find.text('₹0.80'), findsOneWidget);
    expect(find.text('₹543'), findsNothing);
    expect(find.text('Trip Fare'), findsOneWidget);
    expect(find.text('Movezo Fee'), findsOneWidget);
  });

  testWidgets('Pay Now opens the completed sheet with cash and UPI actions', (
    tester,
  ) async {
    final socket = FindingDriverProvider();
    addTearDown(socket.dispose);
    const order = ShipmentOrder(
      tripId: 190,
      id: 'TRIP-190',
      driverName: 'Test Driver',
      driverAvatar: '',
      rating: 0,
      totalTrips: 0,
      vehicleInfoKey: 'pickup',
      status: OrderStatus.delivered,
      pickupLocationKey: 'Pickup',
      dropoffLocationKey: 'Drop',
      timestamp: '',
      price: '₹ 1,207',
    );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: socket,
        child: const MaterialApp(
          home: CustomerPaymentScreen(tripId: 190, order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('customer-payment-pay-now')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('payment-paid-in-cash')), findsOneWidget);
    expect(find.byKey(const ValueKey('payment-pay-via-upi')), findsOneWidget);
  });

  for (final upiId in [null, 'driver@upi']) {
    testWidgets('Pay via UPI opens the sheet (UPI ID: $upiId)', (tester) async {
      final socket = FindingDriverProvider();
      addTearDown(socket.dispose);
      final order = ShipmentOrder(
        tripId: 23,
        id: 'ORD-126',
        driverName: 'Test Driver',
        driverAvatar: '',
        rating: 0,
        totalTrips: 0,
        vehicleInfoKey: 'bike',
        status: OrderStatus.delivered,
        pickupLocationKey: 'Pickup',
        dropoffLocationKey: 'Drop',
        timestamp: '',
        price: '₹ 129',
        raw: {
          'driver': {'id': 18, 'upiId': upiId},
        },
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: socket,
          child: MaterialApp(
            home: CustomerPaymentScreen(tripId: 23, order: order),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('customer-payment-pay-now')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('payment-pay-via-upi')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('upi-sheet-close')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('upi-sheet-qr')),
        upiId == null ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  test('UPI link carries the payee, amount and note', () {
    expect(
      upiPayLink(
        address: 'driver@upi',
        payeeName: 'Rajat Patel',
        amount: 129,
        note: 'Movezo trip 23 payment',
      ),
      'upi://pay?pa=driver@upi&pn=Rajat%20Patel&am=129.00&cu=INR'
      '&tn=Movezo%20trip%2023%20payment',
    );
  });
}
