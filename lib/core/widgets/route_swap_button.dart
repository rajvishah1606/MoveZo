import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../constants/color_constant.dart';

/// The one Swap control of the app: a raised white circle on the right,
/// between pickup and drop.
///
/// Show it only for a trip without stops ([isShownFor]); with stops the order
/// is changed on Add Stop.
class RouteSwapButton extends StatelessWidget {
  const RouteSwapButton({required this.onTap, super.key});

  /// Null while the trip cannot be changed; the arrows turn grey.
  final VoidCallback? onTap;

  /// The tappable square; the circle drawn in it is [_circle] wide.
  static const double size = 44;
  static const double _circle = 38;

  static bool isShownFor({required int stopCount}) => stopCount == 0;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'trip_swap'.tr(),
    excludeFromSemantics: true,
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: 'trip_swap'.tr(),
      child: GestureDetector(
        // Also takes taps while disabled, so they don't open the box below.
        behavior: HitTestBehavior.opaque,
        onTap: onTap ?? () {},
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: Container(
              width: _circle,
              height: _circle,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFDFE3EE)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x220B39FB),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.swap_vert_rounded,
                size: 21,
                color: onTap == null ? colorPlaceHolder : colorsecondary,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
