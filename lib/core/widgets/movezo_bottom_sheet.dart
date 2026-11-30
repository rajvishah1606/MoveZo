import 'package:flutter/material.dart';

import '../constants/color_constant.dart';

/// Modal surface using the same upward shadow as fixed action bars.
Future<T?> showMovezoModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  Color? backgroundColor,
  ShapeBorder? shape,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: isScrollControlled,
  backgroundColor: Colors.transparent,
  elevation: 0,
  builder: (context) => Container(
    // Material 3 sheets loosely constrain their child, so short content
    // would otherwise shrink the sheet to a narrow centred card.
    width: double.infinity,
    decoration: ShapeDecoration(
      color: backgroundColor ?? Colors.white,
      shape:
          shape ??
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
      shadows: movezoBottomSurfaceShadows,
    ),
    child: builder(context),
  ),
);
