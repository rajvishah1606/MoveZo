import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'google_api_headers.dart';

/// Autocomplete could not reach Google or was rejected (e.g. a blocked or
/// mis-restricted API key), as opposed to a search with no matches.
class PlacesSearchException implements Exception {
  const PlacesSearchException(this.message, {this.offline = false});

  final String message;

  /// True when the phone could not reach Google (timeout, no connection);
  /// false when Google answered with an error (e.g. a 403 key restriction).
  final bool offline;

  @override
  String toString() => message;
}

class GooglePlacesService {
  /// Android key, restricted to package `com.movezo.app` + its signing SHA-1
  /// (same key as `com.google.android.geo.API_KEY` in AndroidManifest.xml).
  /// The previous key only allowed the old package `com.app.movezo.movezo`,
  /// so every request from the renamed app was rejected with
  /// `403 API_KEY_ANDROID_APP_BLOCKED`.
  static const String apiKey = "AIzaSyBlN34jBkah4V57skBVQVr1j5jCUHerqSA";
  static const String iosApiKey = "AIzaSyAyEh9_UR5oRxGSU5bwZ7YU9fsa25TLito";
  static const String iosBundleIdentifier = "com.movezo.app";

  /// 1. Fetch search suggestions limited to India ("IN").
  ///
  /// Returns an empty list when nothing matches; throws
  /// [PlacesSearchException] when the request fails, so the screen can say
  /// search is unavailable instead of silently showing no results.
  Future<List<dynamic>> searchPlaces(String query) async {
    if (query.trim().isEmpty) return [];

    final url = Uri.parse(
      "https://places.googleapis.com/v1/places:autocomplete",
    );

    try {
      final response = await http
          .post(
            url,
            headers: {
              "Content-Type": "application/json",
              ...await GoogleApiHeaders.forRequest(),
            },
            body: jsonEncode({
              "input": query,
              "includedRegionCodes": ["IN"],
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data["suggestions"] ?? [];
      }
      debugPrint(
        'Places autocomplete failed (${response.statusCode}): ${response.body}',
      );
      throw PlacesSearchException(
        'Places autocomplete failed (${response.statusCode})',
      );
    } on TimeoutException catch (_) {
      throw const PlacesSearchException(
        'Places autocomplete timed out',
        offline: true,
      );
    } on http.ClientException catch (error) {
      throw PlacesSearchException(
        'Places autocomplete failed: $error',
        offline: true,
      );
    }
  }

  /// 2. Get Latitude & Longitude using Place ID (Needed for Map Pinpoint)
  Future<Map<String, dynamic>?> getPlaceDetails(String placeId) async {
    final url = Uri.parse("https://places.googleapis.com/v1/places/$placeId");

    try {
      final response = await http
          .get(
            url,
            headers: {
              "Content-Type": "application/json",
              ...await GoogleApiHeaders.forRequest(),
              "X-Goog-FieldMask":
                  "id,displayName,formattedAddress,location,addressComponents",
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      debugPrint(
        'Place details failed (${response.statusCode}): ${response.body}',
      );
    } on TimeoutException catch (_) {
      return null;
    } on http.ClientException catch (_) {
      return null;
    }

    return null;
  }
}
