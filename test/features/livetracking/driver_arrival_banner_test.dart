import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/livetracking/widgets/driver_arrival_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  Future<void> pump(WidgetTester tester, Duration elapsed) async {
    final now = DateTime(2026, 11, 25, 12);
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: MaterialApp(
          home: Scaffold(
            body: DriverArrivalBanner(
              arrivedAt: now.subtract(elapsed),
              clock: () => now,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('green with the remaining free wait before 10 minutes', (
    tester,
  ) async {
    await pump(tester, const Duration(minutes: 2));
    expect(find.byKey(const ValueKey('driver-arrived-banner')), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('turns red once the free wait is over', (tester) async {
    await pump(tester, const Duration(minutes: 11));
    expect(find.byKey(const ValueKey('driver-waiting-banner')), findsOneWidget);
    expect(find.byKey(const ValueKey('driver-arrived-timer')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
