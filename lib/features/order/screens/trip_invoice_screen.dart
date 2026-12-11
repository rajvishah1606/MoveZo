import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/common_images.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utils/image_url_resolver.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/trip_invoice.dart';
import '../provider/orders_provider.dart';
import '../services/invoice_pdf.dart';
import '../services/invoice_share.dart';
import '../../../core/services/api_service.dart';

const _muted = Color(0xFF64748B);
const _border = Color(0xFFE2E8F0);
const _panel = Color(0xFFF6F8FB);

/// Shows the standard Movezo trip invoice built from the trip API, and lets
/// the customer download it as a PDF. When the backend has issued its own
/// invoice PDF (`invoice.pdfUrl`), that official file is downloaded instead.
class TripInvoiceScreen extends StatefulWidget {
  const TripInvoiceScreen({
    required ShipmentOrder this.order,
    this.details,
    this.pdfBuilder = buildTripInvoicePdf,
    this.saveFile,
    this.loadServerPdf,
    this.shareFile,
    super.key,
  }) : savedInvoice = null,
       savedPdf = null;

  /// Views an invoice that is already built (ePOD → View): it is shown as is,
  /// and Share / Download use exactly [savedPdf].
  const TripInvoiceScreen.saved({
    required TripInvoice invoice,
    required Uint8List pdf,
    this.saveFile,
    this.shareFile,
    super.key,
  }) : savedInvoice = invoice,
       savedPdf = pdf,
       order = null,
       details = null,
       pdfBuilder = buildTripInvoicePdf,
       loadServerPdf = null;

  /// Null only for [TripInvoiceScreen.saved].
  final ShipmentOrder? order;
  final TripInvoice? savedInvoice;
  final Uint8List? savedPdf;

  /// Overridable for tests.
  final Future<void> Function(String name, Uint8List bytes)? shareFile;

  /// Trip payload already loaded by the caller; refreshed on open.
  final Map<String, dynamic>? details;

  /// Overridable for tests.
  final Future<Uint8List> Function(TripInvoice invoice) pdfBuilder;
  final Future<void> Function(String name, Uint8List bytes)? saveFile;

  /// Fetches the backend invoice PDF (authenticated); overridable in tests.
  final Future<Uint8List> Function(String url)? loadServerPdf;

  @override
  State<TripInvoiceScreen> createState() => _TripInvoiceScreenState();
}

