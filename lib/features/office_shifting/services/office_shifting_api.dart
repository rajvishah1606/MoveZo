import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';

/// Customer Office Shifting API adapter.
class OfficeShiftingApi {
  OfficeShiftingApi({ApiService? apiService})
    : _api = apiService ?? ApiService();

  final ApiService _api;

  Future<String> createBooking({
    required Map<String, dynamic> pickup,
    required Map<String, dynamic> drop,
    required String moveDate,
  }) async {
    final response = await _api.post(ApiEndpoints.createShiftingBooking, {
      'moveType': 'office',
      'pickup': pickup,
      'drop': drop,
      'moveDate': moveDate,
    }, requiresAuth: true);
    final data = _data(response);
    final id = data['bookingId']?.toString() ?? data['id']?.toString() ?? '';
    if (id.isEmpty) {
      throw const FormatException('Office booking ID is missing.');
    }
    return id;
  }

  Future<void> saveSiteDetails(
    String bookingId, {
    required String preferredTimeSlot,
    required String preferredMoveDate,
    required String fullName,
    required String phone,
    required String instructions,
  }) => _patch(bookingId, 'site-details', {
    'preferredTimeSlot': preferredTimeSlot,
    'preferredMoveDate': preferredMoveDate,
    'destinationContact': {
      'fullName': fullName,
      'phone': phone,
      if (instructions.trim().isNotEmpty) 'instructions': instructions.trim(),
    },
  });

  Future<void> saveLocation(
    String bookingId, {
    required bool pickup,
    required Map<String, dynamic> body,
  }) => _patch(bookingId, pickup ? 'pickup-location' : 'drop-location', body);

  Future<void> saveInventory(String bookingId, Map<String, int> inventory) =>
      _patch(bookingId, 'inventory', inventory);

  Future<void> addCustomInventory(
    String bookingId, {
    required String title,
    required String description,
    required int quantity,
    required String imagePath,
  }) => _api.multipartPost(
    ApiEndpoints.officeShifting(bookingId, 'inventory/other'),
    fields: {
      'title': title,
      'description': description,
      'quantity': quantity.toString(),
    },
    files: {'file': imagePath},
    requiresAuth: true,
  );

  Future<dynamic> getSurveyOptions(String bookingId) => _api.get(
    ApiEndpoints.officeShifting(bookingId, 'survey/options'),
    requiresAuth: true,
  );

  Future<void> scheduleSurvey(
    String bookingId, {
    required String surveyType,
    required String surveyDate,
    required String preferredTimeSlot,
  }) => _post(bookingId, 'survey/schedule', {
    'surveyType': surveyType,
    'surveyDate': surveyDate,
    'preferredTimeSlot': preferredTimeSlot,
  });

  Future<void> _patch(
    String bookingId,
    String path,
    Map<String, dynamic> body,
  ) => _api.patch(
    ApiEndpoints.officeShifting(bookingId, path),
    body,
    requiresAuth: true,
  );

  Future<void> _post(
    String bookingId,
    String path,
    Map<String, dynamic> body,
  ) => _api.post(
    ApiEndpoints.officeShifting(bookingId, path),
    body,
    requiresAuth: true,
  );

  Map<String, dynamic> _data(dynamic response) {
    if (response is! Map) return const {};
    final map = Map<String, dynamic>.from(response);
    final data = map['data'];
    return data is Map ? Map<String, dynamic>.from(data) : map;
  }
}
