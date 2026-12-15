import '../../home/model/booking_route.dart';
import '../../../core/utils/name_format.dart';
import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../finding_driver/widgets/fare_summary_sheet.dart';
import '../../livetracking/model/trip_stop.dart';
import '../rebook/rebook_details.dart';
import 'destination_change.dart';
import 'trip_fare.dart';
import 'trip_times.dart';

/// Everything the P-12 Order details page shows for a running order. Trip
/// API values win; the pricing estimate kept from booking and the customer
/// socket fill what the trip payload leaves out. Missing values stay null so
/// the page can say "Not available" instead of inventing data.
class OrderDetails {
  const OrderDetails({
    required this.orderLabel,
    required this.statusLabel,
    this.pickupAddress,
    this.dropAddress,
    this.stopAddresses = const [],
    this.stopContacts = const [],
    this.pickupTime,
    this.pickupTimeLabelKey,
    this.dropTime,
    this.dropTimeLabelKey,
    this.goodsType,
    this.weightKg,
    this.fragile,
    this.loaderCount,
    this.photoUrls = const [],
    this.senderName,
    this.senderPhone,
    this.receiverName,
    this.receiverPhone,
    this.vehicleLabel,
    this.registration,
    this.driverName,
    this.driverPhone,
    this.apiFare = const TripFare(),
    this.destinationChanges = const [],
    this.estimateFare,
    this.baseFare,
    this.distanceFare,
    this.loaderCharge,
    this.insurance,
    this.discount,
    this.total,
    this.paymentMethod,
    this.paymentStatus,
  });

  final String orderLabel;
  final String statusLabel;
  final String? pickupAddress;
  final String? dropAddress;

  /// Ordered intermediate stop addresses between pickup and the final drop.
  final List<String> stopAddresses;

  /// Each stop's own receiver, in the order of [stopAddresses].
  final List<({String? name, String? phone})> stopContacts;
  final DateTime? pickupTime;

  /// `trip_time_picked_up` / `trip_time_scheduled` (see [TripTimes]).
  final String? pickupTimeLabelKey;
  final DateTime? dropTime;

  /// `trip_time_delivered` / `trip_time_expected` (see [TripTimes]).
  final String? dropTimeLabelKey;
  final String? goodsType;
  final double? weightKg;
  final bool? fragile;

  /// Loaders booked; 0 when none were asked for.
  final int? loaderCount;
  final List<String> photoUrls;

  /// Pickup contact: `contacts.pickup` from the trip API, else the sender
  /// entered while booking.
  final String? senderName;
  final String? senderPhone;
  final String? receiverName;
  final String? receiverPhone;
  final String? vehicleLabel;
  final String? registration;
  final String? driverName;
  final String? driverPhone;

  /// Fare straight from the trip API's `fareDetails` (trip fare, Movezo fee,
  /// fare without tax, GST, total). When [TripFare.hasAny] the page shows
  /// these rows instead of the estimate breakdown.
  final TripFare apiFare;

  /// Mid-trip destination changes, oldest first.
  final List<DestinationChange> destinationChanges;

  /// Itemised fare from the booking's pricing estimate (every charge, the
  /// savings and the net fare, always adding up). Used while the trip has no
  /// `fareDetails` yet, e.g. when searching for a driver.
  final FareSummary? estimateFare;
  final double? baseFare;
  final double? distanceFare;
  final double? loaderCharge;
  final double? insurance;
  final double? discount;
  final double? total;
  final String? paymentMethod;
  final String? paymentStatus;

