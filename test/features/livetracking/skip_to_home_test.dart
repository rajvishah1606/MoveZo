import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/dashboard/provider/dashboard_provider.dart';
import 'package:movezo/features/livetracking/screens/epod_invoice_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_operations_screens.dart';
import 'package:movezo/features/rating/provider/trip_rating_provider.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Opens [screen] above a stand-in dashboard that is on its Orders tab.
Future<DashboardProvider> _open(WidgetTester tester, Widget screen) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final dashboard = DashboardProvider()..updateIndex(1);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: dashboard,
      child: MaterialApp(
        navigatorKey: AppNavigator.navigatorKey,
        home: const Scaffold(body: Text('dashboard')),
      ),
    ),
  );
  AppNavigator.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(builder: (_) => screen),
  );
  await tester.pumpAndSettle();
  return dashboard;
}

void main() {
  testWidgets('Skip on ePOD goes to the Home tab', (tester) async {
    final dashboard = await _open(tester, const EpodInvoiceScreen());
    expect(find.text('rate_now'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('epod-skip')));
    await tester.pumpAndSettle();

    expect(find.text('dashboard'), findsOneWidget);
    expect(find.byType(EpodInvoiceScreen), findsNothing);
    expect(dashboard.currentIndex, 0);
  });

  testWidgets('Skip on Rate Trip is usable before rating and goes Home', (
    tester,
  ) async {
    final provider = TripRatingProvider(tripId: null);
    addTearDown(provider.dispose);
    final dashboard = await _open(
      tester,
      OfficeRateTripScreen(provider: provider),
    );
    // No star is chosen, so Submit is disabled; Skip is not.
    expect(provider.canSubmit, isFalse);

    await tester.tap(find.byKey(const ValueKey('rating-skip')));
    await tester.pumpAndSettle();

    expect(find.text('dashboard'), findsOneWidget);
    expect(find.byType(OfficeRateTripScreen), findsNothing);
    expect(dashboard.currentIndex, 0);
  });
}
