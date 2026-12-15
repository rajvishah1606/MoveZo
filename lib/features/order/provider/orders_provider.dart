import '../../home/model/booking_route.dart';
import 'package:flutter/material.dart';

import 'package:movezo/features/order/model/order_reference.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/api_error_message.dart';
import '../../livetracking/model/trip_stop.dart';
import '../model/trip_fare.dart';
import '../rebook/open_search_check.dart';
import 'package:movezo/core/utils/name_format.dart';
import 'package:movezo/core/utils/vehicle_category.dart';

enum OrderStatus { inTransit, delivered, cancelled }

class ShipmentOrder {
  const ShipmentOrder({
    required this.id,
    required this.driverName,
    required this.driverAvatar,
    required this.rating,
    required this.totalTrips,
    required this.vehicleInfoKey,
    this.vehicleClass = '',
    required this.status,
    required this.pickupLocationKey,
    required this.dropoffLocationKey,
    required this.timestamp,
    this.stopLocations = const [],
    this.hasDriver = true,
    this.time,
    this.scheduledAt,
    this.tripId,
    this.rawStatus = '',
    this.eta,
    this.timeLeft,
    this.invoiceNumber,
    this.distanceLeft,
    this.price,
    this.progress = 0,
    this.step = 0,
    this.pickupLatitude,
    this.pickupLongitude,
    this.dropLatitude,
    this.dropLongitude,
    this.raw = const {},
  });

  final int? tripId;
  final String id;
  final String driverName;
  final String driverAvatar;
  final double rating;
  final int totalTrips;
  final String vehicleInfoKey;

  /// The API vehicle class (`two_wheeler_bike`, `tata_ace`), for its picture.
  final String vehicleClass;
  final OrderStatus status;
  final String rawStatus;
  final String pickupLocationKey;
  final String dropoffLocationKey;

  /// Ordered intermediate stop addresses between pickup and the final drop.
  final List<String> stopLocations;
  final String timestamp;

  /// Local time behind [timestamp], for "Today • 03:45 PM" style labels.
  final DateTime? time;

  /// Planned pickup time of a scheduled trip.
  final DateTime? scheduledAt;

  /// False while no driver is assigned (the card shows "Not Assigned Yet").
  final bool hasDriver;
  final String? eta;
  final String? timeLeft;

  /// Invoice number of a completed trip, when the trip payload carries one.
  final String? invoiceNumber;
  final String? distanceLeft;
  final String? price;
  final double progress;
  final int step;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final double? dropLatitude;
  final double? dropLongitude;
  final Map<String, dynamic> raw;

  /// Before the driver reaches the pickup: the statuses of a booking that
  /// has not started yet.
  static const _beforePickup = {
    '',
    'booked',
    'scheduled',
    'upcoming',
    'queued',
    'searching_driver',
    'assigned',
    'driver_assigned',
  };

  /// A scheduled job still ahead of its pickup slot (the slot is two hours
  /// long): shown under My Orders → Upcoming with its date and time.
  bool get isUpcoming {
    final slot = scheduledAt;
    if (slot == null || status != OrderStatus.inTransit) return false;
    if (!_beforePickup.contains(rawStatus.toLowerCase())) return false;
    return slot.add(const Duration(hours: 2)).isAfter(DateTime.now());
  }

  /// The booking (load) this order came from, when the server names it.
  String? get loadId {
    final load = raw['load'];
    final text = '${raw['loadId'] ?? (load is Map ? load['id'] : null) ?? ''}'
        .trim();
    return text.isEmpty ? null : text;
  }

  /// The driver has recorded the payment.
  bool get isPaid {
    final payment = raw['payment'];
    final value =
        raw['paymentStatus'] ?? (payment is Map ? payment['status'] : null);
    return const {'paid', 'collected'}.contains('$value'.toLowerCase());
  }

