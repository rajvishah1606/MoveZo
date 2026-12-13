import '../../order/model/order_reference.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/utils/vehicle_category.dart';
import '../../../core/constants/vehicle_policy.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import 'package:image_picker/image_picker.dart';

import '../../fare estimation/model/pricing_estimate_request.dart';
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
  /// without a row (unknown classes) keep their previous card copy.
  VehicleSpec? get spec => VehicleSpec.forClass(id);

  String get name =>
      VehicleSpec.nameKeyFor(id)?.tr() ??
      switch (id) {
        'cycle' => 'Cycle',
        'truck_19ft' => 'Truck 19 ft',
        _ =>
          id
              .split('_')
              .where((word) => word.isNotEmpty)
              .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
              .join(' ')
              // "9ft" reads "9 ft", as the named vehicles do.
              .replaceAllMapped(RegExp(r'(\d)ft\b'), (m) => '${m[1]} ft'),
      };

  String get capacityLabel {
    final spec = this.spec;
    if (spec != null) {
      return 'vehicle_spec_weight'.tr(args: ['${spec.maxWeightKg}']);
    }
    return switch (id) {
      'cycle' => 'Up to 5 kg',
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
      'cycle' => 'Best for small parcels',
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
    return [
      if (savings.ecoDeliveryDiscount > 0) 'green_choice'.tr(),
      if (savings.smartReturnDiscount > 0) 'save_more'.tr(),
      if (lowestFare) 'lower_cost'.tr(),
      if (savings.capacityShareDiscount > 0) poolingLabel,
    ].take(2).toList();
  }

  /// "Pooling 12% off", or just "Pooling" without a percentage.
  String get poolingLabel {
    final savings = quote.savings;
    final percent = savings.withoutSavings > 0
        ? (savings.capacityShareDiscount / savings.withoutSavings * 100).round()
        : 0;
    return percent > 0
        ? 'vehicle_chip_pooling_off'.tr(args: ['$percent'])
        : 'vehicle_chip_pooling'.tr();
  }
}

