import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/finding_driver/widgets/fare_summary_sheet.dart';

VehicleQuote _quote(
  double total, {
  Map<String, dynamic> savings = const {},
  Map<String, dynamic> breakdown = const {},
}) => VehicleQuote.fromJson({
  'estimateId': 'e',
  'vehicleClass': 'three_wheeler',
  'currency': 'INR',
  'total': total,
  'savings': savings,
  'breakdown': breakdown,
});

List<(String, double)> _lines(List<FareLine> lines) => [
  for (final line in lines) (line.labelKey, line.amount),
];

void main() {
  test('lists every non-zero charge and balances taxes & other', () {
    final summary = FareSummary.fromQuote(
      _quote(
        250.63,
        breakdown: {
          'baseFare': 80,
          'distanceFare': 120,
          'fuel': 0,
          'toll': 15,
          'commission': 10,
          'loaderCharge': 0,
          'loaderUnitRate': 300,
          'protectionCharge': 5,
          'returnCredit': 12,
          'discounts': {'smartReturn': 0, 'capacityShare': 0, 'ecoDelivery': 0},
        },
      ),
    );
    expect(_lines(summary.charges), [
      ('fare_line_base', 80),
      ('fare_line_distance', 120),
      ('fare_line_toll', 15),
      ('fare_line_platform', 10),
      ('fare_line_protection', 5),
      ('fare_line_taxes_other', 20.63),
    ]);
    expect(summary.savings, isEmpty);
    expect(summary.tripFare, 250.63);
    expect(summary.netFare, 250.63);
    expect(summary.payable, 251);
  });

  test('itemised discounts become savings lines and trip fare adds them', () {
    final summary = FareSummary.fromQuote(
      _quote(
        180,
        savings: {'withoutSavings': 200, 'youSave': 20},
        breakdown: {
          'baseFare': 100,
          'distanceFare': 100,
          'discounts': {
            'smartReturn': 15,
            'capacityShare': 0,
            'ecoDelivery': 5,
          },
        },
      ),
    );
    expect(_lines(summary.savings), [
      ('fare_discount_smart_return', 15),
      ('fare_discount_eco_delivery', 5),
    ]);
    expect(summary.tripFare, 200);
    expect(_lines(summary.charges), [
      ('fare_line_base', 100),
      ('fare_line_distance', 100),
    ]);
    expect(summary.payable, 180);
  });

  test('un-itemised savings use youSave; no breakdown means no lines', () {
    final summary = FareSummary.fromQuote(
      _quote(90, savings: {'withoutSavings': 110, 'youSave': 20}),
    );
    expect(_lines(summary.savings), [('fare_summary_savings', 20)]);
    expect(summary.charges, isEmpty);
    expect(summary.tripFare, 110);
  });

  testWidgets('View Breakup opens the full Fare Summary and closes it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final quote = _quote(
      100.63,
      breakdown: {'baseFare': 50, 'distanceFare': 40, 'toll': 5},
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showFareSummarySheet(context, quote),
              child: const Text('view'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('view'));
    await tester.pumpAndSettle();

    String value(String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key))).data!;
    // Tests run without easy_localization, so `.tr()` returns the key.
    expect(find.text('fare_summary_title'), findsOneWidget);
    expect(value('fare-summary-fare_line_base'), '₹50');
    expect(value('fare-summary-fare_line_distance'), '₹40');
    expect(value('fare-summary-fare_line_toll'), '₹5');
    expect(value('fare-summary-fare_line_taxes_other'), '₹5.63');
    expect(value('fare-summary-trip-fare'), '₹100.63');
    expect(value('fare-summary-net-fare'), '₹101');
    expect(value('fare-summary-payable'), '₹101');
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('fare-summary-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fare-summary-sheet')), findsNothing);
  });
}
