import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/order/model/trip_invoice.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/screens/trip_invoice_screen.dart';
import 'package:movezo/features/order/services/invoice_pdf.dart';

/// Shape of `GET /api/v2/trips/{id}` for a completed trip.
Map<String, dynamic> _trip() => {
  'data': {
    'id': 3,
    'bookingReference': 'ORD-65',
    'status': 'completed',
    'pickup': {'address': 'Titanium City Center, Ahmedabad'},
    'drop': {'address': 'Thaltej Rd, Ahmedabad'},
    'vehicle': {
      'vehicleClass': 'two_wheeler_scooter',
      'registrationNumber': 'KA18S0914',
    },
    'driver': {'fullName': 'suresh patel'},
    'fareDetails': {
      'available': true,
      'status': 'final',
      'currency': 'INR',
      'tripFare': 124.81,
      'fareWithoutTax': 130.06,
      'movezoFee': 5.25,
      'tax': {
        'type': 'GST',
        'amount': 0.94,
        'ratePercent': 18,
        'cgst': 0.47,
        'sgst': 0.47,
        'igst': 0,
      },
      'totalFare': 131,
    },
    'contacts': {
      'pickup': {'available': false},
      'drop': {'available': true, 'name': 'Rajvi Shah', 'phone': '9876543210'},
    },
    'invoice': {'available': false, 'invoiceNumber': null, 'pdfUrl': null},
    'stops': [],
    'completedAt': '2026-11-19T13:30:00.000Z',
  },
};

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('invoice is built from the trip API without invented values', () {
    final invoice = TripInvoice.fromTrip(
      _trip(),
      fallbackOrderId: 'X',
      customerName: 'Rajvi Shah',
      customerPhone: '+919876543210',
    );
    expect(invoice.orderId, 'ORD-65');
    expect(invoice.tripId, 3);
    expect(invoice.invoiceNumber, isNull);
    expect(invoice.serverPdfUrl, isNull);
    expect(invoice.total, 131);
    expect(invoice.dropContact, 'Rajvi Shah · 9876543210');
    expect(invoice.pickupContact, isNull);
    expect(invoice.registration, 'KA18S0914');
    expect(invoice.completedAt, isNotNull);
    expect(invoice.lines.map((line) => (line.labelKey, line.amount)), [
      ('order_details_trip_fare', 124.81),
      ('order_details_movezo_fee', 5.25),
      ('order_details_fare_without_tax', 130.06),
      ('GST', 0.94),
      ('CGST', 0.47),
      ('SGST', 0.47),
    ]);
    expect(invoice.lines[3].labelArg, '18');
    expect(invoice.fileName, 'movezo_invoice_ORD-65');
  });

  test('server-issued invoice number and PDF are used when available', () {
    final trip = _trip();
    (trip['data'] as Map)['invoice'] = {
      'available': true,
      'invoiceNumber': 'INV-2026-0042',
      'pdfUrl': 'invoices/inv-42.pdf',
    };
    final invoice = TripInvoice.fromTrip(trip, fallbackOrderId: 'X');
    expect(invoice.invoiceNumber, 'INV-2026-0042');
    expect(invoice.serverPdfUrl, 'invoices/inv-42.pdf');
    expect(invoice.fileName, 'movezo_invoice_INV-2026-0042');
  });

  test('PDF renders with the bundled ₹ font', () async {
    final bytes = await buildTripInvoicePdf(
      TripInvoice.fromTrip(_trip(), fallbackOrderId: 'X'),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(2000));
  });

  testWidgets('invoice screen shows the invoice and downloads the PDF', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? savedName;
    Uint8List? savedBytes;
    await tester.pumpWidget(
      MaterialApp(
        home: TripInvoiceScreen(
          order: _order,
          details: _trip(),
          pdfBuilder: (_) async => Uint8List.fromList('%PDF-1.4'.codeUnits),
          saveFile: (name, bytes) async {
            savedName = name;
            savedBytes = bytes;
          },
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('invoice-movezo-logo')), findsOneWidget);
    expect(find.textContaining('ORD-65'), findsOneWidget);
    expect(find.text('₹131.00'), findsOneWidget);
    expect(find.text('₹124.81'), findsOneWidget);
    expect(find.text('Rajvi Shah · 9876543210'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('invoice-download')));
    await tester.pumpAndSettle();
    expect(savedName, 'movezo_invoice_ORD-65');
    expect(savedBytes, isNotNull);
    expect(find.byKey(const ValueKey('invoice-saved')), findsOneWidget);
  });
}
