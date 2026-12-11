import 'package:movezo/routes/app_navigator.dart';
import '../../../core/constants/common_font.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';
import '../../dashboard/navigation/dashboard_navigation.dart';
import '../../order/provider/orders_provider.dart';
import '../widgets/booking_menu_actions.dart';
import '../widgets/fare_summary_sheet.dart';
import '../widgets/shipment_help_sheet.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/services/google_routes_service.dart';
import '../../../core/utlis/localization_extension.dart'; // Adjust path based on your project structure
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../livetracking/screens/live_tracking_screen.dart';
import '../../order/screens/order_details_screen.dart';
import '../../livetracking/widgets/driver_bike_icon.dart';
import '../provider/finding_driver_provider.dart';
import '../../../core/widgets/route_point_marker.dart';
import '../../../core/widgets/route_timeline.dart';
import '../../../core/utlis/delivery_slot.dart';

class FindingDriverScreen extends StatefulWidget {
  const FindingDriverScreen({this.nextScreen, super.key});

  final Widget? nextScreen;

  @override
  State<FindingDriverScreen> createState() => _FindingDriverScreenState();
}

class _FindingDriverScreenState extends State<FindingDriverScreen> {
  FindingDriverProvider? _socketProvider;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<FindingDriverProvider>();
      _socketProvider = provider;
      provider.markSearchStarted();
      provider.addListener(_handleSocketState);
      unawaited(provider.connect());
      _handleSocketState();
    });
  }

  @override
  void dispose() {
    _socketProvider?.removeListener(_handleSocketState);
    super.dispose();
  }

  bool _toldCancelled = false;

  /// True from tapping Search again until the new search is placed, so the
  /// countdown card (and a fresh 3-minute timer) show at once instead of the
  /// card vanishing while the old load is cancelled and a new one booked.
  bool _searchingAgain = false;
  DateTime? _searchAgainStartedAt;

  bool _toldExpired = false;

  /// No driver accepted in time: the server's message, then Home with the
  /// booking list refreshed.
  Future<void> _showSearchExpired(String message) async {
    if (!mounted) return;
    unawaited(context.read<OrdersProvider>().loadOrders(refresh: true));
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('finding-driver-search-expired'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(MaterialLocalizations.of(dialogContext).okButtonLabel),
          ),
        ],
      ),
    );
    if (mounted) DashboardNavigation.returnToHome(context);
  }

  void _handleSocketState() {
    final socket = _socketProvider;
    final stage = socket?.bookingStage;
    final expired = socket?.searchExpiredMessage;
    if (expired != null) {
      if (_toldExpired || _navigated) return;
      _toldExpired = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_showSearchExpired(expired)),
      );
      return;
    }
    // Cancelled by Movezo or a driver while searching.
    if (stage == CustomerBookingStage.cancelled &&
        !_toldCancelled &&
        !_navigated &&
        !socket!.isCancelling &&
        !socket.cancelledByCustomer) {
      _toldCancelled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(showBookingCancelledByOther(context));
      });
      return;
    }
    if (stage != CustomerBookingStage.assigned &&
        stage != CustomerBookingStage.inTransit &&
        stage != CustomerBookingStage.delivered) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTracking());
  }

  void _openTracking() {
    if (!mounted || _navigated) return;
    _navigated = true;
    final target = widget.nextScreen ?? const LiveTrackingScreen();
    AppNavigator.pushReplacementRoute(
      context,
      MaterialPageRoute(builder: (_) => target),
    );
  }

  void _openOrderDetails(FindingDriverProvider provider) =>
      AppNavigator.pushRoute(
        context,
        MaterialPageRoute(
          builder: (_) => OrderDetailsScreen(
            orderLabel: provider.orderLabel,
            statusLabel: provider.statusLabel,
            tripId: provider.tripId,
            loadId: provider.loadId,
          ),
        ),
      );

  /// The selected vehicle's quote from the retained estimate.
  VehicleQuote? _quote(FindingDriverProvider provider) {
    final quotes = provider.estimate?.vehicles ?? const <VehicleQuote>[];
    for (final quote in quotes) {
      if (quote.vehicleClass == provider.bookingVehicleClass) return quote;
    }
    return quotes.length == 1 ? quotes.first : null;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FindingDriverProvider>(
      builder: (context, provider, child) {
        final orderLabel = provider.orderLabel;
        final route = provider.trackingRoute;
        // Shifting moves have their own summary screens.
        final hasEstimate = provider.estimate != null;
        final quote = _quote(provider);
        // While searching, Android back keeps the search and says how to stop
        // it; the app bar ‹ asks to cancel with a reason.
        final searching = provider.isSearching;
        return PopScope(
          key: const ValueKey('finding-driver-back-handler'),
          canPop: !searching,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _sayStillSearching();
          },
          child: Scaffold(
            backgroundColor: colorbackground,
            appBar: CommonAppBar(
              onBack: _handleBack,
              titleWidget: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  provider.isSearchingForAnotherDriver
                      ? 'finding_another_title'.tr()
                      : orderLabel.isEmpty
                      ? (route?.scheduledAt != null
                            ? 'order_status_scheduled'.tr()
                            : 'finding_driver_title'.tr())
                      : 'finding_trip_title'.tr(args: [orderLabel]),
                  key: const ValueKey('finding-driver-title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F1F1F),
                  ),
                ),
              ),
            ),
            body: Column(
              children: [
                // Map: full width, rounded bottom corners.
                SizedBox(
                  height: 210,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(24),
                    ),
                    child: MapViewWidget(
                      route: route,
                      onRouteResolved: (result) => provider.updateRouteMetrics(
                        distanceKm: result.distanceKm,
                        duration: result.duration,
                      ),
                      driverPosition:
                          provider.driverLatitude != null &&
                              provider.driverLongitude != null
                          ? LatLng(
                              provider.driverLatitude!,
                              provider.driverLongitude!,
                            )
                          : null,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      MovezoLayout.pageHorizontalPadding,
                      16,
                      MovezoLayout.pageHorizontalPadding,
                      24,
                    ),
                    children: [
                      if (provider.isSearchingForAnotherDriver) ...[
                        const _PartnerCancelledNotice(),
                        const SizedBox(height: 16),
                      ],
                      if (provider.isSearching || _searchingAgain)
                        SearchingDriverCard(
                          searchingKey:
                              provider.isSearchingForAnotherDriver ||
                                  _searchingAgain
                              ? 'searching_another_driver'
                              : 'searching_drivers_nearby',
                          startedAt: _searchingAgain
                              ? _searchAgainStartedAt
                              : provider.searchStartedAt,
                          window: FindingDriverProvider.driverAcceptWindow,
                          onSearchAgain:
                              provider.canSearchAgain && !_searchingAgain
                              ? () => _searchAgain(provider)
                              : null,
                          onExpired:
                              provider.searchRoundsExhausted && !_searchingAgain
                              ? () => _autoCancelNoDriver(provider)
                              : null,
                        ),
                      if (route?.scheduledAt case final slot?
                          when DeliverySlots.isSlotStart(slot)) ...[
                        const SizedBox(height: 16),
                        _PickupSlotCard(slot: slot),
                      ],
                      if (route != null) ...[
                        const SizedBox(height: 16),
                        _RouteCard(
                          route: route,
                          senderName: provider.bookingSenderName,
                          senderPhone: provider.bookingSenderPhone,
                          receiverName: provider.bookingReceiverName,
                          receiverPhone: provider.bookingReceiverPhone,
                          onViewDetails: hasEstimate
                              ? () => _openOrderDetails(provider)
                              : null,
                          // While searching, the customer can still move the
                          // pickup or the drop.
                          onChangePickup:
                              provider.isSearching && provider.canChangePickup
                              ? () => changePickupFromMenu(context)
                              : null,
                          onChangeDrop:
                              provider.isSearching && provider.canChangeDrop
                              ? () => changeDropFromMenu(context)
                              : null,
                        ),
                      ],
                      if (quote != null) ...[
                        const SizedBox(height: 16),
                        _PaymentCard(
                          fare: quote.total,
                          onViewBreakup: () =>
                              showFareSummarySheet(context, quote),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _SupportCard(
                        onContactSupport: () => showShipmentHelpSheet(context),
                        // Not offered once the customer used Search again.
                        onCancel: provider.searchedAgain
                            ? null
                            : () => cancelBookingFromMenu(
                                context,
                                searching: true,
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _autoCancelling = false;

  /// After the last allowed search window ends with no driver, cancels the
  /// trip and tells the customer that no driver accepted.
  Future<void> _autoCancelNoDriver(FindingDriverProvider provider) async {
    if (_autoCancelling || _toldCancelled || _navigated) return;
    _autoCancelling = true;
    final ok = await provider.cancelBooking(
      reason: 'Driver not accepting',
      retrying: true,
    );
    if (!mounted) return;
    if (!ok) {
      _autoCancelling = false;
      return;
    }
    _toldCancelled = true;
    unawaited(showBookingCancelledByOther(context, noDriver: true));
  }

  /// Search again: calls the Finding Driver API once more (no cancel, no
  /// other backend call) and restarts the 3-minute countdown.
  Future<void> _searchAgain(FindingDriverProvider provider) async {
    if (_searchingAgain) return;
    setState(() {
      _searchingAgain = true;
      _searchAgainStartedAt = DateTime.now();
    });
    // Only the Finding Driver API is called again: nothing is cancelled.
    final ok = await provider.searchAgain();
    if (!mounted) return;
    setState(() => _searchingAgain = false);
    if (ok) return;
    final error = provider.bookingActionError;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            error == null
                ? 'booking_action_failed'.tr()
                : const {
                    'booking_not_ready',
                    'search_again_closed',
                    'cancel_not_allowed_after_arrival',
                    'cancel_not_allowed_after_search_again',
                    FindingDriverProvider.locationLockedErrorKey,
                  }.contains(error)
                ? error.tr()
                : error,
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// A stray system back must never lead to cancelling.
  void _sayStillSearching() => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('searching_back_hint'.tr()),
        behavior: SnackBarBehavior.floating,
      ),
    );

  /// App-bar back: the cancel popup while searching, else a normal pop.
  void _handleBack() {
    final provider = context.read<FindingDriverProvider>();
    if (provider.isSearching && provider.searchedAgain) {
      // Searched again: the trip can no longer be cancelled from here.
      _sayStillSearching();
    } else if (provider.isSearching) {
      _confirmLeave();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  bool _isConfirmingLeave = false;

  /// Shows the cancel-reason popup. Go Back keeps the search; Submit
  /// cancels the trip and returns Home (see [cancelBookingFromMenu]).
  Future<void> _confirmLeave() async {
    if (_isConfirmingLeave) return;
    _isConfirmingLeave = true;
    try {
      await cancelBookingFromMenu(context, searching: true);
    } finally {
      _isConfirmingLeave = false;
    }
  }
}

// =========================================================================
// CUSTOM WIDGET 1: Map View with Radar Ripple & Pins
// =========================================================================
class MapViewWidget extends StatefulWidget {
  const MapViewWidget({
    this.route,
    this.driverPosition,
    this.onTap,
    this.onRouteResolved,
    this.routesService,
    super.key,
  });

  final PricingRoute? route;
  final LatLng? driverPosition;
  final VoidCallback? onTap;
  final ValueChanged<GoogleRouteResult>? onRouteResolved;
  final GoogleRoutesService? routesService;

  @override
  State<MapViewWidget> createState() => _MapViewWidgetState();
}

class _MapViewWidgetState extends State<MapViewWidget> {
  static const _fallbackPickup = LatLng(23.0225, 72.5714);
  static const _fallbackDestination = LatLng(23.0305, 72.5804);

  GoogleMapController? _mapController;
  late final GoogleRoutesService _routesService;
  late List<LatLng> _routePoints;
  int _routeRequestId = 0;
  BitmapDescriptor? _bikeIcon;

  List<LatLng> get _waypoints {
    final route = widget.route;
    if (route == null) {
      return const [_fallbackPickup, _fallbackDestination];
    }
    return [
      LatLng(route.pickup.lat, route.pickup.lng),
      ...route.stops.map((stop) => LatLng(stop.lat, stop.lng)),
      LatLng(route.drop.lat, route.drop.lng),
    ];
  }

  @override
  void initState() {
    super.initState();
    _routesService = widget.routesService ?? GoogleRoutesService();
    _routePoints = const [];
    unawaited(_loadRoadRoute());
    DriverBikeIcon.load().then((icon) {
      if (mounted && icon != null) setState(() => _bikeIcon = icon);
    });
  }

  @override
  void didUpdateWidget(covariant MapViewWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route == widget.route) return;
    _routePoints = const [];
    unawaited(_loadRoadRoute());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_showCompleteRoute());
    });
  }

  Future<void> _loadRoadRoute() async {
    final requestId = ++_routeRequestId;
    final fallback = _waypoints;
    final result = await _routesService.routeDetailsThrough(points: fallback);
    if (!mounted || requestId != _routeRequestId || result == null) {
      return;
    }
    widget.onRouteResolved?.call(result);
    if (result.points.length < 2) return;
    setState(() => _routePoints = result.points);
    await _showCompleteRoute();
  }

  Future<void> _showCompleteRoute() async {
    final controller = _mapController;
    if (controller == null || _routePoints.isEmpty) return;

    var minLatitude = _routePoints.first.latitude;
    var maxLatitude = _routePoints.first.latitude;
    var minLongitude = _routePoints.first.longitude;
    var maxLongitude = _routePoints.first.longitude;
    for (final point in _routePoints.skip(1)) {
      minLatitude = point.latitude < minLatitude ? point.latitude : minLatitude;
      maxLatitude = point.latitude > maxLatitude ? point.latitude : maxLatitude;
      minLongitude = point.longitude < minLongitude
          ? point.longitude
          : minLongitude;
      maxLongitude = point.longitude > maxLongitude
          ? point.longitude
          : maxLongitude;
    }

    if (minLatitude == maxLatitude && minLongitude == maxLongitude) {
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(_routePoints.first, 15),
      );
      return;
    }
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLatitude, minLongitude),
          northeast: LatLng(maxLatitude, maxLongitude),
        ),
        56,
      ),
    );
  }

  @override
  void dispose() {
    _routeRequestId++;
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final waypoints = _waypoints;
    final pickup = waypoints.first;
    final destination = waypoints.last;
    final center = LatLng(
      (pickup.latitude + destination.latitude) / 2,
      (pickup.longitude + destination.longitude) / 2,
    );

    return GoogleMap(
      onMapCreated: (controller) {
        _mapController = controller;
        unawaited(_showCompleteRoute());
      },
      onTap: widget.onTap == null ? null : (_) => widget.onTap!(),
      initialCameraPosition: CameraPosition(target: center, zoom: 13),
      mapType: MapType.normal,
      myLocationEnabled: true,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      compassEnabled: false,
      trafficEnabled: false,
      buildingsEnabled: true,
      markers: {
        Marker(
          markerId: const MarkerId("pickup"),
          position: pickup,
          infoWindow: InfoWindow(
            title: 'recent_pickup'.tr(),
            snippet: widget.route?.pickup.address,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
        for (var index = 1; index < waypoints.length - 1; index++)
          Marker(
            markerId: MarkerId('stop-$index'),
            position: waypoints[index],
            infoWindow: InfoWindow(
              title: '${'stop'.tr()} $index',
              snippet: widget.route?.stops[index - 1].address,
            ),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueOrange,
            ),
          ),
        if (widget.driverPosition != null)
          Marker(
            markerId: const MarkerId("driver"),
            position: widget.driverPosition!,
            anchor: const Offset(0.5, 0.5),
            infoWindow: InfoWindow(title: 'driver_label'.tr()),
            icon:
                _bikeIcon ??
                BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueAzure,
                ),
          ),
        Marker(
          markerId: const MarkerId("destination"),
          position: destination,
          infoWindow: InfoWindow(
            title: 'destination'.tr(),
            snippet: widget.route?.drop.address,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
        ),
      },
      polylines: _routePoints.length < 2
          ? const <Polyline>{}
          : {
              Polyline(
                polylineId: const PolylineId("route"),
                color: colorsecondary,
                width: 5,
                points: _routePoints,
                geodesic: false,
                startCap: Cap.roundCap,
                endCap: Cap.roundCap,
                jointType: JointType.round,
              ),
            },
    );
  }
}

/// White, 20 px-radius section card used on Finding Driver.
/// "Your driver cancelled": the booking is still active and is offered to
/// other drivers.
class _PartnerCancelledNotice extends StatelessWidget {
  const _PartnerCancelledNotice();

  @override
  Widget build(BuildContext context) => _FindingCard(
    key: const ValueKey('finding-driver-partner-cancelled'),
    padding: const EdgeInsets.all(14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: Color(0xFFD97706)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'partner_cancelled_notice'.tr(),
            style: const TextStyle(
              fontFamily: Fonts.fontFamily,
              fontSize: 14,
              height: 1.35,
              color: Color(0xFF1F2937),
            ),
          ),
        ),
      ],
    ),
  );
}

