import 'package:flutter/material.dart';

import '../constants/common_app_bar.dart';
import '../constants/common_font.dart';

/// One row of a three-dot options menu.
class MovezoMenuItem {
  const MovezoMenuItem({
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.key,
  });

  final String label;
  final VoidCallback onTap;

  /// Red text, e.g. "Cancel shipment".
  final bool destructive;
  final Key? key;
}

/// The app bar's "..." button with its small white menu card below it (Figma
/// iPhone 17 - 167 and 168).
class MovezoMoreButton extends StatelessWidget {
  const MovezoMoreButton({required this.items, super.key});

  /// Read when the menu opens, so it always matches the booking's state.
  final List<MovezoMenuItem> Function() items;

  Future<void> _open(BuildContext context) async {
    final button = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final below = button.localToGlobal(
      Offset(0, button.size.height + 8),
      ancestor: overlay,
    );
    final picked = await showMenu<MovezoMenuItem>(
      context: context,
      position: RelativeRect.fromRect(
        below & button.size,
        Offset.zero & overlay.size,
      ),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: const Color(0x40000000),
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      items: [
        for (final item in items())
          PopupMenuItem(
            key: item.key,
            value: item,
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              item.label,
              style: TextStyle(
                fontFamily: Fonts.fontFamily,
                fontSize: Fonts.sizeRegular,
                fontWeight: FontWeight.w500,
                color: item.destructive
                    ? const Color(0xFFD92D20)
                    : const Color(0xFF1F1F1F),
              ),
            ),
          ),
      ],
    );
    picked?.onTap();
  }

  @override
  Widget build(BuildContext context) => CommonAppBarButton.iconData(
    iconData: Icons.more_horiz,
    tooltip: MaterialLocalizations.of(context).showMenuTooltip,
    onTap: () => _open(context),
  );
}