class _TripInvoiceScreenState extends State<TripInvoiceScreen> {
  Map<String, dynamic>? _trip;
  bool _loading = false;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    if (widget.savedInvoice != null) return;
    _trip = widget.details ?? widget.order!.raw;
    final tripId = widget.order!.tripId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ProfileProvider.ensureLoaded(context);
      if (tripId != null) _refresh(tripId);
    });
  }

  Future<void> _refresh(int tripId) async {
    OrdersProvider orders;
    try {
      orders = context.read<OrdersProvider>();
    } on ProviderNotFoundException {
      return;
    }
    setState(() => _loading = true);
    final details = await orders.fetchTripDetails(tripId);
    if (!mounted) return;
    setState(() {
      _trip = details ?? _trip;
      _loading = false;
    });
  }

  TripInvoice _invoice(BuildContext context) {
    final saved = widget.savedInvoice;
    if (saved != null) return saved;
    ProfileProvider? profile;
    try {
      profile = context.watch<ProfileProvider>();
    } on ProviderNotFoundException {
      profile = null;
    }
    final hasLoaded = profile?.hasLoaded ?? false;
    final gstVerified = hasLoaded && profile!.isGstinVerified;
    final order = widget.order!;
    return TripInvoice.fromTrip(
      _trip ?? const {},
      fallbackOrderId: order.id,
      fallbackTripId: order.tripId,
      fallbackInvoiceNumber: order.invoiceNumber,
      fallbackPickup: order.pickupLocationKey,
      fallbackDrop: order.dropoffLocationKey,
      fallbackVehicle: order.vehicleInfoKey,
      fallbackDriver: order.driverName,
      fallbackTotal: double.tryParse(
        order.price?.replaceAll(RegExp(r'[^0-9.]'), '') ?? '',
      ),
      customerName: hasLoaded ? profile!.fullName : null,
      customerPhone: hasLoaded ? profile!.phone : null,
      customerCompany: gstVerified ? profile.gstinCompanyName : null,
      customerGstin: gstVerified ? profile.gstin : null,
    );
  }

  /// The backend invoice (`invoice.pdfUrl`, e.g. `/api/v2/invoices/{id}/pdf`,
  /// which needs the customer's login) when it returns a real PDF, else the
  /// app-built standard invoice.
  Future<Uint8List> _pdfBytes(TripInvoice invoice) async {
    final saved = widget.savedPdf;
    if (saved != null) return saved;
    final url = invoice.serverPdfUrl;
    if (url != null) {
      try {
        final resolved = ImageUrlResolver.resolve(url);
        final load =
            widget.loadServerPdf ??
            (String link) => ApiService().getBytes(link, requiresAuth: true);
        final bytes = await load(resolved).timeout(const Duration(seconds: 20));
        final isPdf =
            bytes.length > 4 && String.fromCharCodes(bytes.take(4)) == '%PDF';
        if (isPdf) return bytes;
      } catch (_) {
        // Fall back to the app-built invoice below.
      }
    }
    return widget.pdfBuilder(invoice);
  }

  /// Shares [ready], or builds the PDF first.
  Future<void> _share(TripInvoice invoice, [Uint8List? ready]) async {
    final messenger = ScaffoldMessenger.of(context);
    final origin = shareOriginOf(context);
    try {
      final bytes = ready ?? await _pdfBytes(invoice);
      final share = widget.shareFile;
      if (share != null) {
        await share(invoice.fileName, bytes);
      } else {
        await shareInvoicePdf(invoice.fileName, bytes, origin: origin);
      }
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red.shade700,
            content: Text('invoice_share_failed'.tr()),
          ),
        );
    }
  }

  Future<void> _download(TripInvoice invoice) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await _pdfBytes(invoice);
      final save = widget.saveFile;
      if (save != null) {
        await save(invoice.fileName, bytes);
      } else {
        await FileSaver.instance.saveFile(
          name: invoice.fileName,
          bytes: bytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
      }
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const ValueKey('invoice-saved'),
            behavior: SnackBarBehavior.floating,
            content: Text('invoice_saved'.tr()),
            action: SnackBarAction(
              label: 'invoice_share'.tr(),
              onPressed: () => _share(invoice, bytes),
            ),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red.shade700,
            content: Text('invoice_download_failed'.tr()),
          ),
        );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoice = _invoice(context);
    return Scaffold(
      key: const ValueKey('trip-invoice-screen'),
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: 'invoice_title',
        actionWidget: CommonAppBarButton.iconData(
          key: const ValueKey('invoice-share'),
          iconData: Icons.share_outlined,
          tooltip: 'invoice_share'.tr(),
          onTap: () {
            if (!_loading) _share(invoice);
          },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          8,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        children: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          _InvoiceDocument(invoice: invoice),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: movezoBottomSurfaceDecoration,
        padding: const EdgeInsets.symmetric(
          horizontal: MovezoLayout.pageHorizontalPadding,
          vertical: 14,
        ),
        child: SafeArea(
          top: false,
          child: FilledButton.icon(
            key: const ValueKey('invoice-download'),
            onPressed: _downloading || _loading
                ? null
                : () => _download(invoice),
            icon: _downloading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download_rounded),
            label: Text('download_invoice'.tr()),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: colorsecondary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontFamily: Fonts.fontFamily,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// On-screen version of the same invoice the PDF contains.
class _InvoiceDocument extends StatelessWidget {
  const _InvoiceDocument({required this.invoice});

  final TripInvoice invoice;

  String _money(double value) =>
      invoiceMoney(value, currency: invoice.currency);

  String _date(DateTime value) =>
      DateFormat('d MMM yyyy, h:mm a').format(value);

  String _lineLabel(InvoiceLine line) {
    final base = line.labelKey.contains('_')
        ? line.labelKey.tr()
        : line.labelKey;
    return line.labelArg == null ? base : '$base (${line.labelArg}%)';
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = invoice.vehicleLabel;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    image: true,
                    label: 'Movezo',
                    child: Image.asset(
                      CommonImages.movzologo,
                      key: const ValueKey('invoice-movezo-logo'),
                      height: 36,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      (invoice.customerGstin == null
                              ? 'invoice_title'
                              : 'gst_invoice')
                          .tr()
                          .toUpperCase(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (invoice.invoiceNumber != null)
                      _meta('${'invoice_no'.tr()} ${invoice.invoiceNumber}'),
                    if (invoice.orderId.isNotEmpty)
                      _meta('${'invoice_order_id'.tr()}: ${invoice.orderId}'),
                    if (invoice.issuedAt != null)
                      _meta(_date(invoice.issuedAt!)),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 28, color: _border),
          _heading('invoice_bill_to'.tr()),
          if (invoice.customerCompany != null)
            _value(invoice.customerCompany!, strong: true),
          if (invoice.customerName != null)
            _value(
              invoice.customerName!,
              strong: invoice.customerCompany == null,
            ),
          if (invoice.customerPhone != null) _value(invoice.customerPhone!),
          if (invoice.customerGstin != null)
            _value('${'gstin'.tr()}: ${invoice.customerGstin}'),
          const SizedBox(height: 14),
          _heading('invoice_trip'.tr()),
          _field('order_details_vehicle'.tr(), vehicle),
          _field('driver_label'.tr(), invoice.driverName),
          _field(
            'invoice_completed'.tr(),
            invoice.completedAt == null ? null : _date(invoice.completedAt!),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _field('recent_pickup'.tr(), invoice.pickupAddress ?? '--'),
                _field('invoice_contact'.tr(), invoice.pickupContact),
                for (final (index, stop) in invoice.stops.indexed)
                  _field('${'stop'.tr()} ${index + 1}', stop),
                _field('recent_drop'.tr(), invoice.dropAddress ?? '--'),
                _field('invoice_contact'.tr(), invoice.dropContact),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _heading('invoice_charges'.tr()),
          // Every charge line (CGST / SGST / IGST too) shares one label column
          // and one right-aligned amount column.
          for (final line in invoice.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _lineLabel(line),
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _money(line.amount),
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 13,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 20, color: _border),
          Row(
            children: [
              Expanded(
                child: Text(
                  'total_fare'.tr(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                invoice.total == null ? '--' : _money(invoice.total!),
                key: const ValueKey('invoice-total'),
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: colorsecondary,
                ),
              ),
            ],
          ),
          if (invoice.fareEstimated)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'order_details_fare_estimated'.tr(),
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'invoice_footer'.tr(),
            style: const TextStyle(fontSize: 11, color: _muted),
          ),
        ],
      ),
    );
  }

  Widget _meta(String value) => Text(
    value,
    textAlign: TextAlign.end,
    style: const TextStyle(fontSize: 12, color: _muted),
  );

  Widget _heading(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      value.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: _muted,
        letterSpacing: 0.4,
      ),
    ),
  );

  Widget _value(String value, {bool strong = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Text(
      value,
      style: TextStyle(
        fontSize: 13,
        fontWeight: strong ? FontWeight.w800 : FontWeight.w400,
      ),
    ),
  );

  Widget _field(String label, String? value) => value == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 84,
                child: Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ),
              Expanded(
                child: Text(value, style: const TextStyle(fontSize: 13)),
              ),
            ],
          ),
        );
}
