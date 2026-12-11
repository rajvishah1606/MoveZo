import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/shared_preferences.dart';
import '../../../core/utils/app_logger.dart';
import '../model/referral_summary.dart';

/// Referral calls (`/api/v2/referrals/*`, bearer token).
class ReferralService {
  ReferralService({ApiService? api}) : _api = api ?? ApiService();

  final ApiService _api;

  Future<ReferralSummary> loadMine() async => ReferralSummary.fromResponse(
    await _api.get(ApiEndpoints.referralsMe, requiresAuth: true),
  );

  Future<void> apply(String code) => _api.post(ApiEndpoints.referralsApply, {
    'referralCode': code,
  }, requiresAuth: true);

  /// Applies the code typed at signup, once, right after the account is
  /// active. The register call itself never carries it (the backend rejects
  /// unknown fields). Never throws: a wrong code must not block sign-in.
  Future<void> applyPendingSignupCode() async {
    final code = await AppPreferences.getPendingReferral();
    if (code == null || code.isEmpty) return;
    await AppPreferences.setPendingReferral(null);
    try {
      await apply(code);
    } catch (error) {
      AppLogger.debug('referral apply failed: $error');
    }
  }
}
