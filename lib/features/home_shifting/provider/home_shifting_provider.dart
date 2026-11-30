import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/api_service.dart';
import '../../../core/services/current_location_service.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utlis/input_validators.dart';
import '../model/home_shifting_models.dart';
import '../services/home_shifting_api.dart';
import '../../../core/services/api_error_message.dart';

class HomeCustomInventoryItem {
  HomeCustomInventoryItem({
    required this.title,
    required this.description,
    required this.image,
    this.quantity = 1,
  });

  final String title;
  final String description;
  final XFile image;
  final int quantity;
  String? id;
}

class HomeShiftingProvider extends ChangeNotifier {
  HomeShiftingProvider({
    HomeShiftingApi? api,
    CurrentLocationService? currentLocationService,
  }) : _api = api ?? HomeShiftingApi(),
       _currentLocationService =
           currentLocationService ?? const CurrentLocationService();

  final HomeShiftingApi _api;
  final CurrentLocationService _currentLocationService;

  final pickupController = TextEditingController();
  final dropController = TextEditingController();
  final receiverController = TextEditingController();
  final phoneController = TextEditingController();
  final instructionsController = TextEditingController();

  String? bookingId;
  String homeSize = '1_bhk';
  String homeType = 'Apartment';
  String dropHomeType = 'Apartment';
  bool pickupLongCarry = false;
  bool dropLongCarry = false;
  // Lift defaults to off for every new booking.
  bool pickupLiftAvailable = false;
  bool dropLiftAvailable = false;
  int floors = 1;
  int dropFloors = 1;
  HomeShiftingLocation? pickupLocation;
  HomeShiftingLocation? dropLocation;
  bool hasManualPickupLocation = false;
  bool isLocatingCurrentLocation = false;
  String? currentLocationError;

  List<HomeTimeSlot> timeSlots = const [];
  String preferredTime = '';
  String customTimeLabel = '';
  bool customDateSelected = false;
  DateTime preferredDate = DateTime.now().add(const Duration(days: 1));
  List<HomeInventoryOption> inventoryOptions = const [];
  final inventory = <String, int>{};
  final List<HomeCustomInventoryItem> _customInventory = [];
  List<HomeCustomInventoryItem> get customInventory =>
      List.unmodifiable(_customInventory);

  bool ecoDelivery = false;
  bool smartReturn = true;
  int flexibility = 1;
  int loaderCount = 0;
  bool packing = true;
  bool insurance = true;

  /// Home Shifting Terms consent: must be ticked by the customer (it is no
  /// longer pre-ticked) before the quote step.
  bool termsAccepted = false;

  HomeShiftingOptions? shiftingOptions;
  String? selectedVehicleClass;
  int selectedLabourCount = 0;
  HomeQuoteOptions? quoteOptions;
  List<HomeMoverBid> bids = const [];

  bool isLoading = false;
  String? errorMessage;

  String get preferredDateIso =>
      '${preferredDate.year.toString().padLeft(4, '0')}-'
      '${preferredDate.month.toString().padLeft(2, '0')}-'
      '${preferredDate.day.toString().padLeft(2, '0')}';

  void update(VoidCallback change) {
    change();
    errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    notifyListeners();
  }

  /// Starts a completely independent booking when the user enters the Home
  /// Shifting flow from Home. The provider is application-scoped, so without
  /// this reset a previously confirmed booking ID would be reused and the API
  /// would correctly reject the next details update as immutable.
  void startNewBooking() {
    bookingId = null;
    pickupController.clear();
    dropController.clear();
    receiverController.clear();
    phoneController.clear();
    instructionsController.clear();

    homeSize = '1_bhk';
    homeType = 'Apartment';
    dropHomeType = 'Apartment';
    pickupLongCarry = false;
    dropLongCarry = false;
    pickupLiftAvailable = false;
    dropLiftAvailable = false;
    floors = 1;
    dropFloors = 1;
    pickupLocation = null;
    dropLocation = null;
    hasManualPickupLocation = false;
    currentLocationError = null;

    preferredTime = '';
    customTimeLabel = '';
    customDateSelected = false;
    preferredDate = DateTime.now().add(const Duration(days: 1));
    inventory.updateAll((key, value) => 0);
    _customInventory.clear();

    ecoDelivery = false;
    smartReturn = true;
    flexibility = 1;
    loaderCount = 0;
    packing = true;
    insurance = true;
    termsAccepted = false;
    shiftingOptions = null;
    selectedVehicleClass = null;
    selectedLabourCount = 0;
    quoteOptions = null;
    bids = const [];
    errorMessage = null;
    notifyListeners();
  }

