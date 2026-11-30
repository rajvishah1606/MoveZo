import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/office_shifting_api.dart';
import '../../../core/services/api_error_message.dart';
import '../../../core/services/current_location_service.dart';

/// P-22 approximate size chips.
enum OfficeItemSize {
  small('Small'),
  medium('Medium'),
  large('Large');

  const OfficeItemSize(this.english);

  /// Wording sent to the API.
  final String english;
  String get labelKey => 'office_item_size_$name';
}

/// P-22 approximate weight chips.
enum OfficeItemWeight {
  under25('Under 25 kg'),
  from25To100('25–100 kg'),
  over100('Over 100 kg');

  const OfficeItemWeight(this.english);
  final String english;
  String get labelKey => 'office_item_weight_$name';
}

/// An Office "Other Item" (P-22): name, approximate size and weight,
/// quantity, dismantling/fragile flags and an optional note for the crew.
class OfficeCustomInventoryItem {
  OfficeCustomInventoryItem({
    required this.title,
    required this.description,
    required this.image,
    this.quantity = 1,
    this.size,
    this.weight,
    this.needsDismantling = false,
    this.fragile = false,
  });

  final String title;

  /// The crew note (may be empty).
  final String description;
  final XFile image;
  final int quantity;
  final OfficeItemSize? size;
  final OfficeItemWeight? weight;
  final bool needsDismantling;
  final bool fragile;
  bool isUploaded = false;

  /// `POST …/inventory/other` only has `description`, so the P-22 choices
  /// travel there: "Large · 25–100 kg · Needs dismantling · Fragile — note".
  String get apiDescription {
    final details = [
      if (size != null) size!.english,
      if (weight != null) weight!.english,
      if (needsDismantling) 'Needs dismantling',
      if (fragile) 'Fragile',
    ].join(' · ');
    final note = description.trim();
    if (details.isEmpty) return note;
    return note.isEmpty ? details : '$details — $note';
  }
}

class OfficeShiftingProvider extends ChangeNotifier {
  OfficeShiftingProvider({
    OfficeShiftingApi? api,
    CurrentLocationService? currentLocationService,
  }) : _api = api ?? OfficeShiftingApi(),
       _currentLocationService =
           currentLocationService ?? const CurrentLocationService();

  final OfficeShiftingApi _api;
  final CurrentLocationService _currentLocationService;
  String? bookingId;
  bool isLoading = false;
  String? errorMessage;
  final companyNameController = TextEditingController();
  final gstinController = TextEditingController();
  final contactNameController = TextEditingController();
  final contactNumberController = TextEditingController();
  final roleController = TextEditingController();
  final fromController = TextEditingController();
  final toController = TextEditingController();
  final siteContactController = TextEditingController();
  final sitePhoneController = TextEditingController();
  final crewInstructionsController = TextEditingController();
  String pickupOfficeFlatNo = '';
  String pickupBuildingTower = '';
  String dropOfficeFlatNo = '';
  String dropBuildingTower = '';
  // Lift defaults to off for every new booking.
  bool pickupLiftAvailable = false;
  bool dropLiftAvailable = false;
  int pickupFloorNumber = 1;
  int dropFloorNumber = 1;
  String dropBuildingAccessTime = 'business_hours';

  bool _isBusinessAccount = false;
  bool _isEcoDelivery = false;
  bool _isSmartReturnSaver = false;
  OfficeGstinStatus _gstinStatus = OfficeGstinStatus.none;
  String _gstinLegalName = '';

  /// GSTIN value the last check ran for, so each value is checked once.
  String? _checkedGstin;
  bool _disposed = false;
  int _pickupFlexibilityHours = 2;
  bool _itServiceRequired = true;
  DateTime? _moveDate;
  String _moveTime = '';
  String _moveTimeCode = '';
  String _surveyType = '';
  DateTime? _surveyDate;
  String _surveyTime = '';
  String _surveyTimeCode = '';
  final Map<String, int> _inventory = {
    'Workstations': 0,
    'Seats': 0,
    'Server': 0,
    'Heavy Assets': 0,
  };
  final List<OfficeCustomInventoryItem> _customInventory = [];
  double _fromLatitude = 23.0395;
  double _fromLongitude = 72.5660;
  double _toLatitude = 23.0732;
  double _toLongitude = 72.6347;
  String _fromPin = '';
  String _fromCity = '';
  String _fromState = '';
  String _toPin = '';
  String _toCity = '';
  String _toState = '';
  bool hasManualPickupLocation = false;
  bool isLocatingCurrentLocation = false;
  String? currentLocationError;

