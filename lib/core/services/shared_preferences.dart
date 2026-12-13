import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences {
  AppPreferences._();

  // ---------------------------------------------------------------------------
  // Keys
  // ---------------------------------------------------------------------------

  static const String onboardingKey = "onboarding_seen";
  static const String languageSelectedKey = "language_selected";

  static const String accessTokenKey = "access_token";
  static const String refreshTokenKey = "refresh_token";

  static const String userKey = "user_data";
  static const String pickupModeDefaultKey = "pickup_mode_default";
  static const String pushNotificationsKey = "push_notifications_enabled";
  static const String recentBookingsKey = "recent_bookings";
  static const String lastGoodsTypeKey = "last_goods_type";
  static const String pendingReferralKey = "pending_referral_code";

  // ---------------------------------------------------------------------------
  // Onboarding
  // ---------------------------------------------------------------------------

  static Future<bool> isOnboardingSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(onboardingKey) ?? false;
  }

  static Future<void> setOnboardingSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(onboardingKey, true);
  }

  // ---------------------------------------------------------------------------
  // Language
  // ---------------------------------------------------------------------------

  static Future<bool> isLanguageSelected() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(languageSelectedKey) ?? false;
  }

  static Future<void> setLanguageSelected() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(languageSelectedKey, true);
  }

  // ---------------------------------------------------------------------------
  // Access Token
  // ---------------------------------------------------------------------------

  static Future<void> setAccessToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(accessTokenKey, token);
  }

  static Future<String?> getAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(accessTokenKey);
  }

  // ---------------------------------------------------------------------------
  // Refresh Token
  // ---------------------------------------------------------------------------

  static Future<void> setRefreshToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(refreshTokenKey, token);
  }

  static Future<String?> getRefreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(refreshTokenKey);
  }

  // ---------------------------------------------------------------------------
  // User
  // ---------------------------------------------------------------------------

  static Future<void> saveUser(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(userKey, jsonEncode(user));
  }

  static Future<Map<String, dynamic>?> getUser() async {
    final prefs = await SharedPreferences.getInstance();

    final data = prefs.getString(userKey);

    if (data == null) return null;

    return jsonDecode(data);
  }

  // ---------------------------------------------------------------------------
  // Save Login Session
  // ---------------------------------------------------------------------------

  static Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    Map<String, dynamic>? user,
  }) async {
    await setAccessToken(accessToken);
    await setRefreshToken(refreshToken);

    if (user != null) {
      await saveUser(user);
    }
  }

  // ---------------------------------------------------------------------------
  // Logout
  // ---------------------------------------------------------------------------

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(accessTokenKey);
    await prefs.remove(refreshTokenKey);
    await prefs.remove(userKey);
    // Per-customer choices must not become the next customer's defaults.
    await prefs.remove(pickupModeDefaultKey);
    await prefs.remove(pushNotificationsKey);
    await prefs.remove(recentBookingsKey);
    await prefs.remove(lastGoodsTypeKey);
    await prefs.remove(pendingReferralKey);
  }

  /// Removes every value stored by the application.
  ///
  /// Explicit user logout uses this stronger reset so authentication, cached
  /// user data, onboarding, language selection, and any future preference keys
  /// cannot leak into the next signed-in session.
  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  /// The customer's saved Instant / Wait & Save choice (P-02), or null when
  /// they want to be asked on every booking.
  static Future<String?> getPickupModeDefault() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(pickupModeDefaultKey);
  }

  static Future<void> setPickupModeDefault(String? mode) async {
    final prefs = await SharedPreferences.getInstance();
    if (mode == null) {
      await prefs.remove(pickupModeDefaultKey);
    } else {
      await prefs.setString(pickupModeDefaultKey, mode);
    }
  }

  /// Push alerts switch (Profile › Notifications) as last confirmed by
  /// `PATCH /notifications/preferences`; on by default.
  static Future<bool> getPushNotificationsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(pushNotificationsKey) ?? true;
  }

  static Future<void> setPushNotificationsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(pushNotificationsKey, enabled);
  }

  /// JSON list of recent bookings, for Book Again (see `BookingMemory`).
  static Future<String?> getRecentBookings() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(recentBookingsKey);
  }

  static Future<void> setRecentBookings(String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(recentBookingsKey, json);
  }

  /// The goods type chosen last on Add More Details and, for "Other", its
  /// description: `[value]` or `[value, description]`. Null when never chosen.
  static Future<List<String>?> getLastGoodsType() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(lastGoodsTypeKey);
  }

  static Future<void> setLastGoodsType(List<String> goods) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(lastGoodsTypeKey, goods);
  }

  /// Referral code typed at signup, applied once the account is active.
  static Future<String?> getPendingReferral() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(pendingReferralKey);
  }

  static Future<void> setPendingReferral(String? code) async {
    final prefs = await SharedPreferences.getInstance();
    if (code == null || code.isEmpty) {
      await prefs.remove(pendingReferralKey);
    } else {
      await prefs.setString(pendingReferralKey, code);
    }
  }

  // ---------------------------------------------------------------------------
  // Check Login
  // ---------------------------------------------------------------------------

  static Future<bool> isLoggedIn() async {
    final token = await getRefreshToken();
    return token != null && token.isNotEmpty;
  }
}
