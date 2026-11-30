import 'package:movezo/core/constants/color_constant.dart';
import 'package:movezo/core/widgets/movezo_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/common_font.dart';

class AddressInputField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? inputFormatters;

  const AddressInputField({
    super.key,
    required this.label,
    required this.controller,
    this.keyboardType = TextInputType.text,
    this.validator,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color(0xFFEFEFEF), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Color(0xFF4F4F53),
              fontWeight: FontWeight.w400,
              fontFamily: Fonts.satoshiRegular,
              fontSize: Fonts.sizeRegular,
            ),
          ),
          MovezoTextField(
            controller: controller,
            keyboardType: keyboardType,
            validator: validator,
            inputFormatters: inputFormatters,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            style: TextStyle(
              color: colorregulartext,
              fontWeight: FontWeight.w400,
              fontFamily: Fonts.satoshiRegular,
              fontSize: Fonts.sizeRegular,
            ),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.only(top: 5, bottom: 2),
              border: InputBorder.none,
            ),
          ),
        ],
      ),
    );
  }
}
