import 'package:movezo/core/widgets/movezo_confirm_dialog.dart';
import 'package:movezo/core/widgets/movezo_button.dart';
import 'dart:async';

import 'package:movezo/core/constants/common_font.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/constants/vehicle_policy.dart';
import '../../../core/services/google_routes_service.dart';
import '../../../core/utlis/eta_format.dart';
import '../../../core/utlis/localization_extension.dart'; // Adjust based on your path
import '../../../core/utils/name_format.dart';
import '../../order/rebook/booked_shipment.dart';
import '../../order/provider/orders_provider.dart';
import '../../dashboard/navigation/dashboard_navigation.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../payment/screens/customer_payment_screen.dart';
import '../provider/epod_invoice_provider.dart';
import '../../order/widgets/order_card_parts.dart';
import '../../order/trip_otp.dart';
import '../../order/model/order_details.dart';
import '../../order/services/consignment_note.dart';
import 'epod_invoice_screen.dart';
import '../model/tracking_share.dart';
import '../model/driver_phone.dart';
import '../model/stop_progress.dart';
import '../model/vehicle_number.dart';
import '../utils/driver_motion.dart';
import '../widgets/driver_arrival_banner.dart';
import '../widgets/map_pin_icons.dart';
import '../widgets/trip_driver_card.dart';
import '../widgets/sos_confirm_sheet.dart';
import '../../../core/widgets/movezo_options_menu.dart';
import '../../finding_driver/widgets/fare_summary_sheet.dart';
import '../../finding_driver/widgets/shipment_help_sheet.dart';
import '../../finding_driver/widgets/trip_cards.dart';
import '../../finding_driver/widgets/trip_details_sheet.dart';
import '../../finding_driver/screens/finding_driver_screen.dart';
import '../../finding_driver/widgets/booking_menu_actions.dart';
import '../../order/screens/order_details_screen.dart';
import '../../../core/widgets/route_point_marker.dart';
import '../../../core/widgets/route_rail.dart';

class LiveTrackingScreen extends StatefulWidget {
  const LiveTrackingScreen({
    this.deliveryTarget,
    this.order,
    this.routesService,
    this.onBack,
    super.key,
  });

