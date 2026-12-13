import 'dart:async';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/vehicle_category.dart';
import '../model/order_details.dart';
import '../widgets/invoice_ready_sheet.dart';
import 'invoice_pdf.dart';
import 'invoice_share.dart';

/// Someone at one end of the shipment.
typedef ConsignmentParty = ({String? name, String? phone, String? address});

/// What the consignment note of a trip says, only from the trip and the
/// booking. Unknown values stay null and are left off; nothing is invented.
class ConsignmentNote {
  const ConsignmentNote({
    required this.orderId,
    required this.consignor,
    required this.consignee,
    this.stops = const [],
    this.date,
    this.goods,
    this.weightKg,
    this.fragile = false,
    this.vehicle,
    this.registration,
    this.driverName,
    this.freight,
    this.paymentStatus,
  });

  /// The trip's own values; the signed-in customer is the consignor when the
  /// booking has no sender.
  factory ConsignmentNote.from(
    OrderDetails details, {
    String? registration,
    String? fallbackSenderName,
    String? fallbackSenderPhone,
    DateTime? bookedAt,
  }) {
    final hasSender = details.senderName != null || details.senderPhone != null;
    return ConsignmentNote(
      orderId: details.orderLabel,
      date: details.pickupTime ?? bookedAt,
      consignor: (
        name: hasSender ? details.senderName : fallbackSenderName,
        phone: hasSender ? details.senderPhone : fallbackSenderPhone,
        address: details.pickupAddress,
      ),
      consignee: (
        name: details.receiverName,
        phone: details.receiverPhone,
        address: details.dropAddress,
      ),
      stops: details.stopAddresses,
      goods: details.goodsType,
      weightKg: details.weightKg,
      fragile: details.fragile ?? false,
      vehicle:
          vehicleCategoryLabel(details.vehicleLabel, english: true) ??
          details.vehicleLabel,
      registration: registration ?? details.registration,
      driverName: details.driverName,
      freight: details.total,
      paymentStatus: details.paymentStatus,
    );
  }

  final String orderId;
  final DateTime? date;
  final ConsignmentParty consignor;
  final ConsignmentParty consignee;
  final List<String> stops;
  final String? goods;
  final double? weightKg;
  final bool fragile;
  final String? vehicle;
  final String? registration;
  final String? driverName;
  final double? freight;
  final String? paymentStatus;

  /// File name without extension, e.g. `movezo_consignment_ORD-65`.
  String get fileName => [
    'movezo_consignment',
    if (orderId.isNotEmpty) orderId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_'),
  ].join('_');
}

/// Builds the note, saves it on the phone and offers Share. Completes once it
/// is saved; throws when that fails.
Future<void> downloadConsignmentNote(
  BuildContext context,
  ConsignmentNote note,
) async {
  final bytes = await buildConsignmentNotePdf(note);
  await FileSaver.instance.saveFile(
    name: note.fileName,
    bytes: bytes,
    fileExtension: 'pdf',
    mimeType: MimeType.pdf,
  );
  if (!context.mounted) return;
  // Not awaited: the download is finished once the choices appear.
  unawaited(
    showInvoiceReadySheet(
      context,
      title: 'consignment_saved'.tr(),
      onShare: (origin) =>
          shareInvoicePdf(note.fileName, bytes, origin: origin),
    ),
  );
}

const _muted = PdfColor.fromInt(0xFF64748B);
const _line = PdfColor.fromInt(0xFFE2E8F0);

/// One A4 page in the invoice's style: who sends what to whom, in which
/// vehicle.
Future<Uint8List> buildConsignmentNotePdf(ConsignmentNote note) async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Helvetica.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Helvetica-Bold.ttf'),
  );
  final logo = pw.MemoryImage(
    (await rootBundle.load('assets/images/movzologo.png')).buffer.asUint8List(),
  );
  final doc = pw.Document(
    title: 'Movezo Consignment Note ${note.orderId}'.trim(),
    author: 'Movezo',
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );

  pw.Widget text(
    String value, {
    double size = 9.5,
    bool strong = false,
    PdfColor color = PdfColors.black,
  }) => pw.Text(
    value,
    style: pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
  );

  pw.Widget box(String title, List<(String, String?)> rows) => pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _line, width: 0.8),
      borderRadius: pw.BorderRadius.circular(4),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        text(title.toUpperCase(), size: 8, strong: true, color: _muted),
        pw.SizedBox(height: 6),
        for (final (label, value) in rows)
          if (value != null && value.trim().isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(width: 78, child: text(label, color: _muted)),
                  pw.Expanded(child: text(value)),
                ],
              ),
            ),
      ],
    ),
  );

  List<(String, String?)> party(ConsignmentParty party) => [
    ('Name', party.name),
    ('Mobile', party.phone),
    ('Address', party.address),
  ];
  String words(String? value) {
    final clean = (value ?? '').replaceAll('_', ' ').trim();
    return clean.isEmpty
        ? ''
        : '${clean[0].toUpperCase()}${clean.substring(1)}';
  }

  final weight = note.weightKg;

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (_) => text(
        'This is a computer-generated document and does not require a signature.',
        size: 7.5,
        color: _muted,
      ),
      build: (_) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Image(logo, height: 34, fit: pw.BoxFit.contain),
            text('CONSIGNMENT NOTE', size: 18, strong: true),
          ],
        ),
        pw.SizedBox(height: 14),
        box('Shipment', [
          ('Order ID', note.orderId),
          ('Date', note.date == null ? null : invoiceDate(note.date!)),
        ]),
        pw.SizedBox(height: 10),
        box('Consignor (pickup)', party(note.consignor)),
        pw.SizedBox(height: 10),
        if (note.stops.isNotEmpty) ...[
          box('Stops', [
            for (final (index, stop) in note.stops.indexed)
              ('Stop ${index + 1}', stop),
          ]),
          pw.SizedBox(height: 10),
        ],
        box('Consignee (drop)', party(note.consignee)),
        pw.SizedBox(height: 10),
        box('Goods', [
          ('Goods type', words(note.goods)),
          (
            'Weight',
            weight == null
                ? null
                : '${weight == weight.roundToDouble() ? weight.toInt() : weight} kg',
          ),
          ('Handling', note.fragile ? 'Fragile items included' : null),
        ]),
        pw.SizedBox(height: 10),
        box('Vehicle & driver', [
          ('Vehicle', note.vehicle),
          ('Number plate', note.registration),
          ('Driver', note.driverName),
        ]),
        pw.SizedBox(height: 10),
        box('Freight', [
          ('Amount', note.freight == null ? null : invoiceMoney(note.freight!)),
          ('Payment', words(note.paymentStatus)),
        ]),
      ],
    ),
  );
  return doc.save();
}
