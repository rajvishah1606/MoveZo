import 'dart:async';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../model/home_shifting_models.dart';
import '../../../core/services/vehicle_image_cache.dart';

class HomeShiftingApi {
  HomeShiftingApi({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  Future<String> createDraft() async {
    final response = await _apiService.post(
      ApiEndpoints.createHomeShiftingBooking,
      const {'moveType': 'home'},
      requiresAuth: true,
    );
    final bookingId = homeDataMap(response)['bookingId']?.toString() ?? '';
    if (bookingId.isEmpty) {
      throw const FormatException('Home Shifting booking ID is missing.');
    }
    return bookingId;
  }

  Future<List<HomeTimeSlot>> getDateOptions() async {
    final response = await _apiService.get(
      ApiEndpoints.homeShiftingDateOptions,
      requiresAuth: true,
    );
    final value = homeDataMap(response)['timeSlots'];
    return value is List
        ? value
              .whereType<Map>()
              .map((item) => HomeTimeSlot.fromJson(_stringMap(item)))
              .where((item) => item.code.isNotEmpty && item.label.isNotEmpty)
              .toList()
        : const [];
  }

  Future<List<HomeInventoryOption>> getInventoryOptions() async {
    final response = await _apiService.get(
      ApiEndpoints.homeShiftingInventoryOptions,
      requiresAuth: true,
    );
    final value = homeDataMap(response)['items'];
    return value is List
        ? value
              .whereType<Map>()
              .map((item) => HomeInventoryOption.fromJson(_stringMap(item)))
              .where((item) => item.code.isNotEmpty && item.name.isNotEmpty)
              .toList()
        : const [];
  }

  Future<void> savePickupDropDetails(
    String bookingId,
    Map<String, dynamic> body,
  ) => _patch(bookingId, 'pickup-drop-details', body);

  Future<void> savePickupLocation(
    String bookingId,
    HomeShiftingLocation location,
  ) => _patch(bookingId, 'pickup-location', location.toJson());

  Future<void> saveDropLocation(
    String bookingId,
    HomeShiftingLocation location,
  ) => _patch(bookingId, 'drop-location', location.toJson());

  Future<void> saveDate(
    String bookingId, {
    required String preferredDate,
    required String preferredTimeSlot,
  }) => _patch(bookingId, 'date-availability', {
    'preferredDate': preferredDate,
    'preferredTimeSlot': preferredTimeSlot,
  });

  Future<void> saveInventory(String bookingId, Map<String, int> quantities) =>
      _patch(bookingId, 'inventory', {
        'items': quantities.entries
            .map((entry) => {'code': entry.key, 'quantity': entry.value})
            .toList(),
      });

  Future<String> addCustomInventory(
    String bookingId, {
    required String title,
    required String description,
    required int quantity,
    required String imagePath,
  }) async {
    final response = await _apiService.multipartPost(
      ApiEndpoints.homeShifting(bookingId, 'inventory/other'),
      fields: {
        'title': title,
        if (description.trim().isNotEmpty) 'description': description.trim(),
        'quantity': quantity.toString(),
      },
      files: {'file': imagePath},
      requiresAuth: true,
    );
    return homeDataMap(response)['id']?.toString() ?? '';
  }

  Future<void> deleteCustomInventory(String bookingId, String itemId) =>
      _apiService.delete(
        ApiEndpoints.homeShifting(bookingId, 'inventory/other/$itemId'),
        requiresAuth: true,
      );

  Future<void> saveServices(String bookingId, Map<String, dynamic> body) =>
      _patch(bookingId, 'services', body);

  Future<Map<String, dynamic>> getFlow(String bookingId) async => homeDataMap(
    await _apiService.get(
      ApiEndpoints.homeShifting(bookingId, 'flow'),
      requiresAuth: true,
    ),
  );

  Future<HomeShiftingOptions> getOptions(String bookingId) async {
    final options = HomeShiftingOptions.fromJson(
      homeDataMap(
        await _apiService.get(
          ApiEndpoints.homeShifting(bookingId, 'options'),
          requiresAuth: true,
        ),
      ),
    );
    // Trip/order payloads carry no artwork; remember it per class.
    unawaited(
      VehicleImageCache.rememberAll({
        for (final vehicle in options.vehicleOptions)
          vehicle.vehicleClass: vehicle.imageUrl,
      }),
    );
    return options;
  }

  Future<void> selectOptions(
    String bookingId, {
    required String vehicleClass,
    required int labourCount,
    required bool packing,
    required bool insurance,
  }) => _post(bookingId, 'select-options', {
    'vehicleClass': vehicleClass,
    'labourCount': labourCount,
    'packing': packing,
    'insurance': insurance,
  });

  Future<HomeQuoteOptions> getQuoteOptions(String bookingId) async =>
      HomeQuoteOptions.fromJson(
        homeDataMap(
          await _apiService.get(
            ApiEndpoints.homeShifting(bookingId, 'quote-bidding'),
            requiresAuth: true,
          ),
        ),
      );

  Future<void> selectQuoteMode(String bookingId, String mode) =>
      _post(bookingId, 'quote-bidding/select', {'mode': mode});

  Future<void> acceptInstantPrice(String bookingId) =>
      _post(bookingId, 'instant-price/accept', const {});

  Future<List<HomeMoverBid>> getBids(
    String bookingId, {
    String sortBy = 'best_price',
  }) async {
    final url = Uri.parse(
      ApiEndpoints.homeShifting(bookingId, 'bids'),
    ).replace(queryParameters: {'sortBy': sortBy}).toString();
    final response = homeDataMap(
      await _apiService.get(url, requiresAuth: true),
    );
    final value = response['bids'];
    return value is List
        ? value
              .whereType<Map>()
              .map((item) => HomeMoverBid.fromJson(_stringMap(item)))
              .where((item) => item.id.isNotEmpty)
              .toList()
        : const [];
  }

  Future<void> acceptBid(String bookingId, String bidId) =>
      _post(bookingId, 'bids/$bidId/accept', const {});

  Future<void> autoSelectBid(String bookingId) =>
      _post(bookingId, 'bids/auto-select', const {});

  Future<void> confirm(String bookingId) =>
      _post(bookingId, 'confirm', const {});

  Future<void> findDriver(String bookingId, {double radiusKm = 10}) =>
      _post(bookingId, 'find-driver', {'radiusKm': radiusKm});

  Future<void> _patch(
    String bookingId,
    String path,
    Map<String, dynamic> body,
  ) => _apiService.patch(
    ApiEndpoints.homeShifting(bookingId, path),
    body,
    requiresAuth: true,
  );

  Future<void> _post(
    String bookingId,
    String path,
    Map<String, dynamic> body,
  ) => _apiService.post(
    ApiEndpoints.homeShifting(bookingId, path),
    body,
    requiresAuth: true,
  );

  Map<String, dynamic> _stringMap(Map value) =>
      value.map((key, value) => MapEntry(key.toString(), value));
}
