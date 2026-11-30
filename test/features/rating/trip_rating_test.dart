import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_operations_screens.dart';
import 'package:movezo/features/rating/model/trip_rating.dart';
import 'package:movezo/features/rating/provider/trip_rating_provider.dart';
import 'package:movezo/features/rating/service/ratings_api.dart';

class _Api extends ApiService {
  final Map<String, dynamic> responses = {};
  final List<String> gets = [];
  final List<(String, Map<String, dynamic>, bool)> posts = [];
  Object? postError;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    expect(requiresAuth, isTrue);
    gets.add(url);
    return responses[url] ?? {'data': []};
  }

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    posts.add((url, body, requiresAuth));
    if (postError != null) throw postError!;
    return {'data': {}};
  }
}

void main() {
  late _Api api;
  late TripRatingProvider provider;

  setUp(() {
    api = _Api();
    provider = TripRatingProvider(tripId: 42, api: RatingsApi(apiService: api));
  });

  test('submits only what the customer chose', () async {
    expect(provider.canSubmit, isFalse);
    expect(await provider.submit(), isFalse);

    provider
      ..setStars(5)
      ..toggleTag('communication')
      ..toggleTag('careful_handling');
    provider.comment.text = '  Delivered safely.  ';
    expect(await provider.submit(), isTrue);

    final (url, body, auth) = api.posts.single;
    expect(url, ApiEndpoints.tripRating(42));
    expect(auth, isTrue);
    expect(body, {
      'rating': 5,
      'targetType': 'driver',
      'tags': ['careful_handling', 'communication'],
      'comment': 'Delivered safely.',
    });
    expect(provider.alreadyRated, isTrue);
    expect(provider.canSubmit, isFalse);
  });

  test('leaves out empty optional fields', () async {
    provider.setStars(2);
    await provider.submit();
    expect(api.posts.single.$2, {'rating': 2, 'targetType': 'driver'});
  });

  test('keeps the form and shows the server message on failure', () async {
    api.postError = ApiException(statusCode: 400, message: 'Trip not complete');
    provider.setStars(4);
    expect(await provider.submit(), isFalse);
    expect(provider.errorMessage, 'Trip not complete');
    expect(provider.canSubmit, isTrue);
  });

  test('shows the rating already given to the driver', () async {
    api.responses[ApiEndpoints.tripRating(42)] = {
      'data': [
        {'rating': 1, 'targetType': 'shipper'},
        {
          'rating': 4,
          'targetType': 'driver',
          'tags': ['polite_staff'],
          'comment': 'Good',
        },
      ],
    };
    await provider.load();
    expect(provider.alreadyRated, isTrue);
    expect(provider.stars, 4);
    expect(provider.selectedTags, {'polite_staff'});
    expect(provider.comment.text, 'Good');
    provider.setStars(1);
    expect(provider.stars, 4);
  });

  test("never shows the driver's rating of the customer", () {
    expect(
      TripRating.fromResponse({
        'data': {
          'ratings': [
            {'rating': 3, 'targetType': 'shipper'},
            {'rating': 2, 'raterRole': 'driver'},
          ],
        },
      }),
      isNull,
    );
    expect(TripRating.fromResponse({'data': null}), isNull);
  });

  test("loads the driver's overall rating once", () async {
    api.responses[ApiEndpoints.userRatings(17)] = {
      'data': {
        'driver': {'averageRating': '4.66', 'totalRatings': 23},
      },
    };
    const trip = {
      'driver': {'id': 17},
    };
    await provider.loadDriverSummary(trip);
    await provider.loadDriverSummary(trip);
    expect(api.gets, [ApiEndpoints.userRatings(17)]);
    expect(provider.driverSummary!.average, closeTo(4.66, 0.001));
    expect(provider.driverSummary!.count, 23);
    expect(
      TripRatingProvider.driverUserId({
        'driver': {'id': 3, 'userId': 90},
      }),
      90,
    );
    expect(
      RatingSummary.fromResponse({
        'data': {'average': 0, 'count': 0},
      }),
      isNull,
    );
  });

  testWidgets(
    'the screen sends the tapped stars and tag, and asks for no tip',
    (tester) async {
      tester.view.physicalSize = const Size(402, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: OfficeRateTripScreen(provider: provider)),
      );
      await tester.pumpAndSettle();
      expect(api.gets, [ApiEndpoints.tripRating(42)]);

      // Nothing is preselected, so nothing can be sent yet.
      await tester.tap(find.text('btn_rate_now_submit'), warnIfMissed: false);
      await tester.pump();
      expect(api.posts, isEmpty);

      await tester.tap(find.byKey(const ValueKey('rating-star-3')));
      await tester.tap(find.text('Polite Staff'));
      expect(find.textContaining('₹'), findsNothing);
      await tester.pump();
      await tester.tap(find.text('btn_rate_now_submit'));
      await tester.pumpAndSettle();

      expect(api.posts.single.$2, {
        'rating': 3,
        'targetType': 'driver',
        'tags': ['polite_staff'],
      });
      expect(find.text('rating_thanks'), findsOneWidget);
      expect(tester.takeException(), isNull);
      provider.dispose();
    },
  );
}
