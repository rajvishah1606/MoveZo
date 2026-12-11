import '../../../core/widgets/movezo_info_button.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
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
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/constants/vehicle_policy.dart';
import '../../../core/services/google_routes_service.dart';
import '../../../core/utlis/eta_format.dart';
import '../../../core/utlis/localization_extension.dart'; // Adjust based on your path
import '../../../core/utils/image_url_resolver.dart';
import '../../../core/utils/name_format.dart';
import '../../../core/widgets/movezo_dashed_line.dart';
import '../../order/provider/orders_provider.dart';
import '../../dashboard/navigation/dashboard_navigation.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../chat/screens/customer_trip_chat_screen.dart';
import '../../payment/screens/customer_payment_screen.dart';
import '../provider/epod_invoice_provider.dart';
import '../widgets/driver_bike_icon.dart';
import '../../order/widgets/order_card_parts.dart';
import '../../order/trip_otp.dart';
import 'epod_invoice_screen.dart';
import '../model/tracking_share.dart';
import '../model/driver_phone.dart';
import '../model/stop_progress.dart';
import '../model/vehicle_number.dart';
import '../utils/driver_motion.dart';
import '../widgets/driver_arrival_banner.dart';
import '../widgets/sos_confirm_sheet.dart';
import '../../../core/widgets/movezo_options_menu.dart';
import '../../finding_driver/widgets/shipment_help_sheet.dart';
import '../../finding_driver/screens/finding_driver_screen.dart';
import '../../finding_driver/widgets/booking_menu_actions.dart';
import '../../order/screens/order_details_screen.dart';
import '../../../core/widgets/route_point_marker.dart';
import 'package:movezo/core/utils/vehicle_category.dart';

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
  BitmapDescriptor? _bikeIcon;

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

  Widget? get deliveryTarget => widget.deliveryTarget;
  ShipmentOrder? get order => widget.order;

  @override
  void initState() {
    super.initState();
    _routesService = widget.routesService ?? GoogleRoutesService();
    _driverMotion = AnimationController(vsync: this)
      ..addListener(_onDriverMotionTick);
    DriverBikeIcon.load().then((icon) {
      if (mounted && icon != null) setState(() => _bikeIcon = icon);
    });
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
    if (socket.pickupOtpRequired == true &&
        tripId != null &&
        pickupOtpFor(tripId, socket: socket, orders: orders) == null &&
        _pickupOtpRequestedForRequiredTripId != tripId) {
      _pickupOtpRequestedForRequiredTripId = tripId;
      unawaited(_loadPickupOtp(force: true));
    }

    if (socket.bookingStage != CustomerBookingStage.delivered ||
        _paymentNavigationScheduled) {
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
      if (socket.bookingStage != CustomerBookingStage.delivered) return;
      final details = await context.read<OrdersProvider>().fetchTripDetails(
        tripId,
      );
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent != true) {
        _schedulePaymentNavigationRetry();
        return;
      }
      if (socket.bookingStage != CustomerBookingStage.delivered) return;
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
              const RoutePointMarker.pickup(size: 20),
              socket.pickupAddress ?? currentOrder.pickupLocationKey.tr(),
            ),
            _buildRouteConnector(),
            _buildRouteNode(
              const RoutePointMarker.drop(size: 20),
              socket.dropAddress ?? currentOrder.dropoffLocationKey.tr(),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(
        key: const ValueKey('live-tracking-back-home'),
        onPressed: () => DashboardNavigation.returnToHome(context),
        child: Text('booking_cancelled_home'.tr()),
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

  /// The free waiting time of the trip's vehicle.
  Duration _freeWait(FindingDriverProvider socket, ShipmentOrder order) {
    final vehicle = order.raw['vehicle'] ?? _tripDetails?['vehicle'];
    final vehicleClass =
        order.raw['vehicleClass'] ??
        _tripDetails?['vehicleClass'] ??
        (vehicle is Map ? vehicle['vehicleClass'] : null) ??
        socket.assignedVehicle?['vehicleClass'] ??
        socket.bookingVehicleClass;
    final minutes = VehiclePolicy.freeWaitingMinutes(vehicleClass?.toString());
    return minutes == null
        ? DriverArrivalBanner.defaultFreeWait
        : Duration(minutes: minutes);
  }

  void _onDriverMotionTick() {
    final from = _driverFrom;
    final to = _driverTo;
    if (from == null || to == null) return;
    _driverShown.value = DriverMotion.lerp(
      from,
      to,
      Curves.easeOut.transform(_driverMotion.value),
    );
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
      final millis = since.inMilliseconds.clamp(800, 4000);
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
      _remainingKey = null;
      socket.releaseRoadMetrics();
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
    if (stage == CustomerBookingStage.delivered ||
        stage == CustomerBookingStage.cancelled) {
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
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          icon: Icon(
            Icons.local_shipping_outlined,
            color: colorsecondary,
            size: 36,
          ),
          title: Text('shifting_status_update'.tr()),
          content: Text(messageKey.tr(), textAlign: TextAlign.center),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            MovezoSheetPrimaryButton(
              key: const ValueKey('shifting-status-ok'),
              label: 'ok'.tr(),
              onPressed: () => AppNavigator.pop(dialogContext),
            ),
          ],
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

  ShipmentOrder _currentOrder() {
    final orders = context.read<OrdersProvider>();
    return order ??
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
      'booked' || 'scheduled' || 'searching_driver' => 'status_booked',
      _ =>
        socket.bookingStage == CustomerBookingStage.inTransit
            ? 'status_transit'
            : 'status_assigned',
    };
    return key.tr();
  }

  String _distanceLabel(
    BuildContext context,
    ShipmentOrder currentOrder,
    FindingDriverProvider socket,
  ) {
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

    return PopScope(
      key: const ValueKey('live-tracking-back-handler'),
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: colorbackground,
        appBar: CommonAppBar(
          title: "live_tracking_title",
          subtitle: _statusLabel(customerSocket, activeOrder),
          onBack: _handleBack,
          actionIconData: cancelled ? null : Icons.more_horiz,
          // P-10 after assignment (CA-34). Share tracking and SOS are tiles on
          // this screen, so they are not repeated here.
          onActionTap: () => showMovezoOptionsMenu(
            context,
            items: [
              MovezoMenuItem(
                icon: Icons.receipt_long_outlined,
                label: 'order_details'.tr(),
                onTap: () => _openOrderDetails(customerSocket, activeOrder),
              ),
              // A matched instant order can no longer be edited (the server
              // refuses); Home Shifting moves have their own endpoint.
              if ((customerSocket.canChangeDrop &&
                      customerSocket.shiftingBookingId != null) ||
                  customerSocket.canChangeDestination)
                MovezoMenuItem(
                  icon: Icons.edit_location_alt_outlined,
                  label: 'menu_change_drop'.tr(),
                  onTap: () => changeDropFromMenu(context),
                ),
              MovezoMenuItem(
                icon: Icons.support_agent_outlined,
                label: 'help_support'.tr(),
                onTap: () => showShipmentHelpSheet(
                  context,
                  tripId: _orderIdentity(customerSocket, activeOrder).tripId,
                ),
              ),
              if (customerSocket.canCancel)
                MovezoMenuItem(
                  icon: Icons.cancel_outlined,
                  label: 'menu_cancel_shipment'.tr(),
                  destructive: true,
                  onTap: () => cancelBookingFromMenu(context, searching: false),
                ),
            ],
          ),
        ),
        body: cancelled
            ? _buildCancelled(customerSocket, activeOrder)
            : SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: MovezoLayout.pageHorizontalPadding,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      // 1. Simulated Map Framework Container
                      _buildMapContainer(context, activeOrder, customerSocket),
                      const SizedBox(height: 16),
                      if (_arrivedSeenAt != null) ...[
                        DriverArrivalBanner(
                          arrivedAt: _arrivedSeenAt!,
                          freeWait: _freeWait(customerSocket, activeOrder),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // 2. Main Order Route Tracking Details Component
                      _buildTrackingDetailsCard(
                        context,
                        activeOrder,
                        customerSocket,
                      ),
                      const SizedBox(height: 16),

                      // 3. Bottom Grid Utility Actions Container
                      _buildBottomActionGrid(
                        context,
                        customerSocket,
                        activeOrder.tripId,
                        arrived: _hasArrivedAtDrop(customerSocket, activeOrder),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 380,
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
                    icon: BitmapDescriptor.defaultMarkerWithHue(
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
                      anchor: const Offset(0.5, 0.5),
                      // The bike badge stays upright, as on Finding Driver.
                      zIndexInt: 2,
                      infoWindow: InfoWindow(title: 'driver_label'.tr()),
                      icon:
                          _bikeIcon ??
                          BitmapDescriptor.defaultMarkerWithHue(
                            BitmapDescriptor.hueAzure,
                          ),
                    ),
                  Marker(
                    markerId: const MarkerId("drop"),
                    position: dropPosition,
                    infoWindow: InfoWindow(title: 'recent_drop'.tr()),
                    icon: BitmapDescriptor.defaultMarkerWithHue(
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
                      width: 6,
                      color: const Color(0xFF1A73E8),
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
                      color: const Color(0xFF1A73E8),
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
                bottom: 10,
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
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),

            // Distance Badge
            if (customerSocket.bookingStage != CustomerBookingStage.delivered)
              Positioned(
                top: 10,
                left: 10,
                child: _buildFloatingMapBadge(
                  context,
                  // "Captain 3.2 km away" before pickup; the distance left
                  // to the destination after it.
                  titleKey: toDrop ? "destination_label" : "captain_label",
                  value: switch (_totalDistanceKm(customerSocket)) {
                    final total? => FindingDriverProvider.formatDistance(
                      total,
                    ).localizeDigits(context),
                    null => _distanceLabel(context, order, customerSocket),
                  },
                  subTitleKey: _totalDistanceKm(customerSocket) == null
                      ? (toDrop ? "left_label" : "away_label")
                      : "total_label",
                ),
              ),

            // ETA Badge
            if (customerSocket.bookingStage != CustomerBookingStage.delivered)
              Positioned(
                top: 10,
                right: 10,
                child: _buildFloatingMapBadge(
                  context,
                  titleKey: toDrop ? "dropping_off_in_label" : "eta_label",
                  // Heading to pickup: the arrival clock time ("02:15 PM")
                  // from the API / route ETA. Heading to drop: minutes.
                  value:
                      (toDrop
                              ? (customerSocket.etaApprox ??
                                    EtaFormat.clock(customerSocket.etaTime) ??
                                    EtaFormat.arrivalText(order.eta))
                              : (EtaFormat.clock(customerSocket.etaTime) ??
                                    EtaFormat.clock(order.eta) ??
                                    customerSocket.etaApprox ??
                                    EtaFormat.arrivalText(order.eta)))
                          .localizeDigits(context),
                  subTitleKey:
                      (toDrop ? null : customerSocket.etaApprox) ??
                      (customerSocket.timeLeft != '--'
                          ? customerSocket.timeLeft
                          : order.timeLeft ?? ""),
                ),
              ),

            // OTP badge: the pickup OTP until pickup, then the drop OTP the
            // customer / receiver gives the driver at drop.
            Positioned(
              bottom: 10,
              left: 10,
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
      child: _buildFloatingMapBadge(
        context,
        titleKey: atDrop ? 'drop_otp_label' : 'pickup_otp_label',
        value: value.localizeDigits(context),
        subTitleKey: '',
      ),
    );
  }

  Widget _buildFloatingMapBadge(
    BuildContext context, {
    required String titleKey,
    required String value,
    required String subTitleKey,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titleKey.tr(),
            style: const TextStyle(
              fontSize: Fonts.sizeRegular,
              color: Color(0xFF4F4F53),
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: Fonts.sizeBold,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1648FF),
            ),
          ),
          if (subTitleKey.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subTitleKey.contains('_')
                  ? subTitleKey.tr()
                  : subTitleKey.localizeDigits(context),
              style: const TextStyle(
                fontSize: Fonts.sizeRegular,
                color: Color(0xFF1F1F1F),
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Opens the device's phone dialer pre-filled with the driver's number.
  Future<void> _callDriver(BuildContext context, String? phone) async {
    final messenger = ScaffoldMessenger.of(context);
    if (phone == null) {
      messenger.showSnackBar(
        SnackBar(content: Text('driver_phone_unavailable'.tr())),
      );
      return;
    }
    final launched = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!launched) {
      messenger.showSnackBar(
        SnackBar(content: Text('call_dialer_failed'.tr())),
      );
    }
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

  // Core Driver Detail + Timeline tracking module components
  Widget _buildTrackingDetailsCard(
    BuildContext context,
    ShipmentOrder order,
    FindingDriverProvider customerSocket,
  ) {
    final driver = customerSocket.assignedDriver;
    final vehicle = customerSocket.assignedVehicle;
    final driverName = _driverDisplayName(driver, order);
    final driverPhone = driverPhoneFrom(driver, order.raw);
    final driverAvatar = ImageUrlResolver.resolve(
      driver?['profileImage'] ?? driver?['avatar'] ?? order.driverAvatar,
    );
    final tripId = customerSocket.tripId ?? order.tripId;
    final vehicleNumber =
        vehicleNumberFrom(vehicle, order.raw) ??
        (_tripDetailsRequestedFor == tripId
            ? vehicleNumberFrom(null, _tripDetails)
            : null);
    final tripVehicle = order.raw['vehicle'] is Map
        ? order.raw['vehicle'] as Map
        : null;
    final vehicleType = [
      vehicleCategoryLabel(
        (vehicle?['vehicleClass'] ??
                tripVehicle?['vehicleClass'] ??
                order.raw['vehicleClass'])
            ?.toString(),
      ),
      if (vehicleNumber == null && vehicle?['id'] != null)
        'Vehicle #${vehicle!['id']}',
    ].whereType<String>().where((value) => value.isNotEmpty).join(' • ');
    final completedStep =
        (customerSocket.step > 0 ? customerSocket.step : order.step).clamp(
          0,
          4,
        );
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Driver Profile and Status line
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      height: 38,
                      width: 38,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        //shape: BoxShape.circle,
                        borderRadius: BorderRadius.all(Radius.circular(5)),
                        image: driverAvatar.isNotEmpty
                            ? DecorationImage(
                                image: NetworkImage(driverAvatar),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      //radius: 20,
                      // backgroundImage: driverAvatar.isEmpty
                      //     ? null
                      //     : NetworkImage(driverAvatar),
                      child: driverAvatar.isEmpty
                          ? const AppImageIcon(CommonImages.user)
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "driver_label".tr(),
                            style: TextStyle(
                              fontSize: Fonts.sizeRegular,
                              color: colorLabel,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            driverName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text.rich(
                            key: const ValueKey('live-tracking-vehicle'),
                            TextSpan(
                              children: [
                                if (vehicleNumber != null) ...[
                                  TextSpan(
                                    text: vehicleNumber,
                                    style: TextStyle(
                                      fontSize: Fonts.sizeBold,
                                      fontWeight: FontWeight.w700,
                                      color: colorregulartext,
                                    ),
                                  ),
                                  if (vehicleType.isNotEmpty)
                                    const TextSpan(text: ' • '),
                                ],
                                if (vehicleType.isNotEmpty)
                                  TextSpan(
                                    text: vehicleType.localizeDigits(context),
                                  )
                                else if (vehicleNumber == null)
                                  TextSpan(
                                    text: order.vehicleInfoKey
                                        .tr()
                                        .localizeDigits(context),
                                  ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: Fonts.sizeRegular,
                              color: colorLabel,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Order ID and a short status chip; the full message follows
              // below. Its width is capped so the driver block keeps room.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.34,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _orderIdentity(
                        customerSocket,
                        order,
                      ).orderLabel.localizeDigits(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: Fonts.sizeBold,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      key: const ValueKey('live-tracking-status-chip'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _statusChipLabel(customerSocket, order),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorsecondary,
                          fontSize: Fonts.sizeRegular,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // The full status message, after the status.
          Container(
            key: const ValueKey('live-tracking-status-message'),
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _statusLabel(customerSocket, order),
              style: TextStyle(
                color: colorsecondary,
                fontSize: Fonts.sizeRegular,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _buildStopProgressPanel(order, customerSocket),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: Color(0xFFEDEDED)),
          ),

          // Route Locations line mapping nodes; Call and Chat sit in the
          // vertical middle of the pickup-to-drop block.
          Row(
            key: const ValueKey('live-tracking-route-row'),
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    // Pickup, stops and drop, all through the trip.
                    _buildRouteNode(
                      const RoutePointMarker.pickup(size: 20),
                      customerSocket.pickupAddress ??
                          order.pickupLocationKey.tr(),
                    ),
                    for (final (index, stop)
                        in customerSocket.routeStops.indexed) ...[
                      _buildRouteConnector(),
                      _buildRouteNode(
                        _StopBadge(
                          number: index + 1,
                          state: customerSocket.stopStateAt(index),
                        ),
                        stop.address,
                        dim:
                            customerSocket.stopStateAt(index) ==
                            StopState.upcoming,
                      ),
                    ],
                    _buildRouteConnector(),
                    _buildRouteNode(
                      const RoutePointMarker.drop(size: 20),
                      customerSocket.dropAddress ??
                          order.dropoffLocationKey.tr(),
                    ),
                  ],
                ),
              ),
              // No call or chat once the shipment is delivered.
              if (customerSocket.bookingStage !=
                  CustomerBookingStage.delivered) ...[
                Container(
                  height: 35,
                  width: 35,
                  decoration: BoxDecoration(
                    gradient: primaryGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: IconButton(
                    key: const ValueKey('live-tracking-call-driver'),
                    onPressed: () => _callDriver(context, driverPhone),
                    icon: Image.asset(
                      CommonImages.phone_Rounded,
                      width: 20,
                      height: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 35,
                  width: 35,
                  decoration: BoxDecoration(
                    color: Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: IconButton(
                    key: const ValueKey('live-tracking-chat-driver'),
                    onPressed: () {
                      final (:tripId, :orderLabel, isSameTrip: _) =
                          _orderIdentity(customerSocket, order);
                      if (tripId == null) return;
                      AppNavigator.pushRoute(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CustomerTripChatScreen(
                            tripId: tripId,
                            driverName: driverName,
                            orderLabel: orderLabel,
                          ),
                        ),
                      );
                    },
                    icon: Image.asset(
                      CommonImages.chat_Dots,
                      width: 20,
                      height: 20,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),

          // Visual Slider Timeline Track Bar
          // The milestones below say the same, so no "50" is read out.
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: completedStep / 4,
              backgroundColor: Color(0xFFCECECE),
              valueColor: AlwaysStoppedAnimation<Color>(colorsecondary),
              minHeight: 4,
            ),
          ),
          const SizedBox(height: 12),

          // Booked / Assigned / In Transit / Delivered: shrinks to fit a
          // narrow phone instead of running past the card.
          OrderMilestones(step: completedStep, nodeSize: 20),
        ],
      ),
    );
  }

  /// Dashed line centred under the 20 px route markers.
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

  Widget _buildRouteConnector() => const SizedBox(
    height: 8,
    width: 20,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 9),
      child: MovezoDashedLine(
        axis: Axis.vertical,
        color: Color(0xFFD1D5DB),
        thickness: 2,
        dashLength: 3,
        gapLength: 2,
      ),
    ),
  );

  /// Pickup / stop / drop marker + address on up to two lines; the marker
  /// lines up with line one.
  Widget _buildRouteNode(Widget leading, String name, {bool dim = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        leading,
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            name,
            key: const ValueKey('live-tracking-route-address'),
            style: TextStyle(
              fontSize: Fonts.sizeBold,
              fontWeight: FontWeight.bold,
              color: dim ? const Color(0xFF64748B) : const Color(0xFF1E293B),
              height: 1.35,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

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

  // Utility grid: Share, SOS and ePOD; only SOS once the driver has arrived
  // at the drop.
  Widget _buildBottomActionGrid(
    BuildContext context,
    FindingDriverProvider customerSocket,
    int? tripId, {
    bool arrived = false,
  }) {
    if (arrived) {
      return Row(
        key: const ValueKey('live-tracking-actions-arrived'),
        children: [
          Expanded(child: _buildSosTile(context, customerSocket, tripId)),
        ],
      );
    }
    return Row(
      children: [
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
        Expanded(child: _buildSosTile(context, customerSocket, tripId)),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            onTap: _isCheckingEpod
                ? null
                : () => _openEpod(customerSocket.tripId ?? tripId),
            child: _buildActionGridItem(
              icon: CommonImages.epod,
              //iconBg: const Color(0xFF7C3AED),
              titleKey: "action_epod_title",
              subtitleKey: _isCheckingEpod
                  ? "epod_checking"
                  : "action_epod_sub",
              isLoading: _isCheckingEpod,
            ),
          ),
        ),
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
      // iconBg: const Color(0xFFEF4444),
      titleKey: "action_sos_title",
      subtitleKey: customerSocket.isSendingSos
          ? "action_sos_sending"
          : "action_sos_sub",
      isLoading: customerSocket.isSendingSos,
    ),
  );

  Widget _buildActionGridItem({
    required String icon,
    //required Color iconBg,
    required String titleKey,
    required String subtitleKey,
    bool isLoading = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.01),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          if (isLoading)
            const SizedBox(
              width: 35,
              height: 35,
              child: Padding(
                padding: EdgeInsets.all(5),
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            )
          else
            Image.asset(icon, width: 35, height: 35),
          const SizedBox(height: 10),
          Text(
            titleKey.tr(),
            style: TextStyle(
              fontSize: Fonts.sizeBold,
              fontWeight: FontWeight.bold,
              fontFamily: Fonts.satoshiBold,
              //color: Colors.black,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          //const SizedBox(height: 2),
          Text(
            subtitleKey.tr(),
            style: TextStyle(
              fontSize: Fonts.sizeRegular,
              color: colorLabel,
              fontWeight: FontWeight.w500,
            ),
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
          statusLabel: _statusLabel(customerSocket, order),
          tripId: tripId,
          order: isSameTrip ? order : null,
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
      text = 'driver_location_stale'
          .tr(args: ['${age.inMinutes}'])
          .localizeDigits(context);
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
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Numbered dot for a stop: completed green with a tick, active blue,
/// upcoming grey.
class _StopBadge extends StatelessWidget {
  const _StopBadge({required this.number, required this.state});

  final int number;
  final StopState state;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('stop-badge-$number-${state.name}'),
    width: 20,
    height: 20,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: StopColors.of(state),
      shape: BoxShape.circle,
    ),
    child: state == StopState.completed
        ? const Icon(Icons.check, size: 13, color: Colors.white)
        : Text(
            '$number',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
  );
}
