import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/notification_permission_service.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:movezo/features/dashboard/provider/dashboard_provider.dart';
import 'package:movezo/features/home/provider/home_provider.dart';
import 'package:movezo/features/profile/provider/profile_provider.dart';
import 'package:movezo/features/profile/screens/profile_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends ApiService {
  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'data': <String, dynamic>{},
  };
}

class _FakePermission extends NotificationPermissionService {
  NotificationAccess access = NotificationAccess.blocked;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<NotificationAccess> status() async => access;

  @override
  Future<NotificationAccess> request() async {
    requests++;
    return access;
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

void main() {
  testWidgets('switch follows the phone permission and offers settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    final permission = _FakePermission();
    final previous = NotificationPermissionService.instance;
    NotificationPermissionService.instance = permission;
    addTearDown(() => NotificationPermissionService.instance = previous);
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => DashboardProvider()),
            ChangeNotifierProvider(create: (_) => HomeProvider()),
            ChangeNotifierProvider(
              create: (_) => ProfileProvider(apiService: _FakeApi()),
            ),
            ChangeNotifierProvider(
              create: (_) => AddressProvider(apiService: _FakeApi()),
            ),
          ],
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const ProfileScreen(),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 30 && find.byType(Switch).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();

    bool switchOn() => tester.widget<Switch>(find.byType(Switch)).value;

    // The saved setting is on, but the phone blocks notifications.
    expect(switchOn(), isFalse);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(permission.requests, 1);
    expect(find.text('notifications_blocked_title'.tr()), findsOneWidget);

    await tester.tap(find.text('open_settings'.tr()));
    await tester.pumpAndSettle();
    expect(permission.settingsOpened, 1);

    // Allowed in settings, then back to the app.
    permission.access = NotificationAccess.allowed;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(switchOn(), isTrue);
    expect(tester.takeException(), isNull);
  });
}
