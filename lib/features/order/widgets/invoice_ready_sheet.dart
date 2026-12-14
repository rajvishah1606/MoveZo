import 'package:movezo/core/widgets/movezo_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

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
                    child: MovezoButton(
                      key: const ValueKey('invoice-ready-view'),
                      label: 'invoice_view'.tr(),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        onView();
                      },
                      outlined: true,
                      icon: const Icon(Icons.visibility_outlined),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Builder(
                    builder: (buttonContext) => MovezoButton(
                      key: const ValueKey('invoice-ready-share'),
                      label: 'invoice_share'.tr(),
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
                      icon: const Icon(Icons.share_outlined),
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