  /// A trip the server still lists as queued although no driver took it for a
  /// day: it is not running, so it must not show as "Finding Driver".
  bool get isAbandoned {
    final booked = time;
    return status == OrderStatus.inTransit &&
        tripId != null &&
        !hasDriver &&
        scheduledAt == null &&
        _bookedStatuses.contains(rawStatus.toLowerCase()) &&
        booked != null &&
        DateTime.now().difference(booked) > const Duration(days: 1);
  }

  /// A booking still looking for a driver: it has no trip yet, and Track
  /// Order opens Finding Driver.
  bool get isSearching => tripId == null && rawStatus == 'searching_driver';

  /// A booking that is still searching, read from its load. (A load's `id`
  /// is not a trip id, so [ShipmentOrder.fromJson] cannot be used.)
  factory ShipmentOrder.fromOpenSearch(OpenDriverSearch search) {
    final raw = {...search.booking, ...search.load, 'loadId': search.loadId}
      ..remove('estimate')
      ..remove('id');
    final vehicleClass = _text(
      _first([search.load['vehicleClass'], search.booking['vehicleClass']]),
    );
    final quotes = _map(search.booking['estimate'])['vehicles'];
    final total = [
      if (quotes is List)
        for (final quote in quotes)
          if (_map(quote)['vehicleClass'] == vehicleClass)
            _asDouble(_map(quote)['total']),
    ].firstOrNull;
    final time = _first([search.booking['bookedAt'], search.load['createdAt']]);
    final pickup = _locationText(
      _first([search.load['pickup'], search.booking['pickup']]),
    );
    final drop = _locationText(
      _first([search.load['drop'], search.booking['drop']]),
    );
    return ShipmentOrder(
      id: orderReferenceIn(search.load) ?? '',
      driverName: 'Driver pending',
      driverAvatar: '',
      rating: 0,
      totalTrips: 0,
      hasDriver: false,
      vehicleInfoKey: vehicleCategoryLabel(vehicleClass) ?? '',
      vehicleClass: vehicleClass,
      status: OrderStatus.inTransit,
      rawStatus: 'searching_driver',
      pickupLocationKey: pickup.isEmpty ? 'Pickup unavailable' : pickup,
      dropoffLocationKey: drop.isEmpty ? 'Drop unavailable' : drop,
      stopLocations: _stopTexts(
        search.load['stops'] ?? search.booking['stops'],
      ),
      timestamp: _formatTimestamp(time),
      time: _dateTime(time),
      price: total == null ? null : '₹${_money(total)}',
      step: 1,
      raw: raw,
    );
  }

