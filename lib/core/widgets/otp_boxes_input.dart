import 'package:flutter/material.dart';
import 'package:movezo/core/constants/common_font.dart';
import 'package:flutter/services.dart';

import '../constants/color_constant.dart';

/// Digit boxes driven by ONE invisible text field, as on the Login OTP screen.
///
/// A field per box cannot see Backspace pressed in an empty box (soft
/// keyboards send no key event), so a single field is the reliable way to
/// delete backwards. It also handles typing, paste and OTP autofill.
class OtpBoxesInput extends StatefulWidget {
  const OtpBoxesInput({
    super.key,
    required this.controller,
    this.length = 5,
    this.focusNode,
    this.autofocus = true,
    this.enabled = true,
    this.onChanged,
  });

  final TextEditingController controller;
  final int length;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  @override
  State<OtpBoxesInput> createState() => _OtpBoxesInputState();
}

class _OtpBoxesInputState extends State<OtpBoxesInput> {
  FocusNode? _ownFocus;
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    _focus.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _focus.removeListener(_refresh);
    _ownFocus?.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    final activeBox = text.length.clamp(0, widget.length - 1);
    return Stack(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(widget.length, (index) {
            final active = _focus.hasFocus && activeBox == index;
            return Flexible(
              child: Padding(
                padding: EdgeInsets.only(left: index == 0 ? 0 : 4),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 56),
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active
                        ? colorPrimary.withValues(alpha: 0.08)
                        : colorWhite,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: active ? colorPrimary : Colors.grey.shade300,
                      width: active ? 2 : 1,
                    ),
                  ),
                  child: Text(
                    index < text.length ? text[index] : '',
                    style: const TextStyle(
                      fontSize: Fonts.sizeHeading,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        Positioned.fill(
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            enabled: widget.enabled,
            autofocus: widget.autofocus,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            enableInteractiveSelection: false,
            showCursor: false,
            maxLength: widget.length,
            style: const TextStyle(color: Colors.transparent, fontSize: 1),
            decoration: const InputDecoration(
              counterText: '',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              fillColor: Colors.transparent,
            ),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: widget.onChanged,
          ),
        ),
      ],
    );
  }
}
