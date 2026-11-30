import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/push/notification_tap_router.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:movezo/routes/app_pages.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late NotificationTapRouter router;
  late int opened;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'session',
    });
    router = NotificationTapRouter();
    opened = 0;
  });

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      navigatorKey: AppNavigator.navigatorKey,
      home: const Text('dashboard'),
      routes: {
        Routes.notifications: (_) {
          return _Page(onCreated: () => opened++);
        },
      },
    ),
  );

  testWidgets('a tap during start-up opens once the dashboard shows', (
    tester,
  ) async {
    await pumpApp(tester);
    await router.open();
    await tester.pumpAndSettle();
    expect(find.text('notifications'), findsNothing);

    router.dashboardShown();
    await tester.pumpAndSettle();
    expect(find.text('notifications'), findsOneWidget);
    expect(opened, 1);
  });

  testWidgets('a second tap reloads the list without stacking it', (
    tester,
  ) async {
    await pumpApp(tester);
    router.dashboardShown();
    await router.open();
    await tester.pumpAndSettle();
    await router.open();
    await tester.pumpAndSettle();
    expect(opened, 2);

    AppNavigator.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('dashboard'), findsOneWidget);
  });

  testWidgets('a tap while signed out is ignored', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);
    await router.open();
    router.dashboardShown();
    await tester.pumpAndSettle();
    expect(find.text('notifications'), findsNothing);
  });

  testWidgets('a waiting tap is dropped when the dashboard closes', (
    tester,
  ) async {
    await pumpApp(tester);
    router.dashboardShown();
    // Tapped, then signed out before the next frame.
    await router.open();
    router.dashboardClosed();
    router.dashboardShown();
    await tester.pumpAndSettle();
    expect(find.text('notifications'), findsNothing);
  });
}

class _Page extends StatefulWidget {
  const _Page({required this.onCreated});

  final VoidCallback onCreated;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  @override
  void initState() {
    super.initState();
    widget.onCreated();
  }

  @override
  Widget build(BuildContext context) => const Text('notifications');
}
