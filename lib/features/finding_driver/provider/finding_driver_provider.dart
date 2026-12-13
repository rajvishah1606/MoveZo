import 'dart:async';
import 'dart:math' show Random;

import '../../order/model/order_reference.dart';
import '../../order/rebook/booking_memory.dart';
import '../../order/rebook/rebook_details.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/server_message.dart';
import '../../../core/services/auth_session_manager.dart';
import '../../../core/services/current_location_service.dart';
import '../../../core/services/push/delivery_vehicle.dart';
import '../../../core/services/push/status_notifier.dart';
import '../../../core/services/shared_preferences.dart';
import '../../../core/constants/vehicle_policy.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/vehicle_category.dart';
import '../../../core/utlis/eta_format.dart';
import 'package:geolocator/geolocator.dart';
import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../chat/model/trip_chat_message.dart';
import '../../livetracking/model/stop_progress.dart';
import '../../livetracking/model/trip_stop.dart';
import '../../livetracking/utils/driver_motion.dart';
import '../../livetracking/utils/pickup_arrival.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import '../../../core/services/api_error_message.dart';

enum CustomerBookingStage {
  idle,
  booked,
  assigned,
  inTransit,
  delivered,
  cancelled,
}

class FindingDriverProvider extends ChangeNotifier {
  FindingDriverProvider({
    ApiService? apiService,
    CurrentLocationService currentLocationService =
        const CurrentLocationService(),
  }) : _apiService = apiService ?? ApiService(),
       _currentLocationService = currentLocationService;

  final ApiService _apiService;
  final CurrentLocationService _currentLocationService;

  String _distanceLeft = "--";
  String _etaTime = "--";
  String _timeLeft = "--";
  int? _etaMinutes;
  DateTime? _etaArrival;

  /// True while the distance and time come from the live road route. The
  /// server's own values are then ignored, so the two never mix sources.
  bool _hasRoadMetrics = false;
  bool _isSearching = true;

  /// How long drivers get to accept before the Finding Driver bar is full.
  static const driverAcceptWindow = Duration(minutes: 3);
  DateTime? _searchStartedAt;
  io.Socket? _socket;
  bool _isConnecting = false;
  bool _isSocketConnected = false;
  static const _connectionFailed =
      'Unable to connect. Please check your internet connection and try again.';
  String? _socketError;
  int? _customerId;
  String? _socketId;
  String? _loadId;
  String? _shiftingBookingId;
  String? _shiftingMoveType;
  int? _tripId;
  String? _bookingStatus;
  String? _uiStatus;
  int _step = 0;
  Map<String, dynamic>? _progress;
  Map<String, dynamic>? _assignedDriver;
  Map<String, dynamic>? _assignedVehicle;
  Map<String, dynamic>? _tripLocation;

  /// When the current [_tripLocation] arrived, so a polled trip snapshot
  /// never replaces a newer socket position.
  DateTime? _tripLocationAt;

  /// Server `recordedAt` of the current position; older pings are ignored.
  DateTime? _tripLocationRecordedAt;

  /// `/realtime` Socket.IO namespace (customer V2 live tracking): the
  /// backend publishes `trip:location`, `eta:update` and `trip:status` here,
  /// not on `/customer`.
  io.Socket? _realtimeSocket;
  bool _isRealtimeConnected = false;
  bool get isRealtimeConnected => _isRealtimeConnected;

  /// When the shown driver position was recorded (server `recordedAt` /
  /// `trackingUpdatedAt`, else when it arrived), or null without one.
  DateTime? get driverLocationUpdatedAt =>
      _tripLocationRecordedAt ?? _tripLocationAt;

  /// Pickup arrival of the tracked trip; kept here so the free wait does not
  /// restart when Live Tracking is reopened.
  final PickupArrivalTracker pickupArrival = PickupArrivalTracker();

  /// Called after `/realtime` (re)connects, so screens reload the REST
  /// snapshot as the handoff asks.
  VoidCallback? onRealtimeReconnected;
  bool _podUploaded = false;
  String? _paymentStatus;

  /// Trips whose payment the server reported as collected.
  final Set<int> _paymentCollectedTripIds = {};
  bool? _pickupOtpRequired;
  bool? _deliveryOtpRequired;

  /// Drop (delivery) OTP the customer shares with the driver at drop, and
  /// the trip it belongs to. Filled from any customer socket event or trip
  /// snapshot that carries it (see [deliveryOtpFrom]).
  String? _deliveryOtp;
  String? _pickupOtp;
  int? _pickupOtpTripId;
  DateTime? _pickupOtpAt;
  int? _deliveryOtpTripId;
  PricingEstimateResponse? _estimate;

  /// The pricing request behind [_estimate]; a pickup/drop edit re-prices it.
  PricingEstimateRequest? _bookingRequest;
  PricingRoute? _shiftingRoute;

  /// Route with the drop the customer changed from Live Tracking.
  PricingRoute? _routeOverride;
  bool _isCancelling = false;
  bool _cancelledByCustomer = false;

  /// A partner cancelled after accepting: the booking stays open and is being
  /// offered to other partners ("Searching for another driver").
  bool _searchingForAnother = false;
  String? _bookingVehicleClass;
  String? _bookingVehicleName;
  String? _bookingSenderName;
  String? _bookingSenderPhone;
  String? _bookingReceiverName;
  String? _bookingReceiverPhone;
  Map<String, dynamic>? _loadDetails;
  bool _isChangingDrop = false;
  String? _bookingActionError;
  bool _isSendingSos = false;
  String? _sosError;
  final List<TripChatMessage> _chatMessages = [];
  int? _joinedChatTripId;
  bool _isJoiningChat = false;
  bool _isSendingChat = false;
  String? _chatError;

  // Getters
  String get distanceLeft => _distanceLeft;
  String get etaTime => _etaTime;
  String get timeLeft => _timeLeft;
  bool get isSearching => _isSearching;

  /// When the current driver search began (set by `prepareBooking` /
  /// `prepareShiftingBooking`); drives the 3-minute acceptance countdown.
  DateTime? get searchStartedAt => _searchStartedAt;

  /// Starts the acceptance countdown now if no search start is recorded.
  void markSearchStarted() => _searchStartedAt ??= DateTime.now();
  bool get isConnecting => _isConnecting;
  bool get isSocketConnected => _isSocketConnected;
  String? get socketError => _socketError;

  /// Set when the server ends the driver search (`no_driver_found`): its
  /// message for the customer.
  String? _searchExpiredMessage;
  String? get searchExpiredMessage => _searchExpiredMessage;
  int? get customerId => _customerId;
  String? get socketId => _socketId;
  String? get loadId => _loadId;
  String? get shiftingBookingId => _shiftingBookingId;
  String? get shiftingMoveType => _shiftingMoveType;
  int? get tripId => _tripId;
  String? get bookingStatus => _bookingStatus;
  String? get uiStatus => _uiStatus;
  int get step => _step;
  Map<String, dynamic>? get progress => _progress;
  Map<String, dynamic>? get assignedDriver => _assignedDriver;
  Map<String, dynamic>? get assignedVehicle => _assignedVehicle;
  Map<String, dynamic>? get tripLocation => _tripLocation;
  bool get podUploaded => _podUploaded;
  String? get paymentStatus => _paymentStatus;

  /// Whether `payment.collected` arrived for [tripId].
  bool isPaymentCollected(int? tripId) =>
      _paymentCollectedTripIds.contains(tripId);
  bool? get pickupOtpRequired => _pickupOtpRequired;
  bool? get deliveryOtpRequired => _deliveryOtpRequired;

  /// The pickup OTP the server pushed for [tripId] (a `pickup:otp` event, or
  /// a `pickupOtp` carried by a status event / snapshot), else null.
  String? socketPickupOtpForTrip(int? tripId) =>
      tripId != null && tripId == _pickupOtpTripId ? _pickupOtp : null;

  /// When the socket code for [tripId] last changed (to tell which of the
  /// socket and REST codes is newer).
  DateTime? socketPickupOtpAt(int? tripId) =>
      tripId != null && tripId == _pickupOtpTripId ? _pickupOtpAt : null;

  /// The drop OTP for [tripId], or null when none is known for that trip.
  String? deliveryOtpForTrip(int? tripId) =>
      tripId != null && tripId == _deliveryOtpTripId ? _deliveryOtp : null;
  PricingEstimateResponse? get estimate => _estimate;
  PricingRoute? get trackingRoute =>
      _routeOverride ?? _shiftingRoute ?? _estimate?.route;
  bool get isCancelling => _isCancelling;

  /// Searching again after the assigned partner cancelled.
  bool get isSearchingForAnotherDriver => _searchingForAnother && _isSearching;

  /// True once this app cancelled the current booking, so screens can tell
  /// that apart from a cancel by the driver or the server.
  bool get cancelledByCustomer => _cancelledByCustomer;
  bool get isChangingDrop => _isChangingDrop;

  /// Server/user message from the last cancel or change-drop attempt.
  String? get bookingActionError => _bookingActionError;

  /// Booking facts the app already knows before a trip exists (Order
  /// details while searching).
  String? get bookingVehicleClass => _bookingVehicleClass;
  String? get bookingVehicleName => _bookingVehicleName;
  String? get bookingSenderName => _bookingSenderName;
  String? get bookingSenderPhone => _bookingSenderPhone;
  String? get bookingReceiverName => _bookingReceiverName;

  /// The intermediate stops as booked, each with its own receiver.
  List<PricingPoint> get bookingStops => _bookingRequest?.stops ?? const [];
  String? get bookingReceiverPhone => _bookingReceiverPhone;

  /// Last `GET /loads/{loadId}` payload for the current booking.
  Map<String, dynamic>? get loadDetails => _loadDetails;

  /// The order reference the server sent with the current trip.
  String? _tripReference;
  int? _tripReferenceTripId;

  /// Order ID for headers, the same before and after a driver is assigned.
  /// Empty until the server sends one.
  String get orderLabel =>
      orderReferenceIn(_loadDetails) ??
      (_tripReferenceTripId == _tripId ? _tripReference : null) ??
      '';

  /// Office drops need building details (floor, lift, access time), so the
  /// menu cannot change them.
  bool get canChangeDrop => _shiftingMoveType != 'office';

  /// The customer can cancel until the driver reaches the pickup. From
  /// "arrived" onward (loading, in transit, drop, delivered) cancelling is
  /// not allowed; cancelled/idle trips have nothing to cancel either.
  bool get canCancel =>
      !_searchedAgain && (_customerCanCancel ?? _statusAllowsCancel);

  /// Trip payload flags (`customerCanCancel`,
  /// `customerCancellationUnavailableReason`, `customerCanChangeDestination`).
  /// Null until a trip payload carries them; the status rules apply then.
  bool? _customerCanCancel;
  String? _cancelUnavailableReason;
  bool? _customerCanChangeDestination;

  /// Why cancelling is unavailable (`pickup_otp_verified`,
  /// `trip_in_progress`), or null.
  String? get cancelUnavailableReason => _cancelUnavailableReason;

  /// Mid-trip destination change (`POST /trips/{id}/destination`): offered
  /// only when the server says so, on an instant trip.
  bool get canChangeDestination =>
      _shiftingBookingId == null &&
      _tripId != null &&
      _customerCanChangeDestination == true;

  /// Set once the customer used Search again: that trip can no longer be
  /// cancelled by the customer (it is re-booked once, then it stays booked).
  bool _searchedAgain = false;
  bool get searchedAgain => _searchedAgain;

  /// Max 3-minute search windows (first search + Search again taps) before
  /// the trip is cancelled automatically as "driver not accepting".
  static const maxSearchRounds = 3;
  int _searchRounds = 1;
  int get searchRounds => _searchRounds;
  bool get searchRoundsExhausted => _searchRounds >= maxSearchRounds;

  /// The partner is at the pickup, so a cancel is no longer promised as free.
  bool get partnerAtPickup =>
      const {'arrived', 'at_pickup'}.contains(_bookingStatus?.toLowerCase());

  bool get _statusAllowsCancel {
    // Still searching and nobody has accepted: always cancellable, whatever
    // status text the last event carried (a stale or unknown status used to
    // block it with "driver has arrived").
    if (_isSearching && _assignedDriver == null && _tripId == null) {
      return true;
    }
    // Arriving does not block it: the server allows a cancel until the pickup
    // OTP is verified, and rejects it after.
    const blocked = {
      'loading',
      'picked_up',
      'in_transit',
      'at_stop',
      'arrived_at_drop',
      'at_drop',
      'reached_destination',
      'unloading',
      'completed',
      'delivered',
      'cancelled',
    };
    // Nothing to cancel, and no right to offer it, until a status is known
    // (a reopened trip, before its first check).
    if (_bookingStatus == null) return false;
    if (blocked.contains(_bookingStatus?.toLowerCase())) return false;
    return bookingStage != CustomerBookingStage.inTransit &&
        bookingStage != CustomerBookingStage.delivered &&
        bookingStage != CustomerBookingStage.cancelled;
  }

