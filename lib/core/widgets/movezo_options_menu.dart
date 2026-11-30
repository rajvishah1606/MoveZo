import 'package:flutter/material.dart';

import '../constants/common_font.dart';
import 'movezo_bottom_sheet.dart';

/// One row of a three-dot options menu.
class MovezoMenuItem {
  const MovezoMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Red text, e.g. "Cancel shipment".
  final bool destructive;
}

const _rowText = Color(0xFF1F1F1F);
const _destructiveText = Color(0xFFD92D20);

/// Bottom-sheet list behind a screen's three-dot button (P-10). The sheet
/// closes before the tapped item's action runs.
Future<void> showMovezoOptionsMenu(
  BuildContext context, {
  required List<MovezoMenuItem> items,
}) => showMovezoModalBottomSheet<void>(
  context: context,
  builder: (sheetContext) => SafeArea(
    top: false,
    // Rows paint their tap ripple on this transparent Material, not hidden
    // under the sheet's coloured box.
    child: Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFDADADA),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            for (final item in items)
              ListTile(
                leading: Icon(
                  item.icon,
                  color: item.destructive ? _destructiveText : _rowText,
                ),
                title: Text(
                  item.label,
                  style: TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: Fonts.sizeRegular,
                    fontWeight: FontWeight.w500,
                    color: item.destructive ? _destructiveText : _rowText,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  item.onTap();
                },
              ),
          ],
        ),
      ),
    ),
  ),
);
