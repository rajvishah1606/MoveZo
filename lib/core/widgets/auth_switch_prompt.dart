import 'package:flutter/material.dart';

import '../constants/color_constant.dart';
import '../constants/common_font.dart';

/// Footer link between Login and Sign up, e.g. "Don't have an account? SignUp".
///
/// The question (up to and including the first "?") is grey and the action
/// after it uses the secondary colour. Text without a "?" is all grey.
class AuthSwitchPrompt extends StatelessWidget {
  const AuthSwitchPrompt({required this.text, required this.onTap, super.key});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final split = text.indexOf('?') + 1;
    final style = TextStyle(
      color: colorDarkGrey,
      fontWeight: FontWeight.w600,
      fontSize: Fonts.sizeBold,
    );
    return GestureDetector(
      onTap: onTap,
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: split > 0 ? text.substring(0, split) : text),
            if (split > 0 && split < text.length)
              TextSpan(
                text: text.substring(split),
                style: style.copyWith(color: colorsecondary),
              ),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
