import '../../../core/utlis/input_validators.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../fare estimation/model/pricing_estimate_request.dart';

enum RoutePlaceKind { pickup, stop, drop }

/// One place of a booking: where it is and who is there.
class RoutePlace {
  const RoutePlace({
    this.address = '',
    this.house = '',
    this.society = '',
    this.lat,
    this.lng,
    this.pin = '',
    this.city = '',
    this.name = '',
    this.phone = '',
    this.instructions = '',
    this.action = 'drop',
  });

  /// The society or street, as found by search or on the map.
  final String address;

  /// House, apartment or shop number (optional).
  final String house;

  /// Society or building, typed by the customer (optional).
  final String society;
  final double? lat;
  final double? lng;
  final String pin;
  final String city;
  final String name;

  /// 10 digits, or empty.
  final String phone;
  final String instructions;

  /// What the driver does at a stop. New stops are drops; a repeated booking
  /// keeps its own (`pickup` / `drop`).
  final String action;

  /// Has an address and a real position. Some old saved addresses have no
  /// coordinates and arrive as 0, 0.
  bool get isSet =>
      address.trim().isNotEmpty &&
      lat != null &&
      lng != null &&
      !(lat == 0 && lng == 0);

  String get fullAddress => joinParts([house, society, address]);

  /// Joins address parts with ", ", leaving out any part already there. A
  /// saved address often repeats its society inside the address, and joining
  /// it again on every save grew "QATower, QATower, QATower…".
  static String joinParts(Iterable<String> parts) {
    final kept = <String>[];
    for (final part in parts.expand((line) => line.split(','))) {
      final text = part.trim();
      if (text.isEmpty) continue;
      if (kept.any((seen) => seen.toLowerCase() == text.toLowerCase())) {
        continue;
      }
      kept.add(text);
    }
    return kept.join(', ');
  }

  RoutePlace copyWith({
    String? address,
    String? house,
    String? society,
    double? lat,
    double? lng,
    String? pin,
    String? city,
    String? name,
    String? phone,
    String? instructions,
  }) => RoutePlace(
    address: address ?? this.address,
    house: house ?? this.house,
    society: society ?? this.society,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    pin: pin ?? this.pin,
    city: city ?? this.city,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    instructions: instructions ?? this.instructions,
    action: action,
  );

  /// Moves to [found], keeping the people. Its contact is only used when
  /// nobody was entered yet.
  RoutePlace movedTo(SelectedLocation found) {
    final hasContact = name.isNotEmpty || phone.isNotEmpty;
    return copyWith(
      address: joinParts([found.address]),
      house: found.house,
      society: found.society,
      lat: found.latitude,
      lng: found.longitude,
      pin: found.pincode,
      city: found.city,
      name: hasContact ? name : found.name.trim(),
      phone: hasContact ? phone : localPhone(found.phone),
    );
  }

  /// Places as split on the Pick-Up / Drop screen and the stop sheet, found
  /// again by the one line the server keeps (see [fromPoint]).
  static final _split = <String, RoutePlace>{};

  static String _key(String line, double? lat, double? lng) =>
      '${line.trim()}|$lat|$lng';

  /// Keeps how [place] was split into house, society and address.
  static void remember(RoutePlace place) {
    if (!place.isSet) return;
    _split[_key(place.fullAddress, place.lat, place.lng)] = place;
    // ponytail: last 30 places only; the app never needs older ones.
    if (_split.length > 30) _split.remove(_split.keys.first);
  }

  factory RoutePlace.fromPoint(
    PricingPoint point, {
    String? name,
    String? phone,
  }) {
    final line = joinParts([point.floor, point.address]);
    final known = _split[_key(line, point.lat, point.lng)];
    if (known != null) {
      return known.copyWith(
        name: name ?? point.receiverName,
        phone: localPhone(phone ?? point.receiverPhone),
        instructions: point.instructions,
      );
    }
    return RoutePlace._fromPoint(point, name: name, phone: phone);
  }

  factory RoutePlace._fromPoint(
    PricingPoint point, {
    String? name,
    String? phone,
  }) => RoutePlace(
    address: joinParts([point.address]),
    house: point.floor,
    lat: point.lat,
    lng: point.lng,
    pin: point.pin,
    name: name ?? point.receiverName,
    phone: localPhone(phone ?? point.receiverPhone),
    instructions: point.instructions,
    action: point.action ?? 'drop',
  );

  /// The trip's own pickup or drop, which takes one address line.
  PricingPoint toPoint() =>
      PricingPoint(address: fullAddress, pin: pin, lat: lat!, lng: lng!);

  /// An entry of `stops`, with its own contact and directions.
  PricingPoint toStopPoint() => PricingPoint(
    address: joinParts([society, address]),
    pin: pin,
    lat: lat!,
    lng: lng!,
    action: action,
    receiverName: name,
    receiverPhone: phone,
    floor: house.trim(),
    instructions: instructions.trim(),
  );

  /// The last 10 digits of [phone], without the country code.
  static String localPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }
}

/// Pickup → stops → drop, as edited on Home, Add Stop and Vehicle Selection.
class BookingRoute {
  const BookingRoute({
    this.pickup = const RoutePlace(),
    this.stops = const [],
    this.drop = const RoutePlace(),
  });

  final RoutePlace pickup;
  final List<RoutePlace> stops;
  final RoutePlace drop;

  List<RoutePlace> get places => [pickup, ...stops, drop];

  /// The place at [index] of [places] replaced by [place].
  BookingRoute replace(int index, RoutePlace place) =>
      _of([...places]..[index] = place);

  /// The trip turned around; everybody stays with their place.
  BookingRoute get reversed => _of(places.reversed.toList());

  static BookingRoute _of(List<RoutePlace> places) => BookingRoute(
    pickup: places.first,
    stops: places.sublist(1, places.length - 1),
    drop: places.last,
  );

  /// Translation key of what is wrong with the route, or null. Every way to
  /// book uses this one check.
  String? get errorKey {
    if (!pickup.isSet) return 'select_pickup_location';
    if (stops.any((stop) => !stop.isSet)) return 'select_stop_validation';
    if (!drop.isSet) return 'select_drop_location';
    if (InputValidators.isDropTooClose(
      pickup.lat!,
      pickup.lng!,
      drop.lat!,
      drop.lng!,
    )) {
      return 'v_drop_too_close';
    }
    final all = places;
    for (var i = 1; i < all.length; i++) {
      final (a, b) = (all[i - 1], all[i]);
      if (InputValidators.isSamePlace(a.lat!, a.lng!, b.lat!, b.lng!)) {
        return 'v_stop_same';
      }
    }
    return null;
  }
}
