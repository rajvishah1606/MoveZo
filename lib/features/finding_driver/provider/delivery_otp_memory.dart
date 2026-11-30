import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the drop OTP of the running trip on this phone.
///
/// The OTP reaches the customer only through the one-time `delivery:otp`
/// socket event; the API has no way to fetch it again (backend gap G-3), so
/// after an app restart at the drop it was lost and showed "-----". It is
/// the customer's own code for their own receiver, kept for one trip only
/// and removed when that trip ends.
abstract final class DeliveryOtpMemory {
  static const _key = 'delivery_otp_by_trip';

  /// Storage can be missing (tests, a failing plugin): the in-memory OTP
  /// still works, it just is not kept across a restart.
  static Future<void> save(int tripId, String otp) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Only the newest trip is kept.
      await prefs.setString(_key, '$tripId:$otp');
    } catch (_) {}
  }

  static Future<String?> read(int tripId) async {
    final String? saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      saved = prefs.getString(_key);
    } catch (_) {
      return null;
    }
    if (saved == null) return null;
    final split = saved.indexOf(':');
    if (split <= 0 || saved.substring(0, split) != '$tripId') return null;
    return saved.substring(split + 1);
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}
