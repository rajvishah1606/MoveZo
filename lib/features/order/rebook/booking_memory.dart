import 'dart:convert';

import '../../../core/services/shared_preferences.dart';
import '../../../core/utils/app_logger.dart';
import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';

/// The details of this customer's recent bookings, kept on the phone so Book
/// Again can repeat them. The trip APIs are not documented to return goods
/// type, weight or the booking options. Cleared on sign-out.
class BookingMemory {
  const BookingMemory._();

  static const _limit = 20;

  /// About 50 m: the same address after a round trip through the server.
  static const _sameSpot = 0.0005;

  /// Never throws: remembering must not disturb a booking.
  static Future<void> remember({
    required PricingEstimateRequest request,
    required String vehicleClass,
    String? loadId,
    String? receiverName,
    String? receiverPhone,
    String? senderName,
    String? senderPhone,
    PricingEstimateResponse? estimate,
    DateTime? bookedAt,
  }) async {
    try {
      String pick(String? preferred, String fallback) =>
          (preferred?.trim().isNotEmpty ?? false)
          ? preferred!.trim()
          : fallback;
      final record = <String, dynamic>{
        ...request.toJson(),
        'vehicleClass': vehicleClass,
        'receiverName': pick(receiverName, request.receiverName),
        'receiverPhone': pick(receiverPhone, request.receiverPhone),
        'senderName': pick(senderName, ''),
        'senderPhone': pick(senderPhone, ''),
        if (loadId != null) 'loadId': loadId,
        'bookedAt': (bookedAt ?? DateTime.now()).toUtc().toIso8601String(),
        if (estimate != null && estimate.raw.isNotEmpty)
          'estimate': estimate.raw,
      };
      // A changed booking replaces its own record. Only the newest one can
      // still be searching, so only that keeps its (large) estimate.
      final records = [
        for (final old in await _read())
          if (loadId == null || '${old['loadId']}' != loadId)
            old..remove('estimate'),
      ];
      await AppPreferences.setRecentBookings(
        jsonEncode([record, ...records].take(_limit).toList()),
      );
    } catch (error) {
      AppLogger.debug('Booking not remembered: $error');
    }
  }

  /// Load ids of the newest [count] bookings made on this phone.
  static Future<List<String>> latestLoadIds(int count) async => [
    for (final record in await _read())
      if (record['loadId'] case final Object id) '$id',
  ].take(count).toList();

  /// The booking with one of [loadIds], else null.
  static Future<Map<String, dynamic>?> byLoadId(Set<String> loadIds) async {
    for (final record in await _read()) {
      if (loadIds.contains('${record['loadId']}')) return record;
    }
    return null;
  }

  /// The newest booking between the same two places (and, when
  /// [vehicleClass] is known, in the same vehicle), else null.
  static Future<Map<String, dynamic>?> byRoute(
    PricingPoint pickup,
    PricingPoint drop, {
    String? vehicleClass,
  }) async {
    bool near(Object? saved, PricingPoint point) {
      if (saved is! Map) return false;
      final lat = saved['lat'];
      final lng = saved['lng'];
      return lat is num &&
          lng is num &&
          (lat - point.lat).abs() < _sameSpot &&
          (lng - point.lng).abs() < _sameSpot;
    }

    final matches = [
      for (final record in await _read())
        if (near(record['pickup'], pickup) && near(record['drop'], drop))
          record,
    ];
    for (final record in matches) {
      if (record['vehicleClass'] == vehicleClass) return record;
    }
    return matches.firstOrNull;
  }

  static Future<List<Map<String, dynamic>>> _read() async {
    try {
      final stored = await AppPreferences.getRecentBookings();
      final list = stored == null ? null : jsonDecode(stored);
      if (list is! List) return [];
      return [
        for (final item in list)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
    } catch (error) {
      AppLogger.debug('Remembered bookings unreadable: $error');
      return [];
    }
  }
}