  bool get isSendingSos => _isSendingSos;
  String? get sosError => _sosError;
  List<TripChatMessage> get chatMessages => List.unmodifiable(_chatMessages);
  int? get joinedChatTripId => _joinedChatTripId;
  bool get isJoiningChat => _isJoiningChat;
  bool get isSendingChat => _isSendingChat;
  String? get chatError => _chatError;
  bool get isChatClosed =>
      bookingStage == CustomerBookingStage.delivered ||
      bookingStage == CustomerBookingStage.cancelled ||
      const {'completed', 'cancelled'}.contains(_bookingStatus?.toLowerCase());
  String? get pickupAddress => trackingRoute?.pickup.address;
  String? get dropAddress => trackingRoute?.drop.address;

  /// Ordered intermediate stops of the active route (empty for single drop).
  List<PricingLocation> get routeStops {
    final booked = trackingRoute?.stops ?? const <PricingLocation>[];
    if (booked.isNotEmpty) return booked;
    // A trip opened from My Orders has no retained estimate: use the stops
    // the trip API lists (`stops[].location`).
    return [
      for (final stop in tripStops)
        if (stop.lat != null && stop.lng != null)
          PricingLocation(
            address: stop.address,
            pin: stop.pin,
            lat: stop.lat!,
            lng: stop.lng!,
          ),
    ];
  }

  // --- Multi-stop progress (2026-12-07) ---------------------------------
  int _completedStops = 0;
  int? _stopProgressTripId;

  /// True once the server itself reported stop progress for this trip; the
  /// location-based fallback then stays out of the way.
  bool _serverStopProgress = false;

  /// Index of the stop the driver is at (`at_stop`), until they leave it.
  int? _arrivedStopIndex;

  // Intermediate stops with their own ids, keyed by trip.
  List<TripStop> _tripStops = const [];
  int? _tripStopsTripId;

  List<TripStop> get tripStops =>
      _tripStopsTripId == _tripId && _tripId != null ? _tripStops : const [];

  /// True while an intermediate stop is still to be done. The drop OTP stays
  /// hidden until then; reaching the final destination always ends it.
  bool get hasPendingStops {
    const atDestination = {
      'reached',
      'reached_destination',
      'arrived_at_drop',
      'at_drop',
      'unloading',
      'delivered',
      'completed',
    };
    if (atDestination.contains(_bookingStatus?.toLowerCase())) return false;
    if (tripStops.isEmpty) return activeStopIndex != null;
    return tripStops.any((stop) => !stop.isDone);
  }

  bool _captureTripStops(Map<String, dynamic> data, int tripId) {
    final stops = tripStopsFrom(data);
    if (stops.isEmpty) return false;
    final changed =
        _tripStopsTripId != tripId ||
        _tripStops.length != stops.length ||
        [
          for (var i = 0; i < stops.length; i++)
            if (stops[i].status != _tripStops[i].status) i,
        ].isNotEmpty;
    _tripStops = stops;
    _tripStopsTripId = tripId;
    return changed;
  }

  void _resetStopProgress() {
    _tripStops = const [];
    _tripStopsTripId = null;
    _completedStops = 0;
    _stopProgressTripId = null;
    _serverStopProgress = false;
    _arrivedStopIndex = null;
  }

  /// Intermediate stops the driver has finished on this trip.
  int get completedStopCount => _stopProgressTripId == _tripId
      ? _completedStops.clamp(0, routeStops.length)
      : 0;

  /// Index of the stop the driver is heading to, or null once every stop is
  /// done (the final drop is then the next destination) or there are none.
  int? get activeStopIndex {
    final done = completedStopCount;
    return done < routeStops.length ? done : null;
  }

  /// State of stop [index]: completed, the active one, or upcoming.
  StopState stopStateAt(int index) {
    final done = completedStopCount;
    if (index < done) return StopState.completed;
    return index == done ? StopState.active : StopState.upcoming;
  }

  /// Raises the completed-stop count (it never goes back). True if changed.
  bool _advanceStops(int completed) {
    final next = completed.clamp(0, routeStops.length);
    if (_stopProgressTripId == _tripId && next <= _completedStops) {
      return false;
    }
    if (_stopProgressTripId != _tripId) {
      _stopProgressTripId = _tripId;
      _completedStops = 0;
    }
    if (next <= _completedStops) return false;
    _completedStops = next;
    return true;
  }

  /// Applies stop progress from a server payload. Returns true if it moved.
  bool _captureStopProgress(Map<String, dynamic> data) {
    if (_tripId == null || routeStops.isEmpty) return false;
    final done = completedStopsFrom(data);
    if (done == null) return false;
    _serverStopProgress = true;
    return _advanceStops(done);
  }

  /// `at_stop` → back on the road, with no stop numbers from the server: the
  /// stop the driver was at is done.
  bool _trackStopStatus(String? status) {
    if (routeStops.isEmpty || _tripId == null) return false;
    if (status == 'at_stop') {
      _arrivedStopIndex ??= completedStopCount;
      return false;
    }
    final arrived = _arrivedStopIndex;
    if (arrived == null) return false;
    _arrivedStopIndex = null;
    if (_serverStopProgress) return false;
    return _advanceStops(arrived + 1);
  }

  /// Fallback while the server sends no stop progress: the driver within
  /// [stopArrivalMeters] of the active stop, after pickup, completes it.
  bool _trackStopArrival() {
    if (_serverStopProgress || stopsTrackingBeforePickup) return false;
    final index = activeStopIndex;
    final lat = driverLatitude;
    final lng = driverLongitude;
    if (index == null || lat == null || lng == null) return false;
    final stop = routeStops[index];
    final meters = DriverMotion.distanceMeters(
      LatLng(lat, lng),
      LatLng(stop.lat, stop.lng),
    );
    return meters <= stopArrivalMeters && _advanceStops(index + 1);
  }

  /// Within this distance of a stop the driver counts as having reached it.
  static const stopArrivalMeters = 50.0;

  /// Stops only start once the goods are picked up.
  bool get stopsTrackingBeforePickup =>
      bookingStage != CustomerBookingStage.inTransit;
  double? get pickupLatitude => trackingRoute?.pickup.lat;
  double? get pickupLongitude => trackingRoute?.pickup.lng;
  double? get dropLatitude => trackingRoute?.drop.lat;
  double? get dropLongitude => trackingRoute?.drop.lng;
  CustomerBookingStage get bookingStage => switch (_uiStatus) {
    'booked' => CustomerBookingStage.booked,
    'assigned' => CustomerBookingStage.assigned,
    'in_transit' => CustomerBookingStage.inTransit,
    'delivered' => CustomerBookingStage.delivered,
    'cancelled' => CustomerBookingStage.cancelled,
    _ => CustomerBookingStage.idle,
  };
  String get statusLabel => switch (_bookingStatus?.toLowerCase()) {
    'driver_arriving' || 'arriving_pickup' => 'Driver arriving at pickup',
    'arrived' || 'at_pickup' => 'Driver arrived at pickup',
    'loading' => 'Loading shipment',
    'picked_up' => 'Shipment picked up',
    'at_stop' => 'Driver at a stop',
    'arrived_at_drop' ||
    'at_drop' ||
    'reached_destination' => 'Driver arrived at drop location',
    'unloading' => 'Unloading shipment',
    _ => switch (bookingStage) {
      CustomerBookingStage.booked => 'Finding driver',
      CustomerBookingStage.assigned => 'Driver assigned',
      CustomerBookingStage.inTransit => 'Shipment in transit',
      CustomerBookingStage.delivered => 'Shipment delivered',
      CustomerBookingStage.cancelled => 'Booking cancelled',
      CustomerBookingStage.idle => 'Connecting to driver network',
    },
  };
  double? get driverLatitude => _asDouble(_tripLocation?['latitude']);
  double? get driverLongitude => _asDouble(_tripLocation?['longitude']);
  double? get driverHeading => _asDouble(_tripLocation?['heading']);
  int? get etaMinutes => _etaMinutes;

  /// Estimated arrival as "~15 min", or null before a route ETA is known.
  String? get etaApprox =>
      _etaMinutes == null ? null : EtaFormat.approxMinutes(_etaMinutes!);

  /// Estimated arrival window as "ETA 3:40–3:50 PM", or null when unknown.
  String? get etaWindowLabel => _etaArrival == null
      ? null
      : EtaFormat.windowLabel(_etaArrival!, now: DateTime.now());

  /// Selects the shifting booking whose customer events should drive the UI.
  /// Calling this before the find-driver REST request also clears driver data
  /// left by a previous standard or shifting booking.
  void prepareShiftingBooking(
    String bookingId,
    String moveType, {
    PricingRoute? route,
  }) {
    _shiftingBookingId = bookingId;
    _shiftingMoveType = moveType;
    _estimate = null;
    _shiftingRoute = route;
    _routeOverride = null;
    _cancelledByCustomer = false;
    _searchingForAnother = false;
    _bookingVehicleClass = null;
    _bookingVehicleName = null;
    _bookingSenderName = null;
    _bookingSenderPhone = null;
    _bookingReceiverName = null;
    _bookingReceiverPhone = null;
    _loadDetails = null;
    _loadId = null;
    _tripId = null;
    _tripLocationRecordedAt = null;
    _hasRoadMetrics = false;
    _deliveryOtp = null;
    _deliveryOtpTripId = null;
    _resetStopProgress();
    _pickupOtp = null;
    _pickupOtpTripId = null;
    _paymentStatus = null;
    _assignedDriver = null;
    _assignedVehicle = null;
    _bookingStatus = 'searching_driver';
    _uiStatus = 'booked';
    _isSearching = true;
    _searchedAgain = false;
    _searchRounds = 1;
    _customerCanCancel = null;
    _cancelUnavailableReason = null;
    _customerCanChangeDestination = null;
    _searchStartedAt = DateTime.now();
    _searchExpiredMessage = null;
    _socketError = null;
    notifyListeners();
  }

  /// Refreshes shifting state from the customer booking endpoint.
  ///
  /// Home normally advances through socket events. Office currently publishes
  /// assignment only, so live tracking polls this endpoint for later statuses.
  Future<bool> refreshShiftingBooking() async {
    final bookingId = _shiftingBookingId;
    if (bookingId == null || bookingId.isEmpty) return false;
    try {
      final response = await _apiService.get(
        ApiEndpoints.shiftingBooking(bookingId),
        requiresAuth: true,
      );
      applyShiftingSnapshot(response);
      return true;
    } catch (error) {
      AppLogger.debug('Unable to refresh shifting booking $bookingId: $error');
      return false;
    }
  }

  /// Applies a shifting REST response using the same lifecycle state as socket
  /// events. Public for contract tests and reconnect recovery.
  void applyShiftingSnapshot(dynamic response) {
    final root = _data(response);
    final booking =
        _firstMap([
          root['booking'],
          root['shiftingBooking'],
          root['data'],
          root,
        ]) ??
        root;
    final eventBookingId =
        booking['bookingId']?.toString() ?? booking['id']?.toString();
    if (_shiftingBookingId != null &&
        eventBookingId != null &&
        eventBookingId != _shiftingBookingId) {
      return;
    }

    _shiftingBookingId = eventBookingId ?? _shiftingBookingId;
    _bookingStatus = booking['status']?.toString() ?? _bookingStatus;
    _tripId =
        _firstInt([
          booking['tripId'],
          booking['activeTripId'],
          _map(booking['trip'])?['id'],
          _map(booking['activeTrip'])?['id'],
        ]) ??
        _tripId;
    _applyShiftingRoute(booking);
    _applyShiftingParticipants(booking);
    _applyShiftingStatus(_bookingStatus);
    _recordEvent('shifting:booking_refresh', booking);
  }

