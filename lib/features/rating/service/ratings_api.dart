import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../model/trip_rating.dart';

/// The Customer Ratings APIs (all need the signed-in customer's token).
class RatingsApi {
  RatingsApi({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  /// `POST /trips/{id}/rating` for the driver of a completed trip.
  Future<void> rateDriver(int tripId, TripRating rating) async {
    await _apiService.post(ApiEndpoints.tripRating(tripId), {
      'rating': rating.stars,
      'targetType': 'driver',
      if (rating.tags.isNotEmpty) 'tags': rating.tags,
      if (rating.comment.isNotEmpty) 'comment': rating.comment,
    }, requiresAuth: true);
  }

  /// `GET /trips/{id}/rating`: the rating already given to the driver.
  Future<TripRating?> driverRatingForTrip(int tripId) async =>
      TripRating.fromResponse(
        await _apiService.get(
          ApiEndpoints.tripRating(tripId),
          requiresAuth: true,
        ),
      );

  /// `GET /users/{id}/ratings`: a driver's overall rating.
  Future<RatingSummary?> summaryFor(int userId) async =>
      RatingSummary.fromResponse(
        await _apiService.get(
          ApiEndpoints.userRatings(userId),
          requiresAuth: true,
        ),
      );
}
