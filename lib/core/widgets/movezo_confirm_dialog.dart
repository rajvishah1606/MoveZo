import 'package:flutter/material.dart';

import '../../routes/app_navigator.dart';
import '../constants/common_font.dart';
import 'movezo_button.dart';

/// The app's one alert: centred title and message over the standard buttons,
/// an outlined cancel beside the confirm. Without a [cancelLabel] it is a
/// notice with the one action.
///
/// Resolves to `true` only when the confirm action is tapped. A tap outside
/// closes it only when [barrierDismissible]; the phone's back button does
/// unless [canPop] is false.
Future<bool> showMovezoConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String? cancelLabel,
  required String confirmLabel,
  bool barrierDismissible = false,
  bool canPop = true,
  Key? dialogKey,
  Key cancelKey = const ValueKey('movezo-confirm-cancel'),
  Key confirmKey = const ValueKey('movezo-confirm-ok'),
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (dialogContext) => PopScope(
        canPop: canPop,
        child: MovezoDialog(
          key: dialogKey,
          title: title,
          message: message,
          actions: [
            if (cancelLabel != null)
              MovezoButton(
                key: cancelKey,
                label: cancelLabel,
                outlined: true,
                onPressed: () => AppNavigator.pop(dialogContext, false),
              ),
            MovezoButton(
              key: confirmKey,
              label: confirmLabel,
              onPressed: () => AppNavigator.pop(dialogContext, true),
            ),
          ],
        ),
      ),
    ) ??
    false;

/// The alert's surface. Use [showMovezoConfirmDialog]; build this directly
/// only when an action needs its own state, such as a spinner.
class MovezoDialog extends StatelessWidget {
  const MovezoDialog({
    required this.title,
    required this.actions,
    this.message,
    super.key,
  });

  final String title;
  final String? message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.white,
    insetPadding: const EdgeInsets.symmetric(horizontal: 25, vertical: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: Fonts.fontFamily,
                fontSize: Fonts.sizeTitle,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1F1F1F),
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: Fonts.sizeRegular,
                  height: 1.4,
                  color: Color(0xFF4F4F53),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                for (final (index, action) in actions.indexed) ...[
                  if (index > 0) const SizedBox(width: 10),
                  Expanded(child: action),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
