import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

/// The `upi://pay` link a UPI app reads from the QR code.
String upiPayLink({
  required String address,
  required String payeeName,
  required double amount,
  required String note,
}) {
  final values = {
    'pa': address,
    'pn': payeeName,
    'am': amount.toStringAsFixed(2),
    'cu': 'INR',
    'tn': note,
  };
  final query = values.entries
      .map(
        (e) =>
            '${e.key}=${Uri.encodeComponent(e.value).replaceAll('%40', '@')}',
      )
      .join('&');
  return 'upi://pay?$query';
}

/// Draws [data] as a black-on-white QR code.
class UpiQrCode extends StatelessWidget {
  const UpiQrCode({required this.data, super.key});

  final String data;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _QrPainter(data));
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data);

  final String data;

  @override
  void paint(Canvas canvas, Size size) {
    final image = QrImage(
      QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    final cell = size.shortestSide / image.moduleCount;
    // Hard edges: anti-aliasing leaves hairlines that hurt scanning.
    final paint = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var row = 0; row < image.moduleCount; row++) {
      for (var column = 0; column < image.moduleCount; column++) {
        if (image.isDark(row, column)) {
          canvas.drawRect(
            Rect.fromLTWH(column * cell, row * cell, cell, cell),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
