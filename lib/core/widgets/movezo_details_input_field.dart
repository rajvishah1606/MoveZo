import 'package:flutter/material.dart';
import '../constants/common_font.dart';
import 'package:flutter/services.dart';

import '../constants/color_constant.dart';
import 'movezo_text_field.dart';

/// Error red for the details field outline, tint and message.
const movezoFieldErrorColor = Color(0xFFE5484D);
const _errorFill = Color(0xFFFFF5F5);
const _fill = Color(0xFFF8FAFC);

/// The input-field treatment established by `FareEstimationScreen`.
///
/// States:
/// * **Empty**: the [label] stays as a small caption and [hint] shows as the
///   placeholder.
/// * **Error**: when [validator] fails (on `Form.validate()`), the box gets a
///   red outline and tint and the message shows *below* the box with an
///   error icon. It re-validates as the user types, so the error clears as
///   soon as the value is fixed.
class MovezoDetailsInputField extends StatelessWidget {
  const MovezoDetailsInputField({
    required this.icon,
    required this.label,
    required this.controller,
    this.hint,
    this.isPhone = false,
    this.maxLines = 1,
    this.minHeight,
    this.readOnly = false,
    this.onTap,
    this.trailing,
    this.validator,
    this.textCapitalization = TextCapitalization.none,
    this.maxLength,
    super.key,
  });

  /// Longest value accepted. A counter is shown for multi-line fields.
  final int? maxLength;

  final String icon;
  final String label;
  final TextEditingController controller;

  /// Placeholder shown while the field is empty.
  final String? hint;
  final bool isPhone;
  final int maxLines;
  final double? minHeight;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? trailing;
  final FormFieldValidator<String>? validator;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    final validate = validator;
    if (validate == null) return _box(null, null);
    return FormField<String>(
      validator: (_) => validate(controller.text),
      builder: (field) {
        final error = field.errorText;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _box(error, (_) {
              if (field.hasError) field.validate();
            }),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.error_outline_rounded,
                          size: 14,
                          color: movezoFieldErrorColor,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          error,
                          style: const TextStyle(
                            color: movezoFieldErrorColor,
                            fontSize: Fonts.sizeRegular,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _box(String? error, ValueChanged<String>? onChanged) {
    final hasError = error != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      constraints: minHeight == null
          ? null
          : BoxConstraints(minHeight: minHeight!),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: hasError ? _errorFill : _fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasError ? movezoFieldErrorColor : Colors.transparent,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Image.asset(icon, height: 20, width: 20),
          const SizedBox(width: 12),
          Expanded(
            child: MovezoTextField(
              controller: controller,
              maxLines: maxLines,
              minLines: 1,
              readOnly: readOnly,
              onTap: onTap,
              onChanged: onChanged,
              textCapitalization: textCapitalization,
              textAlignVertical: TextAlignVertical.center,
              keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
              inputFormatters: isPhone
                  ? [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ]
                  : [
                      if (maxLength != null)
                        LengthLimitingTextInputFormatter(maxLength),
                    ],
              style: const TextStyle(
                fontSize: Fonts.sizeBold,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: label,
                hintText: hint,
                // With a placeholder the label stays a caption so the hint
                // is visible in the empty state.
                floatingLabelBehavior: hint == null
                    ? FloatingLabelBehavior.auto
                    : FloatingLabelBehavior.always,
                alignLabelWithHint: false,
                labelStyle: TextStyle(
                  color: hasError ? movezoFieldErrorColor : colorPlaceHolder,
                  fontSize: Fonts.sizeRegular,
                ),
                floatingLabelStyle: TextStyle(
                  color: hasError ? movezoFieldErrorColor : colorPlaceHolder,
                  fontSize: Fonts.sizeRegular,
                  fontWeight: FontWeight.w500,
                ),
                // MovezoTextField applies the shared placeholder colour.
                hintStyle: const TextStyle(
                  fontSize: Fonts.sizeRegular,
                  fontWeight: FontWeight.w400,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
  }
}
