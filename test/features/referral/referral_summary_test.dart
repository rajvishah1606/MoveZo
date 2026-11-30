import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/referral/referral_repository.dart';

void main() {
  test('reads code and counts from the data envelope', () {
    final summary = ReferralSummary.fromResponse({
      'status': true,
      'data': {
        'referralCode': 'OMG123',
        'successfulReferrals': 2,
        'pendingReferrals': 1,
        'totalCredits': 20,
      },
    });
    expect(summary.code, 'OMG123');
    expect(summary.successfulReferrals, 2);
    expect(summary.pendingReferrals, 1);
    expect(summary.creditsEarned, 20);
    expect(summary.flexUnlocked, isFalse);
  });

  test('merges a nested summary and unlocks Flex 15 at 3', () {
    final summary = ReferralSummary.fromResponse({
      'data': {
        'code': 'ABCD',
        'summary': {'successful': 3},
      },
    });
    expect(summary.code, 'ABCD');
    expect(summary.flexUnlocked, isTrue);
  });

  test('anything else is an empty summary', () {
    expect(ReferralSummary.fromResponse('x').code, isEmpty);
    expect(ReferralSummary.fromResponse({'data': null}).successfulReferrals, 0);
  });
}
