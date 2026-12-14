import 'package:flutter/material.dart';

import '../constants/common_images.dart';
import 'app_image_icon.dart';

/// The one ✕ of every popup and sheet: a 32 px bordered white square.
class MovezoCloseButton extends StatelessWidget {
  const MovezoCloseButton({required this.onTap, super.key});

  /// Null while the popup is busy and cannot be closed.
  final VoidCallback? onTap;

  static final _radius = BorderRadius.circular(8);

  @override
  Widget build(BuildContext context) => Tooltip(
    message: MaterialLocalizations.of(context).closeButtonTooltip,
    child: Material(
      color: Colors.white,
      borderRadius: _radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: _radius,
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFEDEDED)),
            borderRadius: _radius,
          ),
          child: const AppImageIcon(CommonImages.clear, size: 16),
        ),
      ),
    ),
  );
}