  /// `POST /trips/{id}/sos` with the [category] the customer confirmed and
  /// their current location.
  Future<bool> sendSos({int? tripId, required String category}) async {
    final activeTripId = tripId ?? _tripId;
    if (activeTripId == null) {
      _sosError = 'No active trip is available for this SOS alert.';
      notifyListeners();
      return false;
    }
    if (_isSendingSos) return false;

    _isSendingSos = true;
    _sosError = null;
    notifyListeners();
    try {
      final location = await _currentLocationService.resolve();
      await _apiService.post(ApiEndpoints.tripSos(activeTripId), {
        'category': category,
        'latitude': location.latitude,
        'longitude': location.longitude,
      }, requiresAuth: true);
      return true;
    } on ApiException catch (error) {
      _sosError = error.message;
      return false;
    } on CurrentLocationException catch (error) {
      _sosError = error.message;
      return false;
    } catch (error) {
      _sosError = userFacingError(error);
      return false;
    } finally {
      _isSendingSos = false;
      notifyListeners();
    }
  }

  void prepareBooking(
    PricingEstimateResponse estimate, {
    String? vehicleClass,
    String? vehicleName,
    String? receiverName,
    String? receiverPhone,
    String? senderName,
    String? senderPhone,
    PricingEstimateRequest? request,
  }) {
    _estimate = estimate;
    _bookingRequest = request;
    _bookingSenderName = _blankToNull(senderName);
    _bookingSenderPhone = _blankToNull(senderPhone);
    _bookingVehicleClass = vehicleClass;
    _bookingVehicleName = vehicleName;
    _bookingReceiverName = _blankToNull(receiverName);
    _bookingReceiverPhone = _blankToNull(receiverPhone);
    _loadDetails = null;
    // A new search: forget the previous booking's ids and route so Cancel
    // never targets an older load.
    _shiftingBookingId = null;
    _shiftingMoveType = null;
    _shiftingRoute = null;
    _routeOverride = null;
    _cancelledByCustomer = false;
    _searchingForAnother = false;
    _loadId = null;
    _tripId = null;
    _tripLocationRecordedAt = null;
    _hasRoadMetrics = false;
    _deliveryOtp = null;
    _deliveryOtpTripId = null;
    _resetStopProgress();
    _pickupOtp = null;
    _pickupOtpTripId = null;
    _paymentStatus = null;
    // A fresh search, also after a cancel / Get Another Driver: searching
    // state, no driver yet, and a restarted 3-minute acceptance countdown.
    _assignedDriver = null;
    _assignedVehicle = null;
    _bookingStatus = 'searching_driver';
    _uiStatus = 'booked';
    _isSearching = true;
    _searchedAgain = false;
    _searchRounds = 1;
    _customerCanCancel = null;
    _cancelUnavailableReason = null;
    _customerCanChangeDestination = null;
    _socketError = null;
    _searchStartedAt = DateTime.now();
    _searchExpiredMessage = null;
    final distanceKm = estimate.route.estimatedDistanceKm;
    final fallbackDuration = distanceKm <= 0
        ? Duration.zero
        : Duration(minutes: ((distanceKm / 30) * 60).ceil().clamp(1, 24 * 60));
    _applyRouteMetrics(distanceKm: distanceKm, duration: fallbackDuration);
    notifyListeners();
  }

  void updateRouteMetrics({double? distanceKm, Duration? duration}) {
    if (distanceKm == null && duration == null) return;
    _applyRouteMetrics(distanceKm: distanceKm, duration: duration);
    notifyListeners();
  }

  /// Distance and time left along the road route from the driver.
  void updateRoadMetrics({required double distanceKm, Duration? duration}) {
    _hasRoadMetrics = duration != null;
    updateRouteMetrics(distanceKm: distanceKm, duration: duration);
  }

  /// No road route any more: show the server's values again.
  void releaseRoadMetrics() => _hasRoadMetrics = false;

  void _applyRouteMetrics({double? distanceKm, Duration? duration}) {
    if (distanceKm != null && distanceKm >= 0) {
      _distanceLeft = formatDistance(distanceKm);
    }
    if (duration != null && !duration.isNegative) {
      _etaMinutes = (duration.inSeconds / 60).ceil();
      _timeLeft = _formatDurationLeft(duration);
      _etaArrival = DateTime.now().add(duration);
      _etaTime = DateFormat('hh:mm a').format(_etaArrival!);
    }
  }

