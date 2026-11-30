/// Models for MoveZo Flex 15 (Wait & Save). Amounts ending in `Paise` are
/// integer paise; use [paiseToRupees] to display them.
library;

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
  });

  final bool eligible;
  final String status;
  final List<String> reasons;
  final int windowMinutes;
  final String customerTermsVersion;
  static const termsRequiredReason = 'customer_flex_terms_required';

  /// The customer Flex rules version in force for this app build.
  static const minimumTermsVersion = '1.3';

  /// The server's rules version when it is newer than [minimumTermsVersion],
  /// else that version: an older or missing value is refused on acceptance.
  static String _termsVersion(String server) {
    List<int> parts(String version) => [
      for (final part in version.split('.')) int.tryParse(part) ?? 0,
    ];
    final offered = parts(server);
    final minimum = parts(minimumTermsVersion);
    for (var i = 0; i < offered.length || i < minimum.length; i++) {
      final a = i < offered.length ? offered[i] : 0;
      final b = i < minimum.length ? minimum[i] : 0;
      if (a != b) return a > b ? server : minimumTermsVersion;
    }
    return minimumTermsVersion;
  }

  bool get needsTerms => reasons.contains(termsRequiredReason);

  /// The rules are asked for only when they are the one thing locking Flex;
  /// agreeing cannot remove any other lock.
  bool get onlyNeedsTerms =>
      reasons.isNotEmpty && reasons.every((r) => r == termsRequiredReason);

  /// The locks to tell the customer about: every one but the rules, which
  /// have their own sheet.
  List<String> get lockReasons => [
    for (final reason in reasons.toSet())
      if (reason != termsRequiredReason) reason,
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
      customerTermsVersion: _termsVersion(
        _string(data['customerTermsVersion']),
      ),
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

  factory FlexLoadStatus.fromApi(dynamic response) {
    final data = _data(response);
    final matchType = _string(data['matchType'] ?? data['flexMatchType']);
    final payable = _int(data['payablePaise']);
    return FlexLoadStatus(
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
