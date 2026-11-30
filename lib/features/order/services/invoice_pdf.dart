import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../model/trip_invoice.dart';

String invoiceMoney(double value, {String currency = 'INR'}) {
  final symbol = currency.toUpperCase() == 'INR' ? '₹' : '$currency ';
  return intl.NumberFormat.currency(
    locale: 'en_IN',
    symbol: symbol,
    decimalDigits: 2,
  ).format(value);
}

String invoiceDate(DateTime value) =>
    intl.DateFormat('d MMM yyyy, h:mm a', 'en_US').format(value);

const _brand = PdfColor.fromInt(0xFF0B39FB);
const _muted = PdfColor.fromInt(0xFF64748B);
const _line = PdfColor.fromInt(0xFFE2E8F0);
const _panel = PdfColor.fromInt(0xFFF6F8FB);

/// SAC (Services Accounting Code) printed on the invoice lines: road
/// transport services of goods.
const invoiceSacCode = '996511';

/// Indian-system amount in words, e.g. 145.5 → "Rupees One Hundred Forty Five
/// and Fifty Paise Only".
String amountInWords(double value, {String currency = 'INR'}) {
  const ones = [
    '',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];
  const tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];
  String below100(int n) => n < 20
      ? ones[n]
      : '${tens[n ~/ 10]}${n % 10 == 0 ? '' : ' ${ones[n % 10]}'}';
  String below1000(int n) {
    final hundred = n ~/ 100;
    final rest = n % 100;
    return [
      if (hundred > 0) '${ones[hundred]} Hundred',
      if (rest > 0) below100(rest),
    ].join(' ');
  }

  String words(int n) {
    if (n == 0) return 'Zero';
    final parts = <String>[];
    final crore = n ~/ 10000000;
    final lakh = (n ~/ 100000) % 100;
    final thousand = (n ~/ 1000) % 100;
    final rest = n % 1000;
    if (crore > 0) parts.add('${words(crore)} Crore');
    if (lakh > 0) parts.add('${below100(lakh)} Lakh');
    if (thousand > 0) parts.add('${below100(thousand)} Thousand');
    if (rest > 0) parts.add(below1000(rest));
    return parts.join(' ');
  }

  final totalPaise = (value.abs() * 100).round();
  final rupees = totalPaise ~/ 100;
  final paise = totalPaise % 100;
  final unit = currency.toUpperCase() == 'INR' ? 'Rupees' : currency;
  return '$unit ${words(rupees)}'
      '${paise > 0 ? ' and ${below100(paise)} Paise' : ''} Only';
}

