import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/auth_session_manager.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:movezo/core/widgets/session_scope.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('unauthorized clears session, shows dialog, and opens login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.pickupModeDefaultKey: 'instant',
      AppPreferences.pushNotificationsKey: false,
      AppPreferences.accessTokenKey: 'expired-access',
      AppPreferences.refreshTokenKey: 'expired-refresh',
      AppPreferences.userKey: '{"id":1}',
    });

    await tester.pumpWidget(
      SessionScope(
        builder: (signedOut) => MaterialApp(
          navigatorKey: AppNavigator.navigatorKey,
          home: Scaffold(
            body: Text(signedOut ? 'login-screen' : 'protected-screen'),
          ),
        ),
      ),
    );

    final handling = AuthSessionManager.handleUnauthorized();
    await tester.pumpAndSettle();

    expect(await AppPreferences.getAccessToken(), isNull);
    expect(await AppPreferences.getRefreshToken(), isNull);
    expect(await AppPreferences.getUser(), isNull);
    expect(await AppPreferences.getPickupModeDefault(), isNull);
    expect(await AppPreferences.getPushNotificationsEnabled(), isTrue);
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.text('ok'));
    await tester.pumpAndSettle();
    await handling;

    expect(find.text('login-screen'), findsOneWidget);
    expect(find.text('protected-screen'), findsNothing);
  });
}
