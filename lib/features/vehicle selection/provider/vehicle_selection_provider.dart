import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/vehicle_category.dart';
import '../../../core/constants/vehicle_policy.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../../core/services/api_error_message.dart';
import '../../../core/services/shared_preferences.dart';
import '../model/pickup_mode.dart';
import '../model/vehicle_spec.dart';

class VehicleModel {
  const VehicleModel(this.quote);

  final VehicleQuote quote;

  String get id => quote.vehicleClass;

  /// API vehicle artwork (`imageUrl`); empty when none was sent.
  String get imageUrl => quote.imageUrl;
  bool get recommended => quote.selected;

  /// Category, weight and load space from the Vehicle Specs tab; classes
  /// without a row (cycle, truck_19ft) keep their previous card copy.
  VehicleSpec? get spec => VehicleSpec.forClass(id);

  String get name {
    // Owner rule 30 Nov 2026: two-wheelers are only "Bike" or "Scooter".
    final twoWheeler = twoWheelerNameKey(id);
    if (twoWheeler != null) return twoWheeler.tr();
    final rowName = spec?.nameKey.tr();
    if (rowName != null) {
      final variant = VehicleSpec.variantKeyForClass(id)?.tr();
      return variant == null ? rowName : '$rowName · $variant';
    }
    return switch (id) {
      'cycle' || 'bicycle' => 'Cycle',
      'truck_19ft' => 'Truck 19 ft',
      _ => readableVehicleCode(id),
    };
  }

  /// `pickup_9ft` → "Pickup 9 ft", `three_wheeler_ev` → "Three Wheeler EV".
  static String readableVehicleCode(String code) => code
      .split('_')
      .where((word) => word.isNotEmpty)
      .map((word) {
        if (word == 'ev') return 'EV';
        final feet = RegExp(r'^(\d+)ft$').firstMatch(word);
        if (feet != null) return '${feet.group(1)} ft';
        return '${word[0].toUpperCase()}${word.substring(1)}';
      })
      .join(' ');

  String get capacityLabel {
    final spec = this.spec;
    if (spec != null) {
      return 'vehicle_spec_weight'.tr(args: ['${spec.maxWeightKg}']);
    }
    return switch (id) {
      'cycle' || 'bicycle' => 'Up to 5 kg',
      'truck_19ft' => 'Up to 15000 kg',
      _ => 'Capacity on request',
    };
  }

  String get dimensionLabel {
    final spec = this.spec;
    if (spec != null) {
      return 'vehicle_spec_size'.tr(
        args: ['${spec.lengthCm}', '${spec.widthCm}', '${spec.heightCm}'],
      );
    }
    return switch (id) {
      'cycle' || 'bicycle' => 'Best for small parcels',
      'truck_19ft' => '19ft loading deck',
      _ => 'Vehicle dimensions vary',
    };
  }

  /// Highlight chips for the expanded card (CA-19): at most two, in the
  /// order Green Choice, Save More, Lower Cost, Pooling N% off. Each chip is
  /// backed by this quote's discount data; [lowestFare] marks the cheapest
  /// vehicle in the list.
  List<String> highlightChips({required bool lowestFare}) {
    final savings = quote.savings;
    final poolingPercent = savings.withoutSavings > 0
        ? (savings.capacityShareDiscount / savings.withoutSavings * 100).round()
        : 0;
    return [
      if (savings.ecoDeliveryDiscount > 0) 'green_choice'.tr(),
      if (savings.smartReturnDiscount > 0) 'save_more'.tr(),
      if (lowestFare) 'lower_cost'.tr(),
      if (savings.capacityShareDiscount > 0)
        poolingPercent > 0
            ? 'vehicle_chip_pooling_off'.tr(args: ['$poolingPercent'])
            : 'vehicle_chip_pooling'.tr(),
    ].take(2).toList();
  }
}

