import 'package:movezo/core/widgets/movezo_logo.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/services/shared_preferences.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../splash/screens/splash_screen.dart';

class StartingScreen extends StatefulWidget {
  const StartingScreen({super.key});

  @override
  State<StartingScreen> createState() => _StartingScreenState();
}

class _StartingScreenState extends State<StartingScreen> {
  /// Was a fixed 5 s; the logo now shows only as long as this minimum.
  static const Duration _minimumLogoTime = Duration(milliseconds: 1200);

  @override
  void initState() {
    super.initState();

    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    // Read the session while the logo shows, then wait only for whatever is
    // left of a short minimum so the logo does not just flash.
    final shownSince = DateTime.now();
    final accessToken = await AppPreferences.getAccessToken();
    final left = _minimumLogoTime - DateTime.now().difference(shownSince);
    if (left > Duration.zero) await Future.delayed(left);

    if (!mounted) return;

    if (accessToken != null && accessToken.isNotEmpty) {
      AppNavigator.pushReplacementRoute(
        context,
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
      );
    } else {
      AppNavigator.pushReplacementRoute(
        context,
        MaterialPageRoute(builder: (_) => const SplashScreen()),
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