  factory OrderDetails.from({
    required String orderLabel,
    required String statusLabel,
    Map<String, dynamic>? trip,
    PricingEstimateResponse? estimate,
    Map<String, dynamic>? assignedDriver,
    Map<String, dynamic>? assignedVehicle,
    String? socketPaymentStatus,
    String? bookingVehicleClass,
    String? bookingVehicleName,
    String? bookingSenderName,
    String? bookingSenderPhone,
    String? bookingReceiverName,
    String? bookingReceiverPhone,
    List<PricingPoint> bookingStops = const [],
    // See `loadBookedShipment`: used last, for what nothing else knows.
    List<Map<String, dynamic>> booked = const [],
  }) {
    final root = _root(trip ?? const {});
    final kept = [
      for (final source in booked.map(_root)) ...[
        source,
        _map(source['shipment']),
        _map(source['goods']),
        _map(source['options']),
      ],
    ];
    List<dynamic> fromBooking(String key) => [
      for (final source in kept) source[key],
    ];
    final bookedRoute = booked.isEmpty ? null : RebookDetails.from(booked);
    final knownStops = bookingStops.isNotEmpty
        ? bookingStops
        : bookedRoute?.stops ?? const <PricingPoint>[];
    final route = _firstMap([root['route'], root['routeDetails']]);
    final pickup = _firstMap([
      route['pickup'],
      root['pickup'],
      root['pickupLocation'],
    ]);
    final drop = _firstMap([
      route['drop'],
      route['dropoff'],
      root['drop'],
      root['dropoff'],
      root['dropLocation'],
    ]);
    final shipment = _firstMap([root['shipment'], root['load'], root['goods']]);
    final receiver = _firstMap([
      root['receiver'],
      shipment['receiver'],
      drop['contact'],
      drop['receiver'],
    ]);
    final driver = _firstMap([
      root['driver'],
      root['assignedDriver'],
      root['driverDetails'],
      assignedDriver,
    ]);
    final vehicle = _firstMap([
      root['vehicle'],
      root['assignedVehicle'],
      root['vehicleDetails'],
      assignedVehicle,
    ]);
    final pricing = _firstMap([
      root['pricing'],
      root['fare'],
      root['fareDetails'],
      root['fareBreakdown'],
    ]);
    final payment = _firstMap([root['payment'], root['paymentDetails']]);
    final apiFare = TripFare.fromTrip(root);
    final times = TripTimes.fromTrip(root);
    // Before the trip exists, a scheduled booking still has its pickup time.
    final estimateSchedule = times.pickup == null
        ? estimate?.route.scheduledAt
        : null;
    final senderContact = TripContact.fromTrip(root, 'pickup');
    final receiverContact = TripContact.fromTrip(root, 'drop');

    final vehicleClass = _text([
      vehicle['vehicleClass'],
      root['vehicleClass'],
      bookingVehicleClass,
      ...fromBooking('vehicleClass'),
    ]);
    final quote = _quoteFor(estimate, vehicleClass);
    final breakdown = quote?.breakdown;
    final discounts = breakdown?.discounts;
    final estimateDiscount = discounts == null
        ? null
        : discounts.smartReturn +
              discounts.capacityShare +
              discounts.ecoDelivery;

    return OrderDetails(
      orderLabel: orderLabel,
      statusLabel: statusLabel,
      destinationChanges: DestinationChange.listFrom(
        root['destinationChanges'],
      ),
      pickupAddress: _text([
        pickup['address'],
        pickup['formattedAddress'],
        estimate?.route.pickup.address,
      ]),
      dropAddress: _text([
        drop['address'],
        drop['formattedAddress'],
        estimate?.route.drop.address,
      ]),
      stopAddresses: _stopAddresses(
        route['stops'] ?? root['stops'],
        estimate?.route.stops,
      ),
      stopContacts: _stopContacts(route['stops'] ?? root['stops'], knownStops),
      pickupTime: times.pickup ?? estimateSchedule,
      pickupTimeLabelKey:
          times.pickupLabelKey ??
          (estimateSchedule == null ? null : 'trip_time_scheduled'),
      dropTime: times.drop,
      dropTimeLabelKey: times.dropLabelKey,
      goodsType: _text([
        shipment['goodsType'],
        root['goodsType'],
        // `POST /loads` payloads keep it as goods.type.
        _map(root['goods'])['type'],
        estimate?.shipment.goodsType,
        ...fromBooking('goodsType'),
        for (final source in booked) _map(_root(source)['goods'])['type'],
      ]),
      weightKg: _number([
        shipment['weightKg'],
        root['weightKg'],
        if ((estimate?.shipment.weightKg ?? 0) > 0) estimate?.shipment.weightKg,
        ...fromBooking('weightKg'),
      ]),
      fragile: _bool([
        shipment['fragileItems'],
        shipment['fragile'],
        root['fragileItems'],
        estimate?.shipment.fragileItems,
        ...fromBooking('fragileItems'),
      ]),
      loaderCount: _number([
        shipment['loaderCount'],
        root['loaderCount'],
        estimate?.options.loaderCount,
        ...fromBooking('loaderCount'),
      ])?.toInt(),
      photoUrls: [
        ...{
          ..._strings(shipment['mediaUrls']),
          ..._strings(root['mediaUrls']),
          ...?estimate?.shipment.mediaUrls,
        },
      ],
      senderName: _text([
        senderContact.name,
        bookingSenderName,
        bookedRoute?.senderName,
      ]),
      senderPhone: _text([
        senderContact.phone,
        bookingSenderPhone,
        bookedRoute?.senderPhone,
      ]),
      receiverName: _text([
        receiverContact.name,
        receiver['fullName'],
        receiver['name'],
        root['receiverName'],
        // A load keeps them with its goods.
        shipment['receiverName'],
        drop['contactName'],
        bookingReceiverName,
        bookedRoute?.receiverName,
      ]),
      receiverPhone: _text([
        receiverContact.phone,
        receiver['phone'],
        receiver['phoneNumber'],
        root['receiverPhone'],
        shipment['receiverPhone'],
        drop['contactPhone'],
        bookingReceiverPhone,
        bookedRoute?.receiverPhone,
      ]),
      vehicleLabel: _text([
        vehicle['displayName'],
        if (vehicle['vehicleClass'] == null && root['vehicleClass'] == null)
          bookingVehicleName,
        vehicleClass,
        vehicle['type'],
      ]),
      registration: _text([
        vehicle['registrationNumber'],
        vehicle['registrationNo'],
        vehicle['numberPlate'],
      ]),
      driverName: _text([driver['fullName'], driver['name']]) == null
          ? null
          : capitalizeName(_text([driver['fullName'], driver['name']])!),
      driverPhone: _text([driver['phone'], driver['phoneNumber']]),
      apiFare: apiFare,
      estimateFare: quote == null ? null : FareSummary.fromQuote(quote),
      baseFare: _number([pricing['baseFare'], breakdown?.baseFare]),
      distanceFare: _number([pricing['distanceFare'], breakdown?.distanceFare]),
      loaderCharge: _number([pricing['loaderCharge'], breakdown?.loaderCharge]),
      insurance: _number([
        pricing['protectionCharge'],
        pricing['insurance'],
        breakdown?.protectionCharge,
      ]),
      discount: _number([
        pricing['discount'],
        pricing['totalDiscount'],
        estimateDiscount,
      ]),
      total: _number([
        apiFare.total,
        pricing['totalAmount'],
        pricing['total'],
        pricing['payableAmount'],
        pricing['amount'],
        root['totalAmount'],
        root['amount'],
        quote?.total,
        root['estimatedFareAmount'],
      ]),
      paymentMethod: _text([payment['method'], root['paymentMethod']]),
      paymentStatus: _text([
        payment['status'],
        root['paymentStatus'],
        socketPaymentStatus,
      ]),
    );
  }

