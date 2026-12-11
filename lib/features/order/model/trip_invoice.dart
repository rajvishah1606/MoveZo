import '../../../core/utils/name_format.dart';
import '../../livetracking/model/trip_stop.dart';
import 'trip_fare.dart';
import 'package:movezo/core/utils/vehicle_category.dart';

/// A charge line on the standard trip invoice.
class InvoiceLine {
  const InvoiceLine(
    this.labelKey,
    this.amount, {
    this.labelArg,
    this.sub = false,
  });

  /// Translation key (or a literal such as `CGST`) for the description.
  final String labelKey;

  /// Optional value appended to the label, e.g. the GST rate `18`.
  final String? labelArg;
  final double amount;

  /// Indented breakdown row (CGST / SGST / IGST).
  final bool sub;
}

/// Everything the standard Movezo trip invoice shows, built only from the
/// trip API payload (`GET /trips/{id}`) and the signed-in customer. Values
/// the API does not send stay null and are left off the invoice; nothing is
/// invented (no made-up invoice number or seller GSTIN).
class TripInvoice {
  const TripInvoice({
    required this.orderId,
    this.tripId,
    this.invoiceNumber,
    this.issuedAt,
    this.customerName,
    this.customerPhone,
    this.customerCompany,
    this.customerGstin,
    this.pickupAddress,
    this.pickupContact,
    this.dropAddress,
    this.dropContact,
    this.stops = const [],
    this.startedAt,
    this.completedAt,
    this.vehicle,
    this.registration,
    this.driverName,
    this.distanceKm,
    this.lines = const [],
    this.total,
    this.currency = 'INR',
    this.fareEstimated = false,
    this.paymentMethod,
    this.paymentStatus,
    this.serverPdfUrl,
  });

  final String orderId;
  final int? tripId;
  final String? invoiceNumber;
  final DateTime? issuedAt;
  final String? customerName;
  final String? customerPhone;
  final String? customerCompany;
  final String? customerGstin;
  final String? pickupAddress;
  final String? pickupContact;
  final String? dropAddress;
  final String? dropContact;
  final List<String> stops;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? vehicle;
  final String? registration;
  final String? driverName;
  final double? distanceKm;
  final List<InvoiceLine> lines;
  final double? total;
  final String currency;
  final bool fareEstimated;
  final String? paymentMethod;
  final String? paymentStatus;

  /// Backend-issued invoice PDF (`invoice.pdfUrl` when `available`). When
  /// present, Download saves this official file instead of the app-built one.
  final String? serverPdfUrl;

  /// "Two Wheeler · KA18S0914" (translated category), or null.
  String? get vehicleLabel => _vehicleLabel(english: false);

  /// English version for the English-only invoice PDF.
  String? get englishVehicleLabel => _vehicleLabel(english: true);

