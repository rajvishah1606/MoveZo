import '../../core/constants/api_endpoints.dart';
import '../../core/services/api_service.dart';

/// Refer & Earn (`GET /api/v2/referrals/me`): the code to share and how the
/// customer's referrals are doing.
class ReferralSummary {
  const ReferralSummary({
    this.code = '',
    this.inviteLink = '',
    this.successfulReferrals = 0,
    this.pendingReferrals = 0,
    this.creditsEarned = 0,
  });

  /// Successful referrals that unlock Flex 15 (owner rule, 30 Nov 2026).
  static const flexUnlockReferrals = 3;

  final String code;
  final String inviteLink;
  final int successfulReferrals;
  final int pendingReferrals;
  final num creditsEarned;

  bool get flexUnlocked => successfulReferrals >= flexUnlockReferrals;

  factory ReferralSummary.fromResponse(dynamic response) {
    dynamic data = response is Map ? response['data'] ?? response : null;
    if (data is Map && data['summary'] is Map) {
      data = {...data, ...(data['summary'] as Map)};
    }
    if (data is! Map) return const ReferralSummary();
    String text(List<String> keys) {
      for (final key in keys) {
        final value = data[key]?.toString().trim() ?? '';
        if (value.isNotEmpty && value != 'null') return value;
      }
      return '';
    }

    num number(List<String> keys) => num.tryParse(text(keys)) ?? 0;
    return ReferralSummary(
      code: text(['referralCode', 'code']),
      inviteLink: text(['inviteLink', 'shareLink', 'link', 'url']),
      successfulReferrals: number([
        'successfulReferrals',
        'successful',
        'completed',
        'completedReferrals',
      ]).toInt(),
      pendingReferrals: number([
        'pendingReferrals',
        'pending',
        'pendingRewards',
      ]).toInt(),
      creditsEarned: number([
        'totalRewardsEarned',
        'totalCredits',
        'creditsEarned',
        'totalEarnings',
        'totalEarningsPoints',
        'earned',
      ]),
    );
  }
}

class ReferralRepository {
  ReferralRepository({ApiService? apiService})
    : _api = apiService ?? ApiService();
  final ApiService _api;

  Future<ReferralSummary> summary() async => ReferralSummary.fromResponse(
    await _api.get(ApiEndpoints.referralsMe, requiresAuth: true),
  );
}
