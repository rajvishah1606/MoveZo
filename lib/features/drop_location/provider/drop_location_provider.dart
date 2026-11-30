import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/constants/common_images.dart';
import '../model/saved_address_model.dart';

class DropLocationProvider extends ChangeNotifier {
  String _currentDropLocation = "Enter your Drop Location";
  String _selectedAddressId = "1";

  String get currentDropLocation => _currentDropLocation;
  String get selectedAddressId => _selectedAddressId;

  // ---- ADDED: pickup + distance tracking ----
  String? _pickupAddress;
  LatLng? _pickupLatLng;
  LatLng? _dropLatLng;
  double? _distanceInKm;

  String? get pickupAddress => _pickupAddress;
  LatLng? get pickupLatLng => _pickupLatLng;
  LatLng? get dropLatLng => _dropLatLng;
  double? get distanceInKm => _distanceInKm;

  final List<SavedAddressModel> _savedAddresses = [
    SavedAddressModel(
      id: "1",
      titleKey: "address_home",
      name: "Jayesh Chandnani",
      phone: "7283818392",
      address: "4140 Parker Rd. Allentown, New Mexico 31134",
      icon: CommonImages.addressHome,
    ),
    SavedAddressModel(
      id: "2",
      titleKey: "address_office",
      name: "Jayesh Chandnani",
      phone: "7283818392",
      address: "2972 Westheimer Rd. Santa Ana, Illinois 85486",
      icon: CommonImages.addressOffice,
    ),
    SavedAddressModel(
      id: "3",
      titleKey: "address_other",
      name: "Jayesh Chandnani",
      phone: "7283818392",
      address: "2715 Ash Dr. San Jose, South Dakota 83475",
      icon: CommonImages.addressOther,
    ),
  ];

  List<SavedAddressModel> get savedAddresses => _savedAddresses;

  void selectAddress(SavedAddressModel address) {
    _selectedAddressId = address.id;
    _currentDropLocation = address.address;
    // Note: SavedAddressModel doesn't carry lat/lng, so picking a saved
    // address can't recompute _distanceInKm the way setRoute() can - it
    // clears to null rather than showing a stale/wrong number. Add
    // latitude/longitude to SavedAddressModel if you want distance for
    // saved addresses too.
    _dropLatLng = null;
    _distanceInKm = null;
    notifyListeners();
  }

  void updateDropLocationText(String location) {
    _currentDropLocation = location;
    notifyListeners();
  }

  // ---- ADDED ----
  // Called once by DropLocationScreen right after this provider is
  // created, with whatever DropLoactionSave passed through via
  // the centralized navigation flow. Reuses _currentDropLocation (the same field your
  // existing UI already reads) rather than introducing a second,
  // competing "drop address" field.
  void setRoute({
    String? pickupAddress,
    LatLng? pickupLatLng,
    String? dropAddress,
    LatLng? dropLatLng,
  }) {
    _pickupAddress = pickupAddress;
    _pickupLatLng = pickupLatLng;
    _dropLatLng = dropLatLng;

    if (dropAddress != null && dropAddress.isNotEmpty) {
      _currentDropLocation = dropAddress;
    }

    if (pickupLatLng != null && dropLatLng != null) {
      final double meters = Geolocator.distanceBetween(
        pickupLatLng.latitude,
        pickupLatLng.longitude,
        dropLatLng.latitude,
        dropLatLng.longitude,
      );
      _distanceInKm = meters / 1000;
    } else {
      _distanceInKm = null;
    }

    notifyListeners();
  }
}
