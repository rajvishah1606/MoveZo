/// The customer's own referral code and totals (`GET /api/v2/referrals/me`).
///
/// The handoff names the endpoint but not its fields, so the common names are
/// accepted, flat or under `totals` / `stats` / `summary`.
class ReferralSummary {
  const ReferralSummary({
    required this.code,
    required this.totalEarnings,
    required this.successfulReferrals,
    required this.pendingReferrals,
    this.successfulKnown = true,
  });

  final String code;
  final int totalEarnings;
  final int successfulReferrals;
  final int pendingReferrals;

  /// False when the response carried no successful-referral count at all,
  /// so a 0 must not be read as "none yet".
  final bool successfulKnown;

  factory ReferralSummary.fromResponse(dynamic response) {
    final root = response is Map ? response : const {};
    final data = root['data'] is Map ? root['data'] as Map : root;
    final totals = [
      data['totals'],
      data['stats'],
      data['summary'],
    ].whereType<Map>().fold<Map>({}, (all, next) => {...all, ...next});
    final all = {...data, ...totals};
    return ReferralSummary(
      code: _string(all, const ['referralCode', 'code', 'myCode']),
      totalEarnings: _int(all, const [
        'totalEarnings',
        'totalEarned',
        'totalRewards',
        'totalPoints',
        'earnings',
      ]),
      successfulReferrals: _int(all, _successfulKeys),
      successfulKnown: _has(all, _successfulKeys),
      pendingReferrals: _int(all, const [
        'pendingReferrals',
        'pendingRewards',
        'pending',
      ]),
    );
  }

  static const _successfulKeys = [
    'successfulReferrals',
    'qualifiedReferrals',
    'successful',
    'qualified',
    'credited',
  ];

  static bool _has(Map data, List<String> keys) =>
      keys.any((key) => num.tryParse('${data[key] ?? ''}') != null);

  static String _string(Map data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  static int _int(Map data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is num) return value.round();
      final parsed = num.tryParse('${value ?? ''}');
      if (parsed != null) return parsed.round();
    }
    return 0;
  }
}
