import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/order/provider/orders_provider.dart';

class _FakeOrdersApi extends ApiService {
  final Map<String, dynamic> getResponses = {};
  final List<String> getUrls = [];
  String? postedUrl;
  Map<String, dynamic>? postedBody;
  bool? requiresAuth;
  dynamic pickupOtpResponse;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    getUrls.add(url);
    this.requiresAuth = requiresAuth;
    final response = getResponses[url];
    if (response is Object && response is ApiException) throw response;
    return response ?? <String, dynamic>{};
  }

  @override
  Future<dynamic> post(
    String url,
    Map<String, dynamic> body, {
    String? token,
    bool requiresAuth = false,
  }) async {
    postedUrl = url;
    postedBody = body;
    this.requiresAuth = requiresAuth;
    if (url.endsWith('/otp/pickup')) {
      return pickupOtpResponse ??
          {
            'data': {'tripId': 41, 'otp': '12345', 'verified': false},
          };
    }
    return {'status': true};
  }
}

Map<String, dynamic> _trip(
  int id,
  String status, {
  String driver = 'Mahesh Y.',
}) => {
  'id': id,
  'bookingReference': 'ORD-$id',
  'status': status,
  'driver': {
    'fullName': driver,
    'rating': 4.8,
    'totalTrips': 240,
    'profileImage': 'drivers/$id.jpg',
  },
  'vehicle': {
    'vehicleClass': 'Pickup Truck',
    'registrationNumber': 'GJ01AB1234',
  },
  'route': {
    'pickup': {
      'address': 'Ahmedabad Warehouse',
      'lat': 23.0225,
      'lng': 72.5714,
    },
    'drop': {
      'address': 'Mumbai Delivery Hub',
      'latitude': 23.0305,
      'longitude': 72.5804,
    },
  },
  'totalAmount': 1420,
  'createdAt': '2026-09-30T10:30:00.000Z',
};

