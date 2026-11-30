import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/order/services/invoice_pdf.dart';

void main() {
  test('amount in words uses the Indian system', () {
    expect(amountInWords(131), 'Rupees One Hundred Thirty One Only');
    expect(
      amountInWords(145.5),
      'Rupees One Hundred Forty Five and Fifty Paise Only',
    );
    expect(
      amountInWords(1234567.89),
      'Rupees Twelve Lakh Thirty Four Thousand Five Hundred Sixty Seven '
      'and Eighty Nine Paise Only',
    );
    expect(amountInWords(0), 'Rupees Zero Only');
    expect(amountInWords(20000000), 'Rupees Two Crore Only');
  });
}
