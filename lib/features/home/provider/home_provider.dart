import 'package:flutter/material.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/current_location_service.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utils/app_logger.dart';

import '../model/user_model.dart';

class VehicleItem {
  final String title;
  final String capacity;
  final IconData icon;

  VehicleItem({
    required this.title,
    required this.capacity,
    required this.icon,
  });
}

/// Position of an entry in the multi-stop journey:
/// Pickup 1 (the main pickup) -> extra pickups -> stops -> final drop.
enum RouteStopKind { pickup, stop, drop }

/// What happens at an intermediate stop (no OTP either way). Stop 1 is always
/// a pickup; only the second stop can be either.
enum StopAction { pickup, drop }

class RouteStop {
  const RouteStop({
    required this.id,
    this.kind = RouteStopKind.stop,
    this.floor = '',
    this.instructions = '',
    this.address = '',
    this.latitude,
    this.longitude,
    this.pin = '',
    this.name = '',
    this.phone = '',
    this.city = '',
    this.action,
  });

  final int id;
  final RouteStopKind kind;

  /// Optional floor / building details.
  final String floor;

  /// Optional pickup or delivery instructions.
  final String instructions;
  final String address;
  final double? latitude;
  final double? longitude;
  final String pin;
  final String name;
  final String phone;
  final String city;

  /// Chosen pickup / drop for the second stop (Stop 1 is always a pickup;
  /// see [HomeProvider.stopActionOf]).
  final StopAction? action;

  RouteStop copyWith({
    String? address,
    double? latitude,
    double? longitude,
    String? pin,
    String? name,
    String? phone,
    String? city,
    String? floor,
    String? instructions,
    StopAction? action,
    RouteStopKind? kind,
  }) {
    return RouteStop(
      id: id,
      kind: kind ?? this.kind,
      action: action ?? this.action,
      floor: floor ?? this.floor,
      instructions: instructions ?? this.instructions,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      pin: pin ?? this.pin,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      city: city ?? this.city,
    );
  }
}

class HomeProvider extends ChangeNotifier {
  HomeProvider({CurrentLocationService? currentLocationService})
    : _currentLocationService =
          currentLocationService ?? const CurrentLocationService();

  /// Pickup 1 is the main pickup; up to 3 more pickups can follow it.
  static const int maxExtraPickups = 3;

  /// Intermediate stops between the pickups and the final drop.
  static const int maxIntermediateStops = 2;

  /// Entries after Pickup 1: extra pickups, stops and the final drop
  /// (6 = 3 + 2 + 1). The last entry is always the drop.
  static const int maximumStops = maxExtraPickups + maxIntermediateStops + 1;
  final CurrentLocationService _currentLocationService;
  final List<RouteStop> _routeStops = [];
  int _nextStopId = 1;

  List<RouteStop> get routeStops => List.unmodifiable(_routeStops);
  int _selectedVehicleIndex =
      3; // Default selection: Pickup matching visual layout
  int get selectedVehicleIndex => _selectedVehicleIndex;
  final ApiService _apiService = ApiService();
  UserModel? _user;

  UserModel? get user => _user;

  bool _isLoading = false;
  bool get isLoading => _isLoading;
  bool isLocatingPickup = false;
  String? currentLocationError;

  /// Reason for [currentLocationError], when it came from the location service.
  CurrentLocationIssue? currentLocationIssue;

  double? pickupLatitude;
  double? pickupLongitude;
  String pickupPin = '';
  String pickupCity = '';

  /// Sender entered on the Pickup details screen; empty when none was given.
  String pickupContactName = '';
  String pickupContactPhone = '';

  /// A sender parked here while their place sits in To after a swap, so that
  /// swapping back does not lose it.
  String _dropSenderName = '';
  String _dropSenderPhone = '';
  double? dropLatitude;
  double? dropLongitude;
  String dropPin = '';
  String dropCity = '';

