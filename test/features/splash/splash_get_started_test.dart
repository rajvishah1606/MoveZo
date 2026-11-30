import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/login/provider/login_provider.dart';
import 'package:movezo/features/login/screens/login_screen.dart';
import 'package:movezo/features/splash/provider/splash_provider.dart';
import 'package:movezo/features/splash/screens/splash_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('Next, Next, then Get Started opens Login', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        child: ChangeNotifierProvider(
          create: (_) => LoginProvider(),
          child: const MaterialApp(home: SplashScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.byType(ElevatedButton);
    SplashProvider splash() =>
        Provider.of<SplashProvider>(tester.element(button), listen: false);

    for (final expectedPage in [1, 2]) {
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(splash().currentPage, expectedPage);
    }

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });
}
