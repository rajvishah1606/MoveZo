import 'package:easy_localization/easy_localization.dart';

/// Public live-tracking link (P-11, e.g. movezo.in/t/xxxxx) from a trip
/// payload, or null when the backend has not issued one.
String? trackingLinkFrom(Map<String, dynamic>? trip) {
  if (trip == null) return null;
  const keys = [
    'trackingUrl',
    'publicTrackingUrl',
    'trackingLink',
    'shareUrl',
    'shareLink',
  ];
  for (final key in keys) {
    final value = trip[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) return value;
  }
  for (final nested in const ['tracking', 'share', 'trip', 'data']) {
    final value = trip[nested];
    if (value is Map) {
      final link = trackingLinkFrom(Map<String, dynamic>.from(value));
      if (link != null) return link;
    }
  }
  return null;
}

/// Share text for CA-24 / P-11. Never includes addresses, phone numbers,
/// fare or OTPs; without a link only the order reference is shared.
String trackingShareText({required String orderLabel, String? link}) =>
    (link == null
            ? 'share_tracking_text_no_link'.tr(args: [orderLabel])
            : 'share_tracking_text'.tr(args: [orderLabel, link]))
        // No Order ID yet: leave no gap where it would go.
        .replaceAll('  ', ' ')
        .replaceAll(' :', ':');
