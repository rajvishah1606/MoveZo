import '../constants/common_images.dart';
import 'vehicle_category.dart';

/// The bundled picture for an API `vehicleClass`, or null when the class is
/// unknown: a bike for every two-wheeler (bike, scooter, EV), a cycle, a
/// pickup, and the mini truck for three-wheelers, Tata Ace and trucks.
String? vehicleAssetFor(String? vehicleClass) =>
    switch (vehicleCategoryKey(vehicleClass)) {
      'vehicle_category_two_wheeler' => CommonImages.vehicleBike,
      'vehicle_category_bicycle' => CommonImages.vehicleCycle,
      'vehicle_category_pickup' => CommonImages.vehiclePickupTruck,
      'vehicle_category_three_wheeler' ||
      'vehicle_category_truck' => CommonImages.vehicleMiniTruck,
      _ => null,
    };
