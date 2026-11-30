/// "+919876543210" → "+91 ******3210": only the last four digits are shown.
/// Empty when there are not enough digits to mask.
String maskPhone(String? phone) {
  final text = phone?.trim() ?? '';
  final digits = text.replaceAll(RegExp(r'\D'), '');
  if (digits.length <= 4) return '';
  final prefix = text.startsWith('+91') && digits.length > 10 ? '+91 ' : '';
  return '$prefix******${digits.substring(digits.length - 4)}';
}