class VehicleSelectionProvider extends ChangeNotifier {
  VehicleSelectionProvider({
    PricingEstimateResponse? estimate,
    ApiService? apiService,
    Future<String?> Function()? loadPickupModeDefault,
    Future<void> Function(String?)? savePickupModeDefault,
    this.isScheduled = false,
  }) : _estimate = estimate,
       _vehicles = _bikeAndScooterOnly(
         estimate?.vehicles
                 .where((quote) => _takesStops(quote, estimate))
                 .toList() ??
             const [],
       ).map(VehicleModel.new).toList(),
       _apiService = apiService ?? ApiService(),
       _savePickupModeDefault =
           savePickupModeDefault ?? AppPreferences.setPickupModeDefault {
    _capacityShare = estimate?.options.capacityShare ?? false;
    _defaultLoaded = _loadPickupModeDefault(
      loadPickupModeDefault ?? AppPreferences.getPickupModeDefault,
    );
  }

  /// Owner rule 30 Nov 2026: the customer picks only Bike or Scooter. An
  /// EV two-wheeler quote is a second "Bike", so it is left out when a
  /// petrol bike is quoted; any two-wheeler partner should get the order
  /// (dispatch is the server's job, backend gap G-17).
  static List<VehicleQuote> _bikeAndScooterOnly(List<VehicleQuote> quotes) {
    bool evBike(VehicleQuote quote) {
      final code = quote.vehicleClass.toLowerCase();
      return twoWheelerNameKey(code) == 'vehicle_name_bike' &&
          (code.endsWith('_ev') || code.contains('electric'));
    }

    final hasPetrolBike = quotes.any(
      (quote) =>
          twoWheelerNameKey(quote.vehicleClass) == 'vehicle_name_bike' &&
          !evBike(quote),
    );
    if (!hasPetrolBike) return quotes;
    return quotes.where((quote) => !evBike(quote)).toList();
  }

  /// Each vehicle takes only so many stops between pickup and drop.
  static bool _takesStops(
    VehicleQuote quote,
    PricingEstimateResponse estimate,
  ) {
    final limit = VehiclePolicy.maxExtraStops(quote.vehicleClass);
    return limit == null || estimate.route.stops.length <= limit;
  }

  /// Whether vehicles are left out because the route has too many stops.
  bool get hidesVehiclesForStops =>
      _vehicles.length < (_estimate?.vehicles.length ?? 0);

  final PricingEstimateResponse? _estimate;
  final List<VehicleModel> _vehicles;
  final ApiService _apiService;
  String? _selectedVehicleId;
  bool _capacityShare = false;
  bool _isFindingDriver = false;
  String? _findDriverError;
  final Future<void> Function(String?) _savePickupModeDefault;
  PickupMode? _pickupMode;
  PickupMode? _defaultPickupMode;
  late final Future<void> _defaultLoaded;
  bool _disposed = false;

  PricingEstimateResponse? get estimate => _estimate;

  /// Scheduled bookings already have a fixed pickup time, so the Instant /
  /// Wait & Save choice (P-02) does not apply.
  final bool isScheduled;

  /// Instant / Wait & Save for this booking (P-02). The backend has no field
  /// for it yet, so it is not sent with choose-vehicle.
  PickupMode? get pickupMode => _pickupMode;
  PickupMode? get defaultPickupMode => _defaultPickupMode;

  /// Flex 15 is for two-wheelers booked for now.
  bool get flexAvailable =>
      !isScheduled &&
      vehicleCategoryKey(_selectedVehicleId) == 'vehicle_category_two_wheeler';

  /// Find Driver asks first unless the customer saved a default.
  bool get shouldAskPickupMode => flexAvailable && _defaultPickupMode == null;

  /// What Find Driver uses: waits for the saved default to finish loading,
  /// so a quick tap never shows the sheet to someone who set a default.
  Future<bool> needsPickupModeChoice() async {
    await _defaultLoaded;
    return shouldAskPickupMode;
  }

  /// The saved-default pill is shown only where Flex 15 can be booked.
  bool get showPickupModePill => flexAvailable && _defaultPickupMode != null;

  Future<void> _loadPickupModeDefault(Future<String?> Function() load) async {
    try {
      final saved = PickupMode.fromValue(await load());
      if (saved == null || _disposed) return;
      _defaultPickupMode = saved;
      _pickupMode ??= saved;
      notifyListeners();
    } catch (_) {
      // No saved default; the sheet is shown.
    }
  }

  Future<void> setPickupMode(
    PickupMode mode, {
    required bool makeDefault,
  }) async {
    _pickupMode = mode;
    _defaultPickupMode = makeDefault ? mode : null;
    notifyListeners();
    try {
      await _savePickupModeDefault(makeDefault ? mode.value : null);
    } catch (_) {
      // The choice still applies to this booking.
    }
  }

