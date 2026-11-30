import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/color_constant.dart';

/// Reserves OS bars once, above the Navigator, including modal routes.
class AppSystemSafeArea extends StatelessWidget {
  const AppSystemSafeArea({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: colorbackground,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    ),
    child: ColoredBox(
      color: colorbackground,
      child: SafeArea(child: child),
    ),
  );
}
