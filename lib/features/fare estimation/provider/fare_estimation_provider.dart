import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/shared_preferences.dart';
import '../model/goods_type_model.dart';
import '../model/pricing_estimate_request.dart';
import '../model/pricing_estimate_response.dart';
import '../model/weight_option_model.dart';
import '../../../core/services/api_error_message.dart';
import '../../../core/services/server_message.dart';
import '../../../core/utlis/input_validators.dart';
import '../../../core/services/vehicle_image_cache.dart';

class FareEstimationProvider extends ChangeNotifier {
  FareEstimationProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService() {
    weightController.addListener(_onWeightTyped);
  }

  /// Weight bands matched to the vehicle classes (2 Wheeler → Truck 14 ft).
  /// Pricing only receives [weightKg], so the app owns these bands instead of
  /// the load-weight-options API. Labels are translation keys.
  static const List<WeightOptionModel> vehicleWeightBands = [
    WeightOptionModel(id: 'up_to_20_kg', label: 'up_to_20_kg', weightKg: 20),
    WeightOptionModel(id: 'up_to_500_kg', label: 'up_to_500_kg', weightKg: 500),
    WeightOptionModel(id: 'up_to_750_kg', label: 'up_to_750_kg', weightKg: 750),
    WeightOptionModel(
      id: 'up_to_1500_kg',
      label: 'up_to_1500_kg',
      weightKg: 1500,
    ),
    WeightOptionModel(
      id: 'up_to_2500_kg',
      label: 'up_to_2500_kg',
      weightKg: 2500,
    ),
  ];

  final ApiService _apiService;

  /// Weight pre-filled in the Enter Weight field.
  static const double defaultWeightKg = 5;

  /// Enter Weight field. The customer can type any weight; tapping a band
  /// chip below it writes that band's kg here.
  final TextEditingController weightController = TextEditingController(
    text: _formatKg(defaultWeightKg),
  );
  double _weightKg = defaultWeightKg;
  GoodsTypeModel? _selectedGoodsType;
  final List<GoodsTypeModel> _goodsTypes = [];
  bool _isLoadingGoodsTypes = false;
  String? _goodsTypesError;
  bool _isFragile = false;
  bool _isEcoDelivery = false;
  bool _isSmartReturnSaver = false;
  String _selectedFlexibility = '±2 Hour';

  /// Figma Pickup Flexibility chips. The discount for each is the
  /// server's; the app no longer keeps its own percentage table (removed
  /// 12 Dec 2026 with the savings banner, on Om's suggestion).
  final List<String> _flexibilityOptions = const [
    '±1 Hour',
    '±2 Hour',
    '±4 Hour',
    '±5 Hour',
  ];
  bool _isCapacityShare = false;
  int _loaderCount = 0;
  bool _isEstimating = false;
  String? _estimateError;
  PricingEstimateResponse? _estimateResponse;
  final ImagePicker _imagePicker = ImagePicker();
  final List<XFile> _selectedMedia = [];
  double? _mediaUploadProgress;

  static const int maxShipmentImageBytes = 10 * 1024 * 1024;

  /// Phone photos are scaled down to this width and compressed when picked,
  /// before the size check.
  static const double shipmentImageMaxWidth = 1920;
  static const int shipmentImageQuality = 80;
  static const int maxShipmentImages = 5;

  static const String shipmentImageTooLargeErrorKey =
      'shipment_image_too_large';

  /// A picked photo's file disappeared before upload (Android or the picker
  /// cleared its cache); those photos were removed and must be re-added.
  static const String shipmentImagesMissingErrorKey = 'shipment_images_missing';

  /// Where picked photos are copied so the picker's temporary cache files
  /// (`cache/scaled_*.jpg`, deleted at any time) are never uploaded.
  /// Overridable in tests.
  Directory Function() shipmentMediaDirectory = () =>
      Directory('${Directory.systemTemp.path}/shipment_media');

  /// Our copy's path → the picker's original path (duplicate detection).
  final Map<String, String> _mediaSources = {};

  final TextEditingController nameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController notesController = TextEditingController();

  /// Band chip matching the typed weight, or null for any other value.
  WeightOptionModel? get selectedWeightOption {
    for (final band in vehicleWeightBands) {
      if (band.weightKg == _weightKg) return band;
    }
    return null;
  }

  /// Whether the Enter Weight field holds a usable weight.
  static const double minWeightKg = 0.1;
  static const double maxWeightKg = 2500;
  static const int maxLoaders = 4;
  static const _imageExtensions = {'jpg', 'jpeg', 'png', 'heic', 'heif'};
  static const shipmentImageTypeErrorKey = 'v_photo_type';

