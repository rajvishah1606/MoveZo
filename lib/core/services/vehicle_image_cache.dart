import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the API vehicle artwork URL per `vehicleClass`.
///
/// Only the pricing estimate (`data.vehicles[].imageUrl`) and Home Shifting
/// vehicle options carry vehicle images; trip and order payloads send just
/// `vehicle.vehicleClass`. Screens for an existing trip (Trip Details, the
/// invoice) look the class up here so they show the same admin-uploaded
/// image instead of a generic icon. Persisted so it survives restarts.
class VehicleImageCache {
  VehicleImageCache._();

  static const _prefsKey = 'vehicle_image_urls';
  static final Map<String, String> _urls = {};
  static Future<void>? _loading;

  static String _key(String vehicleClass) => vehicleClass.trim().toLowerCase();

  /// Loads persisted URLs once; safe to call repeatedly.
  static Future<void> ensureLoaded() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      decoded.forEach((key, value) {
        final url = value?.toString() ?? '';
        // Values remembered this session are newer than the stored ones.
        if (url.isNotEmpty) _urls.putIfAbsent(key.toString(), () => url);
      });
    } catch (_) {
      // A missing/corrupt cache just means no artwork until the next estimate.
    }
  }

  /// Records already-resolved image URLs keyed by vehicle class. Empty
  /// classes or URLs are ignored.
  static Future<void> rememberAll(Map<String, String> urlsByClass) async {
    var changed = false;
    urlsByClass.forEach((vehicleClass, url) {
      final key = _key(vehicleClass);
      final value = url.trim();
      if (key.isEmpty || value.isEmpty || _urls[key] == value) return;
      _urls[key] = value;
      changed = true;
    });
    if (!changed) return;
    await ensureLoaded();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(_urls));
    } catch (_) {
      // In-memory values still serve this session.
    }
  }

  /// The remembered image URL for [vehicleClass], or '' when unknown.
  static String urlFor(String? vehicleClass) {
    if (vehicleClass == null) return '';
    return _urls[_key(vehicleClass)] ?? '';
  }

  /// Test hook.
  static void resetForTest() {
    _urls.clear();
    _loading = null;
  }
}