  factory ShipmentOrder.fromJson(
    Map<String, dynamic> json, {
    bool isActive = false,
  }) {
    final data = _unwrapTrip(json);
    final driver = _firstMap([
      data['driver'],
      data['assignedDriver'],
      data['driverDetails'],
    ]);
    final vehicle = _firstMap([
      data['vehicle'],
      data['assignedVehicle'],
      data['vehicleDetails'],
    ]);
    final route = _firstMap([data['route'], data['routeDetails']]);
    final pricing = _firstMap([data['pricing'], data['fare'], data['payment']]);
    final progressData = _firstMap([data['progress'], data['tripProgress']]);
    // A scheduled booking without a trip is listed with its load's id.
    final isLoad = _text(data['orderType']).toLowerCase().contains('load');
    final tripId = isLoad
        ? _asInt(data['tripId'])
        : _asInt(_first([data['tripId'], data['id'], data['_id']]));
    final backendStatus = _text(
      _first([data['uiStatus'], data['status'], data['tripStatus']]),
    ).toLowerCase();
    final status = _orderStatus(backendStatus, isActive: isActive);
    final pickup = _locationText(
      _first([
        route['pickup'],
        data['pickup'],
        data['pickupLocation'],
        data['origin'],
      ]),
    );
    final drop = _locationText(
      _first([
        route['drop'],
        route['dropoff'],
        data['drop'],
        data['dropoff'],
        data['dropLocation'],
        data['destination'],
      ]),
    );
    final pickupData = _firstMap([
      route['pickup'],
      data['pickup'],
      data['pickupLocation'],
      data['origin'],
    ]);
    final dropData = _firstMap([
      route['drop'],
      route['dropoff'],
      data['drop'],
      data['dropoff'],
      data['dropLocation'],
      data['destination'],
    ]);
    final amount = _asDouble(
      _first([
        // Trip API: `fareDetails.totalFare` (unless `available: false`).
        TripFare.fromTrip(data).total,
        data['totalAmount'],
        data['amount'],
        data['price'],
        data['grandTotal'],
        pricing['totalAmount'],
        pricing['total'],
        pricing['amount'],
      ]),
    );
    final currency = _text(_first([data['currency'], pricing['currency']]));
    final distance = _asDouble(
      _first([
        data['remainingDistanceKm'],
        data['distanceRemainingKm'],
        data['distanceLeft'],
      ]),
    );
    final step =
        _asInt(
          _first([data['step'], progressData['step'], data['currentStep']]),
        ) ??
        _stepForStatus(status, backendStatus);
    final driverNameText = _text(
      _first([driver['fullName'], driver['name'], data['driverName']]),
    );
    final timeValue = _first([
      data['completedAt'],
      // Some completed trips only have the arrival-at-drop time.
      if (status == OrderStatus.delivered) data['destinationArrivedAt'],
      data['cancelledAt'],
      data['startedAt'],
      data['scheduledAt'],
      data['createdAt'],
    ]);
    final progress = _progress(
      _first([data['progressPercent'], data['progress'], data['percentage']]),
      step,
    );

    return ShipmentOrder(
      tripId: tripId,
      id: orderReferenceIn(data) ?? '',
      driverName: driverNameText.isEmpty
          ? 'Driver pending'
          : capitalizeName(driverNameText),
      hasDriver: driverNameText.isNotEmpty,
      driverAvatar: _text(
        _first([
          driver['imageUrl'],
          driver['profileImage'],
          driver['profileImageUrl'],
          driver['avatar'],
          driver['avatarUrl'],
        ]),
      ),
      rating:
          _asDouble(
            _first([
              driver['rating'],
              driver['averageRating'],
              data['driverRating'],
            ]),
          ) ??
          0,
      totalTrips:
          _asInt(
            _first([
              driver['totalTrips'],
              driver['completedTrips'],
              driver['tripCount'],
            ]),
          ) ??
          0,
      vehicleInfoKey: _vehicleText(vehicle, data),
      vehicleClass: _text(
        _first([
          vehicle['vehicleClass'],
          vehicle['type'],
          vehicle['model'],
          data['vehicleClass'],
        ]),
      ),
      status: status,
      rawStatus: backendStatus,
      pickupLocationKey: pickup.isEmpty ? 'Pickup unavailable' : pickup,
      dropoffLocationKey: drop.isEmpty ? 'Drop unavailable' : drop,
      stopLocations: _stopTexts(route['stops'] ?? data['stops']),
      timestamp: _formatTimestamp(timeValue),
      time: _dateTime(timeValue),
      scheduledAt: _dateTime(data['scheduledAt']),
      eta: _textOrNull(
        _first([
          data['eta'],
          data['estimatedArrival'],
          if (status == OrderStatus.inTransit &&
              (_asInt(data['etaMinutes']) ?? 0) > 0)
            '${_asInt(data['etaMinutes'])} min',
        ]),
      ),
      timeLeft: _textOrNull(_first([data['timeLeft'], data['remainingTime']])),
      invoiceNumber: _textOrNull(
        _first([
          data['invoiceNumber'],
          data['invoiceNo'],
          _firstMap([data['invoice']])['invoiceNumber'],
          _firstMap([data['invoice']])['invoiceNo'],
          _firstMap([data['invoice']])['number'],
        ]),
      ),
      distanceLeft: distance?.toStringAsFixed(
        distance == distance.roundToDouble() ? 0 : 1,
      ),
      price: amount == null
          ? null
          : currency.isEmpty || currency == 'INR'
          ? '₹${_money(amount)}'
          : '$currency ${_money(amount)}',
      progress: progress,
      step: step,
      pickupLatitude: _coordinate(pickupData, latitude: true),
      pickupLongitude: _coordinate(pickupData, latitude: false),
      dropLatitude: _coordinate(dropData, latitude: true),
      dropLongitude: _coordinate(dropData, latitude: false),
      raw: data,
    );
  }

