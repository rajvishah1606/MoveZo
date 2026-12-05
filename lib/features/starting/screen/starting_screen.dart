import 'package:movezo/core/widgets/movezo_logo.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/utils/app_logger.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/services/shared_preferences.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../language/screens/language_screen.dart';
import '../../splash/screens/splash_screen.dart';

class StartingScreen extends StatefulWidget {
  const StartingScreen({super.key});

  @override
  State<StartingScreen> createState() => _StartingScreenState();
}

class _StartingScreenState extends State<StartingScreen> {
  @override
  void initState() {
    super.initState();

    _checkLoginStatus();
  }

  /// How long the logo stays at least, while the saved login is read.
  static const Duration _logoTime = Duration(milliseconds: 1200);

  Future<void> _checkLoginStatus() async {
    final results = await Future.wait<String?>([
      AppPreferences.getAccessToken(),
      Future<String?>.delayed(_logoTime),
    ]);
    if (!mounted) return;
    final accessToken = results.first;
    // Debug builds only: a release build never writes the token to the log.
    AppLogger.debug('Access Token: $accessToken');

    if (accessToken != null && accessToken.isNotEmpty) {
      AppNavigator.pushReplacementRoute(
        context,
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    } else {
      // First start: the language is chosen before onboarding and Login,
      // and remembered.
      final chosen = await AppPreferences.isLanguageSelected();
      if (!mounted) return;
      AppNavigator.pushReplacementRoute(
        context,
        MaterialPageRoute(
          builder: (_) =>
              chosen ? const SplashScreen() : const _FirstLanguageScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorWhite, // Matches your onboarding style
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: const MovezoLogo(),
        ),
      ),
    );
  }
}

/// The language choice before onboarding and Login (first start only): the
/// shared language screen with a Continue button that remembers the choice.
class _FirstLanguageScreen extends StatelessWidget {
  const _FirstLanguageScreen();

  @override
  Widget build(BuildContext context) => LanguageScreen(
    onContinue: () async {
      await AppPreferences.setLanguageSelected();
      if (!context.mounted) return;
      AppNavigator.pushReplacementRoute(
        context,
        MaterialPageRoute(builder: (_) => const SplashScreen()),
      );
    },
  );
}
