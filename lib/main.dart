import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:movezo/features/address/provider/recent_address_provider.dart';
import 'package:movezo/features/dashboard/provider/dashboard_provider.dart';
import 'package:movezo/features/drop_location/provider/drop_location_provider.dart';
import 'package:movezo/features/fare%20estimation/provider/fare_estimation_provider.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/home/provider/home_provider.dart';
import 'package:movezo/features/home/provider/vehicle_banner_provider.dart';
import 'package:movezo/features/home_shifting/provider/home_shifting_provider.dart';
import 'package:movezo/features/office_shifting/provider/office_shifting_provider.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';
import 'package:movezo/features/support/provider/support_ticket_provider.dart';
import 'package:movezo/features/otp/provider/otp_provider.dart';
import 'package:movezo/features/profile/provider/profile_provider.dart';
import 'package:movezo/features/registration/provider/registration_provider.dart';
import 'package:movezo/features/vehicle%20selection/provider/vehicle_selection_provider.dart';
import 'package:movezo/core/providers/connectivity_provider.dart';
import 'package:movezo/core/services/push/firebase_push.dart';
import 'package:movezo/core/services/push/push_registration_service.dart';
import 'package:movezo/core/widgets/app_text_scale_lock.dart';
import 'package:movezo/core/widgets/app_system_safe_area.dart';
import 'package:movezo/core/widgets/connectivity_banner.dart';
import 'package:movezo/core/widgets/locale_refresh.dart';
import 'package:movezo/core/widgets/session_scope.dart';
import 'package:movezo/core/constants/common_font.dart';
import 'package:movezo/core/constants/color_constant.dart';
import 'package:movezo/core/constants/layout_constants.dart';
import 'package:movezo/routes/app_pages.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:provider/provider.dart'; // ADDED: Provider package

import 'features/language/provider/language_provider.dart';

// ADDED: Architecture Imports for Login, Signup, and OTP features
import 'features/login/provider/login_provider.dart';

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

final _buttonShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(MovezoLayout.buttonRadius),
);

final _buttonStyle = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(
    Size(64, MovezoLayout.buttonHeight),
  ),
  textStyle: WidgetStatePropertyAll(Fonts.bold()),
  shape: WidgetStatePropertyAll(_buttonShape),
);

/// MoveZo currently ships a light-only Figma design system. Both branches of
/// [ThemeMode.system] deliberately use this theme so a device-wide dark-mode
/// preference cannot inject white foreground text into the app's fixed white
/// cards and `colorbackground` scaffolds.
ThemeData buildMovezoTheme() => ThemeData(
  brightness: Brightness.light,
  fontFamily: Fonts.fontFamily,
  scaffoldBackgroundColor: colorbackground,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Colors.blue,
    brightness: Brightness.light,
  ),
  // Unstyled text, inputs and buttons follow the app-wide scale in [Fonts]:
  // regular and medium copy. Display/headline/title roles keep Material's
  // larger sizes.
  textTheme: const TextTheme(
    bodyLarge: TextStyle(fontSize: Fonts.sizeRegular),
    bodyMedium: TextStyle(fontSize: Fonts.sizeRegular),
    bodySmall: TextStyle(fontSize: Fonts.sizeRegular),
    labelLarge: TextStyle(fontSize: Fonts.sizeRegular),
    labelMedium: TextStyle(fontSize: Fonts.sizeRegular),
    labelSmall: TextStyle(fontSize: Fonts.sizeRegular),
  ),
  // Any plain Material button matches [MovezoButton].
  filledButtonTheme: FilledButtonThemeData(style: _buttonStyle),
  elevatedButtonTheme: ElevatedButtonThemeData(style: _buttonStyle),
  outlinedButtonTheme: OutlinedButtonThemeData(style: _buttonStyle),
  // Text links ("Change", "Retry", "Send again").
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: colorsecondary,
      textStyle: Fonts.bold(),
      shape: _buttonShape,
    ),
  ),
  // Plain three-dot menus match [MovezoMoreButton]'s white card.
  popupMenuTheme: PopupMenuThemeData(
    color: Colors.white,
    surfaceTintColor: Colors.transparent,
    labelTextStyle: WidgetStatePropertyAll(
      Fonts.regular(color: const Color(0xFF1F1F1F)),
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  ),
  snackBarTheme: SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    contentTextStyle: Fonts.regular(color: Colors.white),
    shape: _buttonShape,
  ),
  useMaterial3: true,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The booking forms are designed for portrait only.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await EasyLocalization.ensureInitialized();
  await initializeFirebasePush();
  // Re-registers a signed-in customer's push token on every start (it does
  // nothing when signed out).
  unawaited(PushRegistrationService.instance.register());

  const supported = ['en', 'hi', 'gu'];
  final deviceLocale = ui.PlatformDispatcher.instance.locale;
  final startLocale = supported.contains(deviceLocale.languageCode)
      ? Locale(deviceLocale.languageCode)
      : const Locale('en');

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('hi'), Locale('gu')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: startLocale,
      // Providers live inside the session scope, so signing out discards them.
      child: SessionScope(
        builder: (signedOut) => MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LoginProvider()),
            ChangeNotifierProvider(create: (_) => RegistrationProvider()),
            ChangeNotifierProvider(create: (_) => OtpProvider()),
            ChangeNotifierProvider(create: (_) => DashboardProvider()),
            ChangeNotifierProvider(create: (_) => HomeProvider()),
            ChangeNotifierProvider(create: (_) => VehicleBannerProvider()),
            ChangeNotifierProvider(create: (_) => HomeShiftingProvider()),
            ChangeNotifierProvider(create: (_) => OrdersProvider()),
            ChangeNotifierProvider(create: (_) => SupportTicketProvider()),
            ChangeNotifierProvider(create: (_) => ProfileProvider()),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => AddressProvider()),
            ChangeNotifierProvider(create: (_) => RecentAddressProvider()),
            ChangeNotifierProvider(create: (_) => DropLocationProvider()),
            ChangeNotifierProvider(create: (_) => FareEstimationProvider()),
            ChangeNotifierProvider(create: (_) => VehicleSelectionProvider()),
            ChangeNotifierProvider(create: (_) => FindingDriverProvider()),
            ChangeNotifierProvider(create: (_) => OfficeShiftingProvider()),
            ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
          ],
          child: MyApp(startAtLogin: signedOut),
        ),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.startAtLogin = false});

  /// True once a session has ended: Login becomes the only route.
  final bool startAtLogin;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, child) {
        return MaterialApp(
          navigatorKey: AppNavigator.navigatorKey,
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (context) => 'title'.tr(),
          builder: (context, child) => LocaleRefresh(
            child: AppTextScaleLock(
              child: AppSystemSafeArea(
                child: ConnectivityBanner(
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),

          locale: context.locale,
          supportedLocales: context.supportedLocales,
          localizationsDelegates: context.localizationDelegates,

          theme: buildMovezoTheme(),

          // The current product surfaces are light-only. Supplying the same
          // supported palette here keeps inherited foreground colors legible
          // when the operating system is in dark mode.
          darkTheme: buildMovezoTheme(),

          themeMode: mode,

          // Keep your initial app entry point
          initialRoute: AppPages.initialRoute,
          onGenerateInitialRoutes: startAtLogin
              ? (_) => [
                  MaterialPageRoute<void>(
                    settings: const RouteSettings(name: Routes.login),
                    builder: AppPages.routes[Routes.login]!,
                  ),
                ]
              : null,
          routes: AppPages.routes,
        );
      },
    );
  }
}
