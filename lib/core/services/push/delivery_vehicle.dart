import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../features/order/rebook/booking_memory.dart';
import '../../utils/app_logger.dart';

/// Remembers which vehicle each delivery was booked with, keyed by its
/// notification subject (`trip-12`, `load-L1`), so a delivery card shows that
/// vehicle even when the update itself does not name it.
class DeliveryVehicle {
  const DeliveryVehicle._();

  static const _key = 'delivery_vehicle_classes';
  static const _limit = 40;

  /// With [onlyIfNew] an already remembered vehicle is kept.
  static Future<void> remember(
    String? vehicleClass,
    Iterable<String?> subjects, {
    bool onlyIfNew = false,
  }) async {
    final value = vehicleClass?.trim() ?? '';
    if (value.isEmpty) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      final known = _read(preferences);
      var changed = false;
      for (final subject in subjects.nonNulls) {
        if (known[subject] == value ||
            onlyIfNew && known.containsKey(subject)) {
          continue;
        }
        known
          ..remove(subject)
          ..[subject] = value;
        changed = true;
      }
      if (!changed) return;
      // Oldest first, so the oldest are the ones dropped.
      while (known.length > _limit) {
        known.remove(known.keys.first);
      }
      await preferences.setString(_key, jsonEncode(known));
    } catch (error) {
      AppLogger.debug('Delivery vehicle not remembered: $error');
    }
  }

  /// The vehicle of the first of [subjects] that is known, else null. A load
  /// booked on this phone is also found in [BookingMemory].
  static Future<String?> classFor(Iterable<String?> subjects) async {
    try {
      final known = _read(await SharedPreferences.getInstance());
      for (final subject in subjects.nonNulls) {
        final value = known[subject];
        if (value != null) return value;
      }
      final loads = {
        for (final subject in subjects.nonNulls)
          if (subject.startsWith('load-')) subject.substring(5),
      };
      if (loads.isEmpty) return null;
      return (await BookingMemory.byLoadId(loads))?['vehicleClass']?.toString();
    } catch (error) {
      AppLogger.debug('Delivery vehicle unknown: $error');
      return null;
    }
  }

  static Map<String, String> _read(SharedPreferences preferences) {
    final stored = preferences.getString(_key);
    if (stored == null) return {};
    final decoded = jsonDecode(stored);
    return decoded is Map
        ? {for (final e in decoded.entries) '${e.key}': '${e.value}'}
        : {};
  }
}