  static Map<String, dynamic> _unwrapTrip(Map<String, dynamic> json) {
    for (final key in const ['trip', 'activeTrip', 'order']) {
      final nested = _map(json[key]);
      if (nested.isNotEmpty) return nested;
    }
    return json;
  }

  /// Backend statuses of a trip that is still running. Trip history
  /// (`GET /trips`) returns these too, e.g. `in_transit` or `at_pickup`, and
  /// they must open Live Tracking, not Completed Trip Details.
  static const _runningStatuses = {
    'booked',
    'scheduled',
    'searching_driver',
    'assigned',
    'driver_assigned',
    'driver_arriving',
    'arriving_pickup',
    'arrived',
    'at_pickup',
    'loading',
    'started',
    'picked_up',
    'in_transit',
    'arrived_at_drop',
    'reached_destination',
    'at_stop',
    'at_drop',
    'unloading',
  };

  static OrderStatus _orderStatus(String value, {required bool isActive}) {
    if (value.contains('cancel')) return OrderStatus.cancelled;
    if (value.contains('complete') || value.contains('deliver')) {
      return OrderStatus.delivered;
    }
    if (_runningStatuses.contains(value)) return OrderStatus.inTransit;
    return isActive ? OrderStatus.inTransit : OrderStatus.delivered;
  }

  /// Backend statuses before a driver is assigned (tracker: Booked).
  static const _bookedStatuses = {
    'booked',
    'queued',
    'scheduled',
    'searching_driver',
  };

  /// Driver assigned, not yet picked up (tracker: Assigned).
  static const assignedStatuses = {
    'assigned',
    'driver_assigned',
    'driver_arriving',
    'arriving_pickup',
    'arrived',
    'at_pickup',
    'loading',
  };

  static int _stepForStatus(OrderStatus status, String backendStatus) =>
      switch (status) {
        OrderStatus.inTransit when _bookedStatuses.contains(backendStatus) => 1,
        OrderStatus.inTransit when assignedStatuses.contains(backendStatus) =>
          2,
        OrderStatus.inTransit => 3,
        OrderStatus.delivered => 4,
        OrderStatus.cancelled => 0,
      };

  static double _progress(dynamic value, int step) {
    final numeric = _asDouble(value);
    if (numeric != null) {
      return (numeric > 1 ? numeric / 100 : numeric).clamp(0, 1);
    }
    // Booked starts at the left, Delivered fills the track.
    return ((step - 1) / 3).clamp(0, 1);
  }

  static String _vehicleText(
    Map<String, dynamic> vehicle,
    Map<String, dynamic> data,
  ) {
    final parts = <String>[
      vehicleCategoryLabel(
            _text(
              _first([
                vehicle['vehicleClass'],
                vehicle['type'],
                vehicle['model'],
                data['vehicleClass'],
              ]),
            ),
          ) ??
          '',
      _text(
        _first([
          vehicle['registrationNumber'],
          vehicle['registrationNo'],
          vehicle['numberPlate'],
        ]),
      ),
    ].where((part) => part.isNotEmpty).toList();
    return parts.isEmpty ? 'Vehicle details unavailable' : parts.join(' • ');
  }

  static List<String> _stopTexts(dynamic value) => value is List
      ? [
          for (final stop in value)
            if (_locationText(stop).isNotEmpty)
              // With the stop's house / shop number (`floor`).
              RoutePlace.joinParts([
                '${flatStop(stop)['floor'] ?? ''}',
                _locationText(stop),
              ]),
        ]
      : const [];