class _FindingCard extends StatelessWidget {
  const _FindingCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );
}

/// "Searching for drivers nearby …" card: driver-search illustration, title
/// and a three-segment progress bar — one segment per minute of the
/// 3-minute driver-acceptance window — plus the time left. After the window
/// all segments stay full and the copy says the search is still running.
class SearchingDriverCard extends StatefulWidget {
  const SearchingDriverCard({
    required this.startedAt,
    this.window = const Duration(minutes: 3),
    this.now = DateTime.now,
    this.onSearchAgain,
    this.onExpired,
    this.onCancel,
    this.searchingKey = 'searching_drivers_nearby',
    super.key,
  });

  /// The heading while the search is running.
  final String searchingKey;

  /// Offered once [window] has passed; null hides the choice.
  final VoidCallback? onSearchAgain;
  final VoidCallback? onCancel;

  /// Called once when the [window] ends.
  final VoidCallback? onExpired;

  /// Search start; counts from when the card first appears if null.
  final DateTime? startedAt;
  final Duration window;

  /// Clock, overridable in tests.
  final DateTime Function() now;

  @override
  State<SearchingDriverCard> createState() => _SearchingDriverCardState();
}

class _SearchingDriverCardState extends State<SearchingDriverCard>
    with SingleTickerProviderStateMixin {
  static const _blue = Color(0xFF1648FF);
  static const _track = Color(0xFFE9ECF2);

  late DateTime _fallbackStart;
  late final AnimationController _pulse;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _fallbackStart = widget.now();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _startTicker();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (_remaining == Duration.zero) {
        _ticker?.cancel();
        widget.onExpired?.call();
      }
    });
  }

  @override
  void didUpdateWidget(covariant SearchingDriverCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new search (e.g. after Change vehicle) restarts the countdown.
    if (oldWidget.startedAt != widget.startedAt &&
        (_ticker == null || !_ticker!.isActive)) {
      _startTicker();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  Duration get _elapsed {
    final elapsed = widget.now().difference(widget.startedAt ?? _fallbackStart);
    if (elapsed.isNegative) return Duration.zero;
    return elapsed > widget.window ? widget.window : elapsed;
  }

  Duration get _remaining => widget.window - _elapsed;

  /// Fill (0–1) of each one-minute segment.
  List<double> get _segments {
    final segments = widget.window.inMinutes.clamp(1, 10);
    final perSegment = widget.window.inMilliseconds / segments;
    final elapsed = _elapsed.inMilliseconds;
    return [
      for (var i = 0; i < segments; i++)
        ((elapsed - i * perSegment) / perSegment).clamp(0.0, 1.0),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _remaining;
    final expired = remaining == Duration.zero;
    final showTimeoutActions =
        expired && (widget.onSearchAgain != null || widget.onCancel != null);
    final minutes = remaining.inMinutes;
    final seconds = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    final segments = _segments;

    return _FindingCard(
      key: const ValueKey('finding-driver-accept-countdown'),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        children: [
          ScaleTransition(
            scale: Tween(
              begin: 0.92,
              end: 1.06,
            ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: Color(0xFFEFF3FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.person_search_rounded,
                size: 30,
                color: _blue,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            (expired ? 'waiting_driver_longer' : widget.searchingKey).tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: Fonts.fontFamily,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (index, fill) in segments.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: ExcludeSemantics(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: fill),
                        duration: const Duration(seconds: 1),
                        curve: Curves.linear,
                        builder: (context, value, _) => LinearProgressIndicator(
                          key: ValueKey(
                            'finding-driver-accept-progress-$index',
                          ),
                          value: value,
                          minHeight: 4,
                          color: _blue,
                          backgroundColor: _track,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (!showTimeoutActions) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    (expired
                            ? 'waiting_driver_longer_hint'
                            : 'waiting_driver_accept_hint')
                        .tr(args: [widget.window.inMinutes.toString()])
                        .localizeDigits(context),
                    style: const TextStyle(
                      fontFamily: Fonts.fontFamily,
                      fontSize: 12,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ),
                if (!expired) ...[
                  const SizedBox(width: 8),
                  Text(
                    '$minutes:$seconds'.localizeDigits(context),
                    key: const ValueKey('finding-driver-accept-time'),
                    style: const TextStyle(
                      fontFamily: Fonts.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _blue,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ],
          // Nobody accepted in time: say so and offer the ways forward.
          if (showTimeoutActions) ...[
            const SizedBox(height: 14),
            Text(
              'search_no_driver_hint'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: Fonts.fontFamily,
                fontSize: 13,
                color: Color(0xFF1F2937),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (widget.onCancel != null)
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('finding-driver-timeout-cancel'),
                      onPressed: widget.onCancel,
                      child: Text('cancel_trip'.tr()),
                    ),
                  ),
                if (widget.onCancel != null && widget.onSearchAgain != null)
                  const SizedBox(width: 10),
                if (widget.onSearchAgain != null)
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('finding-driver-search-again'),
                      onPressed: widget.onSearchAgain,
                      style: FilledButton.styleFrom(backgroundColor: _blue),
                      child: Text('search_again'.tr()),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The 2-hour pickup slot of a scheduled booking.
class _PickupSlotCard extends StatelessWidget {
  const _PickupSlotCard({required this.slot});

  final DateTime slot;

  @override
  Widget build(BuildContext context) => _FindingCard(
    key: const ValueKey('finding-driver-pickup-slot'),
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'schedule_slot_card'.tr(),
          style: const TextStyle(
            fontFamily: Fonts.fontFamily,
            fontSize: 12,
            color: Color(0xFF6B7280),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          DeliverySlots.describe(slot).localizeDigits(context),
          style: const TextStyle(
            fontFamily: Fonts.fontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1F2937),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'schedule_slot_card_hint'.tr(),
          style: const TextStyle(
            fontFamily: Fonts.fontFamily,
            fontSize: 12,
            color: Color(0xFF6B7280),
          ),
        ),
      ],
    ),
  );
}

/// Pickup (green up arrow) → stops (amber) → drop (red down arrow), each in a
/// grey address box, joined by a dashed line, with "View Details".
class _RouteCard extends StatelessWidget {
  const _RouteCard({
    required this.route,
    this.senderName,
    this.senderPhone,
    this.receiverName,
    this.receiverPhone,
    this.onViewDetails,
    this.onChangePickup,
    this.onChangeDrop,
  });

  final PricingRoute route;
  final VoidCallback? onChangePickup;
  final VoidCallback? onChangeDrop;
  final String? senderName;
  final String? senderPhone;
  final String? receiverName;
  final String? receiverPhone;
  final VoidCallback? onViewDetails;

  @override
  Widget build(BuildContext context) {
    final receiver = [
      receiverName,
      receiverPhone,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' · ');
    final sender = [
      senderName,
      senderPhone,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' · ');
    String address(String value) =>
        value.trim().isEmpty ? 'order_details_unavailable'.tr() : value;
    final points = [
      RouteTimelinePoint(
        // Same treatment as the drop: contact name · number when known.
        title: sender.isEmpty ? 'recent_pickup'.tr() : sender,
        address: address(route.pickup.address),
        marker: const RoutePointMarker.pickup(),
        onEdit: onChangePickup,
        editKey: const ValueKey('finding-driver-change-pickup'),
        editTooltip: 'menu_change_pickup'.tr(),
      ),
      for (final (index, stop) in route.stops.indexed)
        RouteTimelinePoint(
          title: '${'stop'.tr()} ${index + 1}',
          address: address(stop.address),
          marker: RoutePointMarker.stop(index + 1),
        ),
      RouteTimelinePoint(
        title: receiver.isEmpty ? 'recent_drop'.tr() : receiver,
        address: address(route.drop.address),
        marker: const RoutePointMarker.drop(),
        onEdit: onChangeDrop,
        editKey: const ValueKey('finding-driver-change-drop'),
        editTooltip: 'menu_change_drop'.tr(),
      ),
    ];
    return _FindingCard(
      key: const ValueKey('finding-driver-route'),
      child: Column(
        children: [
          RouteTimeline(
            points: points,
            addressMaxLines: 2,
            addressKey: const ValueKey('finding-driver-route-address'),
          ),
          if (onViewDetails != null) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              key: const ValueKey('finding-driver-view-details'),
              onPressed: onViewDetails,
              icon: Icon(
                Icons.format_list_bulleted_rounded,
                size: 20,
                color: colorsecondary,
              ),
              label: Text('view_details'.tr()),
              style: TextButton.styleFrom(
                foregroundColor: colorsecondary,
                textStyle: const TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Payment method + quoted fare with "View Breakup" (opens Order details).
/// Customers pay after delivery (UPI on the Payment screen).
class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.fare, required this.onViewBreakup});

  final double fare;
  final VoidCallback onViewBreakup;

  @override
  Widget build(BuildContext context) {
    final amount = intl.NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: fare == fare.roundToDouble() ? 0 : 2,
    ).format(fare);
    return _FindingCard(
      key: const ValueKey('finding-driver-payment'),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F5F7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.asset(CommonImages.rupees),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'payment_pay_after_delivery'.tr(),
                  style: const TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F2937),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'payment_method_label'.tr(),
                  style: const TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: 14,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amount.localizeDigits(context),
                key: const ValueKey('finding-driver-fare'),
                style: const TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 3),
              InkWell(
                key: const ValueKey('finding-driver-view-breakup'),
                onTap: onViewBreakup,
                child: Text(
                  'view_breakup'.tr(),
                  style: TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colorsecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Facing issues? Contact Support" row, then Cancel Trip.
class _SupportCard extends StatelessWidget {
  const _SupportCard({required this.onContactSupport, this.onCancel});

  final VoidCallback onContactSupport;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) => _FindingCard(
    padding: EdgeInsets.fromLTRB(14, 14, 14, onCancel == null ? 14 : 6),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F5F7),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Image.asset(CommonImages.support_services),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'facing_issues'.tr(),
                  style: const TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F2937),
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('finding-driver-contact-support'),
                onPressed: onContactSupport,
                style: TextButton.styleFrom(
                  foregroundColor: colorsecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  textStyle: const TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text('contact_support'.tr()),
              ),
            ],
          ),
        ),
        if (onCancel != null) const SizedBox(height: 4),
        if (onCancel != null)
          TextButton(
            key: const ValueKey('finding-driver-cancel'),
            onPressed: onCancel,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFBE123C),
              textStyle: const TextStyle(
                fontFamily: Fonts.fontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Text('cancel_trip'.tr()),
          ),
      ],
    ),
  );
}
