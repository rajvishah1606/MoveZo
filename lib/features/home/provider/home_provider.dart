import 'package:flutter/material.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/current_location_service.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utils/app_logger.dart';

import '../model/booking_route.dart';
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

class HomeProvider extends ChangeNotifier {
  HomeProvider({CurrentLocationService? currentLocationService})
    : _currentLocationService =
          currentLocationService ?? const CurrentLocationService();

  final CurrentLocationService _currentLocationService;

  /// Stops between the pickup and the drop, in order.
  List<RoutePlace> _stops = const [];
  List<RoutePlace> get stops => _stops;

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

  /// Receiver and crew instructions of the drop; empty when none were given.
  String dropContactName = '';
  String dropContactPhone = '';
  String dropInstructions = '';
  double? dropLatitude;
  double? dropLongitude;
  String dropPin = '';
  String dropCity = '';

  // True once the user has EXPLICITLY picked a pickup location (on the
  // Pick-Up Location screen), as opposed to it just being their current GPS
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

  /// The whole route as it will be booked.
  BookingRoute get route => BookingRoute(
    pickup: RoutePlace(
      address: pickupLocationController.text,
      lat: pickupLatitude,
      lng: pickupLongitude,
      pin: pickupPin,
      city: pickupCity,
      name: pickupContactName,
      phone: RoutePlace.localPhone(pickupContactPhone),
    ),
    stops: _stops,
    drop: RoutePlace(
      address: dropLocationController.text,
      lat: dropLatitude,
      lng: dropLongitude,
      pin: dropPin,
      city: dropCity,
      name: dropContactName,
      phone: dropContactPhone,
      instructions: dropInstructions,
    ),
  );

  /// Save Details on Add Stop.
  void applyRoute(BookingRoute route) {
    final BookingRoute(:pickup, :drop) = route;
    // An unchanged current location keeps following the phone.
    if (pickup.lat != pickupLatitude || pickup.lng != pickupLongitude) {
      hasManualPickupLocation = true;
      currentLocationError = null;
    }
    _stops = List.unmodifiable(route.stops);
    _setPickup(pickup);
    _setDrop(drop);
    notifyListeners();
  }

  void _setPickup(RoutePlace place) {
    pickupLocationController.text = place.fullAddress;
    pickupLatitude = place.lat;
    pickupLongitude = place.lng;
    pickupPin = place.pin;
    pickupCity = place.city;
    pickupContactName = place.name;
    pickupContactPhone = place.phone;
  }

  void _setDrop(RoutePlace place) {
    dropLocationController.text = place.fullAddress;
    dropLatitude = place.lat;
    dropLongitude = place.lng;
    dropPin = place.pin;
    dropCity = place.city;
    dropContactName = place.name;
    dropContactPhone = place.phone;
    dropInstructions = place.instructions;
    hasManualDropLocation = place.lat != null;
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

  /// Swap button on Home: the trip is turned around. Both places trade
  /// everything that is sent to the server, not only the text shown, the
  /// stops run in the opposite order and the people stay with their place.
  void swapLocations() {
    final turned = route.reversed;
    _stops = List.unmodifiable(turned.stops);
    _setPickup(turned.pickup);
    _setDrop(turned.drop);
    // A swapped-in place must survive the next GPS refresh; an empty From
    // goes back to the current location.
    hasManualPickupLocation = pickupLatitude != null;
    if (hasManualPickupLocation) currentLocationError = null;
    notifyListeners();
  }

  /// Once booked, the drop and stops must not slip into the next booking.
  void clearAcceptedDraft() {
    _setDrop(const RoutePlace());
    _stops = const [];
    notifyListeners();
  }

  void clearManualPickupLocation() {
    hasManualPickupLocation = false;
    notifyListeners();
  }

  Future<bool> getCurrentLocation() async {
    // Don't let a GPS refresh clobber a location the user picked by
    // hand on the Pick-Up Location screen.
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