class VehicleSelectionProvider extends ChangeNotifier {
  VehicleSelectionProvider({
    PricingEstimateResponse? estimate,
    ApiService? apiService,
    Future<String?> Function()? loadPickupModeDefault,
    Future<void> Function(String?)? savePickupModeDefault,
    this.isScheduled = false,
    PricingEstimateRequest? request,
    List<XFile> files = const [],
    String senderName = '',
    String senderPhone = '',
  }) : _estimate = estimate,
       _request = request,
       _files = files,
       _senderName = senderName,
       _senderPhone = senderPhone,
       _vehicles =
           estimate?.vehicles
               .where((quote) => _takesStops(quote, estimate))
               .map(VehicleModel.new)
               .toList() ??
           [],
       _apiService = apiService ?? ApiService(),
       _savePickupModeDefault =
           savePickupModeDefault ?? AppPreferences.setPickupModeDefault {
    _capacityShare = estimate?.options.capacityShare ?? false;
    _defaultLoaded = _loadPickupModeDefault(
      loadPickupModeDefault ?? AppPreferences.getPickupModeDefault,
    );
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

  PricingEstimateResponse? _estimate;
  PricingEstimateRequest? _request;
  final List<XFile> _files;
  String _senderName;
  String _senderPhone;

  /// What the current fares were quoted for, with every route change made here.
  PricingEstimateRequest? get request => _request;

  /// The person at the pickup; empty means the customer themselves.
  String get senderName => _senderName;
  String get senderPhone => _senderPhone;
  List<VehicleModel> _vehicles;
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

  bool get capacityShare => _capacityShare;
  bool get isFindingDriver => _isFindingDriver;

  bool _isStartingBooking = false;

  /// From the Instant / Wait & Save choice until the booking screen opens or
  /// the attempt fails; Find Driver shows loading and ignores taps.
  bool get isStartingBooking => _isStartingBooking;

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

  // ---- Promo code ----------------------------------------------------------
  //
  // The backend owns promo codes: the code goes in the pricing-estimate
  // request (`promoCode`), and the estimate that comes back carries the
  // discounted vehicle totals. The app shows those totals as they are, never
  // works out a discount itself, and does not send the code again when the
  // vehicle is chosen (the saved estimate is revalidated by the backend).

  bool _isApplyingPromo = false;
  String? _promoError;

  bool get isApplyingPromo => _isApplyingPromo;

  /// The promo code the backend applied to the current estimate, or null.
  String? get promoCode {
    final code = _estimate?.promoCode ?? '';
    return code.isEmpty ? null : code;
  }

  /// The server's message when the last code was refused, else null.
  String? get promoError => _promoError;

  /// What the customer typed ("#movezo20 " -> "MOVEZO20").
  static String normalizePromo(String input) =>
      input.replaceAll('#', '').trim().toUpperCase();

  /// Rupees the backend took off [quote] (already inside its total).
  double promoDiscountFor(VehicleQuote quote) => quote.promoDiscount;

  /// Prices the trip again with [input] as the promo code: the same request
  /// (and photos) as before, plus `promoCode`. True when the backend accepts
  /// it; otherwise [promoError] holds its message and the estimate is kept.
  Future<bool> applyPromoCode(
    String input, {
    required PricingEstimateRequest request,
    List<XFile> files = const [],
  }) {
    final code = normalizePromo(input);
    if (code.isEmpty) {
      _promoError = 'promo_code_empty';
      notifyListeners();
      return Future.value(false);
    }
    return _requote(request.withPromoCode(code), files);
  }

  /// Prices the trip again without a promo code.
  Future<bool> removePromoCode({
    required PricingEstimateRequest request,
    List<XFile> files = const [],
  }) => _requote(request.withPromoCode(''), files);

  // ---- Route changes -------------------------------------------------------

  /// Why the last route change could not be priced.
  String? get routeError => _promoError;

  /// New fares are being fetched for a changed route.
  bool get isRepricing => _isApplyingPromo;

  /// Prices the trip again for a changed pickup, drop or list of stops. The
  /// route (and its people) only change once the server has priced it.
  Future<bool> changeRoute({
    PricingPoint? pickup,
    PricingPoint? drop,
    List<PricingPoint>? stops,
    (String, String)? sender,
    (String, String)? receiver,
  }) async {
    final base = _request;
    if (base == null) return false;
    final points = [
      pickup ?? base.pickup,
      ...stops ?? base.stops,
      drop ?? base.drop,
    ];
    // Straight-line sum through every stop, as Add More Details prices it.
    var meters = 0.0;
    for (var i = 1; i < points.length; i++) {
      meters += Geolocator.distanceBetween(
        points[i - 1].lat,
        points[i - 1].lng,
        points[i].lat,
        points[i].lng,
      );
    }
    final changed = await _requote(
      base.withRoute(
        pickup: pickup,
        drop: drop,
        stops: stops,
        receiverName: receiver?.$1,
        receiverPhone: receiver?.$2,
        distanceKm: double.parse((meters / 1000).toStringAsFixed(2)),
      ),
      _files,
    );
    if (changed && sender != null) {
      _senderName = sender.$1;
      _senderPhone = sender.$2;
    }
    return changed;
  }

  /// Turns the trip around: drop → stops (reversed) → pickup. The people stay
  /// with their places. [self] is the customer, who is the sender when no
  /// other sender was entered.
  Future<bool> swapRoute({(String, String)? self}) {
    final base = _request;
    if (base == null) return Future.value(false);
    final sender = _senderPhone.isEmpty ? self : (_senderName, _senderPhone);
    return changeRoute(
      pickup: base.drop,
      drop: base.pickup,
      stops: base.stops.reversed.toList(),
      // Without a known sender the receiver would be lost, so nobody moves.
      sender: sender == null ? null : (base.receiverName, base.receiverPhone),
      receiver: sender,
    );
  }

  Future<bool> _requote(
    PricingEstimateRequest request,
    List<XFile> files,
  ) async {
    if (_isApplyingPromo) return false;
    _isApplyingPromo = true;
    _promoError = null;
    notifyListeners();
    try {
      final response = await _apiService.multipartPost(
        ApiEndpoints.pricingEstimate,
        fields: request.toMultipartFields(),
        fileArrays: {
          if (files.isNotEmpty)
            'files': files.map((file) => file.path).toList(),
        },
        requiresAuth: true,
      );
      var next = PricingEstimateResponse.fromApi(response);
      if (next.vehicles.isEmpty) {
        throw const FormatException('No vehicle options returned');
      }
      // The API may not echo the stops back.
      if (next.route.stops.isEmpty && request.stops.isNotEmpty) {
        next = next.copyWith(
          route: next.route.copyWith(
            stops: [
              for (final stop in request.stops)
                PricingLocation(
                  address: stop.address,
                  pin: stop.pin,
                  lat: stop.lat,
                  lng: stop.lng,
                ),
            ],
          ),
        );
      }
      _estimate = next;
      _request = request;
      _vehicles = next.vehicles
          .where((quote) => _takesStops(quote, next))
          .map(VehicleModel.new)
          .toList();
      // The chosen vehicle may not serve the new route.
      if (selectedVehicle?.quote.hasNoDriversNearby ?? true) {
        _selectedVehicleId = null;
      }
      return true;
    } catch (error) {
      _promoError = error is ApiException
          ? error.message
          : userFacingError(error);
      return false;
    } finally {
      _isApplyingPromo = false;
      notifyListeners();
    }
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
    final estimate = _estimate;
    if (vehicle == null || estimate == null || estimate.estimateId.isEmpty) {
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
        // The promo code is already in this estimate; it is not sent again.
        'estimateId': estimate.estimateId,
        'vehicleClass': vehicle.id,
        'searchRadiusKm': searchRadiusKm,
      }, requiresAuth: true);
      _loadId = _readLoadId(response);
      _orderReference = orderReferenceIn(
        response is Map
            ? (response['data'] is Map ? response['data'] : response)
            : null,
      );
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

  /// The server's order number from the last booking, when it sent one.
  String? _orderReference;
  String? get orderReference => _orderReference;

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
