/// Models for MoveZo Flex 15 (Wait & Save). Amounts ending in `Paise` are
/// integer paise; use [paiseToRupees] to display them.
library;

import '../../order/model/order_reference.dart';

double paiseToRupees(int paise) => paise / 100;

Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

int _int(Object? value) => switch (value) {
  final int v => v,
  final num v => v.round(),
  final String v => int.tryParse(v) ?? 0,
  _ => 0,
};

String _string(Object? value) => value?.toString().trim() ?? '';

Map<String, dynamic> _data(dynamic response) {
  final root = _map(response);
  final data = _map(root['data']);
  return data.isNotEmpty ? data : root;
}

/// `GET /flex/eligibility`.
class FlexEligibility {
  const FlexEligibility({
    required this.eligible,
    required this.status,
    required this.reasons,
    required this.windowMinutes,
    required this.customerTermsVersion,
    this.successfulReferrals,
    this.minimumSuccessfulReferrals = 3,
  });

  final bool eligible;
  final String status;
  final List<String> reasons;
  final int windowMinutes;
  final String customerTermsVersion;

  /// Credited referrals and how many Flex 15 needs (`GET /flex/eligibility`).
  final int? successfulReferrals;
  final int minimumSuccessfulReferrals;
  static const referralsRequiredReason = 'three_successful_referrals_required';

  /// Flex 15 is locked because fewer than the required referrals are credited.
  bool get needsReferrals => reasons.contains(referralsRequiredReason);

  static const termsRequiredReason = 'customer_flex_terms_required';
  static const onlinePaymentReason = 'online_payment_required';

  bool get needsTerms => reasons.contains(termsRequiredReason);

  /// Flex is paid online: the customer has to pick Wallet or Razorpay.
  bool get needsOnlinePayment => reasons.contains(onlinePaymentReason);

  /// The rules are asked for only when they are the one thing locking Flex;
  /// agreeing cannot remove any other lock. (A missing online payment is
  /// chosen first, so it does not count here.)
  bool get onlyNeedsTerms {
    final rest = reasons.where((r) => r != onlinePaymentReason);
    return rest.isNotEmpty && rest.every((r) => r == termsRequiredReason);
  }

  /// The locks to tell the customer about: every one but the rules and the
  /// payment choice, which have their own sheets.
  List<String> get lockReasons => [
    for (final reason in reasons.toSet())
      if (reason != termsRequiredReason && reason != onlinePaymentReason)
        reason,
  ];

  factory FlexEligibility.fromApi(dynamic response) {
    final data = _data(response);
    final reasons = data['reasons'];
    return FlexEligibility(
      eligible: data['eligible'] == true,
      status: _string(data['status']),
      reasons: reasons is List
          ? reasons.map(_string).where((r) => r.isNotEmpty).toList()
          : const [],
      windowMinutes: _int(data['windowMinutes']) == 0
          ? 15
          : _int(data['windowMinutes']),
      customerTermsVersion: _string(data['customerTermsVersion']),
      successfulReferrals: data['successfulReferrals'] == null
          ? null
          : _int(data['successfulReferrals']),
      minimumSuccessfulReferrals: _int(data['minimumSuccessfulReferrals']) == 0
          ? 3
          : _int(data['minimumSuccessfulReferrals']),
    );
  }
}

/// `GET /flex/terms`: the current Flex 15 terms. The customer accepts exactly
/// this slug and version.
class FlexTerms {
  const FlexTerms({
    required this.slug,
    required this.version,
    required this.title,
    required this.content,
  });

  final String slug;
  final String version;
  final String title;
  final String content;

