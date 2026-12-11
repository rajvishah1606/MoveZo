import 'package:geolocator/geolocator.dart';

import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../livetracking/model/trip_stop.dart';
import '../model/trip_fare.dart';

/// What is known about a past booking, gathered from the trip, the load and
/// the details remembered on this phone.
class RebookDetails {
  const RebookDetails({
    this.pickup,
    this.drop,
    this.stops = const [],
    this.stopsIncomplete = false,
    this.vehicleClass,
    this.goodsType,
    this.weightKg,
    this.fragileItems = false,
    this.ecoDelivery = false,
    this.smartReturnSaver = false,
    this.pickupFlexibilityHours = 1,
    this.capacityShare = false,
    this.loaderCount = 0,
    this.protectShipment = false,
    this.receiverName = '',
    this.receiverPhone = '',
    this.senderName = '',
    this.senderPhone = '',
    this.note = '',
    this.shiftingType,
  });

  final PricingPoint? pickup;
  final PricingPoint? drop;
  final List<PricingPoint> stops;

  /// True when the booking had stops whose position is unknown.
  final bool stopsIncomplete;
  final String? vehicleClass;
  final String? goodsType;
  final double? weightKg;
  final bool fragileItems;
  final bool ecoDelivery;
  final bool smartReturnSaver;
  final int pickupFlexibilityHours;
  final bool capacityShare;
  final int loaderCount;
  final bool protectShipment;
  final String receiverName;
  final String receiverPhone;
  final String senderName;
  final String senderPhone;
  final String note;

  /// `home` or `office` for a shifting booking, which has its own flow.
  final String? shiftingType;

  bool get hasRoute => pickup != null && drop != null && !stopsIncomplete;

  /// True when a driver can be searched without asking anything again.
  bool get isComplete =>
      hasRoute &&
      (goodsType?.isNotEmpty ?? false) &&
      (weightKg ?? 0) > 0 &&
      (vehicleClass?.isNotEmpty ?? false);

  /// Straight-line length through every stop, as Add More Details prices it.
  double get distanceKm {
    final points = [pickup!, ...stops, drop!];
    var meters = 0.0;
    for (var i = 1; i < points.length; i++) {
      meters += Geolocator.distanceBetween(
        points[i - 1].lat,
        points[i - 1].lng,
        points[i].lat,
        points[i].lng,
      );
    }
    return meters / 1000;
  }

  /// An instant booking, now, with these details. Needs [isComplete].
  PricingEstimateRequest toRequest({DateTime? now}) => PricingEstimateRequest(
    vehicleClass: vehicleClass!,
    distanceKm: distanceKm,
    pickup: pickup!,
    drop: drop!,
    stops: stops,
    scheduledAt: now ?? DateTime.now(),
    weightKg: weightKg!,
    goodsType: goodsType!,
    fragileItems: fragileItems,
    ecoDelivery: ecoDelivery,
    smartReturnSaver: smartReturnSaver,
    pickupFlexibilityHours: pickupFlexibilityHours,
    capacityShare: capacityShare,
    loaderCount: loaderCount,
    protectShipment: protectShipment,
    termsAccepted: true,
    toll: 0,
    flexibleReturn: smartReturnSaver,
    receiverName: receiverName,
    receiverPhone: receiverPhone,
    note: note,
  );

  /// Reads each detail from the first of [sources] that has it. A source is a
  /// trip body, a load body or a remembered booking; the usual field names
  /// and nestings are accepted.
  factory RebookDetails.from(List<Map<String, dynamic>> sources) {
    final views = sources.map(_View.new).toList();

    T? first<T>(T? Function(_View view) read) {
      for (final view in views) {
        final value = read(view);
        if (value != null) return value;
      }
      return null;
    }

    String text(List<String> keys) => first((view) => view.text(keys)) ?? '';
    bool flag(String key) => first((view) => view.flag(key)) ?? false;

    String contact(String side, bool phone) =>
        first((view) {
          final found = TripContact.fromTrip(view.root, side);
          final value = phone ? found.phone : found.name;
          if (value != null && value.isNotEmpty) return value;
          final person = side == 'pickup' ? 'sender' : 'receiver';
          final field = phone ? 'Phone' : 'Name';
          final place = view.place(side);
          return _clean(view.root['$person$field']) ??
              _clean(place['$person$field']) ??
              _clean(place['contact$field']);
        }) ??
        '';

    List<PricingPoint>? stops;
    var listedStops = false;
    for (final view in views) {
      final raw = view.route['stops'] ?? view.root['stops'];
      if (raw is! List || raw.isEmpty) continue;
      listedStops = true;
      final points = [for (final stop in raw) _stopPoint(stop)];
      if (points.every((point) => point != null)) {
        stops = points.cast<PricingPoint>();
        break;
      }
    }

    return RebookDetails(
      pickup: first((view) => _point(view.place('pickup'))),
      drop: first((view) => _point(view.place('drop'))),
      stops: stops ?? const [],
      stopsIncomplete: listedStops && stops == null,
      vehicleClass: first(
        (view) =>
            _clean(view.root['vehicleClass']) ??
            _clean(view.vehicle['vehicleClass']),
      ),
      goodsType: first(
        (view) => view.text(const ['goodsType']) ?? _clean(view.goods['type']),
      ),
      weightKg: first((view) => view.number('weightKg')),
      fragileItems: flag('fragileItems'),
      ecoDelivery: flag('ecoDelivery'),
      smartReturnSaver: flag('smartReturnSaver'),
      pickupFlexibilityHours:
          first((view) => view.number('pickupFlexibilityHours'))?.round() ?? 1,
      capacityShare: flag('capacityShare'),
      loaderCount: first((view) => view.number('loaderCount'))?.round() ?? 0,
      protectShipment: flag('protectShipment'),
      receiverName: contact('drop', false),
      receiverPhone: contact('drop', true),
      senderName: contact('pickup', false),
      senderPhone: contact('pickup', true),
      note: text(const ['note', 'instructions']),
      shiftingType: first((view) => view.shiftingType),
    );
  }

