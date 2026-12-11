import 'package:flutter/material.dart';

import '../../routes/app_navigator.dart';
import '../constants/color_constant.dart';

/// App-standard confirmation dialog (the Logout dialog pattern): white card
/// with 16 px corners, centered bold title and message, then a divider and
/// two equal full-width actions split by a vertical line — a grey cancel on
/// the left and a [colorsecondary] confirm on the right.
///
/// Resolves to `true` only when the confirm action is tapped. The barrier is
/// not dismissible, so the customer always makes an explicit choice. Without
/// a [cancelLabel] it is a notice with the one action.
Future<bool> showMovezoConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? cancelLabel,
  required String confirmLabel,
  Key cancelKey = const ValueKey('movezo-confirm-cancel'),
  Key confirmKey = const ValueKey('movezo-confirm-ok'),
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colorWhite,
        surfaceTintColor: colorWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(message, textAlign: TextAlign.center),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        actionsPadding: EdgeInsets.zero,
        actions: [
          const Divider(height: 1),
          IntrinsicHeight(
            child: Row(
              children: [
                if (cancelLabel != null) ...[
                  _DialogAction(
                    key: cancelKey,
                    label: cancelLabel,
                    color: Colors.grey,
                    onTap: () => AppNavigator.pop(dialogContext, false),
                  ),
                  Container(width: 1, color: Colors.grey.shade300),
                ],
                _DialogAction(
                  key: confirmKey,
                  label: confirmLabel,
                  color: colorsecondary,
                  onTap: () => AppNavigator.pop(dialogContext, true),
                ),
              ],
            ),
          ),
        ],
      ),
    ) ??
    false;

class _DialogAction extends StatelessWidget {
  const _DialogAction({
    required this.label,
    required this.color,
    required this.onTap,
    super.key,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    ),
  );
}
