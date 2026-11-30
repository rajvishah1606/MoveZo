import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/common_app_bar.dart';
import 'package:movezo/features/dashboard/provider/dashboard_provider.dart';
import 'package:movezo/features/home_shifting/widgets/home_flow_widgets.dart';
import 'package:movezo/features/office_shifting/widgets/office_flow_widgets.dart';
import 'package:provider/provider.dart';

void main() {
  Future<DashboardProvider> pumpFlowAppBar(
    WidgetTester tester,
    PreferredSizeWidget appBar,
  ) async {
    final dashboardProvider = DashboardProvider()..updateIndex(2);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: dashboardProvider,
        child: MaterialApp(home: const Scaffold(body: Text('Dashboard root'))),
      ),
    );

    final context = tester.element(find.text('Dashboard root'));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(appBar: appBar, body: const Text('Flow')),
      ),
    );
    await tester.pumpAndSettle();
    return dashboardProvider;
  }

  testWidgets('Home Shifting back returns to dashboard Home tab', (
    tester,
  ) async {
    final provider = await pumpFlowAppBar(
      tester,
      const HomeFlowAppBar(title: 'Home Shifting'),
    );

    await tester.tap(find.byType(CommonAppBarButton));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard root'), findsOneWidget);
    expect(find.text('Flow'), findsNothing);
    expect(provider.currentIndex, 0);
  });

  testWidgets('Office Shifting back returns to dashboard Home tab', (
    tester,
  ) async {
    final provider = await pumpFlowAppBar(
      tester,
      const OfficeFlowAppBar(title: 'Office Shifting', exitToHome: true),
    );

    await tester.tap(find.byType(CommonAppBarButton));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard root'), findsOneWidget);
    expect(find.text('Flow'), findsNothing);
    expect(provider.currentIndex, 0);
  });
}