  bool get hasValidWeight =>
      _weightKg >= minWeightKg && _weightKg <= maxWeightKg;
  List<WeightOptionModel> get weightOptions => vehicleWeightBands;
  GoodsTypeModel? get selectedGoodsType => _selectedGoodsType;
  List<GoodsTypeModel> get goodsTypes => List.unmodifiable(_goodsTypes);
  bool get isLoadingGoodsTypes => _isLoadingGoodsTypes;
  String? get goodsTypesError => _goodsTypesError;
  String get selectedGoodsTypeValue => _selectedGoodsType?.value ?? '';
  bool get isFragile => _isFragile;
  bool get isEcoDelivery => _isEcoDelivery;
  bool get isSmartReturnSaver => _isSmartReturnSaver;
  String get selectedFlexibility => _selectedFlexibility;
  List<String> get flexibilityOptions => _flexibilityOptions;
  bool get isCapacityShare => _isCapacityShare;
  int get loaderCount => _loaderCount;

  /// "Do you need loader?" is offered for every band above Up to 20 kg.
  bool get isLoaderAvailable => _weightKg > 20;

  /// Smart Return Saver and Capacity Share are offered only above this weight.
  /// Smart Return Saver and Capacity Share are offered from the 750 kg
  /// (Tata Ace) band upwards.
  static const double shareableMinKg = 750;
  bool get isShareableLoad => _weightKg >= shareableMinKg;

  bool get isEstimating => _isEstimating;
  String? get estimateError => _estimateError;
  PricingEstimateResponse? get estimateResponse => _estimateResponse;
  List<XFile> get selectedMedia => List.unmodifiable(_selectedMedia);
  List<String> get shipmentMediaUrls => const [];
  bool get canAddShipmentImages =>
      !_isEstimating && _selectedMedia.length < maxShipmentImages;

  /// 0–1 while shipment photos are being sent with the pricing estimate;
  /// `null` when no upload is in progress.
  double? get mediaUploadProgress => _mediaUploadProgress;
  bool get isUploadingMedia => _mediaUploadProgress != null;
  double get weightKg => _weightKg;
  int get flexibilityHours => int.parse(
    RegExp(r'\d+').firstMatch(_selectedFlexibility)?.group(0) ?? '1',
  );

