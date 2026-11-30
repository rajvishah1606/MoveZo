import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/providers/connectivity_provider.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:movezo/core/widgets/session_scope.dart';
import 'package:movezo/features/home/provider/home_provider.dart';
import 'package:movezo/features/login/provider/login_provider.dart';
import 'package:movezo/features/login/screens/login_screen.dart';
import 'package:movezo/features/profile/provider/profile_provider.dart';
import 'package:movezo/features/starting/screen/starting_screen.dart';
import 'package:movezo/main.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends ApiService {
  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async => {
    'data': {
      'name': 'First Customer',
      'phone': '+919876543210',
      'email': 'first@example.com',
    },
  };

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async => <String, dynamic>{};
}

class _OnlineConnectivity implements Connectivity {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [
    ConnectivityResult.wifi,
  ];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

void main() {
  testWidgets('logout leaves nothing of the previous customer behind', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'first-access',
      AppPreferences.pickupModeDefaultKey: 'instant',
    });
    await EasyLocalization.ensureInitialized();

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: SessionScope(
          builder: (signedOut) => MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => LoginProvider()),
              ChangeNotifierProvider(create: (_) => HomeProvider()),
              ChangeNotifierProvider(
                create: (_) => ProfileProvider(apiService: _FakeApi()),
              ),
              ChangeNotifierProvider(
                create: (_) =>
                    ConnectivityProvider(connectivity: _OnlineConnectivity()),
              ),
            ],
            child: MyApp(startAtLogin: signedOut),
          ),
        ),
      ),
    );
    // Translations load asynchronously before the first screen appears.
    for (
      var i = 0;
      i < 30 && find.byType(StartingScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    final context = tester.element(find.byType(StartingScreen));
    final profile = context.read<ProfileProvider>();
    final home = context.read<HomeProvider>();
    final navigatorKey = AppNavigator.navigatorKey;
    await profile.fetchProfile();
    home.setPickupLocation(
      address: 'First customer street',
      latitude: 23,
      longitude: 72,
      contactName: 'First Customer',
      contactPhone: '9876543210',
    );
    expect(profile.fullName, 'First Customer');

    await profile.logout(context);
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(StartingScreen), findsNothing);
    expect(AppNavigator.navigatorKey, isNot(navigatorKey));
    expect(AppNavigator.navigatorKey.currentState!.canPop(), isFalse);

    final next = tester.element(find.byType(LoginScreen));
    final nextProfile = next.read<ProfileProvider>();
    final nextHome = next.read<HomeProvider>();
    expect(nextProfile, isNot(same(profile)));
    expect(nextProfile.hasLoaded, isFalse);
    expect(nextProfile.fullName, isEmpty);
    expect(nextProfile.phone, isEmpty);
    expect(nextProfile.email, isEmpty);
    expect(nextHome.pickupLocationController.text, isEmpty);
    expect(nextHome.pickupContactPhone, isEmpty);
    expect(nextHome.hasManualPickupLocation, isFalse);
    expect(await AppPreferences.getAccessToken(), isNull);
    expect(await AppPreferences.getPickupModeDefault(), isNull);
    expect(tester.takeException(), isNull);
  });
}