  String? _vehicleLabel({required bool english}) {
    final name = vehicleCategoryLabel(vehicle, english: english);
    final parts = [
      name,
      registration,
    ].whereType<String>().where((part) => part.isNotEmpty);
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// File name without extension, e.g. `movezo_invoice_ORD-65`.
  String get fileName => [
    'movezo_invoice',
    if ((invoiceNumber ?? orderId).isNotEmpty)
      (invoiceNumber ?? orderId).replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_'),
  ].join('_');

  factory TripInvoice.fromTrip(
    Map<String, dynamic> source, {
    required String fallbackOrderId,
    int? fallbackTripId,
    String? fallbackInvoiceNumber,
    String? fallbackPickup,
    String? fallbackDrop,
    String? fallbackVehicle,
    String? fallbackDriver,
    double? fallbackTotal,
    String? customerName,
    String? customerPhone,
    String? customerCompany,
    String? customerGstin,
  }) {
    final trip = _root(source);
    final route = _firstMap([trip['route'], trip['routeDetails']]);
    final pickup = _firstMap([
      route['pickup'],
      trip['pickup'],
      trip['pickupLocation'],
    ]);
    final drop = _firstMap([
      route['drop'],
      route['dropoff'],
      trip['drop'],
      trip['dropoff'],
      trip['dropLocation'],
    ]);
    final vehicle = _firstMap([
      trip['vehicle'],
      trip['assignedVehicle'],
      trip['vehicleDetails'],
    ]);
    final driver = _firstMap([
      trip['driver'],
      trip['assignedDriver'],
      trip['driverDetails'],
    ]);
    final invoice = _firstMap([trip['invoice'], trip['gstInvoice']]);
    final payment = _firstMap([trip['payment'], trip['paymentDetails']]);
    final fare = TripFare.fromTrip(trip);

    final lines = <InvoiceLine>[
      if (fare.tripFare != null)
        InvoiceLine('order_details_trip_fare', fare.tripFare!),
      if (fare.movezoFee != null)
        InvoiceLine('order_details_movezo_fee', fare.movezoFee!),
      if (fare.fareWithoutTax != null &&
          (fare.tripFare != null || fare.movezoFee != null))
        InvoiceLine('order_details_fare_without_tax', fare.fareWithoutTax!),
      if (fare.taxAmount != null)
        InvoiceLine(
          fare.taxType ?? 'order_details_tax',
          fare.taxAmount!,
          labelArg: fare.taxRatePercent == null
              ? null
              : _plain(fare.taxRatePercent!),
        ),
      for (final (label, value) in [
        ('CGST', fare.cgst),
        ('SGST', fare.sgst),
        ('IGST', fare.igst),
      ])
        if (value != null && value > 0) InvoiceLine(label, value, sub: true),
    ];

    String? contact(Map<String, dynamic> location, String side) {
      final api = TripContact.fromTrip(trip, side);
      final nested = _firstMap([location['contact'], location['receiver']]);
      final name = _text([
        api.name,
        location['contactName'],
        nested['fullName'],
        nested['name'],
      ]);
      final phone = _text([
        api.phone,
        location['contactPhone'],
        nested['phone'],
      ]);
      if (name == null) return phone;
      return phone == null ? name : '$name · $phone';
    }

    final rawStops = route['stops'] ?? trip['stops'];
    final invoiceAvailable = invoice['available'] != false;

    return TripInvoice(
      orderId:
          _text([trip['bookingReference'], trip['orderNumber']]) ??
          fallbackOrderId,
      tripId: _int(trip['id']) ?? fallbackTripId,
      invoiceNumber: _text([
        if (invoiceAvailable) invoice['invoiceNumber'],
        if (invoiceAvailable) invoice['invoiceNo'],
        fallbackInvoiceNumber,
      ]),
      issuedAt: _date([
        if (invoiceAvailable) invoice['invoiceDate'],
        if (invoiceAvailable) invoice['issuedAt'],
        trip['completedAt'],
        trip['deliveredAt'],
        trip['createdAt'],
      ]),
      customerName: _text([customerName]),
      customerPhone: _text([customerPhone]),
      customerCompany: _text([customerCompany]),
      customerGstin: _text([customerGstin]),
      pickupAddress: _text([
        pickup['address'],
        pickup['formattedAddress'],
        fallbackPickup,
      ]),
      pickupContact: contact(pickup, 'pickup'),
      dropAddress: _text([
        drop['address'],
        drop['formattedAddress'],
        fallbackDrop,
      ]),
      dropContact: contact(drop, 'drop'),
      stops: [
        if (rawStops is List)
          for (final stop in rawStops)
            ?(stop is Map
                ? _text([
                    flatStop(stop)['address'],
                    flatStop(stop)['formattedAddress'],
                  ])
                : _text([stop])),
      ],
      startedAt: _date([trip['startedAt'], trip['pickedUpAt']]),
      completedAt: _date([trip['completedAt'], trip['deliveredAt']]),
      vehicle: _text([
        vehicle['displayName'],
        vehicle['vehicleClass'],
        trip['vehicleClass'],
        fallbackVehicle,
      ]),
      registration: _text([
        vehicle['registrationNumber'],
        vehicle['registrationNo'],
        vehicle['numberPlate'],
      ]),
      driverName: _capitalized(
        _text([driver['fullName'], driver['name'], fallbackDriver]),
      ),
      distanceKm: _number([
        trip['distanceKm'],
        route['distanceKm'],
        route['estimatedDistanceKm'],
      ]),
      lines: lines,
      total:
          fare.total ??
          (invoiceAvailable ? _number([invoice['totalAmount']]) : null) ??
          fallbackTotal,
      currency:
          _text([TripFare.pricingOf(trip)['currency'], invoice['currency']]) ??
          'INR',
      fareEstimated: fare.isEstimated,
      paymentMethod: _text([payment['method'], trip['paymentMethod']]),
      paymentStatus: _text([payment['status'], trip['paymentStatus']]),
      serverPdfUrl: invoiceAvailable ? _text([invoice['pdfUrl']]) : null,
    );
  }

  static String _plain(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  static Map<String, dynamic> _root(Map<String, dynamic> source) {
    for (final key in const ['trip', 'data', 'result', 'order']) {
      final nested = _map(source[key]);
      if (nested.isNotEmpty) return nested;
    }
    return source;
  }

  static Map<String, dynamic> _map(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry(key.toString(), item))
      : const {};

  static String? _capitalized(String? name) =>
      name == null ? null : capitalizeName(name);

  static Map<String, dynamic> _firstMap(List<dynamic> values) {
    for (final value in values) {
      final map = _map(value);
      if (map.isNotEmpty) return map;
    }
    return const {};
  }

  static String? _text(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty && text != '--') return text;
    }
    return null;
  }

  static double? _number(List<dynamic> values) {
    for (final value in values) {
      if (value is num) return value.toDouble();
      if (value is String) {
        final parsed = double.tryParse(
          value.replaceAll(RegExp(r'[^0-9.]'), ''),
        );
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  static int? _int(dynamic value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '');

  static DateTime? _date(List<dynamic> values) {
    for (final value in values) {
      final parsed = DateTime.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed.toLocal();
    }
    return null;
  }
}