  bool get isBusinessAccount => _isBusinessAccount;
  bool get isEcoDelivery => _isEcoDelivery;
  bool get isSmartReturnSaver => _isSmartReturnSaver;
  OfficeGstinStatus get gstinStatus => _gstinStatus;
  String get gstinLegalName => _gstinLegalName;
  bool get isGstinVerified =>
      _gstinStatus == OfficeGstinStatus.saved ||
      _gstinStatus == OfficeGstinStatus.verified;
  int get pickupFlexibilityHours => _pickupFlexibilityHours;
  bool get itServiceRequired => _itServiceRequired;
  DateTime? get moveDate => _moveDate;

  String get moveTime => _moveTime;
  String get surveyType => _surveyType;
  DateTime? get surveyDate => _surveyDate;
  String get surveyTime => _surveyTime;
  Map<String, int> get inventory => Map.unmodifiable(_inventory);
  List<OfficeCustomInventoryItem> get customInventory =>
      List.unmodifiable(_customInventory);

  /// Scope Continue needs something to move: a count above 0 or an Other
  /// Item.
  bool get hasInventory =>
      _inventory.values.any((count) => count > 0) ||
      _customInventory.isNotEmpty;
  double get fromLatitude => _fromLatitude;
  double get fromLongitude => _fromLongitude;
  double get toLatitude => _toLatitude;
  double get toLongitude => _toLongitude;
  String get fromPin => _fromPin;
  String get fromCity => _fromCity;
  String get fromState => _fromState;
  String get toPin => _toPin;
  String get toCity => _toCity;
  String get toState => _toState;

  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    notifyListeners();
  }

  void setError(String message) {
    errorMessage = message;
    notifyListeners();
  }

  Future<bool> submitSiteConfiguration() async {
    if (isLoading) return false;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final genericPickup = {
        'address': fromController.text.trim(),
        'pin': _fromPin,
        'city': _fromCity,
        'state': _fromState,
        'lat': _fromLatitude,
        'lng': _fromLongitude,
      };
      final genericDrop = {
        'address': toController.text.trim(),
        'pin': _toPin,
        'city': _toCity,
        'state': _toState,
        'lat': _toLatitude,
        'lng': _toLongitude,
      };
      final officePickup = {
        'address': fromController.text.trim(),
        'officeFlatNo': pickupOfficeFlatNo,
        'buildingTower': pickupBuildingTower,
        'lat': _fromLatitude,
        'lng': _fromLongitude,
        'liftAvailable': pickupLiftAvailable,
        'floorNumber': pickupFloorNumber,
      };
      final officeDrop = {
        'address': toController.text.trim(),
        'officeFlatNo': dropOfficeFlatNo,
        'buildingTower': dropBuildingTower,
        'lat': _toLatitude,
        'lng': _toLongitude,
        'liftAvailable': dropLiftAvailable,
        'floorNumber': dropFloorNumber,
        'buildingAccessTime': dropBuildingAccessTime,
      };
      bookingId ??= await _api.createBooking(
        pickup: genericPickup,
        drop: genericDrop,
        moveDate: _moveDateTimeIso,
      );
      await _api.saveLocation(bookingId!, pickup: true, body: officePickup);
      await _api.saveLocation(bookingId!, pickup: false, body: officeDrop);
      await _api.saveSiteDetails(
        bookingId!,
        preferredTimeSlot: _moveTimeCode,
        preferredMoveDate: _moveDateIso,
        fullName: siteContactController.text.trim(),
        phone: sitePhoneController.text.trim(),
        instructions: crewInstructionsController.text,
      );
      await _api.saveInventory(bookingId!, {
        'workstations': _inventory['Workstations'] ?? 0,
        'seats': _inventory['Seats'] ?? 0,
        'servers': _inventory['Server'] ?? 0,
        'heavyAssets': _inventory['Heavy Assets'] ?? 0,
      });
      for (final item in _customInventory.where((item) => !item.isUploaded)) {
        await _api.addCustomInventory(
          bookingId!,
          title: item.title,
          description: item.apiDescription,
          quantity: item.quantity,
          imagePath: item.image.path,
        );
        item.isUploaded = true;
      }
      return true;
    } catch (error) {
      errorMessage = userFacingError(error);
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void clearAcceptedDraft() {
    companyNameController.clear();
    gstinController.clear();
    _gstinStatus = OfficeGstinStatus.none;
    _gstinLegalName = '';
    _checkedGstin = null;
    contactNameController.clear();
    contactNumberController.clear();
    roleController.clear();
    toController.clear();
    siteContactController.clear();
    sitePhoneController.clear();
    crewInstructionsController.clear();
    pickupOfficeFlatNo = '';
    pickupBuildingTower = '';
    dropOfficeFlatNo = '';
    dropBuildingTower = '';
    _customInventory.clear();
    _inventory.updateAll((key, value) => 0);
    notifyListeners();
  }

  Future<bool> scheduleSurvey() async {
    if (bookingId == null) {
      errorMessage = 'Office booking has not been created yet.';
      notifyListeners();
      return false;
    }
    try {
      await _api.scheduleSurvey(
        bookingId!,
        surveyType: _surveyType == 'home' ? 'home_visit' : _surveyType,
        surveyDate: _surveyDateIso,
        preferredTimeSlot: _surveyTimeCode,
      );
      return true;
    } catch (error) {
      errorMessage = userFacingError(error);
      notifyListeners();
      return false;
    }
  }

  String get _moveDateIso => _isoDate(_moveDate);
  String get _surveyDateIso => _isoDate(_surveyDate);

  String get _moveDateTimeIso =>
      _startOf(_moveDate, _moveTimeCode).toUtc().toIso8601String();

  /// Local start of the chosen move date and time, or null until both are set.
  DateTime? get moveStartDateTime => _moveDate == null || _moveTimeCode.isEmpty
      ? null
      : _startOf(_moveDate, _moveTimeCode);

  /// Local start of the chosen survey date and time, or null until both are set.
  DateTime? get surveyStartDateTime =>
      _surveyDate == null || _surveyTimeCode.isEmpty
      ? null
      : _startOf(_surveyDate, _surveyTimeCode);

  /// `yyyy-MM-dd`, defaulting to tomorrow when no date has been chosen.
  String _isoDate(DateTime? value) {
    final date = value ?? DateTime.now().add(const Duration(days: 1));
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  /// Combines [date] with the start of a `HH:mm-HH:mm` slot or `HH:mm` code.
  DateTime _startOf(DateTime? date, String timeCode) {
    final start = timeCode.split('-').first.trim();
    final time = RegExp(r'^\d{2}:\d{2}$').hasMatch(start) ? start : '00:00';
    return DateTime.parse('${_isoDate(date)}T$time:00');
  }

  String _timeCode(String value) => value.split(' – ').map(_to24Hour).join('-');

  String _to24Hour(String value) {
    final match = RegExp(r'^(\d{1,2}:\d{2})\s*(AM|PM)$').firstMatch(value);
    if (match == null) return value.trim();
    final bits = match.group(1)!.split(':');
    var hour = int.parse(bits[0]);
    if (match.group(2) == 'PM' && hour != 12) hour += 12;
    if (match.group(2) == 'AM' && hour == 12) hour = 0;
    return '${hour.toString().padLeft(2, '0')}:${bits[1]}';
  }

  void setBusinessAccount(bool value) {
    _isBusinessAccount = value;
    notifyListeners();
  }

  void setEcoDelivery(bool value) {
    _isEcoDelivery = value;
    notifyListeners();
  }

  void setSmartReturnSaver(bool value) {
    _isSmartReturnSaver = value;
    notifyListeners();
  }

  void setPickupFlexibility(int hours) {
    _pickupFlexibilityHours = hours;
    notifyListeners();
  }

  /// GSTIN format: 2-digit state code, PAN, entity, `Z`, checksum.
  static final gstinPattern = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
  );

  String get _gstin => gstinController.text.trim().toUpperCase();

  /// CA-60 (a): the account already holds a verified GSTIN, so it is shown
  /// greyed with Verified ✓ and never checked again.
  /// Book as business account is ON with a verified GSTIN, which the GST
  /// invoice needs; turned OFF, the invoice goes out without it.
  bool get invoiceWithoutGstin => isGstinVerified && !_isBusinessAccount;

  /// A verified GSTIN turns business account on and fills an empty company
  /// name from the GSTIN lookup.
  void _applyVerifiedGstin(String companyName) {
    _isBusinessAccount = true;
    final name = companyName.trim();
    if (name.isNotEmpty && companyNameController.text.trim().isEmpty) {
      companyNameController.text = name;
    }
  }

  void useSavedGstin(
    String gstin, {
    String legalName = '',
    String companyName = '',
  }) {
    // Status first: setting the text notifies the auto-check listener,
    // which must see `saved` and skip the API.
    _gstinStatus = OfficeGstinStatus.saved;
    _gstinLegalName = legalName;
    _checkedGstin = gstin.trim().toUpperCase();
    gstinController.text = _checkedGstin!;
    _applyVerifiedGstin(companyName);
    notifyListeners();
  }

  /// "Change" on a saved GSTIN: clears it so a new one can be typed.
  void changeGstin() {
    gstinController.clear();
    _gstinStatus = OfficeGstinStatus.none;
    _gstinLegalName = '';
    _checkedGstin = null;
    notifyListeners();
  }

  /// Called as the GSTIN is typed. Editing clears an old result; 15 valid
  /// characters trigger one automatic check per value (CA-60 b).
  Future<void> onGstinEdited(
    Future<({bool verified, String legalName, String companyName})> Function(
      String gstin,
    )
    check,
  ) async {
    if (_gstinStatus == OfficeGstinStatus.saved) return;
    final gstin = _gstin;
    if (gstin != _checkedGstin &&
        _gstinStatus != OfficeGstinStatus.checking &&
        _gstinStatus != OfficeGstinStatus.none) {
      _gstinStatus = OfficeGstinStatus.none;
      _gstinLegalName = '';
      notifyListeners();
    }
    if (gstin == _checkedGstin || !gstinPattern.hasMatch(gstin)) return;
    await verifyGstin(check);
  }

  /// Checks the current GSTIN (automatically, or the Verify retry button
  /// after a failure). Stale results for an edited value are ignored.
  Future<void> verifyGstin(
    Future<({bool verified, String legalName, String companyName})> Function(
      String gstin,
    )
    check,
  ) async {
    final gstin = _gstin;
    if (!gstinPattern.hasMatch(gstin) ||
        _gstinStatus == OfficeGstinStatus.checking) {
      return;
    }
    _checkedGstin = gstin;
    _gstinStatus = OfficeGstinStatus.checking;
    notifyListeners();
    final result = await check(gstin);
    if (_disposed) return;
    if (_gstin != gstin) {
      // Edited while checking: drop this result and check the new value.
      _gstinStatus = OfficeGstinStatus.none;
      _gstinLegalName = '';
      notifyListeners();
      await onGstinEdited(check);
      return;
    }
    _gstinStatus = result.verified
        ? OfficeGstinStatus.verified
        : OfficeGstinStatus.failed;
    _gstinLegalName = result.legalName;
    if (result.verified) _applyVerifiedGstin(result.companyName);
    notifyListeners();
  }

  /// The most of each item that can be counted.
  static int inventoryLimit(String item) =>
      const {'Server', 'Heavy Assets'}.contains(item) ? 50 : 500;

  void changeInventory(String item, int delta) {
    final current = _inventory[item] ?? 0;
    _inventory[item] = (current + delta).clamp(0, inventoryLimit(item));
    notifyListeners();
  }

  void addCustomInventoryItem({
    required String title,
    required String description,
    required XFile image,
    int quantity = 1,
    OfficeItemSize? size,
    OfficeItemWeight? weight,
    bool needsDismantling = false,
    bool fragile = false,
  }) {
    _customInventory.add(
      OfficeCustomInventoryItem(
        title: title.trim(),
        description: description.trim(),
        image: image,
        quantity: quantity < 1 ? 1 : quantity,
        size: size,
        weight: weight,
        needsDismantling: needsDismantling,
        fragile: fragile,
      ),
    );
    notifyListeners();
  }

  void removeCustomInventoryItem(OfficeCustomInventoryItem item) {
    _customInventory.remove(item);
    notifyListeners();
  }

  void setItServiceRequired(bool value) {
    _itServiceRequired = value;
    notifyListeners();
  }

  void setMoveDate(DateTime value) {
    _moveDate = DateTime(value.year, value.month, value.day);
    notifyListeners();
  }

  /// [label] is what the chip shows; [code] is the API value, derived from a
  /// "9:00 AM – 11:00 AM" slot label when omitted (custom times pass `HH:mm`).
  void setMoveTime(String label, {String? code}) {
    _moveTime = label;
    _moveTimeCode = code ?? _timeCode(label);
    notifyListeners();
  }

  void setSurveyType(String value) {
    _surveyType = value;
    notifyListeners();
  }

  void setSurveyDate(DateTime value) {
    _surveyDate = DateTime(value.year, value.month, value.day);
    notifyListeners();
  }

  /// Same contract as [setMoveTime].
  void setSurveyTime(String label, {String? code}) {
    _surveyTime = label;
    _surveyTimeCode = code ?? _timeCode(label);
    notifyListeners();
  }

  void setFromLocation(
    String address,
    double latitude,
    double longitude, {
    String pin = '',
    String city = '',
    String state = '',
  }) {
    hasManualPickupLocation = true;
    currentLocationError = null;
    fromController.text = address;
    _fromLatitude = latitude;
    _fromLongitude = longitude;
    _fromPin = pin;
    _fromCity = city;
    _fromState = state;
    notifyListeners();
  }

  /// Prefills pickup from the device, matching Home Shifting: shows a loading
  /// state and keeps a user-facing [currentLocationError] when unavailable.
  Future<bool> loadCurrentLocation() async {
    if (hasManualPickupLocation || fromController.text.trim().isNotEmpty) {
      return true;
    }
    if (isLocatingCurrentLocation) return false;
    isLocatingCurrentLocation = true;
    currentLocationError = null;
    notifyListeners();
    try {
      final location = await _currentLocationService.resolve();
      if (hasManualPickupLocation) return true;
      _fromLatitude = location.latitude;
      _fromLongitude = location.longitude;
      _fromPin = location.pin;
      _fromCity = location.city;
      _fromState = location.state;
      fromController.text = location.address;
      return true;
    } on CurrentLocationException catch (error) {
      currentLocationError = error.message;
      return false;
    } catch (_) {
      currentLocationError =
          'Unable to detect your current location. Please try again.';
      return false;
    } finally {
      isLocatingCurrentLocation = false;
      notifyListeners();
    }
  }

  void setToLocation(
    String address,
    double latitude,
    double longitude, {
    String pin = '',
    String city = '',
    String state = '',
  }) {
    toController.text = address;
    _toLatitude = latitude;
    _toLongitude = longitude;
    _toPin = pin;
    _toCity = city;
    _toState = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    companyNameController.dispose();
    gstinController.dispose();
    contactNameController.dispose();
    contactNumberController.dispose();
    roleController.dispose();
    fromController.dispose();
    toController.dispose();
    siteContactController.dispose();
    sitePhoneController.dispose();
    crewInstructionsController.dispose();
    super.dispose();
  }
}

/// CA-60 GSTIN states on Company Details.
enum OfficeGstinStatus {
  /// Empty, incomplete, or edited since the last check.
  none,

  /// Pre-filled from a verified GSTIN in Account; no API call.
  saved,
  checking,

  /// Verified now (and saved to Account).
  verified,

  /// Could not verify; the Verify button retries.
  failed,
}
