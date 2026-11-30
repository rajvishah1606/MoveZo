import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/screens/trip_invoice_screen.dart';

/// Trimmed from `GET /api/v2/trips` (trip history, 2026-11-20).
const _trip5 = {
  'id': 5,
  'bookingReference': 'ORD-76',
  'status': 'completed',
  'tripStatus': 'completed',
  'deliveryStatus': 'delivered',
  'uiStatus': 'delivered',
  'pickup': {
    'lat': 23.024004599999998,
    'lng': 72.5413717,
    'address': 'S.M.Compound, Ambawadi, Ahmedabad',
  },
  'drop': {
    'lat': 23.1362912,
    'lng': 72.5426327,
    'address': 'Vaishnodevi Cir, Ahmedabad',
  },
  'vehicle': {
    'id': 4,
    'vehicleClass': 'two_wheeler_petrol',
    'registrationNumber': 'GJ18FN1422',
  },
  'driver': {'id': 18, 'fullName': 'rajat patel', 'phone': '+918141584769'},
  'fareDetails': {
    'available': true,
    'status': 'final',
    'currency': 'INR',
    'tripFare': 172.83,
    'fareWithoutTax': 181.45,
    'movezoFee': 8.62,
    'tax': {'type': 'GST', 'amount': 1.55, 'ratePercent': 18},
    'totalFare': 183,
  },
  'invoice': {
    'available': true,
    'invoiceNumber': 'CRYO/26-27/000005',
    'status': 'issued',
    'pdfUrl': '/api/v2/invoices/5b96f2c3-e63a-4184-8111-07f0b9ba1c81/pdf',
  },
  'startedAt': '2026-11-20T10:16:59.373Z',
  'completedAt': null,
  'destinationArrivedAt': '2026-11-20T10:21:18.232Z',
  'etaMinutes': 0,
};

const _trip3 = {
  'id': 3,
  'bookingReference': 'ORD-65',
  'status': 'in_transit',
  'tripStatus': 'in_transit',
  'uiStatus': 'in_transit',
  'pickup': {'lat': 23.0125684, 'lng': 72.522835, 'address': 'Titanium'},
  'drop': {'lat': 23.0497594, 'lng': 72.51673, 'address': 'Thaltej'},
  'vehicle': {'vehicleClass': 'two_wheeler_scooter'},
  'fareDetails': {'available': true, 'status': 'estimated', 'totalFare': 131},
  'invoice': {'available': false, 'invoiceNumber': null},
  'startedAt': '2026-11-19T14:02:23.565Z',
  'etaMinutes': 0,
};

const _trip1 = {
  'id': 1,
  'bookingReference': 'ORD-43',
  'status': 'at_pickup',
  'tripStatus': 'at_pickup',
  'uiStatus': 'at_pickup',
  'pickup': {'lat': 23.0125684, 'lng': 72.522835, 'address': 'Titanium'},
  'drop': {'lat': 23.019795, 'lng': 72.5294328, 'address': 'Shivranjani'},
  'vehicle': {'vehicleClass': 'lineup_two_wheeler'},
  'fareDetails': {'available': true, 'status': 'estimated', 'totalFare': 340},
  'createdAt': '2026-11-11T11:04:30.001Z',
  'scheduledAt': '2026-11-11T11:04:09.762Z',
};

void main() {
  test('completed trip: delivered, price from fareDetails, invoice no.', () {
    final order = ShipmentOrder.fromJson(Map<String, dynamic>.from(_trip5));
    expect(order.status, OrderStatus.delivered);
    expect(order.id, 'ORD-76');
    expect(order.tripId, 5);
    expect(order.price, '₹183');
    expect(order.invoiceNumber, 'CRYO/26-27/000005');
    // Tests run without easy_localization, so the category key shows.
    expect(order.vehicleInfoKey, 'vehicle_category_two_wheeler • GJ18FN1422');
    // completedAt is null: the drop-arrival time is used, not the start.
    final arrived = DateTime.parse('2026-11-20T10:21:18.232Z').toLocal();
    expect(order.timestamp, startsWith('${arrived.day}/${arrived.month}/'));
    final hour = arrived.hour % 12 == 0 ? 12 : arrived.hour % 12;
    expect(
      order.timestamp,
      contains('$hour:${arrived.minute.toString().padLeft(2, '0')}'),
    );
    expect(order.eta, isNull);
  });

  test('history trips still running are not shown as delivered', () {
    final inTransit = ShipmentOrder.fromJson(Map<String, dynamic>.from(_trip3));
    final atPickup = ShipmentOrder.fromJson(Map<String, dynamic>.from(_trip1));
    expect(inTransit.status, OrderStatus.inTransit);
    expect(inTransit.price, '₹131');
    expect(inTransit.invoiceNumber, isNull);
    expect(atPickup.status, OrderStatus.inTransit);
    expect(atPickup.rawStatus, 'at_pickup');
    expect(atPickup.price, '₹340');
  });

  testWidgets('invoice download fetches the backend PDF with login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final order = ShipmentOrder.fromJson(Map<String, dynamic>.from(_trip5));
    String? fetched;
    Uint8List? saved;
    var builtLocally = false;
    await tester.pumpWidget(
      MaterialApp(
        home: TripInvoiceScreen(
          order: order,
          details: const {'data': _trip5},
          loadServerPdf: (url) async {
            fetched = url;
            return Uint8List.fromList('%PDF-1.7 official'.codeUnits);
          },
          pdfBuilder: (_) async {
            builtLocally = true;
            return Uint8List.fromList('%PDF-1.4 local'.codeUnits);
          },
          saveFile: (_, bytes) async => saved = bytes,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('invoice-download')));
    await tester.pumpAndSettle();

    expect(
      fetched,
      'https://api.movezo.in/api/v2/invoices/'
      '5b96f2c3-e63a-4184-8111-07f0b9ba1c81/pdf',
    );
    expect(String.fromCharCodes(saved!), '%PDF-1.7 official');
    expect(builtLocally, isFalse);
  });
}