void main() {
  test('the active trip is listed once, and a finished copy wins', () async {
    final api = _FakeOrdersApi()
      ..getResponses[ApiEndpoints.activeTrip] = {
        'data': {'activeTrip': _trip(41, 'in_transit')},
      }
      ..getResponses[ApiEndpoints.tripHistory(page: 1)] = {
        'data': {
          'items': [_trip(41, 'in_transit'), _trip(40, 'completed')],
        },
      };
    final provider = OrdersProvider(apiService: api);
    addTearDown(provider.dispose);
    await provider.loadOrders();
    expect(provider.ordersHistory.map((order) => order.tripId), [41, 40]);

    api.getResponses[ApiEndpoints.tripHistory(page: 1)] = {
      'data': {
        'items': [_trip(41, 'completed'), _trip(40, 'completed')],
      },
    };
    await provider.loadOrders(refresh: true);
    expect(provider.ordersHistory.map((order) => order.tripId), [41, 40]);
    expect(provider.ordersHistory.first.status, OrderStatus.delivered);
  });

  test('loads active trip before completed and cancelled history', () async {
    final api = _FakeOrdersApi()
      ..getResponses[ApiEndpoints.activeTrip] = {
        'data': {'activeTrip': _trip(41, 'in_transit')},
      }
      ..getResponses[ApiEndpoints.tripHistory(page: 1)] = {
        'data': {
          'items': [_trip(40, 'completed'), _trip(39, 'cancelled')],
          'pagination': {'page': 1, 'totalPages': 1},
        },
      };
    final provider = OrdersProvider(apiService: api);
    addTearDown(provider.dispose);

    await provider.loadOrders();

    expect(api.requiresAuth, isTrue);
    expect(provider.ordersHistory.map((order) => order.tripId), [41, 40, 39]);
    expect(provider.ordersHistory.first.status, OrderStatus.inTransit);
    expect(provider.ordersHistory.first.id, 'ORD-41');
    expect(provider.history[0].status, OrderStatus.delivered);
    expect(provider.history[1].status, OrderStatus.cancelled);
    expect(provider.ordersHistory.first.driverName, 'Mahesh Y.');
    expect(
      provider.ordersHistory.first.pickupLocationKey,
      'Ahmedabad Warehouse',
    );
    expect(provider.ordersHistory.first.price, '₹1,420');
    expect(provider.ordersHistory.first.pickupLatitude, 23.0225);
    expect(provider.ordersHistory.first.dropLongitude, 72.5804);
    expect(provider.hasMore, isFalse);
  });

  test('paginates history without duplicating trip ids', () async {
    final api = _FakeOrdersApi()
      ..getResponses[ApiEndpoints.activeTrip] = {'data': null}
      ..getResponses[ApiEndpoints.tripHistory(page: 1)] = {
        'items': [_trip(10, 'completed')],
        'meta': {'hasNext': true},
      }
      ..getResponses[ApiEndpoints.tripHistory(page: 2)] = {
        'items': [_trip(10, 'completed'), _trip(9, 'completed')],
        'meta': {'hasNext': false},
      };
    final provider = OrdersProvider(apiService: api);
    addTearDown(provider.dispose);

    await provider.loadOrders();
    await provider.loadMoreHistory();

    expect(provider.history.map((order) => order.tripId), [10, 9]);
    expect(provider.hasMore, isFalse);
  });

  test('pull refresh reloads page one and replaces stale history', () async {
    final historyUrl = ApiEndpoints.tripHistory(page: 1);
    final api = _FakeOrdersApi()
      ..getResponses[ApiEndpoints.activeTrip] = {'data': null}
      ..getResponses[historyUrl] = {
        'data': {
          'items': [_trip(10, 'completed')],
          'pagination': {'page': 1, 'totalPages': 1},
        },
      };
    final provider = OrdersProvider(apiService: api);
    addTearDown(provider.dispose);

    await provider.loadOrders();
    api.getResponses[historyUrl] = {
      'data': {
        'items': [_trip(11, 'completed')],
        'pagination': {'page': 1, 'totalPages': 1},
      },
    };

    await provider.loadOrders(refresh: true);

    expect(provider.history.map((order) => order.tripId), [11]);
    expect(api.getUrls.where((url) => url == historyUrl), hasLength(2));
    expect(historyUrl, endsWith('/trips/history?page=1&limit=20'));
  });

  test('maps production history envelope and pageCount metadata', () async {
    final api = _FakeOrdersApi()
      ..getResponses[ApiEndpoints.activeTrip] = {'data': null, 'meta': {}}
      ..getResponses[ApiEndpoints.tripHistory(page: 1)] = {
        'status': true,
        'statusCode': 200,
        'data': [
          {
            'id': 4,
            'bookingReference': 'ORD-81',
            'status': 'completed',
            'pickup': {'lat': 23.024, 'lng': 72.541, 'address': 'Pickup'},
            'drop': {'lat': 23.012, 'lng': 72.510, 'address': 'Drop'},
            'vehicle': {
              'vehicleClass': 'bike',
              'registrationNumber': 'MH01AB1232',
            },
            'driver': {
              'fullName': 'Rajvi Shah',
              'imageUrl': '/api/v2/trips/4/driver-image',
            },
            'completedAt': '2026-10-10T18:24:49.826Z',
          },
        ],
        'meta': {'total': 1, 'page': 1, 'limit': 20, 'pageCount': 1},
      };
    final provider = OrdersProvider(apiService: api);
    addTearDown(provider.dispose);

    await provider.loadOrders(refresh: true);

    expect(provider.activeOrder, isNull);
    expect(provider.history, hasLength(1));
    expect(provider.history.single.id, 'ORD-81');
    expect(
      provider.history.single.driverAvatar,
      '/api/v2/trips/4/driver-image',
    );
    expect(provider.hasMore, isFalse);
  });

  test('calls trip details, pickup OTP and SOS with authentication', () async {
    final api = _FakeOrdersApi()
      ..getResponses[ApiEndpoints.tripDetails(41)] = {
        'data': {'tripId': 41, 'status': 'in_transit'},
      };
    final provider = OrdersProvider(apiService: api);
    addTearDown(provider.dispose);

    final details = await provider.fetchTripDetails(41);
    expect(details?['tripId'], 41);
    expect(api.getUrls.last, ApiEndpoints.tripDetails(41));

    final otp = await provider.generatePickupOtp(41);
    expect(api.postedUrl, ApiEndpoints.tripPickupOtp(41));
    expect(api.postedBody, isEmpty);
    expect(otp?['otp'], '12345');
    expect(otp?['otp'].toString(), hasLength(5));
    expect(provider.isGeneratingPickupOtp, isFalse);

    expect(
      await provider.raiseSos(
        41,
        category: 'breakdown',
        message: 'Vehicle stopped on the highway',
        latitude: 19.076,
        longitude: 72.8777,
      ),
      isTrue,
    );
    expect(api.postedUrl, ApiEndpoints.tripSos(41));
    expect(api.postedBody, {
      'category': 'breakdown',
      'message': 'Vehicle stopped on the highway',
      'latitude': 19.076,
      'longitude': 72.8777,
    });
    expect(api.requiresAuth, isTrue);
  });

  test(
    'normalizes alternate pickup OTP response keys for the active trip',
    () async {
      final api = _FakeOrdersApi()
        ..pickupOtpResponse = {
          'data': {
            'pickupOtp': {'code': 14649, 'isVerified': false},
          },
        };
      final provider = OrdersProvider(apiService: api);
      addTearDown(provider.dispose);

      await provider.generatePickupOtp(190);

      expect(provider.pickupOtpForTrip(190), '14649');
      expect(provider.pickupOtpForTrip(191), isNull);
      expect(provider.pickupOtpError, isNull);
    },
  );

  test(
    'reports when pickup OTP is absent from a successful API response',
    () async {
      final api = _FakeOrdersApi()
        ..pickupOtpResponse = {
          'data': {'tripId': 190, 'pickupOtpRequired': true},
        };
      final provider = OrdersProvider(apiService: api);
      addTearDown(provider.dispose);

      await provider.generatePickupOtp(190);

      expect(provider.pickupOtpForTrip(190), isNull);
      expect(
        provider.pickupOtpError,
        'Pickup OTP is missing from the API response.',
      );
    },
  );

  for (final (name, response) in <(String, Map<String, dynamic>)>[
    ('null data', {'status': true, 'statusCode': 200, 'data': null}),
    ('empty data', {'status': true, 'statusCode': 200, 'data': {}}),
    (
      'empty activeTrip',
      {
        'status': true,
        'message': 'No active trip',
        'data': {'activeTrip': null},
      },
    ),
  ]) {
    test('no active trip ($name) shows no phantom order', () async {
      final api = _FakeOrdersApi()
        ..getResponses[ApiEndpoints.activeTrip] = response
        ..getResponses[ApiEndpoints.tripHistory(page: 1)] = {
          'status': true,
          'data': {
            'items': <dynamic>[],
            'meta': {'hasNext': false},
          },
        };
      final provider = OrdersProvider(apiService: api);
      addTearDown(provider.dispose);

      await provider.loadOrders();

      expect(provider.activeOrder, isNull);
      expect(provider.ordersHistory, isEmpty);
    });
  }

  test('an enveloped active trip is still read', () async {
    final api = _FakeOrdersApi()
      ..getResponses[ApiEndpoints.activeTrip] = {
        'status': true,
        'data': _trip(41, 'in_transit'),
      }
      ..getResponses[ApiEndpoints.tripHistory(page: 1)] = {
        'status': true,
        'data': <dynamic>[],
      };
    final provider = OrdersProvider(apiService: api);
    addTearDown(provider.dispose);

    await provider.loadOrders();

    expect(provider.activeOrder?.tripId, 41);
  });
}