  Future<bool> estimate(
    PricingEstimateRequest request, {
    List<XFile> files = const [],
  }) async {
    if (_isEstimating) return false;
    // Every order is priced here, whichever screen chose the route.
    if (InputValidators.isDropTooClose(
      request.pickup.lat,
      request.pickup.lng,
      request.drop.lat,
      request.drop.lng,
    )) {
      _estimateError = localizedOr(
        'v_drop_too_close',
        'Please select a drop-off location at least 1 km away to place your order.',
      );
      notifyListeners();
      return false;
    }
    // A photo deleted after it was picked would fail the whole multipart
    // request (PathNotFoundException): remove it and ask to re-add instead.
    if (files.any(_isMissing)) {
      _dropMissingMedia();
      _estimateError = shipmentImagesMissingErrorKey;
      notifyListeners();
      return false;
    }
    _isEstimating = true;
    _estimateError = null;
    if (files.isNotEmpty) _mediaUploadProgress = 0;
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
        onSendProgress: files.isEmpty ? null : _updateUploadProgress,
      );
      var parsed = PricingEstimateResponse.fromApi(response);
      // Trip/order payloads carry no artwork; remember it per class.
      unawaited(
        VehicleImageCache.rememberAll({
          for (final vehicle in parsed.vehicles)
            vehicle.vehicleClass: vehicle.imageUrl,
        }),
      );
      // Keep the requested intermediate stops visible even if the API does
      // not echo them back in `route.stops`.
      if (parsed.route.stops.isEmpty && request.stops.isNotEmpty) {
        parsed = parsed.copyWith(
          route: parsed.route.copyWith(
            stops: request.stops
                .map(
                  (stop) => PricingLocation(
                    address: stop.address,
                    pin: stop.pin,
                    lat: stop.lat,
                    lng: stop.lng,
                  ),
                )
                .toList(growable: false),
          ),
        );
      }
      _estimateResponse = parsed;
      if (_estimateResponse!.vehicles.isEmpty) {
        throw const FormatException('No vehicle options returned');
      }
      return true;
    } catch (error) {
      _estimateError = error is ApiException
          ? error.message
          : userFacingError(error);
      return false;
    } finally {
      _isEstimating = false;
      _mediaUploadProgress = null;
      notifyListeners();
    }
  }

  void _updateUploadProgress(int sent, int total) {
    if (total <= 0) return;
    final next = (sent / total).clamp(0.0, 1.0);
    // Notify only on whole-percent changes to avoid rebuilding per chunk.
    if (_mediaUploadProgress != null &&
        (next * 100).floor() == (_mediaUploadProgress! * 100).floor()) {
      return;
    }
    _mediaUploadProgress = next;
    notifyListeners();
  }

  void clearAcceptedDraft() {
    nameController.clear();
    phoneController.clear();
    notesController.clear();
    _selectedMedia.clear();
    _estimateResponse = null;
    _estimateError = null;
    notifyListeners();
  }

  Future<bool> fetchGoodsTypes() async {
    if (_isLoadingGoodsTypes) return false;
    _isLoadingGoodsTypes = true;
    _goodsTypesError = null;
    notifyListeners();
    try {
      final response = await _apiService.get(
        ApiEndpoints.goodsTypes,
        requiresAuth: true,
      );
      final items = _goodsTypeList(response)
          .map(GoodsTypeModel.fromJson)
          .where((item) => item.name.isNotEmpty && item.value.isNotEmpty)
          .toList();
      _goodsTypes
        ..clear()
        ..addAll(items);
      // The last booking's goods type stays chosen until the customer changes
      // it; the very first time nothing is preselected.
      final saved = _selectedGoodsType == null
          ? await AppPreferences.getLastGoodsType()
          : null;
      final chosen = _selectedGoodsType?.value ?? saved?.firstOrNull;
      _selectedGoodsType = items
          .where((item) => item.value == chosen)
          .firstOrNull;
      if (saved != null && (_selectedGoodsType?.isOther ?? false)) {
        _otherGoodsText = saved.elementAtOrNull(1) ?? '';
      }
      return true;
    } catch (error) {
      _goodsTypesError = error is ApiException
          ? error.message
          : userFacingError(error);
      return false;
    } finally {
      _isLoadingGoodsTypes = false;
      notifyListeners();
    }
  }

  List<Map<String, dynamic>> _goodsTypeList(dynamic value) {
    if (value is List) {
      return value
          .whereType<Map>()
          .map(
            (item) => item.map((key, value) => MapEntry(key.toString(), value)),
          )
          .toList();
    }
    if (value is Map) {
      for (final key in const ['goodsTypes', 'items', 'data', 'result']) {
        final items = _goodsTypeList(value[key]);
        if (items.isNotEmpty || value[key] is List) return items;
      }
    }
    return [];
  }

  /// Opens the camera (one photo) or the gallery (up to the remaining slots).
  Future<String?> pickShipmentImages({
    ImageSource source = ImageSource.gallery,
  }) async {
    if (!canAddShipmentImages) return null;
    final remaining = maxShipmentImages - _selectedMedia.length;
    try {
      final List<XFile> images;
      if (source == ImageSource.camera || remaining == 1) {
        // pickMultiImage requires a limit of at least 2.
        final image = await _imagePicker.pickImage(
          source: source,
          imageQuality: shipmentImageQuality,
          maxWidth: shipmentImageMaxWidth,
        );
        images = image == null ? const [] : [image];
      } else {
        images = await _imagePicker.pickMultiImage(
          imageQuality: shipmentImageQuality,
          maxWidth: shipmentImageMaxWidth,
          limit: remaining,
        );
      }
      return addShipmentImages(images);
    } on MissingPluginException {
      return 'Image picker was just installed. Stop the app completely and run it again.';
    } on PlatformException catch (error) {
      return error.message ??
          (source == ImageSource.camera
              ? 'Unable to open the camera'
              : 'Unable to open the photo library');
    }
  }

  Future<String?> addShipmentImages(List<XFile> images) async {
    if (images.isEmpty) return null;
    var addedImage = false;
    var rejectedOversizedImage = false;
    var rejectedType = false;
    for (final image in images) {
      if (_selectedMedia.length >= maxShipmentImages) break;
      if (_selectedMedia.any((item) => item.path == image.path) ||
          _mediaSources.containsValue(image.path)) {
        continue;
      }
      final file = image.path.split('/').last;
      // A picker may hand over a file with no extension; leave that to the
      // server.
      if (file.contains('.') &&
          !_imageExtensions.contains(file.split('.').last.toLowerCase())) {
        rejectedType = true;
        continue;
      }
      if (await image.length() > maxShipmentImageBytes) {
        rejectedOversizedImage = true;
        continue;
      }
      final kept = await _keepCopy(image);
      if (kept.path != image.path) _mediaSources[kept.path] = image.path;
      _selectedMedia.add(kept);
      addedImage = true;
    }
    if (addedImage) notifyListeners();
    if (rejectedType) return shipmentImageTypeErrorKey;
    return rejectedOversizedImage ? shipmentImageTooLargeErrorKey : null;
  }

  void removeShipmentImage(XFile image) {
    if (_isEstimating) return;
    _selectedMedia.removeWhere((item) => item.path == image.path);
    _deleteCopy(image.path);
    notifyListeners();
  }

  /// Copies a picked photo into [shipmentMediaDirectory] so it survives the
  /// picker clearing its cache. Falls back to the original on any error.
  Future<XFile> _keepCopy(XFile image) async {
    try {
      final directory = shipmentMediaDirectory();
      await directory.create(recursive: true);
      final name = image.path.split(Platform.pathSeparator).last;
      final target =
          '${directory.path}/${DateTime.now().microsecondsSinceEpoch}_$name';
      await File(image.path).copy(target);
      return XFile(target, name: image.name, mimeType: image.mimeType);
    } catch (_) {
      return image;
    }
  }

  void _deleteCopy(String path) {
    if (_mediaSources.remove(path) == null) return;
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
    } catch (_) {
      // Best effort; the OS clears the temp folder eventually.
    }
  }

  /// A photo backed by a file path that no longer exists. In-memory photos
  /// (no path) are never "missing".
  static bool _isMissing(XFile file) =>
      file.path.isNotEmpty && !File(file.path).existsSync();

  /// Drops selected photos whose file no longer exists. Returns true when
  /// any were removed (the customer must add them again).
  bool _dropMissingMedia() {
    final missing = _selectedMedia.where(_isMissing).toList();
    if (missing.isEmpty) return false;
    for (final file in missing) {
      _selectedMedia.remove(file);
      _mediaSources.remove(file.path);
    }
    return true;
  }

  /// Sets the weight from a band chip, a number, or text like `'5 kg'`, and
  /// shows it in the Enter Weight field.
  void setWeight(dynamic weight) {
    final kg = switch (weight) {
      WeightOptionModel band => band.weightKg,
      num value => value.toDouble(),
      String text => _parseKg(text),
      _ => null,
    };
    if (kg == null) return;
    // The listener updates the weight and notifies.
    weightController.text = _formatKg(kg);
  }

  void _onWeightTyped() {
    final kg = _parseKg(weightController.text) ?? 0;
    if (kg == _weightKg) return;
    _weightKg = kg;
    // A hidden loader option must not be priced.
    if (!isLoaderAvailable) _loaderCount = 0;
    // Hidden options must not be priced either.
    if (!isShareableLoad) {
      _isSmartReturnSaver = false;
      _isCapacityShare = false;
    }
    notifyListeners();
  }

  static double? _parseKg(String text) => double.tryParse(
    RegExp(r'\d+(?:\.\d+)?').firstMatch(text)?.group(0) ?? '',
  );

  static String _formatKg(double kg) =>
      kg == kg.roundToDouble() ? kg.toInt().toString() : kg.toString();

  /// Description typed for the "Other" goods type; empty for any other type.
  String _otherGoodsText = '';
  String get otherGoodsText => _otherGoodsText;

  void setGoodsType(GoodsTypeModel type, {String otherText = ''}) {
    _selectedGoodsType = type;
    _otherGoodsText = type.isOther ? otherText.trim() : '';
    unawaited(
      AppPreferences.setLastGoodsType([
        type.value,
        if (_otherGoodsText.isNotEmpty) _otherGoodsText,
      ]),
    );
    notifyListeners();
  }

  void toggleFragile(bool value) {
    _isFragile = value;
    notifyListeners();
  }

  void toggleEcoDelivery(bool value) {
    _isEcoDelivery = value;
    notifyListeners();
  }

  void toggleSmartReturnSaver(bool value) {
    if (value && !isShareableLoad) return;
    _isSmartReturnSaver = value;
    notifyListeners();
  }

  void setFlexibility(String option) {
    _selectedFlexibility = option;
    notifyListeners();
  }

  void toggleCapacityShare(bool value) {
    if (value && !isShareableLoad) return;
    _isCapacityShare = value;
    notifyListeners();
  }

  void incrementLoader() {
    if (!isLoaderAvailable || _loaderCount >= maxLoaders) return;
    _loaderCount++;
    notifyListeners();
  }

  void decrementLoader() {
    if (_loaderCount > 0) {
      _loaderCount--;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    weightController.dispose();
    nameController.dispose();
    phoneController.dispose();
    notesController.dispose();
    super.dispose();
  }
}