  factory FlexTerms.fromApi(dynamic response) {
    final data = _data(response);
    final doc = _map(data['document']).isNotEmpty
        ? _map(data['document'])
        : data;
    String pick(List<String> keys) {
      for (final key in keys) {
        final value = _string(doc[key]);
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    return FlexTerms(
      slug: pick(['documentSlug', 'slug']),
      version: pick(['documentVersion', 'version']),
      title: pick(['title', 'name']),
      content: pick(['content', 'text', 'body', 'html', 'markdown']),
    );
  }
}

/// `POST /orders/{loadId}/flex/send-now`. The booking becomes Instant at the
/// normal fare; nothing is paid in the app.
class FlexSendNow {
  const FlexSendNow({required this.paymentRequired});

  /// The server still asks for an online payment, so it has not switched the
  /// booking.
  final bool paymentRequired;

  factory FlexSendNow.fromApi(dynamic response) {
    final data = _data(response);
    return FlexSendNow(
      paymentRequired:
          data['completed'] != true &&
          _int(data['amount']) > 0 &&
          _string(data['orderId']).isNotEmpty,
    );
  }
}

/// Result of `POST /loads/choose-vehicle` for a Flex quote.
class FlexLoadSelection {
  const FlexLoadSelection({
    required this.loadId,
    required this.fareRupees,
    this.windowEndsAt,
  });

  final String loadId;
  final double fareRupees;
  final DateTime? windowEndsAt;

  factory FlexLoadSelection.fromApi(dynamic response) {
    final data = _data(response);
    final load = _map(data['load']);
    final search = _map(data['driverSearch']);
    final id = _string(load['id']).isEmpty
        ? _string(search['loadId'])
        : _string(load['id']);
    final fare = _map(data['fare'])['amount'];
    return FlexLoadSelection(
      loadId: id,
      fareRupees: fare is num ? fare.toDouble() : 0,
      windowEndsAt: DateTime.tryParse(_string(load['windowEndsAt'])),
    );
  }
}

/// Where a Flex booking is. Both the spec's `flexState` values (`MATCHING`,
/// `PROPOSED`, `MATCHED`, `UNMATCHED`, `SENT_NOW`, `CANCELLED`) and the
/// earlier `FLEX_*` ones are read; anything else is [other].
enum FlexState {
  matching,
  matched,
  unmatched,
  sentNow,
  cancelled,
  other;

  static FlexState parse(String value) => switch (value.trim().toUpperCase()) {
    'MATCHING' ||
    'PROPOSED' ||
    'MATCH_PROPOSED' ||
    'FLEX_MATCHING' ||
    'FLEX_SEARCHING' ||
    'FLEX_HOLD' => matching,
    'MATCHED' || 'FLEX_MATCHED' => matched,
    // A plain `SEARCHING` is the normal driver search after the window.
    'UNMATCHED' || 'SEARCHING' || 'FLEX_EXPIRED' => unmatched,
    'SENT_NOW' || 'FLEX_SENT_NOW' => sentNow,
    'CANCELLED' || 'FLEX_CANCELLED' => cancelled,
    _ => other,
  };
}

/// `GET /flex/loads/{loadId}`. The server is authoritative for the window,
/// so the client never ends a window on its own timer.
class FlexLoadStatus {
  const FlexLoadStatus({
    this.orderReference,
    required this.rawState,
    required this.windowEndsAt,
    required this.payablePaise,
    required this.partnerAssigned,
    required this.paired,
  });

  final String rawState;
  final DateTime? windowEndsAt;

  /// What the payer gives the partner, when the server says.
  final int? payablePaise;
  final bool partnerAssigned;
  final bool paired;

  FlexState get state => FlexState.parse(rawState);

  /// A match counts once it is confirmed, not while it is only proposed.
  bool get isMatched =>
      state == FlexState.matched ||
      paired && !rawState.toUpperCase().contains('PROPOSED');

  /// Matching continues only while the server reports an open window.
  bool get isWindowOpen => state == FlexState.matching;

  /// The server's Order ID, when it sends one.
  final String? orderReference;

  factory FlexLoadStatus.fromApi(dynamic response) {
    final data = _data(response);
    final matchType = _string(data['matchType'] ?? data['flexMatchType']);
    final payable = _int(data['payablePaise']);
    return FlexLoadStatus(
      orderReference: orderReferenceIn(data),
      rawState: _string(data['flexState'] ?? data['state']),
      windowEndsAt: DateTime.tryParse(
        _string(data['windowEndsAt'] ?? data['flexWindowEndsAt']),
      ),
      payablePaise: payable > 0 ? payable : null,
      partnerAssigned: data['partnerAssigned'] == true,
      paired:
          _string(data['pairId']).isNotEmpty ||
          const {'PAIR', 'JOIN'}.contains(matchType.toUpperCase()),
    );
  }
}
