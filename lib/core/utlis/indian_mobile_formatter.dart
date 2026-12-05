import 'package:flutter/services.dart';

/// Drops country codes and trunk zeros from a pasted Indian mobile number,
/// so "+91 098765 43210" becomes "9876543210" in a field that already shows
/// +91. Place it before the digits-only and length formatters, which would
/// otherwise keep the prefix and cut the last digits.
class IndianMobileTextFormatter extends TextInputFormatter {
  const IndianMobileTextFormatter();

  static const int _length = 10;

  /// The formatters of every mobile number field: prefixes dropped, then ten
  /// digits at most.
  static List<TextInputFormatter> get field => [
    const IndianMobileTextFormatter(),
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(_length),
  ];

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Anything added after a complete number is left to the length limit.
    if (oldValue.text.length == _length &&
        newValue.text.startsWith(oldValue.text)) {
      return newValue;
    }
    // Copied contacts carry spaces, dashes, brackets and hidden marks.
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    var local = digits;
    // A prefix goes only while ten digits remain after it, so a mobile number
    // such as 9123456789 keeps its 91. There can be several: "+91 (0) ...".
    while (true) {
      if (local.length > _length && local.startsWith('0')) {
        local = local.substring(1);
      } else if (local.length >= _length + 2 && local.startsWith('91')) {
        local = local.substring(2);
      } else {
        break;
      }
    }
    // Part of a number copied with its country code, such as "+91 98765".
    if (local.length < _length && newValue.text.trimLeft().startsWith('+91')) {
      local = local.substring(2);
    }
    if (local == digits) return newValue;
    return TextEditingValue(
      text: local,
      selection: TextSelection.collapsed(offset: local.length),
    );
  }
}