  void setLocation(bool pickup, HomeShiftingLocation location) {
    if (pickup) {
      pickupLocation = location;
      pickupController.text = location.displayAddress;
      hasManualPickupLocation = true;
      currentLocationError = null;
    } else {
      dropLocation = location;
      dropController.text = location.displayAddress;
    }
    errorMessage = null;
    notifyListeners();
  }

  /// Loads the device position for the initial From field. A later manual
  /// search/map selection is preserved and will never be overwritten by GPS.
  Future<bool> loadCurrentLocation() async {
    if (hasManualPickupLocation) return true;
    if (isLocatingCurrentLocation) return false;
    isLocatingCurrentLocation = true;
    currentLocationError = null;
    notifyListeners();
    try {
      final location = await _currentLocationService.resolve();
      if (hasManualPickupLocation) return true;
      pickupLocation = HomeShiftingLocation(
        address: location.address,
        latitude: location.latitude,
        longitude: location.longitude,
        society: '',
      );
      pickupController.text = pickupLocation!.address;
      AppLogger.debug(
        'Home Shifting current pickup: '
        '${location.latitude}, ${location.longitude}',
      );
      return true;
    } on CurrentLocationException catch (error) {
      currentLocationError = error.message;
      AppLogger.debug(
        'Home Shifting current location unavailable: ${error.message}',
      );
      return false;
    } catch (error) {
      currentLocationError =
          'Unable to detect your current location. Please try again.';
      AppLogger.debug('Home Shifting current location unavailable: $error');
      return false;
    } finally {
      isLocatingCurrentLocation = false;
      notifyListeners();
    }
  }

  Future<bool> loadReferenceData() => _run(() async {
    final results = await Future.wait([
      _api.getDateOptions(),
      _api.getInventoryOptions(),
    ]);
    timeSlots = results[0] as List<HomeTimeSlot>;
    inventoryOptions = defaultInventoryOptions(
      results[1] as List<HomeInventoryOption>,
    );
    if (preferredTime.isEmpty && timeSlots.isNotEmpty) {
      preferredTime = timeSlots.first.code;
    }
    for (final option in inventoryOptions) {
      inventory.putIfAbsent(option.code, () => 0);
    }
  });

  /// The four default Home inventory items, in display order.
  static const defaultInventoryItems = [
    ('bed', 'Bed'),
    ('cupboard', 'Cupboard'),
    ('table', 'Table'),
    ('fridge', 'Fridge'),
  ];

  /// Shows only [defaultInventoryItems]. Each reuses the matching API
  /// option's code (by code or name, e.g. `double_bed`) so saved quantities
  /// stay backend-compatible, and falls back to its own key otherwise.
  static List<HomeInventoryOption> defaultInventoryOptions(
    List<HomeInventoryOption> apiOptions,
  ) => [
    for (final (key, name) in defaultInventoryItems)
      HomeInventoryOption(
        code:
            apiOptions
                .where(
                  (option) =>
                      option.code.toLowerCase().contains(key) ||
                      option.name.toLowerCase().contains(key),
                )
                .firstOrNull
                ?.code ??
            key,
        name: name,
        description: '',
      ),
  ];

  Future<bool> submitDetails() => _run(() async {
    _validateDetails();
    final id = await _ensureDraft();
    await _api.savePickupDropDetails(id, {
      'homeSize': homeSize,
      'pickupDetails': _propertyDetails(
        homeType,
        pickupLongCarry,
        pickupLiftAvailable,
        floors,
      ),
      'dropDetails': _propertyDetails(
        dropHomeType,
        dropLongCarry,
        dropLiftAvailable,
        dropFloors,
      ),
      'receiver': {
        'name': receiverController.text.trim(),
        'phone': phoneController.text.trim(),
        if (instructionsController.text.trim().isNotEmpty)
          'instructions': instructionsController.text.trim(),
      },
    });
    await _api.savePickupLocation(id, pickupLocation!);
    await _api.saveDropLocation(id, dropLocation!);
  });

  /// Clear editable inputs only once the accepted booking reaches tracking.
  /// Keep bookingId and quote data for the remaining payment/ePOD flow. A
  /// later entry through [HomeShiftingDetailsScreen] calls [startNewBooking]
  /// before creating another draft.
  void clearAcceptedDraft() {
    dropController.clear();
    receiverController.clear();
    phoneController.clear();
    instructionsController.clear();
    _customInventory.clear();
    inventory.updateAll((key, value) => 0);
    notifyListeners();
  }

  Future<bool> submitDate() => _run(() async {
    if (preferredTime.isEmpty) {
      throw const FormatException('Please select a preferred time slot.');
    }
    await _api.saveDate(
      await _ensureDraft(),
      preferredDate: preferredDateIso,
      preferredTimeSlot: preferredTime,
    );
  });

