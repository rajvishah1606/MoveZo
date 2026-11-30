import 'package:flutter/material.dart';

import '../../../core/services/api_error_message.dart';
import '../../../core/utils/app_logger.dart';
import '../model/trip_rating.dart';
import '../service/ratings_api.dart';

/// State of the Rate Trip screen for one trip.
class TripRatingProvider extends ChangeNotifier {
  TripRatingProvider({required this.tripId, RatingsApi? api})
    : _api = api ?? RatingsApi();

  /// The tag values the API accepts.
  static const tags = [
    'on_time_delivery',
    'careful_handling',
    'polite_staff',
    'clean_vehicle',
    'communication',
    'reasonable_price',
  ];

  /// Null when the screen was opened without a trip; nothing can be sent.
  final int? tripId;

  final RatingsApi _api;
  final TextEditingController comment = TextEditingController();
  final Set<String> selectedTags = {};
  int stars = 0;
  bool isLoading = false;
  bool isSubmitting = false;

  /// True once the server has this trip's rating: the form is read-only.
  bool alreadyRated = false;
  String? errorMessage;
  RatingSummary? driverSummary;
  bool _summaryRequested = false;
  bool _disposed = false;

  bool get canSubmit =>
      tripId != null &&
      stars > 0 &&
      !isLoading &&
      !isSubmitting &&
      !alreadyRated;

  /// Shows the rating already submitted for this trip, if there is one. A
  /// failure leaves the form open; the server still rejects a duplicate.
  Future<void> load() async {
    final id = tripId;
    if (id == null) return;
    isLoading = true;
    _notify();
    try {
      final existing = await _api.driverRatingForTrip(id);
      if (existing != null) _showSubmitted(existing);
    } catch (error) {
      AppLogger.debug('Trip rating unavailable: $error');
    } finally {
      isLoading = false;
      _notify();
    }
  }

  /// Loads the overall rating of the driver in a `GET /trips/{id}` body.
  Future<void> loadDriverSummary(Map<String, dynamic> trip) async {
    final driverId = driverUserId(trip);
    if (driverId == null || _summaryRequested) return;
    _summaryRequested = true;
    try {
      driverSummary = await _api.summaryFor(driverId);
      _notify();
    } catch (error) {
      AppLogger.debug('Driver rating unavailable: $error');
    }
  }

  /// The driver's user id: `driver.userId` or `driver.user.id` when sent,
  /// else `driver.id`.
  static int? driverUserId(Map<String, dynamic> trip) {
    final data = trip['trip'] is Map ? trip['trip'] as Map : trip;
    final driver = data['driver'];
    if (driver is! Map) return null;
    final user = driver['user'];
    return int.tryParse(
      '${driver['userId'] ?? (user is Map ? user['id'] : null) ?? driver['id']}',
    );
  }

  void setStars(int value) {
    if (alreadyRated) return;
    stars = value;
    errorMessage = null;
    _notify();
  }

  void toggleTag(String tag) {
    if (alreadyRated) return;
    if (!selectedTags.remove(tag)) selectedTags.add(tag);
    _notify();
  }

  /// True when the server accepted the rating.
  Future<bool> submit() async {
    if (!canSubmit) return false;
    isSubmitting = true;
    errorMessage = null;
    _notify();
    try {
      await _api.rateDriver(
        tripId!,
        TripRating(
          stars: stars,
          tags: tags.where(selectedTags.contains).toList(),
          comment: comment.text.trim(),
        ),
      );
      alreadyRated = true;
      return true;
    } catch (error) {
      errorMessage = userFacingError(error);
      return false;
    } finally {
      isSubmitting = false;
      _notify();
    }
  }

  void _showSubmitted(TripRating rating) {
    alreadyRated = true;
    stars = rating.stars;
    selectedTags
      ..clear()
      ..addAll(rating.tags);
    comment.text = rating.comment;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    comment.dispose();
    super.dispose();
  }
}
