import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the system share sheet with the invoice PDF.
Future<void> shareInvoicePdf(
  String fileName,
  Uint8List bytes, {
  Rect? origin,
}) => SharePlus.instance.share(
  ShareParams(
    files: [
      XFile.fromData(bytes, mimeType: 'application/pdf', name: '$fileName.pdf'),
    ],
    fileNameOverrides: ['$fileName.pdf'],
    // iPad anchors the share sheet to the tapped control.
    sharePositionOrigin: origin,
  ),
);

/// The on-screen rectangle of [context]'s widget, for [shareInvoicePdf].
Rect? shareOriginOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}
