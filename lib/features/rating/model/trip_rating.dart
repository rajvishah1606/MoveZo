/// The rating a customer gave the driver of one trip.
class TripRating {
  const TripRating({
    required this.stars,
    this.tags = const [],
    this.comment = '',
  });

  final int stars;
  final List<String> tags;
  final String comment;

  /// The customer's driver rating in a `GET /trips/{id}/rating` response, or
  /// null when there is none.
  ///
  /// Swagger documents no response body, so a list, `{ratings: [...]}`,
  /// `{items: [...]}` or one rating object are accepted. Only a rating that
  /// says it is about the driver, or was given by the customer, is used: the
  /// driver's rating of the customer must never be shown as the customer's.
  static TripRating? fromResponse(Object? response) {
    final data = response is Map && response.containsKey('data')
        ? response['data']
        : response;
    final candidates = data is List
        ? data
        : data is Map
        ? (data['ratings'] ?? data['items'] ?? [data])
        : const [];
    if (candidates is! List) return null;

    for (final entry in candidates.whereType<Map>()) {
      final target = _lower(
        entry['targetType'] ?? entry['targetRole'] ?? entry['ratedRole'],
      );
      final rater = _lower(entry['raterType'] ?? entry['raterRole']);
      final byCustomer = target.isEmpty
          ? rater == 'shipper' || rater == 'customer'
          : target == 'driver';
      final stars = num.tryParse('${entry['rating'] ?? entry['stars']}');
      if (!byCustomer || stars == null || stars < 1) continue;

      final tags = entry['tags'];
      return TripRating(
        stars: stars.round().clamp(1, 5),
        tags: tags is List ? tags.map((t) => '$t').toList() : const [],
        comment: (entry['comment'] ?? '').toString().trim(),
      );
    }
    return null;
  }

  static String _lower(Object? value) => (value ?? '').toString().toLowerCase();
}

/// A driver's overall rating from `GET /users/{id}/ratings`.
class RatingSummary {
  const RatingSummary({required this.average, required this.count});

  final double average;

  /// Number of ratings behind [average]; null when the server omits it.
  final int? count;

  /// Null when the driver has no rating yet. Swagger documents no response
  /// body, so the usual field names are accepted, at the top level or under
  /// `driver`, `summary` or `aggregate`.
  static RatingSummary? fromResponse(Object? response) {
    var data = response is Map && response.containsKey('data')
        ? response['data']
        : response;
    if (data is! Map) return null;
    for (final key in const ['driver', 'summary', 'aggregate']) {
      final nested = (data as Map)[key];
      if (nested is Map) {
        data = nested;
        break;
      }
    }
    final map = data as Map;

    num? first(List<String> keys) {
      for (final key in keys) {
        final value = num.tryParse('${map[key]}');
        if (value != null) return value;
      }
      return null;
    }

    final average = first(const [
      'average',
      'averageRating',
      'avgRating',
      'ratingAverage',
      'avg',
      'rating',
    ]);
    final count = first(const [
      'count',
      'totalRatings',
      'ratingCount',
      'ratingsCount',
      'totalCount',
      'total',
    ])?.round();
    if (average == null || average <= 0 || count == 0) return null;
    return RatingSummary(average: average.toDouble(), count: count);
  }
}
