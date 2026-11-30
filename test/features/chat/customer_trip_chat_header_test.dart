import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/chat/screens/customer_trip_chat_screen.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  // EasyLocalization is pumped once per file: a second pump in the same file
  // renders before its translations load, so both cases share one test.
  testWidgets('header shows the order ID, else the chat subtitle', (
    tester,
  ) async {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    final orderLabel = ValueNotifier('MZ-1001');
    addTearDown(orderLabel.dispose);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ChangeNotifierProvider<FindingDriverProvider>.value(
          value: provider,
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: ValueListenableBuilder<String>(
                valueListenable: orderLabel,
                builder: (_, label, _) => CustomerTripChatScreen(
                  tripId: 42,
                  driverName: 'Ravi',
                  orderLabel: label,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    String subtitle() => tester
        .widget<Text>(find.byKey(const ValueKey('trip-chat-order-id')))
        .data!;

    expect(subtitle(), 'Order ID: MZ-1001');

    orderLabel.value = '';
    await tester.pumpAndSettle();
    expect(subtitle(), 'Message your driver');
  });
}
