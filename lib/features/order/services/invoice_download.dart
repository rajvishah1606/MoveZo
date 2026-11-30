import 'dart:async';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../routes/app_navigator.dart';
import '../../livetracking/model/epod_bundle.dart';
import '../../livetracking/provider/epod_invoice_provider.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/trip_invoice.dart';
import '../provider/orders_provider.dart';
import '../screens/trip_invoice_screen.dart';
import '../widgets/invoice_ready_sheet.dart';
import 'invoice_pdf.dart';
import 'invoice_share.dart';

typedef InvoiceSaver = Future<void> Function(String name, Uint8List bytes);

/// The Download Invoice action shared by ePOD and Completed trip, so both give
/// the same file: builds the standard tax invoice from the live trip, its
/// ePOD, the customer's profile and (when verified) GSTIN, saves the PDF and
/// offers View / Share. Completes once saved; throws when that fails.
///
/// [epod] is fetched when the caller has none. [fallbackOrder] and
/// [fallbackDetails] are used only when the trip cannot be refreshed.
Future<void> downloadTripInvoice(
  BuildContext context, {
  required int? tripId,
  ShipmentOrder? fallbackOrder,
  Map<String, dynamic>? fallbackDetails,
  EpodBundle? epod,
  Future<Uint8List> Function(TripInvoice invoice) pdfBuilder =
      buildTripInvoicePdf,
  InvoiceSaver saveFile = _saveToDevice,
}) async {
  T? provider<T>() {
    try {
      return Provider.of<T>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  final orders = provider<OrdersProvider>();
  final profile = provider<ProfileProvider>();

  Map<String, dynamic>? fetched;
  var bundle = epod;
  if (tripId != null) {
    fetched = await orders?.fetchTripDetails(tripId);
    if (bundle == null) {
      final loader = EpodInvoiceProvider();
      await loader.load(tripId);
      bundle = loader.bundle;
      loader.dispose();
    }
  }
  await profile?.fetchProfile();
  if (!context.mounted) return;

  final order = fetched == null
      ? fallbackOrder
      : ShipmentOrder.fromJson(fetched);
  final hasProfile = profile?.hasLoaded ?? false;
  final gstVerified = hasProfile && profile!.isGstinVerified;
  final invoice = TripInvoice.fromTrip(
    fetched ?? fallbackDetails ?? const {},
    fallbackOrderId: order?.id ?? (tripId == null ? 'TRIP' : 'TRIP-$tripId'),
    fallbackTripId: tripId,
    fallbackInvoiceNumber: bundle?.invoiceNumber ?? order?.invoiceNumber,
    fallbackPickup: order?.pickupLocationKey,
    fallbackDrop: order?.dropoffLocationKey,
    fallbackVehicle: order?.vehicleInfoKey,
    fallbackDriver: order?.driverName,
    fallbackTotal:
        bundle?.totalAmount?.toDouble() ??
        double.tryParse(order?.price?.replaceAll(RegExp(r'[^0-9.]'), '') ?? ''),
    customerName: hasProfile ? profile!.fullName : null,
    customerPhone: hasProfile ? profile!.phone : null,
    customerCompany: gstVerified ? profile.gstinCompanyName : null,
    customerGstin: gstVerified ? profile.gstin : null,
  );
  final bytes = await pdfBuilder(invoice);
  await saveFile(invoice.fileName, bytes);
  if (!context.mounted) return;
  // Not awaited: the download is finished once the choices appear.
  unawaited(
    showInvoiceReadySheet(
      context,
      onView: () => AppNavigator.pushRoute(
        context,
        MaterialPageRoute(
          builder: (_) => TripInvoiceScreen.saved(invoice: invoice, pdf: bytes),
        ),
      ),
      onShare: (origin) =>
          shareInvoicePdf(invoice.fileName, bytes, origin: origin),
    ),
  );
}

Future<void> _saveToDevice(String name, Uint8List bytes) async {
  await FileSaver.instance.saveFile(
    name: name,
    bytes: bytes,
    fileExtension: 'pdf',
    mimeType: MimeType.pdf,
  );
}