  // True once the user has EXPLICITLY picked a pickup location (via
  // PickUpLoactionSave), as opposed to it just being their current GPS
  // position. getCurrentLocation() checks this before overwriting
  // anything, so a manual pick survives future HomeScreen loads/GPS
  // refreshes.
  bool hasManualPickupLocation = false;
  bool hasManualDropLocation = false;

  final TextEditingController pickupLocationController = TextEditingController(
    text: "",
  );
  final TextEditingController dropLocationController = TextEditingController(
    text: "",
  );

  final List<VehicleItem> vehicles = [
    VehicleItem(
      title: "Cycle",
      capacity: "Up to 5 kg",
      icon: Icons.directions_bike,
    ),
    VehicleItem(
      title: "Bike",
      capacity: "Up to 30 kg",
      icon: Icons.two_wheeler,
    ),
    VehicleItem(
      title: "Ace",
      capacity: "Up to 750 kg",
      icon: Icons.local_shipping,
    ),
    VehicleItem(
      title: "Pickup",
      capacity: "Up to 1500 kg",
      icon: Icons.local_shipping_outlined,
    ),
    VehicleItem(
      title: "Truck",
      capacity: "2500 to 11000 kg",
      icon: Icons.directions_bike,
    ),
  ];

  void selectVehicle(int index) {
    _selectedVehicleIndex = index;
    notifyListeners();
  }

  int _countKind(RouteStopKind kind) =>
      _routeStops.where((stop) => stop.kind == kind).length;

  int get extraPickupCount => _countKind(RouteStopKind.pickup);
  int get intermediateStopCount => _countKind(RouteStopKind.stop);
  bool get canAddPickup => extraPickupCount < maxExtraPickups;
  bool get canAddIntermediateStop =>
      intermediateStopCount < maxIntermediateStops;

  /// The action at [stop]: what the customer chose for an intermediate stop,
  /// else a pickup for the first one and a drop for the next.
  StopAction stopActionOf(RouteStop stop) {
    if (stop.kind == RouteStopKind.pickup) return StopAction.pickup;
    if (stop.kind != RouteStopKind.stop) return StopAction.drop;
    final first = _routeStops.firstWhere(
      (s) => s.kind == RouteStopKind.stop,
      orElse: () => stop,
    );
    return stop.action ??
        (first.id == stop.id ? StopAction.pickup : StopAction.drop);
  }

  void setStopAction(int id, StopAction action) {
    final index = _routeStops.indexWhere((stop) => stop.id == id);
    if (index == -1) return;
    _routeStops[index] = _routeStops[index].copyWith(action: action);
    notifyListeners();
  }

  /// Makes sure the final drop row exists.
  void prepareStopEditor() {
    if (_routeStops.any((stop) => stop.kind == RouteStopKind.drop)) return;
    _routeStops.add(RouteStop(id: _nextStopId++, kind: RouteStopKind.drop));
    notifyListeners();
  }

  /// Adds Pickup 2..4 after the existing pickups.
  void addExtraPickup() {
    if (!canAddPickup) return;
    _routeStops.insert(
      extraPickupCount,
      RouteStop(id: _nextStopId++, kind: RouteStopKind.pickup),
    );
    notifyListeners();
  }

  /// Adds Stop 1..2 just before the final drop.
  void addIntermediateStop() {
    if (!canAddIntermediateStop) return;
    final dropIndex = _routeStops.indexWhere(
      (stop) => stop.kind == RouteStopKind.drop,
    );
    _routeStops.insert(
      dropIndex == -1 ? _routeStops.length : dropIndex,
      RouteStop(id: _nextStopId++, kind: RouteStopKind.stop),
    );
    notifyListeners();
  }

