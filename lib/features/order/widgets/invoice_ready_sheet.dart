import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../services/invoice_share.dart';

/// Shown once a PDF is saved ([title], the invoice by default): View it in the
/// app when [onView] is given, or Share it straight from here.
Future<void> showInvoiceReadySheet(
  BuildContext context, {
  String? title,
  VoidCallback? onView,
  required Future<void> Function(Rect? origin) onShare,
}) {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  const minimumSize = Size.fromHeight(46);
  return showMovezoModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        key: const ValueKey('invoice-ready-sheet'),
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          20,
          MovezoLayout.pageHorizontalPadding,
          16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title ?? 'invoice_saved'.tr(),
              textAlign: TextAlign.center,
              style: Fonts.bold(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (onView != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('invoice-ready-view'),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        onView();
                      },
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: Text('invoice_view'.tr()),
                      style: OutlinedButton.styleFrom(
                        minimumSize: minimumSize,
                        foregroundColor: colorsecondary,
                        side: BorderSide(color: colorsecondary),
                        shape: shape,
                        textStyle: Fonts.bold(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Builder(
                    builder: (buttonContext) => FilledButton.icon(
                      key: const ValueKey('invoice-ready-share'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await onShare(shareOriginOf(buttonContext));
                        } catch (_) {
                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('invoice_share_failed'.tr()),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.share_outlined, size: 18),
                      label: Text('invoice_share'.tr()),
                      style: FilledButton.styleFrom(
                        minimumSize: minimumSize,
                        backgroundColor: colorsecondary,
                        foregroundColor: Colors.white,
                        shape: shape,
                        textStyle: Fonts.bold(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
