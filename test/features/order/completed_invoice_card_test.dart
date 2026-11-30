import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/order/widgets/completed_invoice_card.dart';
import 'package:movezo/features/profile/provider/profile_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../profile/profile_provider_test.dart' show FakeApiService;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  Future<void> pumpCard(WidgetTester tester, {required bool verified}) async {
    final api = FakeApiService()
      ..getResponse = {
        'data': {
          'name': 'Amit Shah',
          'phone': '+919876543210',
          'gstin': '27AAACM4112A1Z2',
          'gstinVerified': verified,
        },
      };
    final profile = ProfileProvider(apiService: api);
    await profile.fetchProfile();
    final order = ShipmentOrder.fromJson({
      'tripId': 9,
      'status': 'completed',
      'invoiceNumber': 'INV-0042',
      'pickup': 'A',
      'drop': 'B',
    });
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ChangeNotifierProvider<ProfileProvider>.value(
          value: profile,
          child: MaterialApp(
            home: Scaffold(body: CompletedInvoiceCard(order: order)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String line(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const ValueKey('order-invoice-number')))
      .textSpan!
      .toPlainText();

  testWidgets('verified GSTIN shows GST Invoice with the number', (
    tester,
  ) async {
    await pumpCard(tester, verified: true);
    expect(line(tester), contains('gst_invoice'.tr()));
    expect(line(tester), contains('INV-0042'));
  });

  testWidgets('unverified customer sees only the invoice number', (
    tester,
  ) async {
    await pumpCard(tester, verified: false);
    expect(line(tester), isNot(contains('gst_invoice'.tr())));
    expect(line(tester), contains('invoice_no'.tr()));
    expect(line(tester), contains('INV-0042'));
  });
}