  /// Saves the optional details of an entry (contact, floor, instructions).
  void updateRouteStopDetails(
    int id, {
    required String name,
    required String phone,
    required String floor,
    required String instructions,
  }) {
    final index = _routeStops.indexWhere((stop) => stop.id == id);
    if (index == -1) return;
    _routeStops[index] = _routeStops[index].copyWith(
      name: name.trim(),
      phone: phone.trim(),
      floor: floor.trim(),
      instructions: instructions.trim(),
    );
    notifyListeners();
  }

  void updateRouteStop(
    int id, {
    required String address,
    required double latitude,
    required double longitude,
    String pin = '',
    String name = '',
    String phone = '',
    String city = '',
  }) {
    final index = _routeStops.indexWhere((stop) => stop.id == id);
    if (index == -1) return;
    _routeStops[index] = _routeStops[index].copyWith(
      address: address,
      latitude: latitude,
      longitude: longitude,
      pin: pin,
      name: name,
      phone: phone,
      city: city,
    );
    notifyListeners();
  }

  /// Removes an extra pickup or stop. The final drop cannot be removed.
  void removeRouteStop(int id) {
    _routeStops.removeWhere(
      (stop) => stop.id == id && stop.kind != RouteStopKind.drop,
    );
    notifyListeners();
  }

