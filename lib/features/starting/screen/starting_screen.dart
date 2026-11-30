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
  @override
  void initState() {
    super.initState();

    // Timer to hold the screen for 5 seconds before navigating
    _checkLoginStatus();
  }

  Future<void> _checkLoginStatus() async {
    // Show logo for 5 seconds
    await Future.delayed(const Duration(seconds: 5));

    if (!mounted) return;

    final accessToken = await AppPreferences.getAccessToken();
    print('Access Token: $accessToken'); // Debugging line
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