  List<VehicleModel> get vehicles => List.unmodifiable(_vehicles);
  String? get selectedVehicleId => _selectedVehicleId;

  /// True for the cheapest vehicle when there is more than one to compare.
  bool isLowestFare(VehicleModel vehicle) {
    if (_vehicles.length < 2 || vehicle.quote.total <= 0) return false;
    return _vehicles.every((other) => vehicle.quote.total <= other.quote.total);
  }

  bool _goodsDeclared = false;
  bool _declarationAttempted = false;

  /// Prohibited Goods confirmation (T&C touchpoint: after vehicle selection,
  /// before payment). Required before Find Driver.
  bool get goodsDeclared => _goodsDeclared;

  /// True once Find Driver was tapped without ticking the declaration.
  bool get showDeclarationError => _declarationAttempted && !_goodsDeclared;

  void setGoodsDeclared(bool value) {
    _goodsDeclared = value;
    notifyListeners();
  }

  /// Marks a blocked attempt so the error shows; true when allowed to go on.
  bool requireGoodsDeclaration() {
    if (_goodsDeclared) return true;
    _declarationAttempted = true;
    notifyListeners();
    return false;
  }

  bool get capacityShare => _capacityShare;
  bool get isFindingDriver => _isFindingDriver;

  bool _isStartingBooking = false;

  /// From the Instant / Wait & Save choice until the booking screen opens or
  /// the attempt fails; Find Driver shows loading and ignores taps.
  bool get isStartingBooking => _isStartingBooking;

  bool _bookingFlowRunning = false;

  /// Runs the whole Find Driver flow (dialogs, socket, load creation) once.
  /// Taps while it runs are ignored, so a second tap in a gap between steps
  /// can never create a second load.
  Future<void> runBookingFlow(Future<void> Function() flow) async {
    if (_bookingFlowRunning) return;
    _bookingFlowRunning = true;
    try {
      await flow();
    } finally {
      _bookingFlowRunning = false;
    }
  }

  void setStartingBooking(bool value) {
    if (_isStartingBooking == value) return;
    _isStartingBooking = value;
    if (!_disposed) notifyListeners();
  }

  String? get findDriverError => _findDriverError;
  VehicleModel? get selectedVehicle {
    for (final vehicle in _vehicles) {
      if (vehicle.id == _selectedVehicleId) return vehicle;
    }
    return null;
  }

  void selectVehicle(String id) {
    if (_selectedVehicleId == id) return;
    final vehicle = _vehicles.where((item) => item.id == id).firstOrNull;
    if (vehicle?.quote.hasNoDriversNearby ?? false) return;
    _selectedVehicleId = id;
    notifyListeners();
  }

  void setCapacityShare(bool value) {
    _capacityShare = value;
    notifyListeners();
  }

  Future<bool> chooseVehicle({double searchRadiusKm = 10}) async {
    final vehicle = selectedVehicle;
    if (vehicle == null || _estimate == null || _estimate.estimateId.isEmpty) {
      _findDriverError = 'Estimate or selected vehicle is missing';
      notifyListeners();
      return false;
    }
    if (_isFindingDriver) return false;
    _isFindingDriver = true;
    _findDriverError = null;
    notifyListeners();
    try {
      final response = await _apiService.post(ApiEndpoints.chooseLoadVehicle, {
        'estimateId': _estimate.estimateId,
        'vehicleClass': vehicle.id,
        'searchRadiusKm': searchRadiusKm,
      }, requiresAuth: true);
      _loadId = _readLoadId(response);
      return true;
    } catch (error) {
      _findDriverError = error is ApiException
          ? error.message
          : userFacingError(error);
      return false;
    } finally {
      _isFindingDriver = false;
      notifyListeners();
    }
  }

  String? _loadId;

  /// Load created by the last successful [chooseVehicle], used to cancel the
  /// search before the socket reports it.
  String? get loadId => _loadId;

  static String? _readLoadId(dynamic response) {
    Object? pick(Object? map) {
      if (map is! Map) return null;
      return map['loadId'] ?? map['id'] ?? map['_id'] ?? pick(map['load']);
    }

    final id =
        (response is Map ? pick(response['data']) : null) ?? pick(response);
    final text = id?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
