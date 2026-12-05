import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/shared_preferences.dart';
import '../../otp/model/otp_session_model.dart';

/// One entry of `GET /delete-account/requests`.
class AccountDeletionRequest {
  const AccountDeletionRequest({required this.status, this.createdAt});

  /// `pending` or `approved`.
  final String status;
  final DateTime? createdAt;

  /// The request under review (or already approved) in [response], else null.
  /// Swagger documents no response body, so common list envelopes are read.
  static AccountDeletionRequest? openFrom(Object? response) {
    for (final item in _list(response)) {
      final status = '${item['status'] ?? 'pending'}'.trim().toLowerCase();
      if (status != 'pending' && status != 'approved') continue;
      return AccountDeletionRequest(
        status: status,
        createdAt: DateTime.tryParse(
          '${item['createdAt'] ?? item['requestedAt']}',
        )?.toLocal(),
      );
    }
    return null;
  }

  static List<Map<dynamic, dynamic>> _list(Object? value) {
    if (value is List) return value.whereType<Map>().toList();
    if (value is Map) {
      for (final key in const ['data', 'requests', 'items', 'results']) {
        if (value[key] != null) return _list(value[key]);
      }
    }
    return const [];
  }
}

/// Customer account deletion: an OTP check on the signed-in number, then a
/// request that MoveZo reviews before deleting the account.
class AccountDeletionApi {
  AccountDeletionApi({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  Future<AccountDeletionRequest?> openRequest() async =>
      AccountDeletionRequest.openFrom(
        await _apiService.get(
          ApiEndpoints.accountDeletionRequests,
          requiresAuth: true,
        ),
      );

  Future<void> requestOtp(String phone, {required String language}) =>
      _apiService.post('${ApiEndpoints.requestOtp}?language=$language', {
        'phone': phone,
      });

  Future<void> resendOtp(String phone, {required String language}) =>
      _apiService.post('${ApiEndpoints.resendOtp}?language=$language', {
        'phone': phone,
      });

  /// Verifying an OTP issues new tokens, which replace the current ones.
  Future<void> verifyOtp(String phone, String otp) async {
    final session = OtpSessionModel.fromResponse(
      await _apiService.post(ApiEndpoints.verifyOtp, {
        'phone': phone,
        'otp': otp,
      }),
    );
    await AppPreferences.saveSession(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
    );
  }

  Future<void> submit(String reason) => _apiService.post(
    ApiEndpoints.accountDeletionRequests,
    {'reason': reason},
    requiresAuth: true,
  );
}
