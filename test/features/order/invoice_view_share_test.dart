import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/order/model/trip_invoice.dart';
import 'package:movezo/features/order/screens/trip_invoice_screen.dart';
import 'package:movezo/features/order/services/invoice_download.dart';
import 'package:movezo/features/order/widgets/invoice_ready_sheet.dart';

void main() {
  testWidgets('a saved invoice offers View and Share', (tester) async {
    var shared = 0;
    var viewed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showInvoiceReadySheet(
                context,
                onView: () => viewed++,
                onShare: (_) async => shared++,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('invoice-ready-share')));
    await tester.pumpAndSettle();
    expect(shared, 1);

    await tester.tap(find.byKey(const ValueKey('invoice-ready-view')));
    await tester.pumpAndSettle();
    expect(viewed, 1);
    expect(find.byKey(const ValueKey('invoice-ready-sheet')), findsNothing);
  });

  testWidgets('Download Invoice saves the PDF and offers View or Share', (
    tester,
  ) async {
    final saved = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => downloadTripInvoice(
                context,
                tripId: null,
                fallbackDetails: const {
                  'fareDetails': {'totalFare': 145},
                },
                pdfBuilder: (_) async => Uint8List(4),
                saveFile: (name, _) async => saved.add(name),
              ),
              child: const Text('download'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('download'));
    await tester.pumpAndSettle();

    expect(saved, ['movezo_invoice_TRIP']);
    expect(find.byKey(const ValueKey('invoice-ready-view')), findsOneWidget);
    expect(find.byKey(const ValueKey('invoice-ready-share')), findsOneWidget);
  });

  testWidgets('the viewed invoice shares the same saved PDF', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final invoice = TripInvoice.fromTrip(const {
      'fareDetails': {'totalFare': 145},
    }, fallbackOrderId: 'ORD-126');
    final pdf = Uint8List.fromList('%PDF-test'.codeUnits);
    final shared = <(String, Uint8List)>[];

    await tester.pumpWidget(
      MaterialApp(
        home: TripInvoiceScreen.saved(
          invoice: invoice,
          pdf: pdf,
          shareFile: (name, bytes) async => shared.add((name, bytes)),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('invoice-share')));
    await tester.pump();

    expect(shared.single.$1, invoice.fileName);
    expect(shared.single.$2, same(pdf));
    expect(tester.takeException(), isNull);
  });
}