  static String _locationText(dynamic value) {
    if (value is String) return value.trim();
    final map = flatStop(value).isNotEmpty ? flatStop(value) : _map(value);
    return _text(
      _first([
        map['address'],
        map['formattedAddress'],
        map['name'],
        map['label'],
      ]),
    );
  }

  static double? _coordinate(
    Map<String, dynamic> value, {
    required bool latitude,
  }) {
    final coordinates = _map(value['coordinates']);
    return _asDouble(
      _first(
        latitude
            ? [
                value['lat'],
                value['latitude'],
                coordinates['lat'],
                coordinates['latitude'],
              ]
            : [
                value['lng'],
                value['longitude'],
                coordinates['lng'],
                coordinates['longitude'],
              ],
      ),
    );
  }

  static String _formatTimestamp(dynamic value) {
    final raw = _text(value);
    if (raw.isEmpty) return '';
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return raw;
    final hour = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
    final minute = parsed.minute.toString().padLeft(2, '0');
    final period = parsed.hour >= 12 ? 'PM' : 'AM';
    return '${parsed.day}/${parsed.month}/${parsed.year} • $hour:$minute $period';
  }

  /// Indian digit grouping: 1420 → 1,420; 125000 → 1,25,000.
  static String _money(double value) {
    final whole = value == value.roundToDouble();
    final fixed = whole
        ? value.toInt().abs().toString()
        : value.abs().toStringAsFixed(2);
    final dot = fixed.indexOf('.');
    final digits = dot < 0 ? fixed : fixed.substring(0, dot);
    final fraction = dot < 0 ? '' : fixed.substring(dot);
    var grouped = digits;
    if (digits.length > 3) {
      final head = digits.substring(0, digits.length - 3);
      final tail = digits.substring(digits.length - 3);
      final parts = <String>[];
      for (var end = head.length; end > 0; end -= 2) {
        parts.insert(0, head.substring(end - 2 < 0 ? 0 : end - 2, end));
      }
      grouped = '${parts.join(',')},$tail';
    }
    return '${value < 0 ? '-' : ''}$grouped$fraction';
  }

  static DateTime? _dateTime(dynamic value) {
    final raw = _text(value);
    return raw.isEmpty ? null : DateTime.tryParse(raw)?.toLocal();
  }

  static dynamic _first(List<dynamic> values) {
    for (final value in values) {
      if (value != null && _text(value).isNotEmpty) return value;
    }
    return null;
  }

  static Map<String, dynamic> _firstMap(List<dynamic> values) {
    for (final value in values) {
      final map = _map(value);
      if (map.isNotEmpty) return map;
    }
    return const {};
  }

  static Map<String, dynamic> _map(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry(key.toString(), item))
      : const {};