  final Widget? deliveryTarget;
  final ShipmentOrder? order;
  final GoogleRoutesService? routesService;
  final VoidCallback? onBack;

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen>
    with SingleTickerProviderStateMixin {
  late final GoogleRoutesService _routesService;
  GoogleMapController? _mapController;

  /// Road route pickup → stops → drop (always shown once known).
  List<LatLng> _tripRoutePoints = const [];
  String? _tripRouteKey;
  int _tripRouteRequestId = 0;

  /// Google's distance / duration for the trip route and the driver leg.
  double? _tripDistanceKm;
  Duration? _tripDuration;
  Duration? _driverLegDuration;

  /// The driver position and route the distance / time left were last
  /// worked out from.
  String? _remainingKey;

  /// When Google last returned no road for the trip route; it is retried
  /// at most every [_routeRetryInterval] (never on every rebuild).
  DateTime? _tripRouteFailedAt;
  static const _routeRetryInterval = Duration(seconds: 30);

  bool get _tripRouteRetryDue =>
      _tripRoutePoints.isEmpty &&
      _tripRouteFailedAt != null &&
      DateTime.now().difference(_tripRouteFailedAt!) >= _routeRetryInterval;

  /// Road route driver → pickup, only before pickup and once the driver's
  /// location is known; re-requested as the driver moves.
  List<LatLng> _driverLegPoints = const [];
  LatLng? _driverLegOrigin;

  /// Where the current leg ends (the pickup, then the drop): a change means
  /// the ride moved on and the old line must go.
  LatLng? _driverLegTarget;
  DateTime? _driverLegRequestedAt;
  int _driverLegRequestId = 0;

  /// Re-route the driver → pickup line only after the driver has moved this
  /// far and this long since the last request (limits Google API calls).
  static const _rerouteDistanceMeters = 75.0;
  static const _rerouteInterval = Duration(seconds: 20);

  /// Further than this from the drawn line counts as leaving it: the line is
  /// re-requested from the driver (at most every [_offRouteInterval]).
  static const _offRouteMeters = 60.0;
  static const _offRouteInterval = Duration(seconds: 8);
  FindingDriverProvider? _customerSocket;

  /// The driver marker glides between location updates instead of jumping:
  /// [_driverShown] is the animated position the map draws.
  late final AnimationController _driverMotion;
  final ValueNotifier<LatLng?> _driverShown = ValueNotifier<LatLng?>(null);
  LatLng? _driverFrom;
  LatLng? _driverTo;
  LatLng? _driverLastRaw;
  DateTime? _driverUpdatedAt;
  MapPin? _pickupPin;
  MapPin? _dropPin;

  /// The driver's pin with its "2 min left" pill, re-drawn per minute.
  MapPin? _driverPin;
  String? _driverPinKey;

  /// Numbered stop pins by `number-state`, drawn once per combination.
  final Map<String, BitmapDescriptor> _stopIcons = {};
  final Set<String> _stopIconsRequested = {};

  /// When the driver arrived at the pickup (for the arrival banner).
  DateTime? _arrivedSeenAt;
  int? _paymentOpenedForTripId;
  bool _paymentNavigationScheduled = false;
  Timer? _paymentNavigationRetryTimer;
  int? _pickupOtpRequestedForRequiredTripId;
  bool _isCheckingEpod = false;
  bool _isSharing = false;
  Timer? _shiftingRefreshTimer;

  /// Re-reads `GET /trips/{id}` so the driver's position and status update
  /// even when the server does not relay `trip:location` on the socket.
  Timer? _tripPollTimer;
  bool _isPollingTrip = false;
  int _pollCount = 0;
  static const _tripPollInterval = Duration(seconds: 10);
  String? _lastShiftingStatus;

  /// `GET /trips/{id}` payload, loaded when the socket vehicle has no plate.
  Map<String, dynamic>? _tripDetails;
  int? _tripDetailsRequestedFor;

  /// The shipment as booked, for a trip opened after the app was closed (see
  /// `loadBookedShipment`), and the load it belongs to.
  List<Map<String, dynamic>> _booked = const [];
  String? _bookedLoadId;
  bool _isLoadingBooked = false;

  Future<void> _loadBooked(FindingDriverProvider socket) async {
    final loadId =
        loadIdOf(order?.raw) ??
        loadIdOf(_tripDetails) ??
        (_showsLiveBooking(socket) ? socket.loadId : null);
    if (loadId == null || loadId == _bookedLoadId || _isLoadingBooked) return;
    _isLoadingBooked = true;
    try {
      final booked = await loadBookedShipment(
        loadId,
        fetchLoad: socket.fetchLoad,
        trip: _tripDetails ?? order?.raw,
      );
      // Nothing yet, e.g. offline: asked again with the next trip update.
      if (!mounted || booked.isEmpty) return;
      setState(() {
        _booked = booked;
        _bookedLoadId = loadId;
      });
    } finally {
      _isLoadingBooked = false;
    }
  }

  Widget? get deliveryTarget => widget.deliveryTarget;
  ShipmentOrder? get order => widget.order;

  @override
  void initState() {
    super.initState();
    _routesService = widget.routesService ?? GoogleRoutesService();
    _driverMotion = AnimationController(vsync: this)
      ..addListener(_onDriverMotionTick);
    unawaited(_loadPlacePins());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _customerSocket = context.read<FindingDriverProvider>()
        ..addListener(_handleTripLifecycleChange)
        // `/realtime` (re)connected: reload the REST snapshot (handoff §1).
        ..onRealtimeReconnected = () {
          if (mounted) unawaited(_pollTrip());
        };
      _lastShiftingStatus = _customerSocket?.bookingStatus?.toLowerCase();
      _handleTripLifecycleChange();
      unawaited(_initializeTracking());
    });
  }

  Future<void> _loadPlacePins() async {
    final pickup = await MapPinIcons.place(MapPinIcons.pickupColor);
    final drop = await MapPinIcons.place(MapPinIcons.dropColor);
    if (!mounted) return;
    setState(() {
      _pickupPin = pickup;
      _dropPin = drop;
    });
  }

  /// Draws the driver's pin off the build path when the vehicle or the
  /// minutes left change; the previous pin stays until the new one is ready.
  void _ensureDriverPin(FindingDriverProvider socket, ShipmentOrder order) {
    final minutes = socket.etaMinutes;
    final label = minutes == null
        ? ''
        : minutes < 60
        ? 'map_minutes_left'.tr(args: ['${minutes < 1 ? 1 : minutes}'])
        : socket.timeLeft;
    final vehicleClass = _vehicleClass(socket, order);
    final key = '$vehicleClass|$label';
    if (key == _driverPinKey) return;
    _driverPinKey = key;
    unawaited(
      MapPinIcons.driver(
        vehicleClass,
        label: label.localizeDigits(context),
      ).then((pin) {
        if (mounted && pin != null && key == _driverPinKey) {
          setState(() => _driverPin = pin);
        }
      }),
    );
  }

  void _handleTripLifecycleChange() {
    final socket = _customerSocket;
    if (!mounted || socket == null) return;

    _watchForCancellation(socket);
    _watchForNewSearch(socket);
    _updateDriverMotion(socket);
    _trackArrival(socket);
    _updateRemaining(socket);
    final currentOrder = _currentOrder();
    final tripId = _activeTripId(socket);
    final orders = context.read<OrdersProvider>();
    _showShiftingStatusNotice(socket);
    _loadVehicleNumberIfMissing(socket, currentOrder, tripId);
    unawaited(_loadBooked(socket));
    if (socket.pickupOtpRequired == true &&
        tripId != null &&
        pickupOtpFor(tripId, socket: socket, orders: orders) == null &&
        _pickupOtpRequestedForRequiredTripId != tripId) {
      _pickupOtpRequestedForRequiredTripId = tripId;
      unawaited(_loadPickupOtp(force: true));
    }

    // Another trip's delivery must not open Payment for the order on screen.
    bool delivered() =>
        socket.bookingStage == CustomerBookingStage.delivered &&
        _showsLiveBooking(socket);
    if (!delivered() || _paymentNavigationScheduled) {
      return;
    }
    if (tripId == null || _paymentOpenedForTripId == tripId) return;

    _paymentNavigationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _paymentNavigationScheduled = false;
      if (!mounted) return;
      // A dialog, bottom sheet, chat, or another temporary route may be on
      // top when the delivered socket event arrives. Keep the transition
      // pending instead of permanently dropping the one-shot event.
      if (ModalRoute.of(context)?.isCurrent != true) {
        _schedulePaymentNavigationRetry();
        return;
      }
      if (!delivered()) return;
      final details = await context.read<OrdersProvider>().fetchTripDetails(
        tripId,
      );
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent != true) {
        _schedulePaymentNavigationRetry();
        return;
      }
      if (!delivered()) return;
      final paymentOrder = details == null
          ? currentOrder
          : ShipmentOrder.fromJson(details);
      _paymentOpenedForTripId = tripId;
      await AppNavigator.pushRoute(
        context,
        MaterialPageRoute(
          builder: (_) => CustomerPaymentScreen(
            tripId: tripId,
            order: paymentOrder,
            deliveryTarget: deliveryTarget,
          ),
        ),
      );
    });
  }

  /// Whether this screen shows the provider's current booking. A shifting
  /// booking opens it without an order; an order from My Orders must match the
  /// live trip, so an older cancelled booking never marks it cancelled.
  bool _showsLiveBooking(FindingDriverProvider socket) =>
      (order == null && socket.shiftingBookingId != null) ||
      (socket.tripId != null && socket.tripId == _activeTripId(socket));

  /// Whether the trip on screen was seen running, so a later cancel is news.
  bool _sawRunningTrip = false;

  /// The driver or Movezo cancelled while this screen is open: say so and go
  /// Home. The customer's own cancel has its own confirmation.
  bool _returnedToSearch = false;

  /// The partner cancelled and the booking is being offered to others: back
  /// to the search screen ("Searching for another driver").
  void _watchForNewSearch(FindingDriverProvider socket) {
    if (_returnedToSearch ||
        !_showsLiveBooking(socket) ||
        !socket.isSearchingForAnotherDriver) {
      return;
    }
    _returnedToSearch = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppNavigator.pushReplacementRoute(
        context,
        MaterialPageRoute(builder: (_) => const FindingDriverScreen()),
      );
    });
  }

  void _watchForCancellation(FindingDriverProvider socket) {
    final isLiveTrip = _showsLiveBooking(socket);
    if (!isLiveTrip) return;
    final stage = socket.bookingStage;
    if (stage != CustomerBookingStage.cancelled) {
      if (stage != CustomerBookingStage.idle) _sawRunningTrip = true;
      return;
    }
    if (!_sawRunningTrip || socket.isCancelling || socket.cancelledByCustomer) {
      return;
    }
    _sawRunningTrip = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(showBookingCancelledByOther(context));
    });
  }

  bool _isCancelled(FindingDriverProvider socket, ShipmentOrder currentOrder) {
    final isLiveTrip = _showsLiveBooking(socket);
    return isLiveTrip
        ? socket.bookingStage == CustomerBookingStage.cancelled
        : currentOrder.status == OrderStatus.cancelled;
  }

  /// A cancelled trip: its route and the way Home. No progress, driver
  /// contact, OTP, SOS or sharing.
  Widget _buildCancelled(
    FindingDriverProvider socket,
    ShipmentOrder currentOrder,
  ) => ListView(
    key: const ValueKey('live-tracking-cancelled'),
    padding: const EdgeInsets.symmetric(
      horizontal: MovezoLayout.pageHorizontalPadding,
      vertical: 16,
    ),
    children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'booking_cancelled_title'.tr(),
              style: Fonts.bold(color: const Color(0xFFDC2626)),
            ),
            const SizedBox(height: 4),
            Text('booking_cancelled_body'.tr(), style: Fonts.regular()),
            const SizedBox(height: 16),
            _buildRouteNode(
              RoutePointMarker.pickupColor,
              first: true,
              socket.pickupAddress ?? currentOrder.pickupLocationKey.tr(),
            ),
            _buildRouteNode(
              RoutePointMarker.dropColor,
              last: true,
              socket.dropAddress ?? currentOrder.dropoffLocationKey.tr(),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      MovezoButton(
        key: const ValueKey('live-tracking-back-home'),
        label: 'booking_cancelled_home'.tr(),
        onPressed: () => DashboardNavigation.returnToHome(context),
      ),
    ],
  );

  /// Shows the arrival banner once the driver has marked arrival (see
  /// `PickupArrivalTracker`).
  void _trackArrival(FindingDriverProvider socket) {
    final tripId = _activeTripId(socket);
    final currentOrder = _currentOrder();
    // The socket and My Orders can still hold another trip.
    final isLiveTrip = socket.tripId == null
        ? order == null
        : socket.tripId == tripId;
    final isTripOrder = tripId == null || currentOrder.tripId == tripId;
    final orderStatus = isTripOrder ? currentOrder.rawStatus : null;
    final arrivedAt = socket.pickupArrival.update(
      tripId: tripId,
      status: isLiveTrip ? socket.bookingStatus ?? orderStatus : orderStatus,
      serverArrivedAt: _serverArrivalTime([
        if (_tripDetails?['id']?.toString() == '$tripId') _tripDetails!,
        if (isTripOrder) currentOrder.raw,
      ]),
    );
    if (arrivedAt != _arrivedSeenAt) {
      setState(() => _arrivedSeenAt = arrivedAt);
    }
  }

  /// The trip's own pickup arrival time, when the server sends one.
  DateTime? _serverArrivalTime(List<Map<String, dynamic>> trips) {
    for (final trip in trips) {
      for (final key in const [
        'arrivalTime',
        'arrivedAt',
        'arrivedAtPickupAt',
        'pickupArrivedAt',
        'driverArrivedAt',
        'atPickupAt',
      ]) {
        final parsed = DateTime.tryParse(trip[key]?.toString() ?? '');
        if (parsed != null) return parsed.toLocal();
      }
    }
    return null;
  }

  String? _vehicleClass(FindingDriverProvider socket, ShipmentOrder order) {
    final vehicle = order.raw['vehicle'] ?? _tripDetails?['vehicle'];
    final vehicleClass =
        order.raw['vehicleClass'] ??
        _tripDetails?['vehicleClass'] ??
        (vehicle is Map ? vehicle['vehicleClass'] : null) ??
        socket.assignedVehicle?['vehicleClass'] ??
        socket.bookingVehicleClass;
    return vehicleClass?.toString();
  }

  /// The free waiting time of the trip's vehicle.
  Duration _freeWait(FindingDriverProvider socket, ShipmentOrder order) {
    final minutes = VehiclePolicy.freeWaitingMinutes(
      _vehicleClass(socket, order),
    );
    return minutes == null
        ? DriverArrivalBanner.defaultFreeWait
        : Duration(minutes: minutes);
  }

  void _onDriverMotionTick() {
    final from = _driverFrom;
    final to = _driverTo;
    if (from == null || to == null) return;
    _driverShown.value = DriverMotion.lerp(from, to, _driverMotion.value);
  }

  /// Called on every socket / poll update. Ignores GPS jitter, snaps the
  /// position onto the road to the drop, then glides the marker there over
  /// about the time since the previous update.
  void _updateDriverMotion(FindingDriverProvider socket) {
    final raw = _driverPosition(socket);
    if (raw == null) {
      _driverMotion.stop();
      _driverFrom = _driverTo = _driverLastRaw = null;
      _driverShown.value = null;
      return;
    }
    final last = _driverLastRaw;
    if (last != null &&
        DriverMotion.distanceMeters(last, raw) < DriverMotion.jitterMeters) {
      return;
    }
    _driverLastRaw = raw;
    var target = raw;
    if (_routePhase(_currentOrder(), socket) == _RoutePhase.toDrop) {
      target = DriverMotion.snapToRoute(raw, _tripRoutePoints);
    }
    final now = DateTime.now();
    final shown = _driverShown.value;
    if (shown == null) {
      _driverFrom = _driverTo = target;
      _driverShown.value = target;
    } else {
      final since = _driverUpdatedAt == null
          ? const Duration(seconds: 2)
          : now.difference(_driverUpdatedAt!);
      // The driver app reports about every 15 s: an even glide over that whole
      // time keeps the marker moving instead of hopping and standing still.
      final millis = since.inMilliseconds.clamp(800, 20000);
      _driverFrom = shown;
      _driverTo = target;
      _driverMotion
        ..duration = Duration(milliseconds: millis)
        ..forward(from: 0);
    }
    _driverUpdatedAt = now;
  }

  /// Distance and time left along the active road route (to the pickup, then
  /// to the drop), updated as the driver moves.
  void _updateRemaining(FindingDriverProvider socket) {
    final driver = _driverPosition(socket);
    final toDrop = _routePhase(_currentOrder(), socket) == _RoutePhase.toDrop;
    // The live line from the driver; the planned trip road only until it
    // is known after pickup.
    final useLeg = _driverLegPoints.length > 1;
    final route = useLeg
        ? _driverLegPoints
        : (toDrop && socket.activeStopIndex == null
              ? _tripRoutePoints
              : const <LatLng>[]);
    final left = driver == null ? null : DriverMotion.remaining(driver, route);
    if (driver == null || left == null) {
      socket.releaseRoadMetrics();
      _showStraightDistance(socket, driver, toDrop: toDrop);
      return;
    }
    // Updating the metrics notifies this listener again: only new input counts.
    final key =
        '$toDrop $useLeg ${_keyFor([driver])} ${identityHashCode(route)}';
    if (key == _remainingKey) return;
    _remainingKey = key;
    final duration = useLeg
        ? _driverLegDuration
        : (toDrop && socket.activeStopIndex == null ? _tripDuration : null);
    socket.updateRoadMetrics(
      distanceKm: left.meters / 1000,
      duration: duration == null ? null : duration * left.fraction,
    );
  }

  /// No road to the next place (yet): the straight-line distance to it, so the
  /// badge never shows the whole trip while the driver is around the corner.
  void _showStraightDistance(
    FindingDriverProvider socket,
    LatLng? driver, {
    required bool toDrop,
  }) {
    final next = _driverLegWaypoints(_currentOrder(), socket)?.last;
    if (driver == null || next == null) {
      _remainingKey = null;
      return;
    }
    final key = 'straight $toDrop ${_keyFor([driver, next])}';
    if (key == _remainingKey) return;
    _remainingKey = key;
    socket.updateRouteMetrics(
      distanceKm: DriverMotion.distanceMeters(driver, next) / 1000,
    );
  }

  void _schedulePaymentNavigationRetry() {
    if (!mounted || _paymentNavigationRetryTimer?.isActive == true) return;
    _paymentNavigationRetryTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _handleTripLifecycleChange();
    });
  }

  /// The socket vehicle often has no plate; load the trip once per trip so
  /// the driver card can show the vehicle number.
  void _loadVehicleNumberIfMissing(
    FindingDriverProvider socket,
    ShipmentOrder currentOrder,
    int? tripId,
  ) {
    if (tripId == null || _tripDetailsRequestedFor == tripId) return;
    if (vehicleNumberFrom(socket.assignedVehicle, currentOrder.raw) != null) {
      return;
    }
    _tripDetailsRequestedFor = tripId;
    final orders = context.read<OrdersProvider>();
    unawaited(
      orders.fetchTripDetails(tripId).then((details) {
        if (!mounted || details == null) return;
        setState(() => _tripDetails = details);
      }),
    );
  }

  Future<void> _initializeTracking() async {
    if (!mounted) return;
    final socket = context.read<FindingDriverProvider>();
    if (!socket.isSocketConnected && !socket.isConnecting) {
      unawaited(socket.connect());
    }
    if (socket.shiftingBookingId != null) {
      await socket.refreshShiftingBooking();
      _shiftingRefreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (mounted) unawaited(socket.refreshShiftingBooking());
      });
    }
    unawaited(_pollTrip());
    _tripPollTimer = Timer.periodic(_tripPollInterval, (_) {
      if (mounted) unawaited(_pollTrip());
    });
    await Future.wait([_loadPickupOtp(), _loadRoutes()]);
  }

  Future<void> _pollTrip() async {
    if (!mounted || _isPollingTrip) return;
    final socket = context.read<FindingDriverProvider>();
    final stage = socket.bookingStage;
    // Finished: nothing more to ask, unless that was another trip.
    if (_showsLiveBooking(socket) &&
        (stage == CustomerBookingStage.delivered ||
            stage == CustomerBookingStage.cancelled)) {
      return;
    }
    final tripId = _activeTripId(socket);
    if (tripId == null) return;
    final orders = context.read<OrdersProvider>();
    _isPollingTrip = true;
    try {
      // V2 tracking snapshot (position, ETA, status) on every check; the
      // heavier trip details (OTPs, contacts) on the first and every third.
      await socket.refreshTrackingSnapshot(tripId);
      if (_pollCount++ % 3 == 0 && mounted) {
        final details = await orders.fetchTripDetails(tripId);
        if (mounted && details != null) {
          _tripDetails = details;
          unawaited(_loadBooked(socket));
          socket.applyTripSnapshot(details);
          _trackArrival(socket);
        }
      }
    } finally {
      _isPollingTrip = false;
    }
    // The server can reject the pickup OTP until the driver is close, and
    // `pickupOtpRequired` may never arrive on the socket: keep asking while
    // the trip is before pickup and no code is known. An existing code is
    // never re-requested, so the driver's code does not change.
    if (!mounted) return;
    if (_routePhase(_currentOrder(), socket) == _RoutePhase.toPickup &&
        pickupOtpFor(tripId, socket: socket, orders: orders) == null &&
        !orders.pickupOtpVerifiedForTrip(tripId) &&
        !orders.isGeneratingPickupOtp) {
      unawaited(_loadPickupOtp());
    }
  }

  /// The trip this screen tracks: the order it was opened with, else the
  /// live socket trip, else the My Orders active trip (which can still be a
  /// previous trip right after a driver accepts, so it comes last).
  int? _activeTripId(FindingDriverProvider socket) =>
      order?.tripId ??
      socket.tripId ??
      context.read<OrdersProvider>().activeOrder?.tripId;

  void _showShiftingStatusNotice(FindingDriverProvider socket) {
    if (socket.shiftingBookingId == null) return;
    final status = socket.bookingStatus?.toLowerCase();
    if (status == null || status == _lastShiftingStatus) return;
    _lastShiftingStatus = status;
    final messageKey = switch (status) {
      'driver_arriving' ||
      'arriving_pickup' => 'shifting_notice_arriving_pickup',
      'arrived' || 'at_pickup' => 'shifting_notice_at_pickup',
      'arrived_at_drop' || 'at_drop' => 'shifting_notice_at_drop',
      _ => null,
    };
    if (messageKey == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      unawaited(
        showMovezoConfirmDialog(
          context,
          title: 'shifting_status_update'.tr(),
          message: messageKey.tr(),
          confirmLabel: 'ok'.tr(),
          barrierDismissible: true,
          confirmKey: const ValueKey('shifting-status-ok'),
        ),
      );
    });
  }

  Future<void> _loadPickupOtp({bool force = false}) async {
    if (!mounted) return;
    final orders = context.read<OrdersProvider>();
    final socket = context.read<FindingDriverProvider>();
    final tripId = _activeTripId(socket);
    if (tripId == null) return;
    final currentOtp = pickupOtpFor(tripId, socket: socket, orders: orders);
    if (!force && currentOtp != null) return;
    await orders.generatePickupOtp(tripId);
  }

  /// The order of the trip on screen. The active order comes after it: once
  /// this trip is delivered, the active order is another one.
  ShipmentOrder _currentOrder() {
    final orders = context.read<OrdersProvider>();
    final tripId = context.read<FindingDriverProvider>().tripId;
    final loaded = _tripDetails;
    return order ??
        (tripId == null
            ? null
            : orders.ordersHistory
                  .where((item) => item.tripId == tripId)
                  .firstOrNull) ??
        (tripId != null && loaded?['id']?.toString() == '$tripId'
            ? ShipmentOrder.fromJson(loaded!)
            : null) ??
        orders.activeOrder ??
        (orders.ordersHistory.isNotEmpty
            ? orders.ordersHistory.first
            : const ShipmentOrder(
                id: '',
                driverName: 'Driver pending',
                driverAvatar: '',
                rating: 0,
                totalTrips: 0,
                vehicleInfoKey: 'Vehicle details unavailable',
                status: OrderStatus.inTransit,
                pickupLocationKey: 'Pickup unavailable',
                dropoffLocationKey: 'Drop unavailable',
                timestamp: '',
              ));
  }

  LatLng? _routePickup(
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) {
    final latitude = socket.pickupLatitude ?? currentOrder.pickupLatitude;
    final longitude = socket.pickupLongitude ?? currentOrder.pickupLongitude;
    return latitude == null || longitude == null
        ? null
        : LatLng(latitude, longitude);
  }

  LatLng? _routeDrop(ShipmentOrder currentOrder, FindingDriverProvider socket) {
    final latitude = socket.dropLatitude ?? currentOrder.dropLatitude;
    final longitude = socket.dropLongitude ?? currentOrder.dropLongitude;
    return latitude == null || longitude == null
        ? null
        : LatLng(latitude, longitude);
  }

  LatLng _pickupPosition(
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) => _routePickup(currentOrder, socket) ?? const LatLng(23.0225, 72.5714);

  LatLng _dropPosition(
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) => _routeDrop(currentOrder, socket) ?? const LatLng(23.0305, 72.5804);

  List<LatLng> _stopPositions(FindingDriverProvider socket) => socket.routeStops
      .map((stop) => LatLng(stop.lat, stop.lng))
      .toList(growable: false);

  /// Which leg the map shows. Before pickup (driver assigned / arriving /
  /// at pickup / loading) the driver's live position → pickup; once the
  /// trip is In Transit (in transit / at drop / unloading / delivered) the
  /// pickup → stops → drop route. Uses the live socket stage, else the
  /// order's own status when Live Tracking was opened from My Orders.
  _RoutePhase _routePhase(
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) {
    switch (socket.bookingStage) {
      case CustomerBookingStage.inTransit:
      case CustomerBookingStage.delivered:
        return _RoutePhase.toDrop;
      case CustomerBookingStage.assigned:
        return _RoutePhase.toPickup;
      case CustomerBookingStage.idle:
      case CustomerBookingStage.booked:
      case CustomerBookingStage.cancelled:
        break;
    }
    const pastPickup = {
      'in_transit',
      'arrived_at_drop',
      'at_drop',
      'unloading',
      'completed',
      'delivered',
    };
    return pastPickup.contains(currentOrder.rawStatus.toLowerCase()) ||
            currentOrder.status == OrderStatus.delivered
        ? _RoutePhase.toDrop
        : _RoutePhase.toPickup;
  }

  LatLng? _driverPosition(FindingDriverProvider socket) {
    final latitude = socket.driverLatitude;
    final longitude = socket.driverLongitude;
    return latitude == null || longitude == null
        ? null
        : LatLng(latitude, longitude);
  }

  /// Pickup → stops → drop, or null until both ends are known.
  List<LatLng>? _tripWaypoints(
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) {
    final pickup = _routePickup(currentOrder, socket);
    final drop = _routeDrop(currentOrder, socket);
    if (pickup == null || drop == null) return null;
    return [pickup, ..._stopPositions(socket), drop];
  }

  /// Driver → pickup before pickup, driver → drop after pickup; null until
  /// the driver's live location and that destination are known.
  List<LatLng>? _driverLegWaypoints(
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) {
    final driver = _driverPosition(socket);
    final target = _routePhase(currentOrder, socket) == _RoutePhase.toPickup
        ? _routePickup(currentOrder, socket)
        : _nextDestination(currentOrder, socket);
    if (driver == null || target == null) return null;
    return [driver, target];
  }

  /// After pickup: the active stop, then the drop once every stop is done.
  LatLng? _nextDestination(
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) {
    final index = socket.activeStopIndex;
    if (index != null) {
      final stop = socket.routeStops[index];
      return LatLng(stop.lat, stop.lng);
    }
    return _routeDrop(currentOrder, socket);
  }

  /// Draws any stop pin not made yet (number × state) off the build path.
  void _ensureStopIcons(FindingDriverProvider socket) {
    for (var i = 0; i < socket.routeStops.length; i++) {
      final state = socket.stopStateAt(i);
      final key = '${i + 1}-${state.name}';
      if (!_stopIconsRequested.add(key)) continue;
      StopMarkerIcons.create(i + 1, state).then((icon) {
        if (mounted && icon != null) setState(() => _stopIcons[key] = icon);
      });
    }
  }

  static String _keyFor(List<LatLng> points) => points
      .map(
        (p) =>
            '${p.latitude.toStringAsFixed(6)},'
            '${p.longitude.toStringAsFixed(6)}',
      )
      .join('|');

  /// Requests the trip route when its ends change, and the driver leg when
  /// it first appears, disappears, or the driver moved far enough.
  void _reloadRouteIfEndpointsChanged(
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) {
    final trip = _tripWaypoints(currentOrder, socket);
    final tripNeeded =
        trip != null && (_keyFor(trip) != _tripRouteKey || _tripRouteRetryDue);
    final leg = _driverLegWaypoints(currentOrder, socket);
    var legNeeded = false;
    if (leg == null) {
      legNeeded = _driverLegPoints.isNotEmpty; // clear it
    } else if (_driverLegOrigin == null ||
        _driverLegTarget?.latitude != leg.last.latitude ||
        _driverLegTarget?.longitude != leg.last.longitude) {
      // First line, or the ride moved on (pickup done): route to the new end.
      legNeeded = true;
    } else if (_driverLegPoints.isEmpty) {
      // Last request returned no road: retry at most every 30 s.
      final requestedAt = _driverLegRequestedAt;
      legNeeded =
          requestedAt == null ||
          DateTime.now().difference(requestedAt) >= _routeRetryInterval;
    } else {
      final requestedAt = _driverLegRequestedAt;
      final since = requestedAt == null
          ? Duration.zero
          : DateTime.now().difference(requestedAt);
      final moved =
          Geolocator.distanceBetween(
            _driverLegOrigin!.latitude,
            _driverLegOrigin!.longitude,
            leg.first.latitude,
            leg.first.longitude,
          ) >=
          _rerouteDistanceMeters;
      // Left the suggested road: route again from where the driver is.
      final offRoute =
          _driverLegPoints.length > 1 &&
          DriverMotion.distanceMeters(
                leg.first,
                DriverMotion.snapToRoute(
                  leg.first,
                  _driverLegPoints,
                  maxMeters: double.infinity,
                ),
              ) >
              _offRouteMeters;
      legNeeded =
          requestedAt != null &&
          ((moved && since >= _rerouteInterval) ||
              (offRoute && since >= _offRouteInterval));
    }
    if (!tripNeeded && !legNeeded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (tripNeeded) unawaited(_loadTripRoute());
      if (legNeeded) unawaited(_loadDriverLeg());
    });
  }

  Future<void> _loadRoutes() =>
      Future.wait([_loadTripRoute(), _loadDriverLeg()]);

  /// Google road route pickup → stops → drop. Never a straight line: until
  /// (or if) Google returns a road, no line is shown.
  Future<void> _loadTripRoute() async {
    if (!mounted) return;
    final currentOrder = _currentOrder();
    final socket = context.read<FindingDriverProvider>();
    final waypoints = _tripWaypoints(currentOrder, socket);
    if (waypoints == null) return;
    final key = _keyFor(waypoints);
    if (key == _tripRouteKey && !_tripRouteRetryDue) return;
    _tripRouteKey = key;
    _tripRouteFailedAt = null;
    final requestId = ++_tripRouteRequestId;
    final result = await _routesService.routeDetailsThrough(points: waypoints);
    if (!mounted || requestId != _tripRouteRequestId) return;
    if (result == null || result.points.length < 2) {
      _tripRouteFailedAt = DateTime.now(); // retried after 30 s
      setState(() {}); // debug chip shows the reason
      return;
    }
    setState(() {
      _tripRoutePoints = result.points;
      _tripDistanceKm = result.distanceKm;
      _tripDuration = result.duration;
    });
    // Once the driver has the goods the badges follow the trip route; until
    // the driver's location is known they show the whole trip.
    if (_routePhase(currentOrder, socket) == _RoutePhase.toDrop) {
      if (_driverPosition(socket) == null) {
        socket.updateRouteMetrics(
          distanceKm: result.distanceKm,
          duration: result.duration,
        );
      } else {
        _updateRemaining(socket);
      }
    }
    await _fitRoute(const []);
  }

  /// Google road route driver → pickup (before pickup only).
  Future<void> _loadDriverLeg() async {
    if (!mounted) return;
    final socket = context.read<FindingDriverProvider>();
    final waypoints = _driverLegWaypoints(_currentOrder(), socket);
    if (waypoints == null) {
      if (_driverLegPoints.isNotEmpty) {
        setState(() => _driverLegPoints = const []);
      }
      _driverLegOrigin = null;
      _driverLegTarget = null;
      return;
    }
    final target = waypoints.last;
    final newTarget =
        _driverLegTarget?.latitude != target.latitude ||
        _driverLegTarget?.longitude != target.longitude;
    // The old line led to the previous stop (the pickup): drop it at once.
    if (newTarget && _driverLegPoints.isNotEmpty) {
      setState(() => _driverLegPoints = const []);
    }
    final firstLeg = _driverLegPoints.isEmpty;
    _driverLegTarget = target;
    _driverLegOrigin = waypoints.first;
    _driverLegRequestedAt = DateTime.now();
    final requestId = ++_driverLegRequestId;
    final result = await _routesService.routeDetailsThrough(points: waypoints);
    if (!mounted || requestId != _driverLegRequestId) return;
    if (result == null || result.points.length < 2) {
      setState(() {}); // keep the old leg; retried after 30 s
      return;
    }
    setState(() {
      _driverLegPoints = result.points;
      _driverLegDuration = result.duration;
    });
    _updateRemaining(socket);
    if (firstLeg) await _fitRoute(const []);
  }

  /// Fits the camera to both routes, the driver and [extra] points.
  Future<void> _fitRoute(List<LatLng> extra) async {
    final controller = _mapController;
    final driver = mounted
        ? _driverPosition(context.read<FindingDriverProvider>())
        : null;
    // The live line from the driver; the planned trip road only until then.
    final points = [
      ...(_driverLegPoints.length > 1 ? _driverLegPoints : _tripRoutePoints),
      ?driver,
      ...extra,
    ];
    if (controller == null || points.isEmpty) return;
    var minLat = points.first.latitude;
    var maxLat = points.first.latitude;
    var minLng = points.first.longitude;
    var maxLng = points.first.longitude;
    for (final point in points.skip(1)) {
      minLat = point.latitude < minLat ? point.latitude : minLat;
      maxLat = point.latitude > maxLat ? point.latitude : maxLat;
      minLng = point.longitude < minLng ? point.longitude : minLng;
      maxLng = point.longitude > maxLng ? point.longitude : maxLng;
    }
    if (minLat == maxLat && minLng == maxLng) {
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(points.first, 15),
      );
      return;
    }
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLng),
          northeast: LatLng(maxLat, maxLng),
        ),
        48,
      ),
    );
  }

  String _statusLabel(
    FindingDriverProvider socket,
    ShipmentOrder currentOrder,
  ) {
    if (socket.bookingStage != CustomerBookingStage.idle) {
      return socket.statusLabel;
    }
    final status = currentOrder.rawStatus;
    if (status.contains('cancel')) return 'Booking cancelled';
    if (status.contains('deliver') || status.contains('complete')) {
      return 'Shipment delivered';
    }
    if (status.contains('assign')) return 'Driver assigned';
    if (status.contains('book') || status.contains('search')) {
      return 'Finding driver';
    }
    return 'Shipment in transit';
  }

  /// A short status for the chip next to the order ID ("In Transit",
  /// "At Drop"); the full sentence is shown after it as a message.
  String _statusChipLabel(
    FindingDriverProvider socket,
    ShipmentOrder currentOrder,
  ) {
    final status =
        (socket.bookingStage != CustomerBookingStage.idle
                ? socket.bookingStatus
                : null)
            ?.toLowerCase() ??
        currentOrder.rawStatus.toLowerCase();
    final key = switch (status) {
      'cancelled' || 'canceled' => 'live_status_cancelled',
      'delivered' || 'completed' => 'status_delivered',
      'arrived_at_drop' ||
      'at_drop' ||
      'reached_destination' => 'live_status_at_drop',
      'unloading' => 'live_status_unloading',
      'picked_up' || 'in_transit' || 'at_stop' => 'status_transit',
      'arrived' || 'at_pickup' => 'live_status_at_pickup',
      'loading' => 'live_status_loading',
      'driver_arriving' || 'arriving_pickup' => 'live_status_arriving',
      'assigned' || 'driver_assigned' => 'status_assigned',
      'booked' ||
      'queued' ||
      'scheduled' ||
      'searching_driver' => 'status_booked',
      _ =>
        socket.bookingStage == CustomerBookingStage.inTransit
            ? 'status_transit'
            : 'status_assigned',
    };
    return key.tr();
  }

  /// The driver's phone has not reported for half an hour, so the distance
  /// and ETA worked out from its last place are no longer true.
  bool _isLocationOutdated(FindingDriverProvider socket) {
    final at = socket.driverLocationUpdatedAt;
    return at != null &&
        DateTime.now().difference(at) > const Duration(minutes: 30);
  }

  String _distanceLabel(
    BuildContext context,
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) {
    if (_isLocationOutdated(socket)) return '--';
    if (socket.distanceLeft != '--') {
      return socket.distanceLeft.localizeDigits(context);
    }
    final distance = currentOrder.distanceLeft;
    return distance == null ? '--' : '$distance KM'.localizeDigits(context);
  }

  /// The whole trip (pickup → stops → drop) while the driver's location is
  /// unknown, so the distance badge is not empty.
  double? _totalDistanceKm(FindingDriverProvider socket) {
    if (_driverPosition(socket) != null) return null;
    final booked = socket.trackingRoute?.estimatedDistanceKm;
    return _tripDistanceKm ?? (booked != null && booked > 0 ? booked : null);
  }

  /// Back from the app bar or the Android system back button. Live Tracking
  /// always handles back itself, so Android never closes the app here:
  /// * a caller-supplied [LiveTrackingScreen.onBack] wins (Office, Home);
  /// * opened from My Orders / Home Active Orders (an [order] was passed and
  ///   there is a page behind) → back to that list;
  /// * reached from the booking flow after a driver accepted → Home, not the
  ///   already-booked Vehicle Selection / Finding Driver pages.
  void _handleBack() {
    final onBack = widget.onBack;
    if (onBack != null) {
      onBack();
      return;
    }
    final navigator = Navigator.of(context);
    if (widget.order != null && navigator.canPop()) {
      navigator.pop();
      return;
    }
    DashboardNavigation.returnToHome(context);
  }

  @override
  Widget build(BuildContext context) {
    // Read the active in-transit order from your provider context
    final customerSocket = context.watch<FindingDriverProvider>();
    final activeOrder = _currentOrder();
    final cancelled = _isCancelled(customerSocket, activeOrder);
    final toPickup =
        !cancelled &&
        _routePhase(activeOrder, customerSocket) == _RoutePhase.toPickup;
    final identity = _orderIdentity(customerSocket, activeOrder);
    final orderLabel = identity.orderLabel.isNotEmpty
        ? identity.orderLabel
        : identity.tripId?.toString() ?? '';

    return PopScope(
      key: const ValueKey('live-tracking-back-handler'),
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: colorbackground,
        appBar: CommonAppBar(
          title: toPickup && orderLabel.isNotEmpty
              ? 'trip_title'.tr(args: [orderLabel])
              : 'live_tracking_title',
          subtitle: toPickup
              ? null
              : _isPlainTransit(customerSocket, activeOrder)
              ? 'finding_driver_subtitle'
              : _statusLabel(customerSocket, activeOrder),
          onBack: _handleBack,
          actionWidget: cancelled
              ? null
              : toPickup
              ? CommonAppBarButton.iconData(
                  key: const ValueKey('live-tracking-share'),
                  iconData: Icons.share_outlined,
                  tooltip: 'action_share_title'.tr(),
                  onTap: () => _shareTracking(customerSocket, activeOrder),
                )
              : MovezoMoreButton(
                  key: const ValueKey('live-tracking-menu'),
                  items: () => _menuItems(customerSocket, activeOrder),
                ),
        ),
        bottomNavigationBar: toPickup && customerSocket.canCancel
            ? TripBottomBar(
                child: TripGradientButton(
                  key: const ValueKey('live-tracking-cancel'),
                  label: 'cancel_trip'.tr(),
                  onPressed: () =>
                      cancelBookingFromMenu(context, searching: false),
                ),
              )
            : null,
        body: cancelled
            ? _buildCancelled(customerSocket, activeOrder)
            : SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  MovezoLayout.pageHorizontalPadding,
                  6,
                  MovezoLayout.pageHorizontalPadding,
                  24,
                ),
                child: Column(
                  children: [
                    _buildMapContainer(context, activeOrder, customerSocket),
                    const SizedBox(height: 12),
                    if (_arrivedSeenAt != null) ...[
                      DriverArrivalBanner(
                        arrivedAt: _arrivedSeenAt!,
                        freeWait: _freeWait(customerSocket, activeOrder),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (toPickup)
                      ..._buildToPickup(customerSocket, activeOrder)
                    else ...[
                      _buildTrackingDetailsCard(
                        context,
                        activeOrder,
                        customerSocket,
                      ),
                      const SizedBox(height: 10),
                      _buildBottomActionGrid(
                        context,
                        customerSocket,
                        activeOrder.tripId,
                        arrived: _hasArrivedAtDrop(customerSocket, activeOrder),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  /// The menu after pickup (Figma iPhone 17 - 168). Share and SOS are tiles
  /// on the screen, so they are not repeated here.
  List<MovezoMenuItem> _menuItems(
    FindingDriverProvider socket,
    ShipmentOrder order,
  ) => [
    MovezoMenuItem(
      key: const ValueKey('live-tracking-menu-details'),
      label: 'order_details_heading'.tr(),
      onTap: () => _openOrderDetails(socket, order),
    ),
    if (_canChangeDrop(socket))
      MovezoMenuItem(
        key: const ValueKey('live-tracking-menu-drop'),
        label: 'menu_change_drop'.tr(),
        onTap: () => _changeDrop(socket, order),
      ),
    MovezoMenuItem(
      key: const ValueKey('live-tracking-menu-help'),
      label: 'help_support'.tr(),
      onTap: () => showShipmentHelpSheet(
        context,
        tripId: _orderIdentity(socket, order).tripId,
      ),
    ),
    if (socket.canCancel)
      MovezoMenuItem(
        key: const ValueKey('live-tracking-menu-cancel'),
        label: 'menu_cancel_shipment'.tr(),
        destructive: true,
        onTap: () => cancelBookingFromMenu(context, searching: false),
      ),
  ];

  /// A matched instant order is edited only when the server offers it; Home
  /// Shifting moves have their own endpoint.
  bool _canChangeDrop(FindingDriverProvider socket) =>
      (socket.canChangeDrop && socket.shiftingBookingId != null) ||
      socket.canChangeDestination;

  void _changeDrop(FindingDriverProvider socket, ShipmentOrder order) {
    final total = _details(socket, order).total;
    unawaited(
      changeDropFromMenu(
        context,
        currentFare: total == null ? null : tripMoney(total),
      ),
    );
  }

  void _say(String key) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(key.tr()), behavior: SnackBarBehavior.floating),
    );

  /// In transit with nothing more to say than that.
  bool _isPlainTransit(FindingDriverProvider socket, ShipmentOrder order) =>
      _statusChipLabel(socket, order) == 'status_transit'.tr();

  /// Everything known about the trip on screen: the trip API's values, then
  /// what was kept from the booking.
  OrderDetails _details(FindingDriverProvider socket, ShipmentOrder order) {
    final identity = _orderIdentity(socket, order);
    final loaded = _tripDetails;
    final live = _showsLiveBooking(socket) || socket.tripId == identity.tripId;
    return OrderDetails.from(
      orderLabel: identity.orderLabel,
      statusLabel: _statusLabel(socket, order),
      trip: loaded != null && loaded['id']?.toString() == '${identity.tripId}'
          ? loaded
          : identity.isSameTrip && order.raw.isNotEmpty
          ? order.raw
          : null,
      estimate: live ? socket.estimate : null,
      assignedDriver: live ? socket.assignedDriver : null,
      assignedVehicle: live ? socket.assignedVehicle : null,
      bookingVehicleClass: live ? socket.bookingVehicleClass : null,
      bookingVehicleName: live ? socket.bookingVehicleName : null,
      bookingSenderName: live ? socket.bookingSenderName : null,
      bookingSenderPhone: live ? socket.bookingSenderPhone : null,
      bookingReceiverName: live ? socket.bookingReceiverName : null,
      bookingReceiverPhone: live ? socket.bookingReceiverPhone : null,
      bookingStops: live ? socket.bookingStops : const [],
      booked: _booked,
    );
  }

  /// The pencils of the route before pickup. The drop changes when the server
  /// allows it; otherwise they say why the place cannot be changed any more.
  List<TripPoint> _tripPoints(
    FindingDriverProvider socket,
    ShipmentOrder order,
    OrderDetails details, {
    bool editable = false,
  }) {
    final profile = orderProfile(context);
    final stops = socket.routeStops.isNotEmpty
        ? [for (final stop in socket.routeStops) stop.address]
        : details.stopAddresses;
    return [
      TripPoint(
        kind: TripPointKind.pickup,
        contact:
            tripContact(details.senderName, details.senderPhone) ??
            tripContact(profile?.fullName, profile?.phone),
        address: socket.pickupAddress ?? order.pickupLocationKey.tr(),
        onEdit: editable ? () => _say('change_location_after_match') : null,
        editKey: const ValueKey('live-tracking-edit-pickup'),
        editTooltip: 'menu_change_pickup'.tr(),
      ),
      for (final (index, address) in stops.indexed)
        TripPoint(
          kind: TripPointKind.stop,
          label: '${'stop'.tr()} ${index + 1}',
          contact: switch (details.stopContacts.elementAtOrNull(index)) {
            final contact? => tripContact(contact.name, contact.phone),
            null => null,
          },
          address: address,
        ),
      TripPoint(
        kind: TripPointKind.drop,
        contact: tripContact(details.receiverName, details.receiverPhone),
        address: socket.dropAddress ?? order.dropoffLocationKey.tr(),
        onEdit: editable
            ? () => _canChangeDrop(socket)
                  ? _changeDrop(socket, order)
                  : _say('change_location_after_match')
            : null,
        editKey: const ValueKey('live-tracking-edit-drop'),
        editTooltip: 'menu_change_drop'.tr(),
      ),
    ];
  }

  /// The trip until the goods are picked up (Figma iPhone 17 - 173): the
  /// driver on the way, the route, the fare, the consignment note and help.
  List<Widget> _buildToPickup(
    FindingDriverProvider socket,
    ShipmentOrder order,
  ) {
    final details = _details(socket, order);
    final points = _tripPoints(socket, order, details, editable: true);
    // Read here, not in the tap: it listens to the profile.
    final sheetPoints = _tripPoints(socket, order, details);
    final total = details.total;
    return [
      _buildArrivingDriverCard(socket, order),
      const SizedBox(height: 12),
      TripCard(
        key: const ValueKey('live-tracking-route'),
        padding: const EdgeInsets.fromLTRB(13, 13, 14, 8),
        child: Column(
          children: [
            TripRoute(
              points: points,
              addressKey: const ValueKey('live-tracking-route-address'),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: TripLinkButton(
                    key: const ValueKey('live-tracking-add-stops'),
                    icon: Icons.add_circle_outline,
                    label: 'trip_add_stops'.tr(),
                    onTap: () => _say('trip_add_stops_after_match'),
                  ),
                ),
                Container(
                  width: 1.5,
                  height: 16,
                  margin: EdgeInsets.symmetric(
                    horizontal: MediaQuery.sizeOf(context).width < 380 ? 2 : 14,
                  ),
                  color: const Color(0xFFD0D0D0),
                ),
                Flexible(
                  child: TripLinkButton(
                    key: const ValueKey('live-tracking-view-details'),
                    icon: Icons.format_list_bulleted_rounded,
                    label: 'view_details'.tr(),
                    onTap: () => showTripDetailsSheet(
                      context,
                      vehicleClass: _vehicleClass(socket, order),
                      points: sheetPoints,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      if (total != null) ...[
        const SizedBox(height: 12),
        TripPaymentCard(
          key: const ValueKey('live-tracking-payment'),
          fare: tripMoney(total),
          breakupKey: const ValueKey('live-tracking-view-breakup'),
          onViewBreakup: () {
            final quoted = details.estimateFare;
            // The trip's own fare rows win; they are on Order Details.
            if (details.apiFare.hasAny || quoted == null) {
              _openOrderDetails(socket, order);
            } else {
              showFareSummary(context, quoted);
            }
          },
        ),
      ],
      const SizedBox(height: 12),
      TripNoteCard(
        isBusy: _isMakingNote,
        onTap: () => _downloadConsignmentNote(socket, order),
      ),
      const SizedBox(height: 12),
      TripSupportCard(
        linkKey: const ValueKey('live-tracking-contact-support'),
        onTap: () => showShipmentHelpSheet(
          context,
          tripId: _orderIdentity(socket, order).tripId,
        ),
      ),
    ];
  }

  bool _isMakingNote = false;

  Future<void> _downloadConsignmentNote(
    FindingDriverProvider socket,
    ShipmentOrder order,
  ) async {
    if (_isMakingNote) return;
    setState(() => _isMakingNote = true);
    final details = _details(socket, order);
    final profile = orderProfileOf(context);
    try {
      await downloadConsignmentNote(
        context,
        ConsignmentNote.from(
          details,
          registration: _plate(socket, order),
          fallbackSenderName: profile?.fullName,
          fallbackSenderPhone: profile?.phone,
          bookedAt: order.time,
        ),
      );
    } catch (_) {
      if (mounted) _say('consignment_failed');
    } finally {
      if (mounted) setState(() => _isMakingNote = false);
    }
  }

  String? _plate(FindingDriverProvider socket, ShipmentOrder order) {
    final tripId = socket.tripId ?? order.tripId;
    return vehicleNumberFrom(socket.assignedVehicle, order.raw) ??
        (_tripDetailsRequestedFor == tripId ||
                _tripDetails?['id']?.toString() == '$tripId'
            ? vehicleNumberFrom(null, _tripDetails)
            : null);
  }

  /// What the driver is doing, over the vehicle with its number plate, the
  /// driver's name and Call.
  Widget _buildArrivingDriverCard(
    FindingDriverProvider socket,
    ShipmentOrder order,
  ) {
    final vehicleClass = _vehicleClass(socket, order);
    final vehicle = tripVehicleName(vehicleClass);
    final plate = _plate(socket, order);
    final name = _driverDisplayName(socket.assignedDriver, order);
    final status =
        (socket.bookingStage == CustomerBookingStage.idle
                ? order.rawStatus
                : socket.bookingStatus ?? order.rawStatus)
            .toLowerCase();
    final hasDriver =
        order.hasDriver ||
        socket.assignedDriver != null ||
        _tripDetails?['driver'] is Map;
    final statusKey = !hasDriver
        ? 'order_driver_not_assigned'
        : _arrivedSeenAt != null || status == 'at_pickup'
        ? 'trip_driver_at_pickup'
        : status == 'loading'
        ? 'trip_driver_loading'
        : 'trip_driver_to_pickup';
    return Container(
      key: const ValueKey('live-tracking-driver'),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF4EB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: const BoxDecoration(
                    color: tripPickupColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    statusKey.tr(),
                    key: const ValueKey('live-tracking-driver-status'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tripText(12.5, color: tripPickupColor),
                  ),
                ),
              ],
            ),
          ),
          TripCard(
            padding: const EdgeInsets.fromLTRB(18, 9, 14, 9),
            child: Row(
              children: [
                SizedBox(
                  width: 60,
                  height: 48,
                  child: TripVehicleImage(vehicleClass: vehicleClass),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (plate != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF0FE),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            plate.localizeDigits(context),
                            key: const ValueKey('live-tracking-plate'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tripText(11, weight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        [
                          if (vehicle.isNotEmpty)
                            vehicle.localizeDigits(context),
                          if (hasDriver) name,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tripText(11.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                TripSquareButton(
                  key: const ValueKey('live-tracking-call-driver'),
                  tooltip: 'trip_call_driver'.tr(),
                  onTap: () => callTripDriver(
                    context,
                    driverPhoneFrom(socket.assignedDriver, order.raw),
                  ),
                  child: const Icon(
                    Icons.phone_outlined,
                    size: 16,
                    color: tripMutedColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Map Framework Component with Overlay Badges
  Widget _buildMapContainer(
    BuildContext context,
    ShipmentOrder order,
    FindingDriverProvider customerSocket,
  ) {
    final liveLatitude = customerSocket.driverLatitude;
    final liveLongitude = customerSocket.driverLongitude;
    final livePosition = liveLatitude != null && liveLongitude != null
        ? LatLng(liveLatitude, liveLongitude)
        : null;
    final pickupPosition = _pickupPosition(order, customerSocket);
    final dropPosition = _dropPosition(order, customerSocket);
    final stops = customerSocket.routeStops;
    final stopPositions = _stopPositions(customerSocket);
    // The pickup, stops and drop pins are always on the map; the live road
    // runs driver → pickup before pickup and driver → drop after it.
    final toDrop = _routePhase(order, customerSocket) == _RoutePhase.toDrop;
    _reloadRouteIfEndpointsChanged(order, customerSocket);
    _ensureStopIcons(customerSocket);
    _ensureDriverPin(customerSocket, order);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        // 477 of the design's 874 pt, so it scales with the phone.
        height: (MediaQuery.sizeOf(context).height * 0.545).clamp(280.0, 520.0),
        width: double.infinity,
        child: Stack(
          children: [
            ValueListenableBuilder<LatLng?>(
              valueListenable: _driverShown,
              builder: (context, value, child) => GoogleMap(
                onMapCreated: (controller) {
                  _mapController = controller;
                  // Pickup, stops, drop and the driver until the roads load.
                  unawaited(
                    _fitRoute([pickupPosition, ...stopPositions, dropPosition]),
                  );
                },
                initialCameraPosition: CameraPosition(
                  target: livePosition ?? pickupPosition,
                  zoom: 14,
                ),
                mapType: MapType.normal,
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                compassEnabled: false,
                trafficEnabled: false,
                markers: {
                  Marker(
                    markerId: const MarkerId("pickup"),
                    position: pickupPosition,
                    infoWindow: InfoWindow(title: 'recent_pickup'.tr()),
                    anchor: _pickupPin?.anchor ?? const Offset(0.5, 1),
                    icon:
                        _pickupPin?.icon ??
                        BitmapDescriptor.defaultMarkerWithHue(
                          BitmapDescriptor.hueGreen,
                        ),
                  ),
                  for (final (index, stop) in stops.indexed)
                    Marker(
                      markerId: MarkerId('stop-$index'),
                      position: stopPositions[index],
                      infoWindow: InfoWindow(
                        title: '${'stop'.tr()} ${index + 1}',
                        snippet: stop.address,
                      ),
                      zIndexInt:
                          customerSocket.stopStateAt(index) == StopState.active
                          ? 1
                          : 0,
                      icon:
                          _stopIcons['${index + 1}-'
                              '${customerSocket.stopStateAt(index).name}'] ??
                          BitmapDescriptor.defaultMarkerWithHue(
                            switch (customerSocket.stopStateAt(index)) {
                              StopState.completed => BitmapDescriptor.hueGreen,
                              StopState.active => BitmapDescriptor.hueAzure,
                              StopState.upcoming => BitmapDescriptor.hueViolet,
                            },
                          ),
                    ),
                  if (livePosition != null)
                    Marker(
                      markerId: const MarkerId('driver'),
                      position: _driverShown.value ?? livePosition,
                      anchor: _driverPin?.anchor ?? const Offset(0.5, 1),
                      zIndexInt: 2,
                      infoWindow: InfoWindow(title: 'driver_label'.tr()),
                      icon:
                          _driverPin?.icon ??
                          BitmapDescriptor.defaultMarkerWithHue(
                            BitmapDescriptor.hueAzure,
                          ),
                    ),
                  Marker(
                    markerId: const MarkerId("drop"),
                    position: dropPosition,
                    infoWindow: InfoWindow(title: 'recent_drop'.tr()),
                    anchor: _dropPin?.anchor ?? const Offset(0.5, 1),
                    icon:
                        _dropPin?.icon ??
                        BitmapDescriptor.defaultMarkerWithHue(
                          BitmapDescriptor.hueRed,
                        ),
                  ),
                },
                polylines: {
                  // The live road from the driver to where they are headed
                  // (the pickup, then the drop), re-drawn as they move.
                  if (_driverLegPoints.length > 1)
                    Polyline(
                      polylineId: const PolylineId('driver-leg'),
                      points: _driverLegPoints,
                      width: 5,
                      color: const Color(0xFF1648FF),
                      geodesic: false,
                      startCap: Cap.roundCap,
                      endCap: Cap.roundCap,
                      jointType: JointType.round,
                      zIndex: 2,
                    )
                  // After pickup, until the driver's line is known: the
                  // planned road to the drop.
                  else if (toDrop && _tripRoutePoints.length > 1)
                    Polyline(
                      polylineId: const PolylineId('route'),
                      points: _tripRoutePoints,
                      width: 5,
                      color: const Color(0xFF1648FF),
                      geodesic: false,
                      startCap: Cap.roundCap,
                      endCap: Cap.roundCap,
                      jointType: JointType.round,
                      zIndex: 1,
                    ),
                },
              ),
            ),

            // Driver location status: waiting for the first ping, or how old
            // the last one is when the driver app has gone quiet.
            Positioned(
              top: 84,
              left: 0,
              right: 0,
              child: Center(
                child: _DriverLocationChip(
                  phaseActive:
                      const {
                        CustomerBookingStage.assigned,
                        CustomerBookingStage.inTransit,
                      }.contains(customerSocket.bookingStage) ||
                      order.status == OrderStatus.inTransit,
                  hasPosition: livePosition != null,
                  updatedAt: customerSocket.driverLocationUpdatedAt,
                ),
              ),
            ),

            // Debug builds: why Google returned no road (e.g. API key 403).
            if (kDebugMode &&
                _tripRoutePoints.isEmpty &&
                _routesService.lastError != null)
              Positioned(
                left: 10,
                right: 10,
                bottom: 80,
                child: Container(
                  key: const ValueKey('live-tracking-route-error'),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _routesService.lastError!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: Fonts.sizeRegular,
                    ),
                  ),
                ),
              ),

            if (customerSocket.bookingStage !=
                CustomerBookingStage.delivered) ...[
              Positioned(
                top: 10,
                left: 10,
                child: TripMapBadge(
                  title: 'distance_label'.tr(),
                  value: switch (_totalDistanceKm(customerSocket)) {
                    final total? => FindingDriverProvider.formatDistance(total),
                    null => _distanceLabel(context, order, customerSocket),
                  },
                  // The whole trip until the driver's location is known.
                  note:
                      (_totalDistanceKm(customerSocket) == null
                              ? 'left_label'
                              : 'total_label')
                          .tr(),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: TripMapBadge(
                  title: 'trip_eta'.tr(),
                  value: _isLocationOutdated(customerSocket)
                      ? '--'
                      : EtaFormat.clock(customerSocket.etaTime) ??
                            EtaFormat.clock(order.eta) ??
                            customerSocket.etaApprox ??
                            EtaFormat.arrivalText(order.eta),
                  note: _isLocationOutdated(customerSocket)
                      ? ''
                      : customerSocket.timeLeft != '--'
                      ? customerSocket.timeLeft
                      : order.timeLeft ?? '',
                  alignEnd: true,
                ),
              ),
            ],

            // OTP badge: the pickup OTP until pickup, then the drop OTP the
            // customer / receiver gives the driver at drop. On the right:
            // the Google logo is at the left.
            if (customerSocket.bookingStage != CustomerBookingStage.delivered)
              Positioned(
                bottom: 10,
                right: 10,
                child: _buildOtpBadge(context, order, customerSocket),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOtpBadge(
    BuildContext context,
    ShipmentOrder order,
    FindingDriverProvider socket,
  ) {
    final orders = context.watch<OrdersProvider>();
    final tripId = _activeTripId(socket);
    final atDrop = _routePhase(order, socket) == _RoutePhase.toDrop;
    final String value;
    final VoidCallback? onTap;
    // Intermediate stops have no OTP: after pickup, nothing is shown until
    // they are all done.
    if (atDrop && socket.hasPendingStops) return const SizedBox.shrink();
    if (atDrop) {
      value = socket.deliveryOtpForTrip(tripId) ?? '-----';
      onTap = _pollTrip;
    } else {
      // Same choice as Home (socket or API code, whichever is newer).
      value = orders.isGeneratingPickupOtp
          ? '•••••'
          : pickupOtpFor(tripId, socket: socket, orders: orders) ?? '-----';
      onTap = orders.isGeneratingPickupOtp ? null : _loadPickupOtp;
    }
    return GestureDetector(
      key: ValueKey(
        atDrop ? 'live-tracking-drop-otp' : 'live-tracking-pickup-otp',
      ),
      onTap: onTap,
      child: TripMapBadge(
        title: (atDrop ? 'trip_drop_otp' : 'trip_pickup_otp').tr(),
        value: value,
        alignEnd: true,
      ),
    );
  }

  /// The driver's name from the first place that has one: the live driver,
  /// the trip details, the order, else "Driver #id" or just "Driver". It is
  /// never blank (it used to be empty when the socket sent an empty name).
  String _driverDisplayName(Map<String, dynamic>? driver, ShipmentOrder order) {
    String? text(Object? value) {
      final v = value?.toString().trim() ?? '';
      return v.isEmpty || v == 'null' ? null : v;
    }

    String? nameOf(Object? source) {
      if (source is! Map) return null;
      final full = text(source['fullName']) ?? text(source['name']);
      if (full != null) return full;
      final joined = [
        text(source['firstName']),
        text(source['lastName']),
      ].whereType<String>().join(' ');
      return joined.isEmpty ? null : joined;
    }

    final name =
        nameOf(driver) ??
        nameOf(_tripDetails?['driver']) ??
        nameOf(order.raw['driver']) ??
        text(order.driverName);
    if (name != null) return capitalizeName(name);
    final id = text(driver?['id']);
    return id == null ? 'driver_label'.tr() : 'Driver #$id';
  }

  /// [order], or the loaded trip while My Orders has not read it yet.
  ShipmentOrder _timedOrder(ShipmentOrder order) =>
      order.time == null && _tripDetails != null
      ? ShipmentOrder.fromJson(_tripDetails!)
      : order;

  /// The driver, the route with Call / Chat and the shipment, once the goods
  /// are picked up (Figma iPhone 17 - 168).
  Widget _buildTrackingDetailsCard(
    BuildContext context,
    ShipmentOrder order,
    FindingDriverProvider socket,
  ) {
    final driver = socket.assignedDriver;
    final details = _details(socket, order);
    final name = _driverDisplayName(driver, order);
    final plate = _plate(socket, order);
    final vehicleClass = _vehicleClass(socket, order);
    final vehicle = [
      ?plate,
      tripVehicleName(vehicleClass),
    ].where((part) => part.isNotEmpty).join(' • ');
    final rating = driver?['rating'] ?? driver?['averageRating'];
    final stops = socket.routeStops;
    final (:tripId, :orderLabel, isSameTrip: _) = _orderIdentity(socket, order);
    return TripCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TripDriverHeader(
            name: name,
            avatar:
                (driver?['profileImage'] ??
                        driver?['avatar'] ??
                        order.driverAvatar)
                    .toString(),
            rating: double.tryParse('${rating ?? ''}') ?? order.rating,
            trips: order.totalTrips,
            vehicle: vehicle.isEmpty ? order.vehicleInfoKey.tr() : vehicle,
            orderLabel: orderLabel,
            status: _statusChipLabel(socket, order),
          ),
          _buildStopProgressPanel(order, socket),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 11),
            child: Divider(height: 1, color: Color(0xFFEDEDED)),
          ),
          Row(
            key: const ValueKey('live-tracking-route-row'),
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildRouteNode(
                      RoutePointMarker.pickupColor,
                      first: true,
                      splitPlace(
                        socket.pickupAddress ?? order.pickupLocationKey.tr(),
                      ).$1,
                    ),
                    for (final (index, stop) in stops.indexed)
                      _buildRouteNode(
                        RoutePointMarker.stopColor,
                        marker: _StopBadge(
                          number: index + 1,
                          state: socket.stopStateAt(index),
                          size: 14,
                        ),
                        splitPlace(stop.address).$1,
                        dim: socket.stopStateAt(index) == StopState.upcoming,
                      ),
                    _buildRouteNode(
                      RoutePointMarker.dropColor,
                      last: true,
                      splitPlace(
                        socket.dropAddress ?? order.dropoffLocationKey.tr(),
                      ).$1,
                    ),
                    if (orderTimeLabel(_timedOrder(order)) case final time
                        when time.isNotEmpty)
                      Text(
                        time.localizeDigits(context),
                        style: tripText(10, color: tripMutedColor),
                      ),
                  ],
                ),
              ),
              // No call or chat once the shipment is delivered.
              if (socket.bookingStage != CustomerBookingStage.delivered) ...[
                const SizedBox(width: 10),
                TripContactButtons(
                  onCall: () => callTripDriver(
                    context,
                    driverPhoneFrom(driver, order.raw),
                  ),
                  onChat: () => chatWithTripDriver(
                    context,
                    tripId: tripId,
                    driverName: name,
                    orderLabel: orderLabel,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          TripSpecTiles(details: details, compact: true),
        ],
      ),
    );
  }

  /// Multi-stop trips only: overall progress, the next stop with its distance
  /// and ETA, and how many stops are done / left.
  Widget _buildStopProgressPanel(
    ShipmentOrder order,
    FindingDriverProvider socket,
  ) {
    final stops = socket.routeStops;
    if (stops.isEmpty ||
        socket.bookingStage == CustomerBookingStage.cancelled ||
        socket.bookingStage == CustomerBookingStage.delivered) {
      return const SizedBox.shrink();
    }
    final done = socket.completedStopCount;
    final activeIndex = socket.activeStopIndex;
    final pickedUp = _routePhase(order, socket) == _RoutePhase.toDrop;
    // Pickup, every stop and the drop count as milestones.
    final milestones = stops.length + 2;
    final progress = ((pickedUp ? 1 : 0) + (pickedUp ? done : 0)) / milestones;
    final toPickup = !pickedUp;
    final target = toPickup
        ? (socket.pickupAddress ?? order.pickupLocationKey.tr())
        : activeIndex != null
        ? stops[activeIndex].address
        : (socket.dropAddress ?? order.dropoffLocationKey.tr());
    final title = toPickup
        ? 'recent_pickup'.tr()
        : activeIndex != null
        ? '${'stop'.tr()} ${activeIndex + 1}'
        : 'final_destination'.tr();
    final driver = _driverPosition(socket);
    final left = driver == null
        ? null
        : DriverMotion.remaining(driver, _driverLegPoints);
    final distance = left == null
        ? null
        : left.meters >= 1000
        ? '${(left.meters / 1000).toStringAsFixed(1)} km'
        : '${left.meters.round()} m';
    final eta = left == null || _driverLegDuration == null
        ? null
        : EtaFormat.approxMinutes(
            (_driverLegDuration! * left.fraction).inMinutes,
          );
    final active = toPickup || activeIndex != null
        ? StopColors.active
        : const Color(0xFFEF4444);
    return Container(
      key: const ValueKey('live-tracking-stop-progress'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'trip_progress'.tr(),
                  style: const TextStyle(
                    fontSize: Fonts.sizeBold,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                key: const ValueKey('live-tracking-trip-progress-percent'),
                style: TextStyle(
                  fontSize: Fonts.sizeBold,
                  fontWeight: FontWeight.w700,
                  color: active,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation(StopColors.completed),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${'next_stop_label'.tr()}: $title',
            style: TextStyle(
              fontSize: Fonts.sizeRegular,
              fontWeight: FontWeight.w700,
              color: active,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            target,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: Fonts.sizeBold,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B),
            ),
          ),
          if (distance != null || eta != null) ...[
            const SizedBox(height: 4),
            Text(
              [?distance, ?eta].join(' · '),
              key: const ValueKey('live-tracking-next-stop-distance-eta'),
              style: const TextStyle(
                fontSize: Fonts.sizeRegular,
                color: Color(0xFF64748B),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < stops.length; i++) ...[
                _StopBadge(number: i + 1, state: socket.stopStateAt(i)),
                const SizedBox(width: 6),
              ],
              const Spacer(),
              Text(
                'stops_done_remaining'.tr(
                  namedArgs: {
                    'done': '$done',
                    'remaining': '${stops.length - done}',
                  },
                ),
                key: const ValueKey('live-tracking-stops-summary'),
                style: const TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Pickup / stop / drop marker + address on one line.
  Widget _buildRouteNode(
    Color color,
    String name, {
    Widget? marker,
    bool first = false,
    bool last = false,
    bool dim = false,
  }) => Padding(
    padding: EdgeInsets.only(bottom: last ? 4 : 0),
    child: RouteRailRow(
      color: color,
      marker: marker,
      lineHeight: Fonts.sizeBold * 1.3,
      first: first,
      last: last,
      child: Text(
        name,
        key: const ValueKey('live-tracking-route-address'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tripText(
          12,
          weight: FontWeight.w700,
          color: dim ? const Color(0xFF64748B) : tripTextColor,
        ),
      ),
    ),
  );

  /// Statuses from the driver marking arrival at the drop until the trip
  /// completes. Share Tracking and ePOD are not offered in them.
  static const _atDropStatuses = {
    'arrived_at_drop',
    'at_drop',
    'reached_destination',
    'unloading',
  };

  /// Uses the live socket status, else the order's own status when Live
  /// Tracking was opened from My Orders.
  bool _hasArrivedAtDrop(FindingDriverProvider socket, ShipmentOrder order) {
    final status =
        (_showsLiveBooking(socket) ? socket.bookingStatus : null) ??
        order.rawStatus;
    return _atDropStatuses.contains(status.toLowerCase());
  }

  /// Share Tracking and SOS; only SOS once the driver has arrived at the
  /// drop, and the proof of delivery in place of Share once delivered.
  Widget _buildBottomActionGrid(
    BuildContext context,
    FindingDriverProvider customerSocket,
    int? tripId, {
    bool arrived = false,
  }) {
    final delivered =
        customerSocket.bookingStage == CustomerBookingStage.delivered;
    return Row(
      key: arrived ? const ValueKey('live-tracking-actions-arrived') : null,
      children: [
        if (delivered) ...[
          Expanded(
            child: GestureDetector(
              onTap: _isCheckingEpod
                  ? null
                  : () => _openEpod(customerSocket.tripId ?? tripId),
              child: _buildActionGridItem(
                icon: CommonImages.epod,
                titleKey: "action_epod_title",
                subtitleKey: _isCheckingEpod
                    ? "epod_checking"
                    : "action_epod_sub",
                isLoading: _isCheckingEpod,
              ),
            ),
          ),
          const SizedBox(width: 10),
        ] else if (!arrived) ...[
          Expanded(
            child: GestureDetector(
              onTap: () => _shareTracking(customerSocket, _currentOrder()),
              child: _buildActionGridItem(
                icon: CommonImages.share,
                titleKey: "action_share_title",
                subtitleKey: "action_share_sub",
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(child: _buildSosTile(context, customerSocket, tripId)),
      ],
    );
  }

  Widget _buildSosTile(
    BuildContext context,
    FindingDriverProvider customerSocket,
    int? tripId,
  ) => GestureDetector(
    onTap: customerSocket.isSendingSos
        ? null
        : () => _sendSos(context, customerSocket, tripId),
    child: _buildActionGridItem(
      icon: CommonImages.sos,
      titleKey: "action_sos_title",
      subtitleKey: customerSocket.isSendingSos
          ? "action_sos_sending"
          : "action_sos_sub",
      isLoading: customerSocket.isSendingSos,
    ),
  );

  Widget _buildActionGridItem({
    required String icon,
    required String titleKey,
    required String subtitleKey,
    bool isLoading = false,
  }) {
    return TripCard(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      child: Column(
        children: [
          SizedBox.square(
            dimension: 36,
            child: isLoading
                ? const Padding(
                    padding: EdgeInsets.all(5),
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Image.asset(icon),
          ),
          const SizedBox(height: 8),
          Text(
            titleKey.tr(),
            style: tripText(12, weight: FontWeight.w700),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            subtitleKey.tr(),
            style: tripText(10.5, color: tripMutedColor),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Future<void> _sendSos(
    BuildContext context,
    FindingDriverProvider customerSocket,
    int? tripId,
  ) async {
    final category = await showSosConfirmSheet(context);
    if (category == null || !context.mounted) return;
    final sent = await customerSocket.sendSos(
      tripId: tripId,
      category: category,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'action_sos_success'.tr()
              : customerSocket.sosError ?? 'action_sos_failed'.tr(),
        ),
      ),
    );
  }

  /// Trip ID and customer-facing Order ID for the order on screen.
  ({int? tripId, String orderLabel, bool isSameTrip}) _orderIdentity(
    FindingDriverProvider customerSocket,
    ShipmentOrder order,
  ) {
    final tripId = customerSocket.tripId ?? order.tripId;
    final isSameTrip = tripId == null || order.tripId == tripId;
    var orderLabel = isSameTrip ? order.id : '';
    final details = _tripDetails;
    // The trip's own Order ID wins, then the live booking's.
    if (orderLabel.isEmpty &&
        details != null &&
        details['id']?.toString() == '$tripId') {
      orderLabel = ShipmentOrder.fromJson(details).id;
    }
    if (orderLabel.isEmpty && customerSocket.tripId == tripId) {
      orderLabel = customerSocket.orderLabel;
    }
    return (tripId: tripId, orderLabel: orderLabel, isSameTrip: isSameTrip);
  }

  void _openOrderDetails(
    FindingDriverProvider customerSocket,
    ShipmentOrder order,
  ) {
    final (:tripId, :orderLabel, :isSameTrip) = _orderIdentity(
      customerSocket,
      order,
    );
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailsScreen(
          orderLabel: orderLabel,
          statusLabel: _statusChipLabel(customerSocket, order),
          tripId: tripId,
          order: isSameTrip ? order : null,
          fromTracking: true,
        ),
      ),
    );
  }

  Future<void> _shareTracking(
    FindingDriverProvider customerSocket,
    ShipmentOrder order,
  ) async {
    if (_isSharing) return;
    _isSharing = true;
    try {
      final orders = context.read<OrdersProvider>();
      final (:tripId, :orderLabel, :isSameTrip) = _orderIdentity(
        customerSocket,
        order,
      );
      var link =
          (isSameTrip ? trackingLinkFrom(order.raw) : null) ??
          trackingLinkFrom(orders.selectedTripDetails);
      // A no-login link comes only from the trip payload.
      if (link == null && tripId != null) {
        link = trackingLinkFrom(await orders.fetchTripDetails(tripId));
      }
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          subject: 'action_share_title'.tr(),
          text: trackingShareText(orderLabel: orderLabel, link: link),
        ),
      );
    } finally {
      _isSharing = false;
    }
  }

  Future<void> _openEpod(int? tripId) async {
    if (tripId == null || _isCheckingEpod) {
      if (tripId == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('epod_trip_unavailable'.tr())));
      }
      return;
    }
    setState(() => _isCheckingEpod = true);
    final provider = EpodInvoiceProvider();
    final ready = await provider.load(tripId);
    final pending = provider.isPending;
    final error = provider.errorMessage;
    provider.dispose();
    if (!mounted) return;
    setState(() => _isCheckingEpod = false);
    if (!ready) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pending
                ? 'epod_not_submitted'.tr()
                : error ?? 'epod_load_failed'.tr(),
          ),
        ),
      );
      return;
    }
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (context) =>
            deliveryTarget ?? EpodInvoiceScreen(tripId: tripId),
      ),
    );
  }

  @override
  void dispose() {
    _shiftingRefreshTimer?.cancel();
    _tripPollTimer?.cancel();
    _paymentNavigationRetryTimer?.cancel();
    _customerSocket?.removeListener(_handleTripLifecycleChange);
    _customerSocket?.onRealtimeReconnected = null;
    _customerSocket?.releaseRoadMetrics();
    _tripRouteRequestId++;
    _driverLegRequestId++;
    _driverMotion.dispose();
    _driverShown.dispose();
    _mapController?.dispose();
    super.dispose();
  }
}

/// Which leg Live Tracking routes: driver → pickup, or pickup → drop.
enum _RoutePhase { toPickup, toDrop }

/// Small pill over the map about the driver's live location: "Waiting for
/// driver's live location" before the first ping, "Driver location updated
/// N min ago" when the last ping is older than 2 minutes, nothing when it is
/// fresh. Rebuilds itself every 30 s so the age stays current.
class _DriverLocationChip extends StatefulWidget {
  const _DriverLocationChip({
    required this.phaseActive,
    required this.hasPosition,
    required this.updatedAt,
  });

  final bool phaseActive;
  final bool hasPosition;
  final DateTime? updatedAt;

  @override
  State<_DriverLocationChip> createState() => _DriverLocationChipState();
}

class _DriverLocationChipState extends State<_DriverLocationChip> {
  static const _staleAfter = Duration(minutes: 2);
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.phaseActive) return const SizedBox.shrink();
    final String text;
    if (!widget.hasPosition) {
      text = 'driver_location_waiting'.tr();
    } else {
      final updatedAt = widget.updatedAt;
      final age = updatedAt == null
          ? Duration.zero
          : DateTime.now().difference(updatedAt);
      if (age < _staleAfter) return const SizedBox.shrink();
      final (key, count) = age.inHours < 1
          ? ('driver_location_stale', age.inMinutes)
          : age.inDays < 1
          ? ('driver_location_stale_hours', age.inHours)
          : ('driver_location_stale_days', age.inDays);
      text = key.tr(args: ['$count']).localizeDigits(context);
    }
    return Container(
      key: const ValueKey('live-tracking-driver-location-chip'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: Fonts.sizeRegular,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Numbered dot for a stop: completed green with a tick, active blue,
/// upcoming grey.
class _StopBadge extends StatelessWidget {
  const _StopBadge({required this.number, required this.state, this.size = 20});

  final int number;
  final StopState state;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('stop-badge-$number-${state.name}'),
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: StopColors.of(state),
      shape: BoxShape.circle,
    ),
    child: state == StopState.completed
        ? Icon(Icons.check, size: size * .65, color: Colors.white)
        : Text(
            '$number',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: Colors.white,
              fontSize: size * .55,
              height: 1,
              fontWeight: FontWeight.w700,
            ),
          ),
  );
}