/// Builds the standard Movezo tax invoice as an A4 PDF: title and invoice
/// details, billed-by / billed-to, shipment details, a line-item table with
/// SAC, taxable value, tax and amount, the tax summary, the total in words,
/// payment details, declaration and an authorised signatory block.
Future<Uint8List> buildTripInvoicePdf(TripInvoice invoice) async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Helvetica.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Helvetica-Bold.ttf'),
  );
  final logo = pw.MemoryImage(
    (await rootBundle.load('assets/images/movzologo.png')).buffer.asUint8List(),
  );
  final isTax = invoice.customerGstin != null;
  final doc = pw.Document(
    title: 'Movezo Invoice ${invoice.invoiceNumber ?? invoice.orderId}',
    author: 'Movezo',
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );

  pw.Widget text(
    String value, {
    double size = 9,
    bool strong = false,
    PdfColor color = PdfColors.black,
    pw.TextAlign? align,
  }) => pw.Text(
    value,
    textAlign: align,
    style: pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
  );

  pw.Widget heading(String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 5),
    child: text(value.toUpperCase(), size: 8, strong: true, color: _muted),
  );

  pw.Widget field(String label, String? value) => value == null
      ? pw.SizedBox()
      : pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 3),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(width: 70, child: text(label, color: _muted)),
              pw.Expanded(child: text(value)),
            ],
          ),
        );

  pw.Widget box(pw.Widget child, {PdfColor? fill}) => pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(
      color: fill,
      border: pw.Border.all(color: _line, width: 0.8),
      borderRadius: pw.BorderRadius.circular(4),
    ),
    child: child,
  );

  String money(double value) => invoiceMoney(value, currency: invoice.currency);
  String plain(double value) =>
      intl.NumberFormat('#,##0.00', 'en_IN').format(value);

  // Line items: the fare lines are the taxable supplies; the tax lines feed
  // the tax summary.
  InvoiceLine? lineFor(String key) {
    for (final line in invoice.lines) {
      if (line.labelKey == key && !line.sub) return line;
    }
    return null;
  }

  final tripFare = lineFor('order_details_trip_fare');
  final fee = lineFor('order_details_movezo_fee');
  final fareWithoutTax = lineFor('order_details_fare_without_tax');
  final taxLine = invoice.lines
      .where(
        (l) =>
            !l.sub &&
            !const {
              'order_details_trip_fare',
              'order_details_movezo_fee',
              'order_details_fare_without_tax',
            }.contains(l.labelKey),
      )
      .firstOrNull;
  double? sub(String key) => invoice.lines
      .where((l) => l.sub && l.labelKey == key)
      .map((l) => l.amount)
      .firstOrNull;
  final cgst = sub('CGST');
  final sgst = sub('SGST');
  final igst = sub('IGST');
  final taxAmount = taxLine?.amount ?? 0;
  final rate = double.tryParse(taxLine?.labelArg ?? '');
  final taxableTotal =
      fareWithoutTax?.amount ?? ((tripFare?.amount ?? 0) + (fee?.amount ?? 0));

  // Which line the tax belongs to: when the tax equals the rate on the fee
  // alone (the usual Movezo fee GST) only the fee carries it.
  bool near(double a, double b) => (a - b).abs() < 0.02;
  final taxOnFeeOnly =
      rate != null &&
      fee != null &&
      taxAmount > 0 &&
      near(fee.amount * rate / 100, taxAmount) &&
      !near(taxableTotal * rate / 100, taxAmount);
  double rowTax(InvoiceLine? line) {
    if (line == null || taxAmount <= 0) return 0;
    if (taxOnFeeOnly) return identical(line, fee) ? taxAmount : 0;
    return taxableTotal == 0 ? 0 : taxAmount * line.amount / taxableTotal;
  }

  final items = <(String, InvoiceLine)>[
    if (tripFare != null)
      (
        'Goods transport service by road'
            '${invoice.englishVehicleLabel == null ? '' : ' - ${invoice.englishVehicleLabel}'}',
        tripFare,
      ),
    if (fee != null) ('Movezo platform / service fee', fee),
  ];

  pw.Widget cell(
    String value, {
    bool strong = false,
    pw.TextAlign align = pw.TextAlign.left,
    PdfColor color = PdfColors.black,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    child: text(value, strong: strong, align: align, color: color, size: 8.5),
  );

  final taxRateText = rate == null
      ? '-'
      : '${rate == rate.roundToDouble() ? rate.toInt() : rate}%';

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (context) => pw.Column(
        children: [
          pw.Divider(color: _line),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              text(
                'This is a computer-generated invoice and does not require a signature.',
                size: 7.5,
                color: _muted,
              ),
              text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                size: 7.5,
                color: _muted,
              ),
            ],
          ),
        ],
      ),
      build: (context) => [
        // Title row.
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Image(logo, height: 34, fit: pw.BoxFit.contain),
                pw.SizedBox(height: 2),
                text('Logistics & moving services', size: 8, color: _muted),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                text(isTax ? 'TAX INVOICE' : 'INVOICE', size: 18, strong: true),
                pw.SizedBox(height: 2),
                text('Original for Recipient', size: 8, color: _muted),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 14),

        // Invoice details.
        box(
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    field('Invoice No.', invoice.invoiceNumber ?? '-'),
                    field(
                      'Invoice Date',
                      invoice.issuedAt == null
                          ? null
                          : intl.DateFormat(
                              'd MMM yyyy',
                              'en_US',
                            ).format(invoice.issuedAt!),
                    ),
                    field('Order ID', invoice.orderId),
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    field(
                      'Trip ID',
                      invoice.tripId == null ? null : '${invoice.tripId}',
                    ),
                    field(
                      'Service Date',
                      (invoice.completedAt ?? invoice.startedAt) == null
                          ? null
                          : invoiceDate(
                              (invoice.completedAt ?? invoice.startedAt)!,
                            ),
                    ),
                    field('SAC', invoiceSacCode),
                  ],
                ),
              ),
            ],
          ),
          fill: _panel,
        ),
        pw.SizedBox(height: 10),

        // Billed by / billed to.
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: box(
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    heading('Billed by'),
                    text('Movezo', strong: true, size: 10),
                    pw.SizedBox(height: 2),
                    text('Logistics & moving services', color: _muted),
                  ],
                ),
              ),
            ),
            pw.SizedBox(width: 10),
            pw.Expanded(
              child: box(
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    heading('Billed to'),
                    if (invoice.customerCompany != null)
                      text(invoice.customerCompany!, strong: true, size: 10),
                    if (invoice.customerName != null)
                      text(
                        invoice.customerName!,
                        strong: invoice.customerCompany == null,
                        size: invoice.customerCompany == null ? 10 : 9,
                      ),
                    if (invoice.customerPhone != null)
                      text(invoice.customerPhone!),
                    if (invoice.customerGstin != null)
                      text('GSTIN: ${invoice.customerGstin}'),
                  ],
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),

        // Shipment details.
        box(
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              heading('Shipment details'),
              field('Pickup', invoice.pickupAddress ?? '-'),
              field('Contact', invoice.pickupContact),
              for (final (index, stop) in invoice.stops.indexed)
                field('Stop ${index + 1}', stop),
              field('Drop', invoice.dropAddress ?? '-'),
              field('Contact', invoice.dropContact),
              field('Vehicle', invoice.englishVehicleLabel),
              field('Driver', invoice.driverName),
              field(
                'Distance',
                invoice.distanceKm == null
                    ? null
                    : '${invoice.distanceKm!.toStringAsFixed(2)} km',
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 12),

        // Line items.
        pw.Table(
          border: pw.TableBorder.all(color: _line, width: 0.6),
          columnWidths: const {
            0: pw.FixedColumnWidth(24),
            1: pw.FlexColumnWidth(3.4),
            2: pw.FixedColumnWidth(48),
            3: pw.FlexColumnWidth(1.4),
            4: pw.FixedColumnWidth(40),
            5: pw.FlexColumnWidth(1.2),
            6: pw.FlexColumnWidth(1.5),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _panel),
              children: [
                cell('#', strong: true),
                cell('Description of service', strong: true),
                cell('SAC', strong: true),
                cell('Taxable value', strong: true, align: pw.TextAlign.right),
                cell('Tax %', strong: true, align: pw.TextAlign.right),
                cell('Tax', strong: true, align: pw.TextAlign.right),
                cell('Amount', strong: true, align: pw.TextAlign.right),
              ],
            ),
            for (final (index, item) in items.indexed)
              pw.TableRow(
                children: [
                  cell('${index + 1}'),
                  cell(item.$1),
                  cell(invoiceSacCode),
                  cell(plain(item.$2.amount), align: pw.TextAlign.right),
                  cell(
                    rowTax(item.$2) > 0 ? taxRateText : '0%',
                    align: pw.TextAlign.right,
                  ),
                  cell(plain(rowTax(item.$2)), align: pw.TextAlign.right),
                  cell(
                    plain(item.$2.amount + rowTax(item.$2)),
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 10),

        // Tax summary and totals.
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 5,
              child: box(
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    heading('Total in words'),
                    text(
                      invoice.total == null
                          ? '-'
                          : amountInWords(
                              invoice.total!,
                              currency: invoice.currency,
                            ),
                      strong: true,
                    ),
                    if (invoice.paymentMethod != null ||
                        invoice.paymentStatus != null) ...[
                      pw.SizedBox(height: 10),
                      heading('Payment'),
                      field('Method', _titleCase(invoice.paymentMethod)),
                      field('Status', _titleCase(invoice.paymentStatus)),
                    ],
                  ],
                ),
              ),
            ),
            pw.SizedBox(width: 10),
            pw.Expanded(
              flex: 4,
              child: box(
                pw.Column(
                  children: [
                    _totalRow(text, 'Taxable value', plain(taxableTotal)),
                    if (cgst != null) _totalRow(text, 'CGST', plain(cgst)),
                    if (sgst != null) _totalRow(text, 'SGST', plain(sgst)),
                    if (igst != null) _totalRow(text, 'IGST', plain(igst)),
                    if (cgst == null && sgst == null && igst == null)
                      if (taxAmount > 0)
                        _totalRow(text, 'Tax', plain(taxAmount)),
                    pw.Divider(color: _line),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        text('Total', size: 12, strong: true),
                        text(
                          invoice.total == null ? '-' : money(invoice.total!),
                          size: 12,
                          strong: true,
                          color: _brand,
                        ),
                      ],
                    ),
                  ],
                ),
                fill: _panel,
              ),
            ),
          ],
        ),
        if (invoice.fareEstimated)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6),
            child: text(
              'Estimated fare. The final amount is confirmed when the trip '
              'is completed.',
              size: 8,
              color: _muted,
            ),
          ),
        pw.SizedBox(height: 14),

        // Declaration and signatory.
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  heading('Declaration'),
                  text(
                    'We declare that this invoice shows the actual price of the '
                    'services described and that all particulars are true and '
                    'correct.',
                    size: 8,
                    color: _muted,
                  ),
                ],
              ),
            ),
            pw.SizedBox(width: 30),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.SizedBox(height: 28),
                pw.Container(width: 130, height: 0.8, color: PdfColors.black),
                pw.SizedBox(height: 3),
                text('Authorised Signatory', size: 8),
                text('For Movezo', size: 8, color: _muted),
              ],
            ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

pw.Widget _totalRow(
  pw.Widget Function(
    String, {
    double size,
    bool strong,
    PdfColor color,
    pw.TextAlign? align,
  })
  text,
  String label,
  String value,
) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 4),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      text(label, color: _muted),
      text(value),
    ],
  ),
);

String? _titleCase(String? value) {
  if (value == null || value.isEmpty) return value;
  if (value.toLowerCase() == 'upi') return 'UPI';
  return value
      .replaceAll('_', ' ')
      .split(' ')
      .where((word) => word.isNotEmpty)
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');
}