  static String _text(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static String? _textOrNull(dynamic value) {
    final text = _text(value);
    return text.isEmpty ? null : text;
  }

  static int? _asInt(dynamic value) => value is int
      ? value
      : value is num
      ? value.toInt()
      : int.tryParse(value?.toString() ?? '');

  static double? _asDouble(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');
}

class OrdersProvider extends ChangeNotifier {
  OrdersProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;
  ShipmentOrder? _activeOrder;
  final List<ShipmentOrder> _history = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isGeneratingPickupOtp = false;
  bool _hasMore = true;
  int _page = 1;
  int _historyRequestGeneration = 0;
  String? _errorMessage;
  String? _pickupOtpError;
  Map<String, dynamic>? _selectedTripDetails;
  Map<String, dynamic>? _pickupOtp;
  DateTime? _pickupOtpAt;

  /// When the pickup OTP of [tripId] was last returned by the API.
  DateTime? pickupOtpAt(int? tripId) =>
      tripId != null && _int(_pickupOtp?['tripId']) == tripId
      ? _pickupOtpAt
      : null;

  /// The running trip: from the active-trip API, else the newest history
  /// entry that still has a driver on the way.
  ShipmentOrder? get activeOrder =>
      // A trip the API still returns as active but that has finished
      // (delivered / cancelled), or that no driver took, is not running.
      (_activeOrder?.status == OrderStatus.inTransit &&
              !_activeOrder!.isAbandoned
          ? _activeOrder
          : null) ??
      _history
          .where(
            (order) => order.status == OrderStatus.inTransit && order.hasDriver,
          )
          .firstOrNull;
  List<ShipmentOrder> get history => List.unmodifiable(_history);

  OpenDriverSearch? _openSearch;

  /// This phone's booking that is still looking for a driver, until a trip
  /// with a driver exists for it.
  OpenDriverSearch? get openSearch {
    final search = _openSearch;
    if (search == null) return null;
    return tripForLoad(search.loadId)?.hasDriver ?? false ? null : search;
  }

  ShipmentOrder? get openSearchOrder {
    final search = openSearch;
    return search == null ? null : ShipmentOrder.fromOpenSearch(search);
  }

  /// The trip made from booking [loadId], once the server lists one.
  ShipmentOrder? tripForLoad(String loadId) => ordersHistory
      .where((order) => order.loadId == loadId && order.tripId != null)
      .firstOrNull;

  /// Running orders: the booking still searching, then the trips on the way.
  List<ShipmentOrder> get activeOrders {
    final search = openSearchOrder;
    return [
      ?search,
      for (final order in ordersHistory)
        if (order.status == OrderStatus.inTransit &&
            !order.isUpcoming &&
            !order.isAbandoned &&
            (search == null || order.loadId != search.loadId))
          order,
    ];
  }

  /// Delivered and cancelled orders, newest first.
  List<ShipmentOrder> get pastOrders => [
    for (final order in ordersHistory)
      if (order.status != OrderStatus.inTransit) order,
  ];

  /// Scheduled jobs not started yet, soonest first.
  List<ShipmentOrder> get upcomingOrders =>
      ordersHistory.where((order) => order.isUpcoming).toList()
        ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));

  /// The active trip first, then history, with each trip listed once. When
  /// history already shows the active trip as finished, that copy wins.
  List<ShipmentOrder> get ordersHistory {
    // Only the API's own active trip is moved to the front.
    final active = _activeOrder;
    final activeId = active?.tripId;
    if (active == null) return List.of(_history);
    if (activeId != null &&
        _history.any(
          (order) =>
              order.tripId == activeId && order.status != OrderStatus.inTransit,
        )) {
      return List.of(_history);
    }
    return [
      active,
      ..._history.where(
        (order) => activeId == null || order.tripId != activeId,
      ),
    ];
  }

  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get isGeneratingPickupOtp => _isGeneratingPickupOtp;
  bool get hasMore => _hasMore;
  String? get errorMessage => _errorMessage;
  String? get pickupOtpError => _pickupOtpError;
  Map<String, dynamic>? get selectedTripDetails => _selectedTripDetails;
  Map<String, dynamic>? get pickupOtp => _pickupOtp;

  /// A refresh asked for while one is running is not lost: it runs next.
  bool _reloadQueued = false;

  Future<void> loadOrders({bool refresh = false}) async {
    if (_isLoading) {
      if (refresh) _reloadQueued = true;
      return;
    }
    _isLoading = true;
    _errorMessage = null;
    if (refresh) {
      _historyRequestGeneration++;
      _page = 1;
      _hasMore = true;
    }
    notifyListeners();

    String? activeError;
    String? historyError;
    await Future.wait([
      _loadActive().catchError((Object error) {
        activeError = _readableError(error);
      }),
      _loadHistoryPage(
        1,
        replace: true,
        generation: _historyRequestGeneration,
      ).catchError((Object error) {
        historyError = _readableError(error);
      }),
      _loadOpenSearch(),
    ]);
    _errorMessage = historyError ?? activeError;
    _isLoading = false;
    notifyListeners();
    if (_reloadQueued) {
      _reloadQueued = false;
      await loadOrders(refresh: true);
    }
  }