  Future<bool> connect() async {
    _sessionReplaced = false;
    if (_socket?.connected == true && _isSocketConnected) return true;
    if (_isConnecting) {
      for (var attempt = 0; attempt < 50 && _isConnecting; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      return _isSocketConnected;
    }

    final token = await AppPreferences.getAccessToken();
    if (token == null || token.isEmpty) {
      // No server text: screens show their own connection message.
      AppLogger.debug('Customer access token not found');
      _socketError = null;
      notifyListeners();
      return false;
    }

    _isConnecting = true;
    _socketError = null;
    notifyListeners();
    final authenticated = Completer<bool>();

    _socket?.dispose();
    final socket = io.io(
      ApiEndpoints.customerSocket,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setExtraHeaders({'Authorization': 'Bearer $token'})
          .setAuth({'token': token})
          .enableReconnection()
          .enableForceNewConnection()
          .disableAutoConnect()
          .build(),
    );
    _socket = socket;

    socket.onConnect((_) {
      AppLogger.debug('Customer socket transport connected');
    });
    socket.on('connected', (payload) {
      final data = _data(payload);
      _socketId = data['socketId']?.toString();
      _customerId = _asInt(data['customerId']);
      _isSocketConnected = true;
      _isConnecting = false;
      _socketError = null;
      AppLogger.pretty('Customer socket connected', data);
      if (!authenticated.isCompleted) authenticated.complete(true);
      notifyListeners();
    });
    socket.on(
      'pong',
      (payload) => AppLogger.pretty('Customer socket pong', payload),
    );
    socket.on(
      'booking:status',
      (payload) => handleServerEvent('booking:status', payload),
    );
    socket.on(
      'driver:assigned',
      (payload) => handleServerEvent('driver:assigned', payload),
    );
    socket.on(
      'trip:status',
      (payload) => handleServerEvent('trip:status', payload),
    );
    socket.on(
      'trip:location',
      (payload) => handleServerEvent('trip:location', payload),
    );
    socket.on(
      'delivery:otp',
      (payload) => handleServerEvent('delivery:otp', payload),
    );
    socket.on(
      'pickup:otp',
      (payload) => handleServerEvent('pickup:otp', payload),
    );
    socket.on(
      'payment.collected',
      (payload) => handleServerEvent('payment.collected', payload),
    );
    for (final event in const [
      'home-shifting:searching_driver',
      'home-shifting:no_driver_found',
      'home-shifting:driver_assigned',
      'home-shifting:status',
      'home-shifting:cancelled',
      'shifting:driver_assigned',
      'shifting:status',
    ]) {
      socket.on(event, (payload) => handleServerEvent(event, payload));
    }
    socket.on('pod:uploaded', _onPodUploaded);
    socket.on('payment:status', _onPaymentStatus);
    for (final event in const [
      'chat:joined',
      'chat:message',
      'chat:read',
      'chat:join:ack',
      'chat:send:ack',
      'chat:read:ack',
    ]) {
      socket.on(event, (payload) => handleChatEvent(event, payload));
    }
    socket.onAny(_notifyStatus);
    // The account signed in on another device: this session is over.
    socket.on('auth:session_replaced', (_) => _onSessionReplaced());
    socket.on('error', (payload) => _onSocketError(payload, authenticated));
    socket.onConnectError((payload) => _onSocketError(payload, authenticated));
    socket.onError((payload) => _onSocketError(payload, authenticated));
    socket.onDisconnect((reason) {
      _isSocketConnected = false;
      _isConnecting = false;
      AppLogger.debug('Customer socket disconnected: $reason');
      notifyListeners();
    });

    socket.connect();
    _connectRealtime(token);
    try {
      return await authenticated.future.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      _isConnecting = false;
      AppLogger.debug('Customer socket connection timed out');
      _socketError = null;
      notifyListeners();
      return false;
    }
  }

  /// Joins `/realtime` with the customer token. The customer is put in their
  /// private room automatically; events are filtered by trip in the
  /// handlers. Safe to call again (reconnects with the new token).
  void _connectRealtime(String token) {
    _realtimeSocket?.dispose();
    final realtime = io.io(
      ApiEndpoints.realtimeSocket,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setExtraHeaders({'Authorization': 'Bearer $token'})
          .setAuth({'token': token})
          .enableReconnection()
          .enableForceNewConnection()
          .disableAutoConnect()
          .build(),
    );
    _realtimeSocket = realtime;
    realtime.on('connected', (_) {
      _isRealtimeConnected = true;
      AppLogger.debug('Realtime socket connected');
      notifyListeners();
      // REST snapshot on every (re)connect, so nothing missed while offline
      // is lost.
      onRealtimeReconnected?.call();
      _subscribeToTripRoom();
    });
    realtime.onDisconnect((reason) {
      _isRealtimeConnected = false;
      _subscribedTripId = null;
      AppLogger.debug('Realtime socket disconnected: $reason');
      notifyListeners();
    });
    for (final event in const [
      'trip:location',
      'eta:update',
      'trip:status',
      'trip:starting_soon',
      'delivery:otp',
      'pickup:otp',
      'payment.collected',
      'trip:destination_changed',
    ]) {
      realtime.on(event, (payload) => handleRealtimeEvent(event, payload));
    }
    realtime.on('auth:session_replaced', (_) => _onSessionReplaced());
    realtime.onAny(_notifyStatus);
    realtime.connect();
  }

  int? _subscribedTripId;

  /// Joins the authorised trip room on `/realtime` so `trip:location` and
  /// `eta:update` arrive. Repeats for the same connection and trip are
  /// skipped; a reconnect joins again.
  void _subscribeToTripRoom({bool force = false}) {
    final tripId = _tripId;
    final realtime = _realtimeSocket;
    if (tripId == null || realtime == null || !_isRealtimeConnected) return;
    if (!force && _subscribedTripId == tripId) return;
    _subscribedTripId = tripId;
    realtime.emit('subscribe:trip', {'tripId': tripId});
  }

  /// Every event on either socket may deserve a phone notification, including
  /// events this provider keeps no state for.
  void _notifyStatus(dynamic event, [dynamic payload]) {
    // Before a driver is assigned only the booking says which vehicle it is.
    unawaited(
      DeliveryVehicle.remember(
        _assignedVehicle?['vehicleClass']?.toString() ??
            (_tripId == null ? _bookingVehicleClass : null),
        [
          if (_tripId != null) 'trip-$_tripId',
          if (_loadId != null) 'load-$_loadId',
        ],
        onlyIfNew: true,
      ),
    );
    unawaited(StatusNotifier.instance.socketEvent('$event', payload));
  }

  /// `/realtime` events (V2 live tracking). Each is applied only for the
  /// trip being tracked (the customer room can carry other trips), and
  /// out-of-order location pings are ignored by `recordedAt`.
  void handleRealtimeEvent(String event, dynamic payload) {
    // Kept for any of the customer's trips, so it does its own matching.
    if (event == 'payment.collected') return _onPaymentCollected(payload);
    final data = _data(payload);
    final tripId = _asInt(data['tripId']);
    if (tripId == null || (_tripId != null && tripId != _tripId)) return;
    switch (event) {
      case 'trip:location':
        final recordedAt = DateTime.tryParse(
          data['recordedAt']?.toString() ?? '',
        );
        if (recordedAt != null &&
            _tripLocationRecordedAt != null &&
            recordedAt.isBefore(_tripLocationRecordedAt!)) {
          return;
        }
        _onTripLocation(payload);
        if (recordedAt != null) {
          _tripLocationRecordedAt = recordedAt.toLocal();
        }
        _applyEta(data);
        notifyListeners();
      case 'eta:update':
        _applyEta(data);
        _recordEvent('eta:update', data);
      case 'trip:status':
        _onTripStatus(payload);
        _subscribeToTripRoom();
      case 'trip:starting_soon':
        // The 30-minute reminder: join the trip room so the map goes live.
        _tripId ??= tripId;
        _subscribeToTripRoom();
        notifyListeners();
      case 'delivery:otp':
        _onDeliveryOtp(payload);
      case 'pickup:otp':
        _onPickupOtp(payload);
      case 'trip:destination_changed':
        // Server is the source of truth for fare and route: move the drop on
        // the map, then refresh.
        _showNewDestination(data['newDestination']);
        unawaited(refreshTrackingSnapshot(tripId));
        notifyListeners();
    }
  }

  void _showNewDestination(Object? destination) {
    final point = _map(destination);
    final route = trackingRoute;
    if (point == null || route == null) return;
    final lat = _firstDouble([point['lat'], point['latitude']]);
    final lng = _firstDouble([point['lng'], point['longitude']]);
    if (lat == null || lng == null) return;
    _routeOverride = PricingRoute(
      pickup: route.pickup,
      stops: route.stops,
      drop: PricingLocation(
        address: '${point['address'] ?? route.drop.address}',
        pin: route.drop.pin,
        lat: lat,
        lng: lng,
      ),
      estimatedDistanceKm: route.estimatedDistanceKm,
      scheduledAt: route.scheduledAt,
    );
  }

  /// ETA from `estimatedArrivalAt` (preferred) or `etaMinutes`.
  void _applyEta(Map<String, dynamic> data) {
    final arrival = DateTime.tryParse(
      data['estimatedArrivalAt']?.toString() ?? '',
    )?.toLocal();
    final minutes = _asInt(data['etaMinutes']);
    final duration = arrival != null
        ? arrival.difference(DateTime.now())
        : minutes == null
        ? null
        : Duration(minutes: minutes);
    if (duration == null || _hasRoadMetrics) return;
    _applyRouteMetrics(
      duration: duration.isNegative ? Duration.zero : duration,
    );
  }

  /// Loads `GET /api/v2/tracking/{tripId}` (latest position, ETA, status)
  /// and applies it like a trip snapshot. Returns false on error.
  Future<bool> refreshTrackingSnapshot(int tripId) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.trackingSnapshot(tripId),
        requiresAuth: true,
      );
      final data = _data(response);
      if (data.isEmpty) return false;
      applyTripSnapshot({...data, 'tripId': _asInt(data['tripId']) ?? tripId});
      return true;
    } catch (error) {
      AppLogger.debug('Tracking snapshot failed for $tripId: $error');
      return false;
    }
  }

  /// Applies documented `/customer` server events to customer lifecycle state.
  /// Public so socket payload mapping can be covered without a live backend.
  void handleServerEvent(String event, dynamic payload) {
    switch (event) {
      case 'booking:status':
        _onBookingStatus(payload);
        break;
      case 'driver:assigned':
        _onDriverAssigned(payload);
        break;
      case 'trip:status':
        _onTripStatus(payload);
        break;
      case 'trip:location':
        _onTripLocation(payload);
        break;
      case 'delivery:otp':
        _onDeliveryOtp(payload);
        break;
      case 'pickup:otp':
        _onPickupOtp(payload);
        break;
      case 'payment.collected':
        _onPaymentCollected(payload);
        break;
      case 'home-shifting:searching_driver':
      case 'home-shifting:no_driver_found':
      case 'home-shifting:driver_assigned':
      case 'home-shifting:status':
      case 'home-shifting:cancelled':
      case 'shifting:driver_assigned':
      case 'shifting:status':
        _onShiftingEvent(event, payload);
        break;
      default:
        AppLogger.debug('Unhandled customer socket event: $event');
    }
  }

  Future<bool> joinChat(int tripId) async {
    _chatError = null;
    if (isChatClosed) {
      _chatError = 'Trip chat is closed.';
      notifyListeners();
      return false;
    }
    if (!await connect() || _socket?.connected != true) {
      _chatError =
          _socketError ?? localizedOr('connection_failed', _connectionFailed);
      notifyListeners();
      return false;
    }
    if (_joinedChatTripId != tripId) {
      _chatMessages.clear();
      _joinedChatTripId = null;
    }
    _isJoiningChat = true;
    notifyListeners();
    _socket!.emit('chat:join', {'tripId': tripId});
    return true;
  }

  Future<bool> sendChatMessage(int tripId, String value) async {
    final message = value.trim();
    if (message.isEmpty || _isSendingChat) return false;
    if (isChatClosed) {
      _chatError = 'Trip chat is closed.';
      notifyListeners();
      return false;
    }
    if (_joinedChatTripId != tripId && !await joinChat(tripId)) return false;
    final clientMessageId = 'customer-${DateTime.now().microsecondsSinceEpoch}';
    _isSendingChat = true;
    _chatError = null;
    _chatMessages.add(
      TripChatMessage(
        id: clientMessageId,
        tripId: tripId,
        message: message,
        senderRole: 'customer',
        senderId: _customerId,
        clientMessageId: clientMessageId,
        createdAt: DateTime.now(),
        pending: true,
      ),
    );
    notifyListeners();
    _socket!.emit('chat:send', {
      'tripId': tripId,
      'message': message,
      'clientMessageId': clientMessageId,
    });
    return true;
  }

  void markChatMessageRead(int tripId, String messageId) {
    if (messageId.isEmpty || _socket?.connected != true) return;
    _socket!.emit('chat:read', {'tripId': tripId, 'messageId': messageId});
  }

  void handleChatEvent(String event, dynamic payload) {
    final data = _data(payload);
    final succeeded = data['success'] != false && data['status'] != false;
    if (!succeeded) {
      _chatError =
          readableServerMessage(data['message']) ??
          localizedOr('chat_action_failed', 'Trip chat action failed.');
    }
    switch (event) {
      case 'chat:joined':
        _joinedChatTripId = _asInt(data['tripId']) ?? _joinedChatTripId;
        _isJoiningChat = false;
        _replaceChatHistory(data);
        if (_joinedChatTripId != null) {
          for (final message in _chatMessages.where(
            (item) => !item.isMine(_customerId) && item.readAt == null,
          )) {
            if (message.id.isNotEmpty) {
              markChatMessageRead(_joinedChatTripId!, message.id);
            }
          }
        }
        break;
      case 'chat:message':
        _isSendingChat = false;
        final message = _chatMessage(data);
        if (message != null) {
          _upsertChatMessage(message);
          final messageTripId = message.tripId ?? _joinedChatTripId;
          if (!message.isMine(_customerId) &&
              message.id.isNotEmpty &&
              messageTripId != null) {
            markChatMessageRead(messageTripId, message.id);
          }
        }
        break;
      case 'chat:read':
        _applyReadReceipt(data);
        break;
      case 'chat:join:ack':
        if (!succeeded) _isJoiningChat = false;
        break;
      case 'chat:send:ack':
        _isSendingChat = false;
        final message = _chatMessage(data);
        if (message != null) _upsertChatMessage(message);
        break;
      case 'chat:read:ack':
        break;
    }
    AppLogger.pretty('Customer socket $event', data);
    notifyListeners();
  }

  void _replaceChatHistory(Map<String, dynamic> data) {
    final raw = data['messages'] ?? data['recentMessages'] ?? data['history'];
    if (raw is! List) return;
    _chatMessages
      ..clear()
      ..addAll(
        raw
            .whereType<Map>()
            .map((item) => TripChatMessage.fromJson(_map(item)!))
            .where((message) => message.message.isNotEmpty),
      );
    _chatMessages.sort(
      (a, b) =>
          (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
    );
  }

  TripChatMessage? _chatMessage(Map<String, dynamic> data) {
    final source = _map(data['message']) ?? _map(data['chatMessage']) ?? data;
    final message = TripChatMessage.fromJson(source);
    return message.message.isEmpty ? null : message;
  }

  void _upsertChatMessage(TripChatMessage message) {
    final index = _chatMessages.indexWhere(
      (item) =>
          (message.id.isNotEmpty && item.id == message.id) ||
          (message.clientMessageId != null &&
              item.clientMessageId == message.clientMessageId),
    );
    if (index == -1) {
      _chatMessages.add(message);
    } else {
      _chatMessages[index] = message.copyWith(pending: false);
    }
  }

  void _applyReadReceipt(Map<String, dynamic> data) {
    final messageId = (data['messageId'] ?? data['id'] ?? '').toString();
    final readAt =
        DateTime.tryParse(data['readAt']?.toString() ?? '')?.toLocal() ??
        DateTime.now();
    final index = _chatMessages.indexWhere((item) => item.id == messageId);
    if (index != -1) {
      _chatMessages[index] = _chatMessages[index].copyWith(readAt: readAt);
    }
  }

  void _onBookingStatus(dynamic payload) {
    final data = _data(payload);
    final loadId = data['loadId']?.toString();
    final status = data['status']?.toString();
    // An older booking being cancelled must not end the current one.
    if (status?.toLowerCase() == 'cancelled' &&
        loadId != null &&
        _loadId != null &&
        loadId != _loadId) {
      return;
    }
    if ('${data['reason']}'.toLowerCase() == 'no_driver_found') {
      // An older booking expiring must not end the current one.
      if (loadId != null && _loadId != null && loadId != _loadId) return;
      final message = '${data['message'] ?? ''}'.trim();
      _searchExpiredMessage = message.isEmpty
          ? localizedOr(
              'search_expired_message',
              'No driver was found, so your request has expired.',
            )
          : message;
      _bookingStatus = 'expired';
      _uiStatus = 'booked';
      _isSearching = false;
      _recordEvent('booking:status', data);
      return;
    }
    _loadId = loadId ?? _loadId;
    // Back to searching after a partner was assigned: the partner cancelled
    // and the booking is offered to others.
    if (status?.toLowerCase() == 'searching_driver' &&
        _assignedDriver != null) {
      _searchForAnotherDriver();
      _recordEvent('booking:status', data);
      return;
    }
    _bookingStatus = status;
    _uiStatus = data['uiStatus']?.toString() ?? _uiStatusForStatus(status);
    _step = _asInt(data['step']) ?? _step;
    _progress = _map(data['progress']);
    _isSearching = _bookingStatus == 'searching_driver';
    _recordEvent('booking:status', data);
  }

  /// A cancelled trip is the partner's cancel (not the customer's, Movezo's
  /// or a trip that never had a partner) when a partner was assigned.
  bool _isPartnerCancel(Map<String, dynamic> data) {
    if (_cancelledByCustomer || _isCancelling || _assignedDriver == null) {
      return false;
    }
    if (_shiftingBookingId != null) return false;
    final by = '${data['cancelledBy'] ?? data['cancelled_by'] ?? ''}'
        .toLowerCase();
    return !const ['customer', 'admin', 'movezo', 'system'].any(by.contains);
  }

  /// Puts the booking back to searching without the partner that cancelled
  /// (owner rule 29 Nov): no driver, trip or live position, a fresh search.
  void _searchForAnotherDriver() {
    _searchingForAnother = true;
    _assignedDriver = null;
    _assignedVehicle = null;
    _tripId = null;
    _tripLocation = null;
    _tripLocationAt = null;
    _tripLocationRecordedAt = null;
    _deliveryOtp = null;
    _deliveryOtpTripId = null;
    _resetStopProgress();
    _pickupOtp = null;
    _pickupOtpTripId = null;
    _bookingStatus = 'searching_driver';
    _uiStatus = 'booked';
    _isSearching = true;
    _step = 1;
    _progress = null;
    _socketError = null;
    _searchStartedAt = DateTime.now();
    _searchExpiredMessage = null;
  }

  void _onDriverAssigned(dynamic payload) {
    final data = _data(payload);
    _loadId = data['loadId']?.toString() ?? _loadId;
    _tripId = _asInt(data['tripId']) ?? _tripId;
    _bookingStatus = data['status']?.toString();
    _uiStatus = data['uiStatus']?.toString();
    _step = _asInt(data['step']) ?? _step;
    _progress = _map(data['progress']);
    _assignedDriver = _map(data['driver']);
    _assignedVehicle = _map(data['vehicle']);
    _pickupOtpRequired = _asBool(data['pickupOtpRequired']);
    _deliveryOtpRequired = _asBool(data['deliveryOtpRequired']);
    _isSearching = false;
    _searchingForAnother = false;
    _recordEvent('driver:assigned', data);
  }

  void _onTripStatus(dynamic payload) {
    final data = _data(payload);
    final eventTripId = _asInt(data['tripId']);
    if (data['status']?.toString().trim().toLowerCase() == 'cancelled' &&
        eventTripId != null &&
        _tripId != null &&
        eventTripId != _tripId) {
      return;
    }
    // The assigned partner cancelled: the booking goes on, searching again.
    if (data['status']?.toString().trim().toLowerCase() == 'cancelled' &&
        _isPartnerCancel(data)) {
      _searchForAnotherDriver();
      _recordEvent('trip:status', data);
      return;
    }
    _tripId = eventTripId ?? _tripId;
    // Some backend versions include the delivery code directly with the
    // reached_destination status instead of emitting a separate event.
    _captureDeliveryOtp(data, _tripId);
    _bookingStatus = data['status']?.toString().trim().toLowerCase();
    _captureStopProgress(data);
    _trackStopStatus(_bookingStatus);
    final eventUiStatus = data['uiStatus']?.toString().trim().toLowerCase();
    _uiStatus = eventUiStatus == null
        ? _uiStatusForStatus(_bookingStatus)
        : _uiStatusForStatus(eventUiStatus) ?? eventUiStatus;
    _step = _asInt(data['step']) ?? _step;
    _progress = _map(data['progress']) ?? _progress;
    _pickupOtpRequired =
        _asBool(data['pickupOtpRequired']) ?? _pickupOtpRequired;
    _deliveryOtpRequired =
        _asBool(data['deliveryOtpRequired']) ?? _deliveryOtpRequired;
    _recordEvent('trip:status', data);
  }

  void _onDeliveryOtp(dynamic payload) {
    final data = _data(payload);
    final eventTripId = _asInt(data['tripId']);
    if (eventTripId != null && _tripId != null && eventTripId != _tripId) {
      return;
    }
    _tripId ??= eventTripId;
    // The dedicated event may send the code as a plain `otp` / `code`.
    final plain = deliveryOtpFrom({
      ...data,
      'deliveryOtp': data['deliveryOtp'] ?? data['otp'] ?? data['code'],
    });
    if (plain != null) {
      _captureDeliveryOtp({'deliveryOtp': plain}, _tripId);
    }
    _recordEvent('delivery:otp', data);
  }

  void _onPickupOtp(dynamic payload) {
    final data = _data(payload);
    final eventTripId = _asInt(data['tripId']);
    if (eventTripId != null && _tripId != null && eventTripId != _tripId) {
      return;
    }
    // Only the field names are logged here, never the code.
    AppLogger.debug('pickup:otp fields: ${data.keys.join(', ')}');
    _tripId ??= eventTripId;
    // The dedicated event may send the code as a plain `otp` / `code`.
    final plain = pickupOtpFrom({
      ...data,
      'pickupOtp': data['pickupOtp'] ?? data['otp'] ?? data['code'],
    });
    if (plain != null) {
      _capturePickupOtp({'pickupOtp': plain}, eventTripId ?? _tripId);
    }
    _recordEvent('pickup:otp', data);
  }

  String? _uiStatusForStatus(String? value) {
    switch (value?.toLowerCase()) {
      case 'completed':
      case 'delivered':
        return 'delivered';
      case 'cancelled':
        return 'cancelled';
      case 'in_transit':
      case 'picked_up':
      case 'at_stop':
      case 'reached_destination':
      case 'arrived_at_drop':
      case 'at_drop':
      case 'unloading':
        return 'in_transit';
      case 'assigned':
      case 'driver_assigned':
      case 'driver_arriving':
      case 'arriving_pickup':
      case 'arrived':
      case 'at_pickup':
      case 'loading':
        return 'assigned';
      case 'booked':
      case 'queued':
      case 'searching_driver':
        return 'booked';
      default:
        return null;
    }
  }

  void _onTripLocation(dynamic payload) {
    final data = _data(payload);
    _tripId = _asInt(data['tripId']) ?? _tripId;
    // Keep the extra fields (ETA, distance) with normalised coordinates. An
    // update without coordinates keeps the last known position.
    final position = driverPositionFrom(data);
    if (position != null) {
      _tripLocation = {...data, ...position};
      _tripLocationAt = DateTime.now();
      _captureStopProgress(data);
      _trackStopArrival();
    }
    final etaMinutes = _firstInt([
      data['etaMinutes'],
      data['estimatedMinutes'],
      // `durationMinutes` is the trip's elapsed time, not the ETA.
      data['remainingMinutes'],
    ]);
    final etaSeconds = _firstInt([
      data['etaSeconds'],
      data['durationSeconds'],
      data['remainingSeconds'],
    ]);
    final remainingDistanceKm = _firstDouble([
      data['remainingDistanceKm'],
      data['distanceRemainingKm'],
      data['distanceKm'],
    ]);
    final remainingDistanceMeters = _firstDouble([
      data['remainingDistanceMeters'],
      data['distanceRemainingMeters'],
    ]);
    if (!_hasRoadMetrics) {
      _applyRouteMetrics(
        distanceKm:
            remainingDistanceKm ??
            (remainingDistanceMeters == null
                ? null
                : remainingDistanceMeters / 1000),
        duration: etaMinutes != null
            ? Duration(minutes: etaMinutes)
            : etaSeconds == null
            ? null
            : Duration(seconds: etaSeconds),
      );
    }
    _recordEvent('trip:location', data);
  }

  void _onShiftingEvent(String event, dynamic payload) {
    final data = _data(payload);
    final eventBookingId = data['bookingId']?.toString();
    if (_shiftingBookingId != null &&
        eventBookingId != null &&
        eventBookingId != _shiftingBookingId) {
      AppLogger.debug(
        'Ignoring $event for shifting booking $eventBookingId; '
        'active booking is $_shiftingBookingId',
      );
      return;
    }

    _shiftingBookingId = eventBookingId ?? _shiftingBookingId;
    _shiftingMoveType = event.startsWith('home-shifting:')
        ? 'home'
        : (_shiftingMoveType ?? 'office');
    _bookingStatus = data['status']?.toString() ?? _bookingStatus;
    if (event.endsWith('driver_assigned') &&
        (_bookingStatus == null || _bookingStatus == 'searching_driver')) {
      _bookingStatus = 'assigned';
    }
    _tripId =
        _firstInt([
          data['tripId'],
          data['activeTripId'],
          _map(data['trip'])?['id'],
          _map(data['activeTrip'])?['id'],
        ]) ??
        _tripId;
    _applyShiftingRoute(data);
    _applyShiftingParticipants(data);

    if (event.endsWith('no_driver_found')) {
      _uiStatus = 'booked';
      _isSearching = false;
      _socketError = readableServerMessage(data['message']);
    } else if (event.endsWith('cancelled')) {
      _bookingStatus = 'cancelled';
      _applyShiftingStatus(_bookingStatus);
    } else {
      _applyShiftingStatus(_bookingStatus);
    }
    _recordEvent(event, data);
  }

  void _applyShiftingParticipants(Map<String, dynamic> data) {
    final driverId = _asInt(data['assignedDriverId'] ?? data['driverId']);
    final vehicleId = _asInt(data['assignedVehicleId'] ?? data['vehicleId']);
    final driver = _map(data['driver'] ?? data['assignedDriver']);
    final vehicle = _map(data['vehicle'] ?? data['assignedVehicle']);
    if (driver != null) {
      _assignedDriver = driver;
    } else if (driverId != null) {
      _assignedDriver = {
        ...?_assignedDriver,
        'id': driverId,
        'fullName': _assignedDriver?['fullName'] ?? 'Driver #$driverId',
      };
    }
    if (vehicle != null) {
      _assignedVehicle = vehicle;
    } else if (vehicleId != null) {
      _assignedVehicle = {...?_assignedVehicle, 'id': vehicleId};
    }
  }

  void _applyShiftingRoute(Map<String, dynamic> data) {
    final route = _map(data['route']);
    final pickup = _firstMap([
      data['pickup'],
      data['pickupLocation'],
      route?['pickup'],
    ]);
    final drop = _firstMap([
      data['drop'],
      data['dropLocation'],
      data['destination'],
      route?['drop'],
      route?['dropoff'],
    ]);
    if (pickup == null || drop == null) return;
    final pickupLat = _firstDouble([pickup['lat'], pickup['latitude']]);
    final pickupLng = _firstDouble([
      pickup['lng'],
      pickup['longitude'],
      pickup['lon'],
    ]);
    final dropLat = _firstDouble([drop['lat'], drop['latitude']]);
    final dropLng = _firstDouble([drop['lng'], drop['longitude'], drop['lon']]);
    if (pickupLat == null ||
        pickupLng == null ||
        dropLat == null ||
        dropLng == null) {
      return;
    }
    _shiftingRoute = PricingRoute(
      pickup: PricingLocation(
        address: pickup['address']?.toString() ?? '',
        pin: pickup['pin']?.toString() ?? '',
        lat: pickupLat,
        lng: pickupLng,
      ),
      stops: const [],
      drop: PricingLocation(
        address: drop['address']?.toString() ?? '',
        pin: drop['pin']?.toString() ?? '',
        lat: dropLat,
        lng: dropLng,
      ),
      estimatedDistanceKm:
          _firstDouble([
            data['distanceKm'],
            data['estimatedDistanceKm'],
            route?['estimatedDistanceKm'],
          ]) ??
          0,
    );
  }

  void _applyShiftingStatus(String? value) {
    final status = (value ?? '').toLowerCase();
    if (status == 'cancelled') {
      _uiStatus = 'cancelled';
      _isSearching = false;
      _step = 0;
    } else if (const {
      'assigned',
      'driver_assigned',
      'driver_arriving',
      'arriving_pickup',
      'arrived',
      'at_pickup',
      'loading',
    }.contains(status)) {
      _uiStatus = 'assigned';
      _isSearching = false;
      _step = 2;
    } else if (const {
      'in_transit',
      'picked_up',
      'at_stop',
      'reached_destination',
      'arrived_at_drop',
      'at_drop',
      'unloading',
    }.contains(status)) {
      _uiStatus = 'in_transit';
      _isSearching = false;
      _step = 3;
    } else if (status == 'completed' || status == 'delivered') {
      _uiStatus = 'delivered';
      _isSearching = false;
      _step = 4;
    } else {
      _uiStatus = 'booked';
      _isSearching = true;
      _step = 1;
    }
  }

  void _onPodUploaded(dynamic payload) {
    final data = _data(payload);
    _tripId = _asInt(data['tripId']) ?? _tripId;
    _podUploaded = true;
    _recordEvent('pod:uploaded', data);
  }

  void _onPaymentStatus(dynamic payload) {
    final data = _data(payload);
    _tripId = _asInt(data['tripId']) ?? _tripId;
    _paymentStatus = data['status']?.toString();
    _recordEvent('payment:status', data);
  }

  /// `payment.collected`: the payment for a trip was received. The trip is
  /// read from `tripId` or `trip.id`; with only a `loadId`, it must be the
  /// current load. Either socket may deliver it, so repeats are ignored.
  void _onPaymentCollected(dynamic payload) {
    final data = _data(payload);
    final loadId = data['loadId']?.toString();
    final tripId =
        _asInt(data['tripId']) ??
        _asInt(_map(data['trip'])?['id']) ??
        (loadId != null && loadId == _loadId ? _tripId : null);
    if (tripId == null) {
      AppLogger.pretty('payment.collected without a known trip', data);
      return;
    }
    if (!_paymentCollectedTripIds.add(tripId)) return;
    if (_tripId == null || _tripId == tripId) {
      _paymentStatus = data['paymentStatus']?.toString() ?? 'paid';
    }
    _recordEvent('payment.collected', data);
  }

  void _recordEvent(String event, Map<String, dynamic> data) {
    _captureDeliveryOtp(data, _asInt(data['tripId']) ?? _tripId);
    _capturePickupOtp(data, _asInt(data['tripId']) ?? _tripId);
    AppLogger.pretty('Customer socket $event', data);
    notifyListeners();
  }

  bool _sessionReplaced = false;

  /// `auth:session_replaced`: the customer signed in on another device, which
  /// invalidated this session. Disconnects both sockets, clears the saved
  /// tokens and returns to Login (no refresh is attempted).
  void _onSessionReplaced() {
    if (_sessionReplaced) return;
    _sessionReplaced = true;
    AppLogger.debug('Session replaced by a sign-in on another device');
    _socket?.dispose();
    _realtimeSocket?.dispose();
    _socket = null;
    _realtimeSocket = null;
    _isSocketConnected = false;
    _isRealtimeConnected = false;
    _isConnecting = false;
    notifyListeners();
    unawaited(AuthSessionManager.handleSessionReplaced());
  }

  void _onSocketError(dynamic payload, Completer<bool> authenticated) {
    final data = _data(payload);
    // Transport exceptions and raw payloads are for the log, not the screen.
    _socketError = readableServerMessage(data['message']);
    final raw = '${data['message'] ?? payload}';
    _isConnecting = false;
    _isSocketConnected = false;
    AppLogger.pretty('Customer socket error', payload);
    if (!authenticated.isCompleted) authenticated.complete(false);
    if (raw.toUpperCase().contains('UNAUTHORIZED')) {
      unawaited(AuthSessionManager.handleUnauthorized());
    }
    notifyListeners();
  }

  /// Normalised driver position `{latitude, longitude, heading?}` from a
  /// location payload, or null when it has no coordinates. Accepts flat
  /// `latitude`/`longitude` or `lat`/`lng`/`lon`, the same nested under
  /// `location` / `currentLocation` / `driverLocation` / `coords` /
  /// `position`, and GeoJSON `coordinates: [lng, lat]`.
  static Map<String, double>? driverPositionFrom(Map<String, dynamic> data) {
    double? number(dynamic value) => value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    Map<String, dynamic>? asMap(dynamic value) => value is Map
        ? value.map((key, item) => MapEntry(key.toString(), item))
        : null;

    Map<String, double>? read(Map<String, dynamic> map, int depth) {
      final latitude = number(map['latitude'] ?? map['lat']);
      final longitude = number(
        map['longitude'] ?? map['lng'] ?? map['lon'] ?? map['long'],
      );
      final heading = number(map['heading'] ?? map['bearing']);
      if (latitude != null &&
          longitude != null &&
          latitude.abs() <= 90 &&
          longitude.abs() <= 180 &&
          !(latitude == 0 && longitude == 0)) {
        return {
          'latitude': latitude,
          'longitude': longitude,
          'heading': ?heading,
        };
      }
      final coordinates = map['coordinates'];
      if (coordinates is List && coordinates.length >= 2) {
        final lng = number(coordinates[0]);
        final lat = number(coordinates[1]);
        if (lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180) {
          return {'latitude': lat, 'longitude': lng, 'heading': ?heading};
        }
      }
      if (depth >= 2) return null;
      for (final key in const [
        'location',
        'currentLocation',
        'driverLocation',
        'lastLocation',
        'coords',
        'position',
      ]) {
        final nested = asMap(map[key]);
        if (nested == null) continue;
        final found = read(nested, depth + 1);
        if (found != null) {
          return {
            ...found,
            if (!found.containsKey('heading') && heading != null)
              'heading': heading,
          };
        }
      }
      return null;
    }

    return read(data, 0);
  }

  /// Applies a `GET /trips/{id}` snapshot (polled by Live Tracking every few
  /// seconds) so the driver's position and the trip status still update
  /// when the server does not relay `trip:location` / `trip:status` on the
  /// socket. Ignored for another trip; a socket position from the last
  /// [freshFor] wins over the snapshot.
  void applyTripSnapshot(
    Map<String, dynamic> trip, {
    Duration freshFor = const Duration(seconds: 8),
  }) {
    final root = _map(trip['trip']) ?? _map(trip['data']) ?? trip;
    final tripId = _asInt(root['id']) ?? _asInt(root['tripId']);
    if (tripId == null || (_tripId != null && _tripId != tripId)) return;
    // Null until this trip's status is known: the first snapshot is where the
    // trip already stands, not news.
    final knownStatus = _tripId == tripId
        ? _bookingStatus?.toLowerCase()
        : null;
    unawaited(
      DeliveryVehicle.remember(
        (_map(root['vehicle'])?['vehicleClass'] ?? root['vehicleClass'])
            ?.toString(),
        ['trip-$tripId'],
      ),
    );
    var changed = _captureDeliveryOtp(root, tripId);
    changed = _capturePickupOtp(root, tripId) || changed;
    changed = _captureStopProgress(root) || changed;
    changed = _captureTripStops(root, tripId) || changed;
    // Cancel acts on the booking of the trip on screen, so a reopened trip
    // brings its own booking id.
    final snapshotLoadId =
        (root['loadId'] ?? _map(root['load'])?['id'])?.toString() ?? '';
    if (snapshotLoadId.isNotEmpty && snapshotLoadId != _loadId) {
      _loadId = snapshotLoadId;
      changed = true;
    }
    final reference = orderReferenceIn(root);
    if (reference != null &&
        (reference != _tripReference || tripId != _tripReferenceTripId)) {
      _tripReference = reference;
      _tripReferenceTripId = tripId;
      changed = true;
    }
    if (root.containsKey('customerCanCancel')) {
      final can = _asBool(root['customerCanCancel']);
      final reason = root['customerCancellationUnavailableReason']
          ?.toString()
          .trim();
      final cleanReason = reason == null || reason.isEmpty ? null : reason;
      if (can != _customerCanCancel ||
          cleanReason != _cancelUnavailableReason) {
        _customerCanCancel = can;
        _cancelUnavailableReason = cleanReason;
        changed = true;
      }
    }
    if (root.containsKey('customerCanChangeDestination')) {
      final can = _asBool(root['customerCanChangeDestination']);
      if (can != _customerCanChangeDestination) {
        _customerCanChangeDestination = can;
        changed = true;
      }
    }
    final pickupRequired = _asBool(root['pickupOtpRequired']);
    final deliveryRequired = _asBool(root['deliveryOtpRequired']);
    if (pickupRequired != null && pickupRequired != _pickupOtpRequired) {
      _pickupOtpRequired = pickupRequired;
      changed = true;
    }
    if (deliveryRequired != null && deliveryRequired != _deliveryOtpRequired) {
      _deliveryOtpRequired = deliveryRequired;
      changed = true;
    }

    final socketIsFresh =
        _tripLocationAt != null &&
        DateTime.now().difference(_tripLocationAt!) < freshFor;
    final position = driverPositionFrom(root);
    if (position != null && !socketIsFresh) {
      final eta = _firstInt([root['etaMinutes']]);
      final current = _tripLocation;
      if (current?['latitude'] != position['latitude'] ||
          current?['longitude'] != position['longitude']) {
        _tripId = tripId;
        _tripLocation = {'tripId': tripId, ...position, 'etaMinutes': ?eta};
        _tripLocationAt = DateTime.now();
        final location = _map(root['location']);
        _tripLocationRecordedAt =
            DateTime.tryParse(
              (location?['recordedAt'] ??
                          root['trackingUpdatedAt'] ??
                          root['updatedAt'])
                      ?.toString() ??
                  '',
            )?.toLocal() ??
            _tripLocationRecordedAt;
        _applyEta(root);
        changed = true;
      }
    }

    final status = root['tripStatus'] ?? root['status'];
    changed =
        _trackStopStatus(status?.toString().trim().toLowerCase()) || changed;
    final uiStatus = _uiStatusForStatus(
      (root['uiStatus'] ?? status)?.toString(),
    );
    if (uiStatus != null &&
        uiStatus != _uiStatus &&
        uiStatus != 'booked' &&
        // Never move a live trip backwards from a stale snapshot.
        _stageRank(uiStatus) > _stageRank(_uiStatus)) {
      _tripId = tripId;
      final update = {
        'tripId': tripId,
        'status': status,
        'uiStatus': root['uiStatus'] ?? uiStatus,
      };
      handleServerEvent('trip:status', {'data': update});
      if (knownStatus != null) _notifyStatus('trip:status', update);
      return;
    }
    // Progress within the pickup leg keeps the same stage, so apply it here.
    final nextStatus = status?.toString().trim().toLowerCase();
    final currentRank = _pickupStatusRank[_bookingStatus?.toLowerCase()];
    final nextRank = _pickupStatusRank[nextStatus];
    if (_tripId == tripId &&
        currentRank != null &&
        nextRank != null &&
        nextRank > currentRank) {
      _bookingStatus = nextStatus;
      changed = true;
      _notifyStatus('trip:status', {'tripId': tripId, 'status': nextStatus});
    }
    if (changed) notifyListeners();
  }

  static const _pickupStatusRank = {
    'assigned': 0,
    'driver_assigned': 0,
    'driver_arriving': 1,
    'arriving_pickup': 1,
    'arrived': 2,
    'at_pickup': 2,
    'loading': 3,
  };

  /// Keeps a drop OTP found in [data] for [tripId]; returns whether it
  /// changed.
  bool _captureDeliveryOtp(Map<String, dynamic> data, int? tripId) {
    final otp = deliveryOtpFrom(data);
    if (otp == null || tripId == null) return false;
    if (otp == _deliveryOtp && tripId == _deliveryOtpTripId) return false;
    _deliveryOtp = otp;
    _deliveryOtpTripId = tripId;
    return true;
  }

  /// Keeps a pickup OTP found in [data] for [tripId]; returns whether it
  /// changed.
  bool _capturePickupOtp(Map<String, dynamic> data, int? tripId) {
    final otp = pickupOtpFrom(data);
    if (otp == null || tripId == null) return false;
    if (otp == _pickupOtp && tripId == _pickupOtpTripId) return false;
    _pickupOtp = otp;
    _pickupOtpTripId = tripId;
    _pickupOtpAt = DateTime.now();
    return true;
  }

  /// A 4–6 digit pickup OTP from `pickupOtp` / `pickupOTP`, nested
  /// `pickup.otp` or `otp.pickup` (`otp` as an object). A plain `otp` is only
  /// trusted on the dedicated `pickup:otp` event (handled there), so the drop
  /// OTP is never mistaken for it.
  static String? pickupOtpFrom(Map<String, dynamic> data) {
    Map<String, dynamic>? asMap(dynamic value) => value is Map
        ? value.map((key, item) => MapEntry(key.toString(), item))
        : null;
    String? digits(dynamic value) {
      if (value == null) return null;
      if (value is Map) return digits(value['otp'] ?? value['code']);
      if (value is List) return null;
      final text = value.toString().replaceAll(RegExp(r'\D'), '');
      return text.length >= 4 && text.length <= 6 ? text : null;
    }

    final pickup = asMap(data['pickup']);
    final otp = asMap(data['otp']);
    for (final value in [
      data['pickupOtp'],
      data['pickupOTP'],
      pickup?['otp'],
      otp?['pickup'],
    ]) {
      final found = digits(value);
      if (found != null) return found;
    }
    return null;
  }

  /// A 4–6 digit drop OTP from `deliveryOtp` / `receiverOtp` / `dropOtp` /
  /// `deliveryOTP`, nested `delivery.otp`, `epod.deliveryOtp` / `epod.otp`,
  /// `otp.delivery` / `otp.drop`. A plain `otp` is only trusted on the
  /// dedicated `delivery:otp` event (handled there), so the pickup OTP is
  /// never mistaken for it.
  static String? deliveryOtpFrom(Map<String, dynamic> data) {
    Map<String, dynamic>? asMap(dynamic value) => value is Map
        ? value.map((key, item) => MapEntry(key.toString(), item))
        : null;
    String? digits(dynamic value) {
      if (value == null || value is Map || value is List) return null;
      final text = value.toString().replaceAll(RegExp(r'\D'), '');
      return text.length >= 4 && text.length <= 6 ? text : null;
    }

    final delivery = asMap(data['delivery']);
    final epod = asMap(data['epod']);
    final otp = asMap(data['otp']);
    for (final value in [
      data['deliveryOtp'],
      data['deliveryOTP'],
      data['receiverOtp'],
      data['dropOtp'],
      delivery?['otp'],
      epod?['deliveryOtp'],
      epod?['otp'],
      otp?['delivery'],
      otp?['drop'],
    ]) {
      final found = digits(value);
      if (found != null) return found;
    }
    return null;
  }

  static int _stageRank(String? uiStatus) => switch (uiStatus) {
    'assigned' => 1,
    'in_transit' => 2,
    'delivered' => 3,
    'cancelled' => 3,
    _ => 0,
  };

  Map<String, dynamic> _data(dynamic payload) {
    final envelope = _map(payload) ?? const <String, dynamic>{};
    return _map(envelope['data']) ?? envelope;
  }

  Map<String, dynamic>? _map(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry(key.toString(), item))
      : null;

  Map<String, dynamic>? _firstMap(List<dynamic> values) {
    for (final value in values) {
      final mapped = _map(value);
      if (mapped != null && mapped.isNotEmpty) return mapped;
    }
    return null;
  }

  int? _asInt(dynamic value) => value is int ? value : int.tryParse('$value');

  bool? _asBool(dynamic value) {
    if (value is bool) return value;
    switch (value?.toString().trim().toLowerCase()) {
      case 'true':
      case '1':
        return true;
      case 'false':
      case '0':
        return false;
      default:
        return null;
    }
  }

  double? _asDouble(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');

  double? _firstDouble(List<dynamic> values) {
    for (final value in values) {
      final parsed = _asDouble(value);
      if (parsed != null) return parsed;
    }
    return null;
  }

  int? _firstInt(List<dynamic> values) {
    for (final value in values) {
      final parsed = _asInt(value);
      if (parsed != null) return parsed;
    }
    return null;
  }

  static String formatDistance(double distanceKm) {
    if (distanceKm < 1) return '${(distanceKm * 1000).round()} m';
    return '${NumberFormat('0.##').format(distanceKm)} KM';
  }

  String _formatDurationLeft(Duration duration) {
    if (duration == Duration.zero) return '0 min left';
    final minutes = (duration.inSeconds / 60).ceil();
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes.remainder(60);
    if (hours == 0) return '$minutes min left';
    if (remainingMinutes == 0) return '${hours}h left';
    return '${hours}h ${remainingMinutes}m left';
  }

  // Simulate status update or refresh
  void updateTrackingDetails({
    required String distance,
    required String eta,
    required String remainingTime,
  }) {
    _distanceLeft = distance;
    _etaTime = eta;
    _timeLeft = remainingTime;
    notifyListeners();
  }

  void cancelSearch() {
    _isSearching = false;
    notifyListeners();
  }

  /// `GET /loads/{id}` of any booking, without touching the current one. Null
  /// when it cannot be read.
  Future<Map<String, dynamic>?> fetchLoad(String loadId) async {
    try {
      final response = await _apiService.get(
        ApiEndpoints.load(loadId),
        requiresAuth: true,
      );
      final data = response is Map ? response['data'] ?? response : null;
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } catch (error) {
      AppLogger.debug('Unable to load load $loadId: $error');
      return null;
    }
  }

  /// Loads `GET /loads/{loadId}` of the current booking.
  /// Keeps the last copy when it cannot be loaded.
  Future<Map<String, dynamic>?> fetchLoadDetails() async {
    final loadId = _loadId;
    if (loadId == null) return null;
    try {
      final response = await _apiService.get(
        ApiEndpoints.load(loadId),
        requiresAuth: true,
      );
      final data = response is Map ? response['data'] ?? response : null;
      if (data is! Map) return _loadDetails;
      _loadDetails = Map<String, dynamic>.from(data);
      notifyListeners();
      return _loadDetails;
    } catch (error) {
      AppLogger.debug('Unable to load load $loadId: $error');
      return _loadDetails;
    }
  }

  static String? _blankToNull(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }

  /// Load id returned by `POST /loads/choose-vehicle`, before the socket
  /// reports it.
  void setLoadId(String? loadId) {
    if (loadId == null || loadId.isEmpty) return;
    _loadId = loadId;
  }

  /// Cancels the current search or shipment: `POST /loads/{id}/cancel`, or
  /// `POST /shifting/bookings/{id}/cancel` for Home/Office shifting.
  ///
  /// Both endpoints accept only `reason`, and any other field gets the request
  /// refused, so the customer's optional comment [note] is sent inside it as
  /// `<reason>: <note>`.
  Future<bool> cancelBooking({
    required String reason,
    String? note,
    bool retrying = false,
  }) async {
    if (_isCancelling) return false;
    if (_searchedAgain && !retrying) {
      _bookingActionError = 'cancel_not_allowed_after_search_again';
      notifyListeners();
      return false;
    }
    if (!(retrying ? _statusAllowsCancel : canCancel)) {
      _bookingActionError = switch (_cancelUnavailableReason) {
        'pickup_otp_verified' => 'cancel_unavailable_pickup_otp_verified',
        'trip_in_progress' => 'cancel_unavailable_trip_in_progress',
        _ => 'cancel_no_longer_possible',
      };
      notifyListeners();
      return false;
    }
    final shiftingId = _shiftingBookingId;
    final loadId = _loadId;
    final url = shiftingId != null
        ? ApiEndpoints.cancelShiftingBooking(shiftingId)
        : loadId != null
        ? ApiEndpoints.cancelLoad(loadId)
        : null;
    if (url == null) {
      _bookingActionError = 'booking_not_ready';
      notifyListeners();
      return false;
    }
    _isCancelling = true;
    _bookingActionError = null;
    notifyListeners();
    try {
      final trimmedNote = note?.trim() ?? '';
      await _apiService.post(url, {
        'reason': trimmedNote.isEmpty ? reason : '$reason: $trimmedNote',
      }, requiresAuth: true);
      _cancelledByCustomer = true;
      _bookingStatus = 'cancelled';
      _uiStatus = 'cancelled';
      _isSearching = false;
      return true;
    } catch (error) {
      if (error is ApiException && error.statusCode == 409) {
        // Pickup began meanwhile: show the trip as the server has it now.
        _bookingActionError = 'cancel_no_longer_possible';
        final tripId = _tripId;
        if (tripId != null) await refreshTrackingSnapshot(tripId);
      } else {
        _bookingActionError = error is ApiException
            ? error.message
            : userFacingError(error);
      }
      return false;
    } finally {
      _isCancelling = false;
      notifyListeners();
    }
  }

  /// Whether "Get Another Driver" can re-book: an instant booking whose
  /// estimate and vehicle class are still known (not Home/Office shifting).
  bool get canGetAnotherDriver =>
      _shiftingBookingId == null &&
      _estimate != null &&
      _estimate!.estimateId.isNotEmpty &&
      (_bookingVehicleClass?.isNotEmpty ?? false);

  /// **Search again** after the 3-minute accept window: the same booking is
  /// priced again and `PATCH /loads/{id}` with that estimate makes the server
  /// start its driver search again. Nothing is cancelled, the booking keeps
  /// its id and the 3-minute countdown restarts. Returns false (with
  /// [bookingActionError]) when a request fails.
  bool get canSearchAgain =>
      !searchRoundsExhausted &&
      _shiftingBookingId == null &&
      _estimate != null &&
      _estimate!.estimateId.isNotEmpty &&
      (_bookingVehicleClass?.isNotEmpty ?? false);

  Future<bool> searchAgain() async {
    final estimate = _estimate;
    final request = _bookingRequest;
    final loadId = _loadId;
    if (_isCancelling ||
        !canSearchAgain ||
        estimate == null ||
        request == null ||
        loadId == null) {
      _bookingActionError = 'booking_not_ready';
      notifyListeners();
      return false;
    }
    return _runBookingAction(() async {
      final next = await _requestEstimate(request, estimate.route);
      await _apiService.patch(ApiEndpoints.load(loadId), {
        'estimateId': next.estimateId,
      }, requiresAuth: true);
      _estimate = next;
      _isSearching = true;
      _searchingForAnother = false;
      _searchStartedAt = DateTime.now();
      _searchExpiredMessage = null;
      _searchedAgain = true;
      _searchRounds++;
      _socketError = null;
      _rememberBooking();
      unawaited(connect());
    });
  }

  /// "Get Another Driver": cancels the current load with [reason], then
  /// starts a new search for the same trip (priced again) and vehicle via
  /// `POST /loads/choose-vehicle`. There is no reassign endpoint, so this is
  /// cancel + re-book. On success the provider is back in the searching
  /// state with the new load ID; errors are kept in [bookingActionError].
  Future<bool> requestAnotherDriver({
    required String reason,
    String? note,
  }) async {
    var estimate = _estimate;
    final vehicleClass = _bookingVehicleClass;
    if (!canGetAnotherDriver || estimate == null || vehicleClass == null) {
      _bookingActionError = 'booking_not_ready';
      notifyListeners();
      return false;
    }
    final vehicleName = _bookingVehicleName;
    final receiverName = _bookingReceiverName;
    final receiverPhone = _bookingReceiverPhone;
    final senderName = _bookingSenderName;
    final senderPhone = _bookingSenderPhone;
    final request = _bookingRequest;
    // The booked estimate cannot be used twice: quote the trip again before
    // the current booking is cancelled.
    if (request != null) {
      final route = estimate.route;
      final quoted = await _runBookingAction(() async {
        final next = await _requestEstimate(request, route);
        if (!next.vehicles.any((item) => item.vehicleClass == vehicleClass)) {
          throw ApiException(statusCode: 0, message: 'reprice_failed');
        }
        estimate = next;
      });
      if (!quoted) return false;
    }
    final quote = estimate;
    if (quote == null) return false;
    if (!await cancelBooking(reason: reason, note: note, retrying: true)) {
      return false;
    }
    _isCancelling = true;
    notifyListeners();
    try {
      final response = await _apiService.post(ApiEndpoints.chooseLoadVehicle, {
        'estimateId': quote.estimateId,
        'vehicleClass': vehicleClass,
        'searchRadiusKm': 10,
      }, requiresAuth: true);
      // Fresh search state (clears the old trip, driver and load IDs).
      prepareBooking(
        quote,
        vehicleClass: vehicleClass,
        vehicleName: vehicleName,
        receiverName: receiverName,
        receiverPhone: receiverPhone,
        senderName: senderName,
        senderPhone: senderPhone,
        request: request,
      );
      setLoadId(_loadIdFrom(response));
      _searchedAgain = true;
      _rememberBooking();
      return true;
    } catch (error) {
      _bookingActionError = error is ApiException
          ? error.message
          : userFacingError(error);
      return false;
    } finally {
      _isCancelling = false;
      notifyListeners();
    }
  }

  /// Keeps this booking on the phone, so it can be shown again (and repeated)
  /// after the app was closed.
  void _rememberBooking() {
    final request = _bookingRequest;
    final vehicleClass = _bookingVehicleClass;
    if (request == null || vehicleClass == null || _loadId == null) return;
    unawaited(
      BookingMemory.remember(
        request: request,
        vehicleClass: vehicleClass,
        loadId: _loadId,
        receiverName: _bookingReceiverName,
        receiverPhone: _bookingReceiverPhone,
        senderName: _bookingSenderName,
        senderPhone: _bookingSenderPhone,
        estimate: _estimate,
        bookedAt: _searchStartedAt,
      ),
    );
  }

  /// Shows a booking that is still searching after the app was closed: its
  /// route, contacts, fare and vehicle come from the server's [load] and from
  /// what this phone remembered ([booking]). Does nothing when that search is
  /// already the current one.
  void resumeSearch({
    required String loadId,
    required Map<String, dynamic> load,
    Map<String, dynamic> booking = const {},
  }) {
    if (_loadId == loadId && _isSearching && _estimate != null) return;
    final details = RebookDetails.from([load, booking]);
    final remembered = booking['estimate'];
    final saved = remembered is Map
        ? PricingEstimateResponse.fromApi(remembered)
        : null;
    PricingLocation place(PricingPoint point) => PricingLocation(
      address: point.address,
      pin: point.pin,
      lat: point.lat,
      lng: point.lng,
    );
    final scheduledAt = DateTime.tryParse(
      '${load['scheduledAt'] ?? booking['scheduledAt'] ?? ''}',
    );
    final route = details.hasRoute
        ? PricingRoute(
            pickup: place(details.pickup!),
            stops: [for (final stop in details.stops) place(stop)],
            drop: place(details.drop!),
            estimatedDistanceKm:
                saved?.route.estimatedDistanceKm ?? details.distanceKm,
            scheduledAt: saved?.route.scheduledAt ?? scheduledAt,
          )
        : saved?.route;
    if (route == null) {
      // Nothing to draw yet: the booking itself can still be followed.
      _loadId = loadId;
      _loadDetails = load;
      _isSearching = true;
      notifyListeners();
      return;
    }
    final vehicleClass = details.vehicleClass;
    prepareBooking(
      saved?.copyWith(route: route) ??
          PricingEstimateResponse(
            estimateId: '',
            type: PricingEstimateRequest.instantType,
            distanceKm: route.estimatedDistanceKm,
            currency: 'INR',
            route: route,
            shipment: PricingShipment(
              weightKg: details.weightKg ?? 0,
              goodsType: details.goodsType ?? '',
              fragileItems: details.fragileItems,
              mediaUrls: const [],
            ),
            options: PricingOptions(
              ecoDelivery: details.ecoDelivery,
              smartReturnSaver: details.smartReturnSaver,
              pickupFlexibilityHours: details.pickupFlexibilityHours,
              capacityShare: details.capacityShare,
              loaderCount: details.loaderCount,
              protectShipment: details.protectShipment,
              termsAccepted: true,
            ),
            vehicles: const [],
          ),
      vehicleClass: vehicleClass,
      vehicleName: vehicleCategoryLabel(vehicleClass),
      receiverName: details.receiverName,
      receiverPhone: details.receiverPhone,
      senderName: details.senderName,
      senderPhone: details.senderPhone,
      request: details.isComplete ? details.toRequest(now: scheduledAt) : null,
    );
    _loadId = loadId;
    _loadDetails = load;
    _searchStartedAt =
        (DateTime.tryParse('${booking['bookedAt'] ?? ''}') ??
                DateTime.tryParse('${load['createdAt'] ?? ''}'))
            ?.toLocal() ??
        _searchStartedAt;
    notifyListeners();
  }

  /// Vehicles this booking can switch to while it is still searching.
  List<VehicleQuote> get changeableVehicles {
    final estimate = _estimate;
    if (estimate == null || estimate.estimateId.isEmpty) return const [];
    return [
      for (final quote in estimate.vehicles)
        if ((VehiclePolicy.maxExtraStops(quote.vehicleClass) ?? 99) >=
            estimate.route.stops.length)
          quote,
    ];
  }

  /// Change Vehicle is offered only while nobody has accepted an instant
  /// booking and there is another vehicle to choose.
  bool get canChangeVehicle =>
      _shiftingBookingId == null &&
      _isSearching &&
      _loadId != null &&
      changeableVehicles.length > 1;

  /// Switches a booking that is still searching to [quote]'s vehicle:
  /// `PATCH /loads/{id}` with the vehicle and a fresh estimate. The booking
  /// keeps its id and the server starts the search again. Errors are kept in
  /// [bookingActionError] and leave the booking as it was.
  Future<bool> changeVehicle(VehicleQuote quote, {String? vehicleName}) async {
    final estimate = _estimate;
    final request = _bookingRequest;
    final loadId = _loadId;
    if (_isCancelling ||
        !canChangeVehicle ||
        estimate == null ||
        request == null ||
        loadId == null) {
      _bookingActionError = 'change_vehicle_closed';
      notifyListeners();
      return false;
    }
    return _runBookingAction(() async {
      // One estimate books one vehicle, so the change needs a new quote.
      final next = await _requestEstimate(request, estimate.route);
      _estimate = next;
      final updated = next.vehicles
          .where((item) => item.vehicleClass == quote.vehicleClass)
          .firstOrNull;
      if (updated == null || (updated.total - quote.total).abs() >= 1) {
        throw ApiException(
          statusCode: 0,
          message: 'change_vehicle_fare_updated',
        );
      }
      if (!canChangeVehicle || _loadId != loadId) {
        throw ApiException(statusCode: 0, message: 'change_vehicle_closed');
      }
      await _apiService.patch(ApiEndpoints.load(loadId), {
        'vehicleClass': quote.vehicleClass,
        'estimateId': next.estimateId,
      }, requiresAuth: true);
      _bookingVehicleClass = quote.vehicleClass;
      _bookingVehicleName = vehicleName;
      _searchStartedAt = DateTime.now();
      _rememberBooking();
    });
  }

  /// Runs [action] as the one booking action in progress, keeping its error
  /// in [bookingActionError].
  Future<bool> _runBookingAction(Future<void> Function() action) async {
    _isCancelling = true; // blocks double taps while the request runs
    _bookingActionError = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (error) {
      _bookingActionError = error is ApiException
          ? error.message
          : userFacingError(error);
      return false;
    } finally {
      _isCancelling = false;
      notifyListeners();
    }
  }

  static String? _loadIdFrom(dynamic response) {
    Object? pick(Object? map) {
      if (map is! Map) return null;
      return map['loadId'] ?? map['id'] ?? map['_id'] ?? pick(map['load']);
    }

    final id =
        (response is Map ? pick(response['data']) : null) ?? pick(response);
    final text = id?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  /// Shown when the pickup or drop can no longer be changed: a partner has
  /// been matched.
  static const locationLockedErrorKey = 'change_location_after_match';

  /// Pickup can be changed on an instant booking; shifting moves have their
  /// own pickup screens.
  bool get canChangePickup => _shiftingBookingId == null;

  /// Changes the drop: `PATCH /loads/{id}` for instant loads, or the Home
  /// Shifting drop-location endpoint. The server decides whether the change
  /// is still allowed; its message is kept in [bookingActionError]. A new
  /// receiver travels with the new quote of an instant booking.
  Future<bool> changeDropLocation({
    required String address,
    required double latitude,
    required double longitude,
    String pin = '',
    String city = '',
    String? receiverName,
    String? receiverPhone,
  }) {
    if (!canChangeDrop) return Future.value(false);
    return _changeRoutePoint(
      pickup: false,
      address: address,
      latitude: latitude,
      longitude: longitude,
      pin: pin,
      city: city,
      receiverName: receiverName,
      receiverPhone: receiverPhone,
    );
  }

  /// Changes the pickup of an instant booking: `PATCH /loads/{id}` with the
  /// new `pickup`. The server decides whether it is still allowed.
  Future<bool> changePickupLocation({
    required String address,
    required double latitude,
    required double longitude,
    String pin = '',
    String city = '',
  }) {
    if (!canChangePickup) return Future.value(false);
    return _changeRoutePoint(
      pickup: true,
      address: address,
      latitude: latitude,
      longitude: longitude,
      pin: pin,
      city: city,
    );
  }

  String? _destinationKey;
  String? _destinationKeyFor;

  /// The latest successful destination change (`data` of the response).
  Map<String, dynamic>? lastDestinationChange;

  /// Changes the destination of a trip in progress:
  /// `POST /trips/{id}/destination`. Only the place is sent: the backend
  /// works out the road distance and the fare. One idempotency key per user
  /// action, reused when the same change is retried after a failure.
  Future<bool> changeDestination({
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    final tripId = _tripId;
    if (_isChangingDrop) return false;
    if (tripId == null || !canChangeDestination) {
      _bookingActionError = 'destination_change_unavailable';
      notifyListeners();
      return false;
    }
    final signature = '$tripId|$latitude|$longitude|$address';
    if (_destinationKeyFor != signature) {
      _destinationKeyFor = signature;
      _destinationKey = _newUuid();
    }
    _isChangingDrop = true;
    _bookingActionError = null;
    notifyListeners();
    try {
      final response = await _apiService
          .post(ApiEndpoints.tripDestination(tripId), {
            'idempotencyKey': _destinationKey,
            'address': address,
            'lat': latitude,
            'lng': longitude,
          }, requiresAuth: true);
      final data = _data(response);
      lastDestinationChange = data;
      _destinationKey = null;
      _destinationKeyFor = null;
      _showNewDestination(
        data['newDestination'] ??
            {'address': address, 'lat': latitude, 'lng': longitude},
      );
      unawaited(refreshTrackingSnapshot(tripId));
      return true;
    } catch (error) {
      // A server fault (e.g. 503 "Road routing is not configured") is not
      // something to show a customer.
      _bookingActionError = error is ApiException
          ? (error.statusCode >= 500
                ? 'destination_change_unavailable'
                : error.message)
          : userFacingError(error);
      // The trip may have moved on (finished, stale GPS): re-read it.
      unawaited(refreshTrackingSnapshot(tripId));
      return false;
    } finally {
      _isChangingDrop = false;
      notifyListeners();
    }
  }

  static String _newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int from, int to) => bytes
        .sublist(from, to)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  /// `POST /pricing/estimate` for the booking with the moved pickup/drop.
  /// Throws when the fare cannot be quoted.
  Future<(PricingEstimateRequest, PricingEstimateResponse)> _repriceRoute({
    required bool pickup,
    required String address,
    required String pin,
    required double latitude,
    required double longitude,
    String? receiverName,
    String? receiverPhone,
  }) async {
    final base = _bookingRequest;
    final vehicleClass = _bookingVehicleClass;
    final route = trackingRoute;
    if (base == null || vehicleClass == null || route == null) {
      throw ApiException(statusCode: 0, message: 'booking_not_ready');
    }
    final moved = PricingPoint(
      address: address,
      pin: pin,
      lat: latitude,
      lng: longitude,
    );
    final newPickup = pickup ? moved : base.pickup;
    final newDrop = pickup ? base.drop : moved;
    // Same straight-line sum through every stop as the original booking.
    final points = [
      (newPickup.lat, newPickup.lng),
      for (final stop in base.stops) (stop.lat, stop.lng),
      (newDrop.lat, newDrop.lng),
    ];
    var meters = 0.0;
    for (var i = 1; i < points.length; i++) {
      meters += Geolocator.distanceBetween(
        points[i - 1].$1,
        points[i - 1].$2,
        points[i].$1,
        points[i].$2,
      );
    }
    final request = base.withRoute(
      pickup: newPickup,
      drop: newDrop,
      receiverName: receiverName,
      receiverPhone: receiverPhone,
      distanceKm: double.parse((meters / 1000).toStringAsFixed(2)),
    );
    final next = await _requestEstimate(request, route);
    if (!next.vehicles.any((quote) => quote.vehicleClass == vehicleClass)) {
      throw ApiException(statusCode: 0, message: 'reprice_failed');
    }
    return (request, next);
  }

  /// `POST /pricing/estimate`. The stops of [route] are kept when the answer
  /// leaves them out.
  Future<PricingEstimateResponse> _requestEstimate(
    PricingEstimateRequest request,
    PricingRoute route,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.pricingEstimate,
      request.toJson(),
      requiresAuth: true,
    );
    final next = PricingEstimateResponse.fromApi(response);
    if (next.estimateId.isEmpty) {
      throw ApiException(statusCode: 0, message: 'reprice_failed');
    }
    return next.route.stops.isEmpty && route.stops.isNotEmpty
        ? next.copyWith(route: next.route.copyWith(stops: route.stops))
        : next;
  }

  /// The fare of this booking with a new drop, before the customer confirms
  /// it. Null when it cannot be quoted (a trip already under way is priced by
  /// the server when the change is made). The booking is not touched.
  Future<double?> previewDropFare({
    required String address,
    required double latitude,
    required double longitude,
    String pin = '',
  }) async {
    if (!_isSearching || _bookingRequest == null) return null;
    try {
      final (_, next) = await _repriceRoute(
        pickup: false,
        address: address,
        pin: pin,
        latitude: latitude,
        longitude: longitude,
      );
      return next.vehicles
          .firstWhere((quote) => quote.vehicleClass == _bookingVehicleClass)
          .total;
    } catch (error) {
      AppLogger.debug('Unable to preview the new drop fare: $error');
      return null;
    }
  }

  Future<bool> _changeRoutePoint({
    required bool pickup,
    required String address,
    required double latitude,
    required double longitude,
    required String pin,
    required String city,
    String? receiverName,
    String? receiverPhone,
  }) async {
    if (_isChangingDrop) return false;
    final shiftingId = _shiftingBookingId;
    final loadId = _loadId;
    if (shiftingId == null && loadId == null) {
      _bookingActionError = 'booking_not_ready';
      notifyListeners();
      return false;
    }
    // The server edits an instant load only before a partner is matched
    // (`400 Load can be edited only before it is matched`).
    if (shiftingId == null && !_isSearching) {
      _bookingActionError = locationLockedErrorKey;
      notifyListeners();
      return false;
    }
    _isChangingDrop = true;
    _bookingActionError = null;
    notifyListeners();
    try {
      if (shiftingId != null) {
        await _apiService.patch(
          ApiEndpoints.homeShifting(shiftingId, 'drop-location'),
          {'address': address, 'latitude': latitude, 'longitude': longitude},
          requiresAuth: true,
        );
      } else {
        // A price-affecting edit needs a fresh estimate first; the PATCH
        // carries its `estimateId`.
        final (request, estimate) = await _repriceRoute(
          pickup: pickup,
          address: address,
          pin: pin,
          latitude: latitude,
          longitude: longitude,
          receiverName: receiverName,
          receiverPhone: receiverPhone,
        );
        await _apiService.patch(ApiEndpoints.load(loadId!), {
          pickup ? 'pickup' : 'drop': {
            'address': address,
            if (pin.isNotEmpty) 'pin': pin,
            if (city.isNotEmpty) 'city': city,
            'lat': latitude,
            'lng': longitude,
          },
          'estimateId': estimate.estimateId,
        }, requiresAuth: true);
        // The server searches again for an edited booking.
        _searchStartedAt = DateTime.now();
        _bookingRequest = request;
        _estimate = estimate;
        _bookingReceiverName =
            _blankToNull(receiverName) ?? _bookingReceiverName;
        _bookingReceiverPhone =
            _blankToNull(receiverPhone) ?? _bookingReceiverPhone;
      }
      final route = trackingRoute;
      if (route != null) {
        final moved = PricingLocation(
          address: address,
          pin: pin,
          lat: latitude,
          lng: longitude,
        );
        _routeOverride = PricingRoute(
          pickup: pickup ? moved : route.pickup,
          stops: route.stops,
          drop: pickup ? route.drop : moved,
          estimatedDistanceKm: route.estimatedDistanceKm,
          scheduledAt: route.scheduledAt,
        );
      }
      _rememberBooking();
      return true;
    } catch (error) {
      _bookingActionError = error is ApiException
          ? (error.statusCode == 409 ||
                    error.message.toLowerCase().contains('before it is matched')
                ? locationLockedErrorKey
                : error.message)
          : userFacingError(error);
      return false;
    } finally {
      _isChangingDrop = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _socket?.dispose();
    _realtimeSocket?.dispose();
    super.dispose();
  }
}