  /// An intermediate stop with its own action, contact and directions.
  static PricingPoint? _stopPoint(Object? raw) {
    final point = _point(raw);
    if (point == null) return null;
    final value = flatStop(raw);
    final contact = value['contact'] is Map
        ? value['contact'] as Map
        : const {};
    return PricingPoint(
      address: point.address,
      pin: point.pin,
      lat: point.lat,
      lng: point.lng,
      action: _clean(value['action']),
      receiverName:
          _clean(value['receiverName']) ??
          _clean(value['contactName']) ??
          _clean(contact['name']) ??
          '',
      receiverPhone:
          _clean(value['receiverPhone']) ??
          _clean(value['contactPhone']) ??
          _clean(value['contactNumber']) ??
          _clean(contact['phone']) ??
          '',
      floor: _clean(value['floor']) ?? '',
      instructions:
          _clean(value['stopInstructions']) ??
          _clean(value['instructions']) ??
          '',
    );
  }

  static PricingPoint? _point(Object? raw) {
    if (raw is! Map) return null;
    // A trip stop nests its place under `location`.
    final value = flatStop(raw);
    double? number(List<String> keys) {
      for (final key in keys) {
        final parsed = double.tryParse('${value[key]}');
        if (parsed != null) return parsed;
      }
      return null;
    }

    final lat = number(const ['lat', 'latitude']);
    final lng = number(const ['lng', 'longitude', 'lon']);
    final address =
        _clean(value['address']) ?? _clean(value['formattedAddress']);
    if (lat == null || lng == null || (lat == 0 && lng == 0)) return null;
    if (address == null) return null;
    return PricingPoint(
      address: address,
      pin: _clean(value['pin']) ?? _clean(value['pincode']) ?? '',
      lat: lat,
      lng: lng,
    );
  }

  static String? _clean(Object? value) {
    if (value is Map || value is List) return null;
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }
}

/// One source body with its nested parts.
class _View {
  _View(Map<String, dynamic> source) : root = _unwrap(source);

  final Map<String, dynamic> root;

  static Map<String, dynamic> _unwrap(Map<String, dynamic> source) {
    for (final key in const ['data', 'trip', 'load', 'order']) {
      final nested = source[key];
      // A trip body may carry a small `load` object beside its own route.
      if (nested is Map &&
          source['pickup'] == null &&
          source['route'] == null) {
        return _unwrap(Map<String, dynamic>.from(nested));
      }
    }
    return source;
  }

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  Map<String, dynamic> get route => _map(root['route']);
  Map<String, dynamic> get vehicle => _map(root['vehicle']);
  Map<String, dynamic> get _load => _map(root['load']);
  Map<String, dynamic> get _shipment => _map(root['shipment']);
  Map<String, dynamic> get goods => _map(root['goods'] ?? _load['goods']);

  Map<String, dynamic> place(String side) =>
      _map(route[side] ?? root[side] ?? root['${side}Location']);

  Iterable<Map<String, dynamic>> get _holders => [
    root,
    _shipment,
    goods,
    _map(root['options']),
    _load,
  ];

  String? text(List<String> keys) {
    for (final holder in _holders) {
      for (final key in keys) {
        final value = RebookDetails._clean(holder[key]);
        if (value != null) return value;
      }
    }
    return null;
  }

  double? number(String key) {
    final value = double.tryParse(text([key]) ?? '');
    return value;
  }

  bool? flag(String key) => switch (text([key])?.toLowerCase()) {
    'true' => true,
    'false' => false,
    _ => null,
  };

  String? get shiftingType {
    final kind = [
      for (final key in const [
        'moveType',
        'shiftingType',
        'bookingType',
        'serviceType',
        'type',
      ])
        '${root[key] ?? _load[key] ?? ''}',
    ].join(' ').toLowerCase();
    final isShifting =
        kind.contains('shifting') || root['shiftingBookingId'] != null;
    if (!isShifting) return null;
    return kind.contains('office') ? 'office' : 'home';
  }
}