  /// Moves an address to another position. What a position is (stop, final
  /// drop) stays put, so whichever address ends up last is the final drop.
  void reorderRouteStops(int oldIndex, int newIndex) {
    final target = newIndex.clamp(0, _routeStops.length - 1);
    if (target == oldIndex) return;
    final kinds = [for (final stop in _routeStops) stop.kind];
    _routeStops.insert(target, _routeStops.removeAt(oldIndex));
    for (var i = 0; i < _routeStops.length; i++) {
      _routeStops[i] = _routeStops[i].copyWith(kind: kinds[i]);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    pickupLocationController.dispose();
    dropLocationController.dispose();
    super.dispose();
  }

  Future<void> loadUserDetails() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _apiService.get(
        ApiEndpoints.getUserDetails,
        requiresAuth: true,
      );
      _user = UserModel.fromJson(response["data"]);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Called from PickUpLoactionSave's submit handler once the form
  // validates successfully. Writes straight into the same controller
  // RouteSelectorCard's pickup field already displays, so the UI
  // updates the moment we're back on HomeScreen - no extra plumbing
  // needed in HomeScreen or RouteSelectorCard.
  void setPickupLocation({
    required String address,
    required double latitude,
    required double longitude,
    String pin = '',
    String city = '',
    String contactName = '',
    String contactPhone = '',
  }) {
    pickupLocationController.text = address;
    pickupLatitude = latitude;
    pickupLongitude = longitude;
    pickupPin = pin;
    pickupCity = city;
    pickupContactName = contactName.trim();
    pickupContactPhone = contactPhone.trim();
    hasManualPickupLocation = true;
    currentLocationError = null;
    notifyListeners();
  }

  /// Sets the final drop location shown by [RouteSelectorCard].
  ///
  /// DropLoactionSave calls this after its detail form is submitted so Home
  /// displays the completed address and retains route metadata for pricing.
  void setDropLocation({
    required String address,
    required double latitude,
    required double longitude,
    String pin = '',
    String city = '',
  }) {
    dropLocationController.text = address;
    dropLatitude = latitude;
    dropLongitude = longitude;
    dropPin = pin;
    dropCity = city;
    hasManualDropLocation = true;
    _dropSenderName = '';
    _dropSenderPhone = '';
    notifyListeners();
  }

  /// Swap button on Home: the two places trade everything that is sent to the
  /// server (address, map point, PIN, city), not only the text shown.
  void swapLocations() {
    final address = pickupLocationController.text;
    final latitude = pickupLatitude;
    final longitude = pickupLongitude;
    final pin = pickupPin;
    final city = pickupCity;

    pickupLocationController.text = dropLocationController.text;
    pickupLatitude = dropLatitude;
    pickupLongitude = dropLongitude;
    pickupPin = dropPin;
    pickupCity = dropCity;

    dropLocationController.text = address;
    dropLatitude = latitude;
    dropLongitude = longitude;
    dropPin = pin;
    dropCity = city;

    // The sender stays with their place.
    final senderName = pickupContactName;
    final senderPhone = pickupContactPhone;
    pickupContactName = _dropSenderName;
    pickupContactPhone = _dropSenderPhone;
    _dropSenderName = senderName;
    _dropSenderPhone = senderPhone;
    // A swapped-in place must survive the next GPS refresh; an empty From
    // goes back to the current location.
    hasManualPickupLocation = pickupLatitude != null;
    hasManualDropLocation = dropLatitude != null;
    if (hasManualPickupLocation) currentLocationError = null;
    notifyListeners();
  }

  // Optional: lets you add a "use my current location" reset action
  // somewhere later if you want one. Not required for the current ask.
  void clearAcceptedDraft() {
    dropLocationController.clear();
    dropLatitude = null;
    dropLongitude = null;
    dropPin = '';
    dropCity = '';
    hasManualDropLocation = false;
    _dropSenderName = '';
    _dropSenderPhone = '';
    _routeStops.clear();
    notifyListeners();
  }

  void clearManualPickupLocation() {
    hasManualPickupLocation = false;
    notifyListeners();
  }

  Future<bool> getCurrentLocation() async {
    // Don't let a GPS refresh clobber a location the user picked by
    // hand in PickUpLoactionSave.
    if (hasManualPickupLocation) return true;
    if (isLocatingPickup) return false;

    isLocatingPickup = true;
    currentLocationError = null;
    currentLocationIssue = null;
    notifyListeners();
    try {
      final location = await _currentLocationService.resolve();
      if (hasManualPickupLocation) return true;

      AppLogger.debug(
        'Home current pickup: ${location.latitude}, ${location.longitude}',
      );
      pickupLocationController.text = location.address;
      pickupLatitude = location.latitude;
      pickupLongitude = location.longitude;
      pickupCity = location.city;
      pickupPin = location.pin;
      return true;
    } on CurrentLocationException catch (error) {
      currentLocationError = error.message;
      currentLocationIssue = error.issue;
      AppLogger.debug('Home current location unavailable: ${error.message}');
      return false;
    } catch (e) {
      currentLocationError =
          'Unable to detect your current location. Please try again.';
      AppLogger.debug('Home current location unavailable: $e');
      return false;
    } finally {
      isLocatingPickup = false;
      notifyListeners();
    }
  }

  /// GPS-button action on the From field.
  ///
  /// An explicit tap always means "use where I am now", so it replaces a
  /// hand-picked pickup. When Location Services are off (or the permission is
  /// permanently denied) the matching system settings screen is opened; Home
  /// retries via [retryCurrentLocationIfNeeded] once the app resumes.
  Future<bool> useCurrentLocation() async {
    if (isLocatingPickup) return false;
    hasManualPickupLocation = false;
    final resolved = await getCurrentLocation();
    final issue = currentLocationIssue;
    if (!resolved &&
        (issue == CurrentLocationIssue.serviceOff ||
            issue == CurrentLocationIssue.permissionDeniedForever)) {
      await _currentLocationService.openSettingsFor(issue!);
    }
    return resolved;
  }

  /// Retries detection after the customer returns to the app (for example
  /// from Settings), but only while the last attempt failed and no pickup was
  /// chosen by hand.
  ///
  /// Only checks the current state (never prompts): asking for a permission
  /// pauses and resumes the app, which would call this again and loop.
  Future<void> retryCurrentLocationIfNeeded() async {
    if (currentLocationError == null ||
        hasManualPickupLocation ||
        isLocatingPickup) {
      return;
    }
    if (!await _currentLocationService.isReady()) return;
    if (currentLocationError == null || hasManualPickupLocation) return;
    await getCurrentLocation();
  }
}
