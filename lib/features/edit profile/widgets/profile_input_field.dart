import 'package:movezo/core/constants/color_constant.dart';
import 'package:movezo/core/widgets/movezo_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/common_font.dart';

class ProfileInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData? icon;
  final TextInputType? keyboardType;
  final VoidCallback? onIconTap;
  final bool readOnly;
  final TextCapitalization textCapitalization;

  const ProfileInputField({
    super.key,
    required this.label,
    required this.controller,
    this.icon,
    this.keyboardType,
    this.onIconTap,
    this.readOnly = false,
    this.textCapitalization = TextCapitalization.none,
    this.validator,
    this.inputFormatters,
    this.hintText,
  });

  final String? hintText;

  final FormFieldValidator<String>? validator;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color(0xFFEFEFEF)),
      ),
      child: Row(
        children: [
          Expanded(
            child: MovezoTextField(
              controller: controller,
              keyboardType: keyboardType,
              validator: validator,
              inputFormatters: inputFormatters,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              readOnly: readOnly,
              textCapitalization: textCapitalization,
              style: TextStyle(
                color: colorregulartext,
                fontWeight: FontWeight.w400,
                fontFamily: Fonts.satoshiRegular,
                fontSize: Fonts.sizeRegular,
              ),
              decoration: InputDecoration(
                labelText: label,
                hintText: hintText,
                labelStyle: TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: Color(0xFF4F4F53),
                  fontWeight: FontWeight.w400,
                  fontFamily: Fonts.satoshiRegular,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (icon != null)
            GestureDetector(
              onTap: onIconTap,
              child: Icon(icon, color: Colors.grey.shade400, size: 20),
            ),
        ],
      ),
    );
  }
}
