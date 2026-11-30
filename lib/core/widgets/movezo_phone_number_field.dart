import 'package:flutter/material.dart';
import '../constants/common_font.dart';
import 'package:flutter/services.dart';

import '../constants/color_constant.dart';
import 'movezo_text_field.dart';

/// Shared Indian phone-number row used by authentication screens.
class MovezoPhoneNumberField extends StatelessWidget {
  const MovezoPhoneNumberField({
    required this.controller,
    required this.hintText,
    this.countryCode = '+91',
    this.flag = '🇮🇳',
    this.validator,
    this.autovalidateMode,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final String countryCode;
  final String flag;
  final FormFieldValidator<String>? validator;
  final AutovalidateMode? autovalidateMode;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Container(
        height: 56,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: colorWhite,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(flag, style: const TextStyle(fontSize: 20, height: 1)),
            const SizedBox(width: 8),
            Text(
              countryCode,
              style: const TextStyle(
                fontSize: Fonts.sizeBold,
                height: 1,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Container(
          height: 56,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: colorWhite,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: MovezoTextField(
            controller: controller,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            textAlignVertical: TextAlignVertical.center,
            maxLength: 10,
            validator: validator,
            autovalidateMode: autovalidateMode,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            style: const TextStyle(
              fontSize: Fonts.sizeBold,
              height: 1,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintMaxLines: 1,
              floatingLabelBehavior: FloatingLabelBehavior.never,
              hintStyle: TextStyle(
                color: colorPlaceHolder,
                fontSize: Fonts.sizeRegular,
                height: 1,
                fontWeight: FontWeight.w400,
              ),
              border: InputBorder.none,
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              counterText: '',
            ),
          ),
        ),
      ),
    ],
  );
}
