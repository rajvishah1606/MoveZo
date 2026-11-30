import 'package:flutter/widgets.dart';

/// Keeps MoveZo typography at its designed scale and weight regardless of the
/// device's system font-size and bold-text settings while preserving all other
/// MediaQuery values.
class AppTextScaleLock extends StatelessWidget {
  const AppTextScaleLock({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.noScaling, boldText: false),
    child: child,
  );
}
