import 'package:flutter/material.dart';
import '../constants/common_font.dart';
import 'package:flutter/services.dart';

import '../constants/color_constant.dart';

/// The single editable text control used across MoveZo.
class MovezoTextField extends StatelessWidget {
  const MovezoTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.textAlign = TextAlign.start,
    this.textAlignVertical,
    this.style,
    this.autofocus = false,
    this.readOnly = false,
    this.enabled,
    this.obscureText = false,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.inputFormatters,
    this.autovalidateMode,
    this.validator,
    this.onChanged,
    this.onTap,
    this.onFieldSubmitted,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final InputDecoration decoration;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final TextAlign textAlign;
  final TextAlignVertical? textAlignVertical;
  final TextStyle? style;
  final bool autofocus;
  final bool readOnly;
  final bool? enabled;
  final bool obscureText;
  final int? maxLength;
  final int? maxLines;
  final int? minLines;
  final List<TextInputFormatter>? inputFormatters;
  final AutovalidateMode? autovalidateMode;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    focusNode: focusNode,
    decoration: decoration.copyWith(
      hintStyle: (decoration.hintStyle ?? const TextStyle()).copyWith(
        color: colorPlaceHolder,
      ),
      errorStyle:
          decoration.errorStyle ??
          TextStyle(
            color: Theme.of(context).colorScheme.error,
            fontSize: Fonts.sizeRegular,
            height: 1.25,
          ),
      errorMaxLines: decoration.errorMaxLines ?? 2,
    ),
    keyboardType: keyboardType,
    textInputAction: textInputAction,
    textCapitalization: textCapitalization,
    textAlign: textAlign,
    textAlignVertical:
        textAlignVertical ??
        (maxLines == 1 ? TextAlignVertical.center : TextAlignVertical.top),
    // Entered values use one readable treatment across every MoveZo form.
    // Preserve caller-specific sizing/height while preventing individual
    // screens from making editable text bold or changing its foreground.
    style: (style ?? DefaultTextStyle.of(context).style).copyWith(
      color: colorregulartext,
      fontWeight: FontWeight.w400,
    ),
    autofocus: autofocus,
    readOnly: readOnly,
    enabled: enabled,
    obscureText: obscureText,
    maxLength: maxLength,
    maxLines: maxLines,
    minLines: minLines,
    inputFormatters: inputFormatters,
    autovalidateMode: autovalidateMode,
    validator: validator,
    onChanged: onChanged,
    onTap: onTap,
    onFieldSubmitted: onFieldSubmitted,
  );
}