  Future<bool> submitInventory() => _run(() async {
    if (!inventory.values.any((quantity) => quantity > 0) &&
        _customInventory.isEmpty) {
      throw const FormatException('Please add at least one inventory item.');
    }
    final id = await _ensureDraft();
    await _api.saveInventory(id, inventory);
    for (final item in _customInventory.where((item) => item.id == null)) {
      item.id = await _api.addCustomInventory(
        id,
        title: item.title,
        description: item.description,
        quantity: item.quantity,
        imagePath: item.image.path,
      );
    }
  });

  Future<bool> submitServicesAndLoadOptions() => _run(() async {
    if (!termsAccepted) {
      throw FormatException('legal_consent_required'.tr());
    }
    final id = await _ensureDraft();
    await _api.saveServices(id, {
      'ecoDelivery': ecoDelivery,
      'smartReturnSaver': smartReturn,
      'pickupFlexibilityHours': smartReturn ? flexibility : 0,
      'loaderCount': loaderCount.clamp(0, 8),
      'packing': true,
      'packingType': packing ? 'full' : 'partial',
      'protectShipment': insurance,
      'termsAccepted': termsAccepted,
    });
    shiftingOptions = await _api.getOptions(id);
    selectedVehicleClass = shiftingOptions!.recommendedVehicleClass;
    selectedLabourCount = shiftingOptions!.requiredLabourCount;
  });

  Future<bool> selectVehicleAndLoadQuote() => _run(() async {
    final vehicleClass = selectedVehicleClass;
    if (vehicleClass == null || vehicleClass.isEmpty) {
      throw const FormatException('Please select an eligible vehicle.');
    }
    final id = await _ensureDraft();
    await _api.selectOptions(
      id,
      vehicleClass: vehicleClass,
      labourCount: selectedLabourCount,
      packing: true,
      insurance: insurance,
    );
    quoteOptions = await _api.getQuoteOptions(id);
  });

  Future<bool> acceptInstantAndFindDriver() => _run(() async {
    final id = await _ensureDraft();
    await _api.selectQuoteMode(id, 'instant_price');
    await _api.acceptInstantPrice(id);
    await _api.confirm(id);
    await _api.findDriver(id);
  });

  Future<bool> loadBids({String sortBy = 'best_price'}) => _run(() async {
    final id = await _ensureDraft();
    await _api.selectQuoteMode(id, 'mover_bidding');
    bids = await _api.getBids(id, sortBy: sortBy);
  });

  Future<bool> acceptBidAndFindDriver(String bidId) => _run(() async {
    final id = await _ensureDraft();
    await _api.acceptBid(id, bidId);
    await _api.confirm(id);
    await _api.findDriver(id);
  });

  Future<String> _ensureDraft() async {
    if (bookingId?.isNotEmpty == true) return bookingId!;
    bookingId = await _api.createDraft();
    return bookingId!;
  }

  Map<String, dynamic> _propertyDetails(
    String type,
    bool longCarry,
    bool lift,
    int floor,
  ) => {
    'homeFloorType': type == 'Apartment' ? 'apartment' : 'independent_house',
    'longCarryOver75m': longCarry,
    'liftAvailable': lift,
    'floorNumber': floor,
  };

  void _validateDetails() {
    if (pickupLocation == null) {
      throw const FormatException('Please select a pick-up location.');
    }
    if (dropLocation == null) {
      throw const FormatException('Please select a drop location.');
    }
    final receiverError = InputValidators.required(
      receiverController.text,
      'Please enter the receiver name',
    );
    if (receiverError != null) throw FormatException(receiverError);
    final phoneError = InputValidators.mobileNumber(phoneController.text);
    if (phoneError != null) throw FormatException(phoneError);
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (isLoading) return false;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (error) {
      errorMessage = error is ApiException
          ? error.message
          : userFacingError(error);
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void changeInventory(String key, int delta) {
    inventory[key] = ((inventory[key] ?? 0) + delta).clamp(0, 99);
    errorMessage = null;
    notifyListeners();
  }

  void addCustomInventoryItem({
    required String title,
    required String description,
    required XFile image,
  }) {
    _customInventory.add(
      HomeCustomInventoryItem(
        title: title.trim(),
        description: description.trim(),
        image: image,
      ),
    );
    errorMessage = null;
    notifyListeners();
  }

  Future<void> removeCustomInventoryItem(HomeCustomInventoryItem item) async {
    final itemId = item.id;
    if (itemId != null && bookingId != null) {
      try {
        await _api.deleteCustomInventory(bookingId!, itemId);
      } catch (error) {
        errorMessage = error is ApiException
            ? error.message
            : userFacingError(error);
        notifyListeners();
        return;
      }
    }
    _customInventory.remove(item);
    notifyListeners();
  }

  @override
  void dispose() {
    pickupController.dispose();
    dropController.dispose();
    receiverController.dispose();
    phoneController.dispose();
    instructionsController.dispose();
    super.dispose();
  }
}