  Future<void> loadMoreHistory() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;
    _isLoadingMore = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _loadHistoryPage(_page + 1, generation: _historyRequestGeneration);
    } catch (error) {
      _errorMessage = _readableError(error);
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> fetchTripDetails(int tripId) async {
    _errorMessage = null;
    try {
      final response = await _apiService.get(
        ApiEndpoints.tripDetails(tripId),
        requiresAuth: true,
      );
      _selectedTripDetails = _mapEnvelope(response);
      notifyListeners();
      return _selectedTripDetails;
    } catch (error) {
      _errorMessage = _readableError(error);
      notifyListeners();
      return null;
    }
  }

  Future<Map<String, dynamic>?> generatePickupOtp(int tripId) async {
    if (_isGeneratingPickupOtp) return null;
    _isGeneratingPickupOtp = true;
    _errorMessage = null;
    _pickupOtpError = null;
    if (_int(_pickupOtp?['tripId']) != tripId) _pickupOtp = null;
    notifyListeners();
    try {
      final response = await _apiService.post(
        ApiEndpoints.tripPickupOtp(tripId),
        const {},
        requiresAuth: true,
      );
      _pickupOtp = _normalizePickupOtp(response, tripId);
      _pickupOtpAt = DateTime.now();
      if (pickupOtpForTrip(tripId) == null &&
          !pickupOtpVerifiedForTrip(tripId)) {
        _pickupOtpError = 'Pickup OTP is missing from the API response.';
      }
      return _pickupOtp;
    } catch (error) {
      _pickupOtpError = _readableError(error);
      _errorMessage = _pickupOtpError;
      return null;
    } finally {
      _isGeneratingPickupOtp = false;
      notifyListeners();
    }
  }

  String? pickupOtpForTrip(int? tripId) {
    if (tripId == null || _int(_pickupOtp?['tripId']) != tripId) return null;
    final digits = _pickupOtp?['otp']?.toString().replaceAll(RegExp(r'\D'), '');
    return digits?.length == 5 ? digits : null;
  }

  bool pickupOtpVerifiedForTrip(int? tripId) =>
      tripId != null &&
      _int(_pickupOtp?['tripId']) == tripId &&
      _pickupOtp?['verified'] == true;

  Future<bool> raiseSos(
    int tripId, {
    required String category,
    String? message,
    double? latitude,
    double? longitude,
  }) async {
    _errorMessage = null;
    try {
      await _apiService.post(ApiEndpoints.tripSos(tripId), {
        'category': category,
        if (message?.trim().isNotEmpty == true) 'message': message!.trim(),
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      }, requiresAuth: true);
      return true;
    } catch (error) {
      _errorMessage = _readableError(error);
      notifyListeners();
      return false;
    }
  }

  Future<void> _loadOpenSearch() async {
    _openSearch = await openDriverSearch(apiService: _apiService);
  }

  Future<void> _loadActive() async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.activeTrip,
        requiresAuth: true,
      );
      final data = _tripMap(response);
      _activeOrder = data == null
          ? null
          : ShipmentOrder.fromJson(data, isActive: true);
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        _activeOrder = null;
        return;
      }
      rethrow;
    }
  }

  Future<void> _loadHistoryPage(
    int page, {
    bool replace = false,
    required int generation,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.tripHistory(page: page),
      requiresAuth: true,
    );
    if (generation != _historyRequestGeneration) return;
    final items = _tripList(
      response,
    ).map((item) => ShipmentOrder.fromJson(item)).toList();
    if (replace) _history.clear();
    final knownIds = _history.map((order) => order.tripId ?? order.id).toSet();
    _history.addAll(
      items.where((order) => knownIds.add(order.tripId ?? order.id)),
    );
    _page = page;
    _hasMore = _readHasMore(response, page: page, received: items.length);
  }

  bool _readHasMore(
    dynamic response, {
    required int page,
    required int received,
  }) {
    final root = _asMap(response);
    final meta = _firstMapValue([
      root['meta'],
      root['pagination'],
      _asMap(root['data'])['meta'],
      _asMap(root['data'])['pagination'],
    ]);
    final explicit = meta['hasNext'] ?? meta['hasMore'];
    if (explicit is bool) return explicit;
    final totalPages = _int(
      meta['pageCount'] ?? meta['totalPages'] ?? meta['pages'],
    );
    if (totalPages != null) return page < totalPages;
    final nextPage = _int(meta['nextPage']);
    if (nextPage != null) return nextPage > page;
    final limit = _int(meta['limit'] ?? meta['pageSize']) ?? 20;
    return received >= limit;
  }

  Map<String, dynamic>? _tripMap(dynamic value) {
    if (value is! Map) return null;
    final map = _asMap(value);
    for (final key in const ['activeTrip', 'trip', 'data', 'result']) {
      final nested = _tripMap(map[key]);
      if (nested != null) return nested;
    }
    return _looksLikeTrip(map) ? map : null;
  }

  /// A trip has a real ID, or a textual trip status. The API envelope also
  /// carries `status` (a boolean, e.g. `{status: true, data: null}` when there
  /// is no active trip), so a key alone must not turn the envelope into a
  /// phantom "Trip" order.
  static bool _looksLikeTrip(Map<String, dynamic> map) {
    bool present(Object? value) =>
        value != null && value.toString().trim().isNotEmpty;
    if (['id', '_id', 'tripId'].any((key) => present(map[key]))) return true;
    return ['status', 'uiStatus'].any((key) {
      final value = map[key];
      return value is String && value.trim().isNotEmpty;
    });
  }

  List<Map<String, dynamic>> _tripList(dynamic value) {
    if (value is List) return value.whereType<Map>().map(_asMap).toList();
    if (value is Map) {
      final map = _asMap(value);
      for (final key in const [
        'trips',
        'items',
        'history',
        'data',
        'results',
      ]) {
        final list = _tripList(map[key]);
        if (list.isNotEmpty || map[key] is List) return list;
      }
    }
    return const [];
  }

  Map<String, dynamic> _mapEnvelope(dynamic value) {
    final root = _asMap(value);
    for (final key in const ['data', 'trip', 'result']) {
      final nested = _asMap(root[key]);
      if (nested.isNotEmpty) return nested;
    }
    return root;
  }

  Map<String, dynamic> _normalizePickupOtp(dynamic response, int tripId) {
    final root = _mapEnvelope(response);
    final nested = _firstMapValue([
      root['otp'],
      root['pickupOtp'],
      root['pickupOTP'],
      root['otpData'],
      root['pickupOtpData'],
    ]);
    final source = nested.isEmpty ? root : {...root, ...nested};
    dynamic otp;
    for (final value in [
      source['otp'],
      source['pickupOtp'],
      source['pickupOTP'],
      source['code'],
    ]) {
      if (value != null) {
        otp = value;
        break;
      }
    }
    final verifiedValue = source['verified'] ?? source['isVerified'];
    return {
      ...source,
      'tripId': _int(source['tripId']) ?? tripId,
      if (otp != null) 'otp': otp,
      'verified':
          verifiedValue == true ||
          verifiedValue?.toString().toLowerCase() == 'true',
    };
  }

  Map<String, dynamic> _firstMapValue(List<dynamic> values) {
    for (final value in values) {
      final map = _asMap(value);
      if (map.isNotEmpty) return map;
    }
    return const {};
  }

  Map<String, dynamic> _asMap(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry(key.toString(), item))
      : const {};

  int? _int(dynamic value) => value is int
      ? value
      : value is num
      ? value.toInt()
      : int.tryParse(value?.toString() ?? '');

  String _readableError(Object error) =>
      error is ApiException ? error.message : userFacingError(error);
}
