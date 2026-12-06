import 'package:flutter/services.dart';

/// Date of birth as shown to the customer: `dd/mm/yyyy`.
class DobFormat {
  const DobFormat._();

  /// Reads `d-m-yyyy`, `dd/mm/yyyy`, `yyyy-mm-dd` and ISO date-times (the
  /// server's form). Null when [value] is not a real calendar date.
  static DateTime? parse(String? value) {
    var text = (value ?? '').trim();
    if (text.isEmpty) return null;
    text = text.split('T').first.split(' ').first.replaceAll('/', '-');
    final parts = text.split('-');
    if (parts.length != 3) return null;
    final yearFirst = parts.first.length == 4;
    final year = int.tryParse(yearFirst ? parts[0] : parts[2]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(yearFirst ? parts[2] : parts[0]);
    if (year == null || month == null || day == null) return null;
    if (year < 1000 || month < 1 || month > 12 || day < 1) return null;
    final date = DateTime(year, month, day);
    // Rejects 31/02 and the like (DateTime rolls them into the next month).
    if (date.month != month || date.day != day) return null;
    return date;
  }

  /// `05/12/1990` for [date].
  static String format(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year.toString().padLeft(4, '0')}';

  /// [value] from the server or the old `d-m-yyyy` form as `dd/mm/yyyy`;
  /// unchanged when it cannot be read.
  static String display(String? value) {
    final date = parse(value);
    return date == null ? (value ?? '') : format(date);
  }
}

/// Types a date of birth as `dd/mm/yyyy`: digits only, and the `/` is added
/// automatically after the day and the month. Backspace over a `/` also
/// removes the digit before it.
class DobInputFormatter extends TextInputFormatter {
  const DobInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final oldDigits = oldValue.text.replaceAll(RegExp(r'\D'), '');
    // A deleted "/" leaves the digits unchanged: delete one more.
    if (newValue.text.length < oldValue.text.length &&
        digits == oldDigits &&
        digits.isNotEmpty) {
      digits = digits.substring(0, digits.length - 1);
    }
    if (digits.length > 8) digits = digits.substring(0, 8);
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 2 || i == 4) buffer.write('/');
      buffer.write(digits[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
