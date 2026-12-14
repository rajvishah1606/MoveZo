import 'package:flutter/material.dart';

import '../constants/color_constant.dart';
import '../constants/common_font.dart';
import '../constants/layout_constants.dart';

/// The app's one action button: blue gradient, or white with a border when
/// [outlined]. Every screen and popup uses it, so height, corners and label
/// size are always the same. It fills the width it is given; a long label
/// shrinks to stay on one line.
class MovezoButton extends StatelessWidget {
  const MovezoButton({
    required this.label,
    required this.onPressed,
    this.outlined = false,
    this.compact = false,
    this.loading = false,
    this.color,
    this.borderColor,
    this.icon,
    this.trailingIcon,
    super.key,
  });

  final String label;

  /// Null greys the button out and ignores taps.
  final VoidCallback? onPressed;
  final bool outlined;

  /// The smaller button used inside cards.
  final bool compact;

  /// Shows a spinner in place of the label and ignores taps.
  final bool loading;

  /// Replaces the brand blue, e.g. red for SOS: the fill, or the label and
  /// border of an [outlined] button.
  final Color? color;

  /// The border of an [outlined] button, when it differs from the label.
  final Color? borderColor;
  final Widget? icon;
  final IconData? trailingIcon;

  static const _disabledFill = Color(0xFFC7CBD6);
  static const _disabledText = Color(0xFF9CA3AF);

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null && !loading;
    final foreground = !outlined
        ? Colors.white
        : disabled
        ? _disabledText
        : color ?? colorsecondary;
    final radius = BorderRadius.circular(MovezoLayout.buttonRadius);
    return Semantics(
      button: true,
      enabled: onPressed != null && !loading,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: compact
              ? MovezoLayout.compactButtonHeight
              : MovezoLayout.buttonHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            color: outlined
                ? Colors.white
                : disabled
                ? _disabledFill
                : color,
            gradient: outlined || disabled || color != null
                ? null
                : primaryGradient,
            border: outlined
                ? Border.all(
                    color: disabled
                        ? _disabledFill
                        : borderColor ?? color ?? colorsecondary,
                  )
                : null,
            borderRadius: radius,
          ),
          child: InkWell(
            onTap: loading ? null : onPressed,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                child: loading
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: foreground,
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _content(foreground),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(Color foreground) => IconTheme(
    data: IconThemeData(color: foreground, size: 18),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: 8)],
        Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontFamily: Fonts.fontFamily,
            fontSize: compact ? Fonts.sizeRegular : Fonts.sizeBold,
            fontWeight: FontWeight.w700,
            color: foreground,
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 8),
          Icon(trailingIcon),
        ],
      ],
    ),
  );
}