  /// Trip API stops win (maps with an address, or plain strings); otherwise
  /// the stops retained from the booking estimate are used.
  /// A stop's house / shop number (`floor`) goes in front of its address.
  static String? _withFloor(Map stop, String? address) => address == null
      ? null
      : RoutePlace.joinParts(['${flatStop(stop)['floor'] ?? ''}', address]);

  static List<String> _stopAddresses(
    dynamic tripStops,
    List<PricingLocation>? estimateStops,
  ) {
    final fromTrip = tripStops is List
        ? [
            for (final stop in tripStops)
              ?(stop is Map
                  ? _withFloor(
                      stop,
                      _text([
                        flatStop(stop)['address'],
                        flatStop(stop)['formattedAddress'],
                      ]),
                    )
                  : _text([stop])),
          ]
        : const <String>[];
    if (fromTrip.isNotEmpty) return fromTrip;
    return [
      for (final stop in estimateStops ?? const <PricingLocation>[])
        if (stop.address.trim().isNotEmpty) stop.address.trim(),
    ];
  }

  /// The trip API's contact for each stop, else the one entered while
  /// booking. Skips the same entries [_stopAddresses] skips, so both line up.
  static List<({String? name, String? phone})> _stopContacts(
    dynamic tripStops,
    List<PricingPoint> bookingStops,
  ) {
    final listed = [
      if (tripStops is List)
        for (final stop in tripStops)
          if (stop is Map
              ? _text([
                      flatStop(stop)['address'],
                      flatStop(stop)['formattedAddress'],
                    ]) !=
                    null
              : _text([stop]) != null)
            flatStop(stop),
    ];
    final count = listed.isNotEmpty ? listed.length : bookingStops.length;
    return [
      for (var i = 0; i < count; i++)
        () {
          final stop = i < listed.length
              ? listed[i]
              : const <String, dynamic>{};
          final contact = _firstMap([stop['contact'], stop['receiver']]);
          final booked = i < bookingStops.length ? bookingStops[i] : null;
          return (
            name: _text([
              stop['receiverName'],
              stop['contactName'],
              contact['fullName'],
              contact['name'],
              booked?.receiverName,
            ]),
            phone: _text([
              stop['receiverPhone'],
              stop['contactPhone'],
              stop['contactNumber'],
              contact['phone'],
              contact['phoneNumber'],
              booked?.receiverPhone,
            ]),
          );
        }(),
    ];
  }

  static VehicleQuote? _quoteFor(
    PricingEstimateResponse? estimate,
    String? vehicleClass,
  ) {
    final quotes = estimate?.vehicles ?? const <VehicleQuote>[];
    for (final quote in quotes) {
      if (quote.vehicleClass == vehicleClass) return quote;
    }
    return quotes.length == 1 ? quotes.first : null;
  }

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
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  static double? _number(List<dynamic> values) {
    for (final value in values) {
      if (value is num) return value.toDouble();
      final parsed = double.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return null;
  }

  static bool? _bool(List<dynamic> values) {
    for (final value in values) {
      if (value is bool) return value;
    }
    return null;
  }

  static List<String> _strings(dynamic value) => value is List
      ? [
          for (final item in value)
            if ((item?.toString().trim() ?? '').isNotEmpty)
              item.toString().trim(),
        ]
      : const [];
}
