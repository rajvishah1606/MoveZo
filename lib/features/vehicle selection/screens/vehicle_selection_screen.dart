import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shimmer/shimmer.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/widgets/legal_consent.dart';
import '../../../core/services/google_routes_service.dart';
import '../../../core/widgets/movezo_dashed_line.dart';
import '../../../core/widgets/vehicle_image.dart';
import '../../../routes/app_navigator.dart';
import 'package:image_picker/image_picker.dart';

import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../flex15/flex_booking_flow.dart';
import '../../finding_driver/screens/finding_driver_screen.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../office_shifting/widgets/office_flow_widgets.dart';
import '../../home/provider/home_provider.dart';
import '../provider/vehicle_selection_provider.dart';
import '../../order/rebook/booking_memory.dart';
import '../../order/rebook/open_search_check.dart';
import '../../referral/services/referral_service.dart';
import '../model/pickup_mode.dart';
import '../widgets/pickup_mode_sheet.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import '../widgets/coupon_row.dart';
import '../widgets/scheduled_job_added_dialog.dart';
import '../../order/screens/order_details_screen.dart';
import '../widgets/vehicle_info_sheet.dart';
import '../../../core/widgets/route_point_marker.dart';
import '../../../core/utlis/delivery_slot.dart';
import '../../finding_driver/widgets/fare_summary_sheet.dart';

class VehicleSelectionScreen extends StatelessWidget {
  const VehicleSelectionScreen({
    this.estimate,
    this.nextScreen,
    this.isScheduled = false,
    this.receiverName,
    this.receiverPhone,
    this.request,
    this.requestFiles = const [],
    super.key,
  });

  /// The pricing request behind [estimate]. Wait & Save re-quotes it with
  /// `isFlex: true`; without it (e.g. shifting) every booking is Instant.
  final PricingEstimateRequest? request;
  final List<XFile> requestFiles;

  /// Receiver from Add More Details, kept for Order details while searching.
  final String? receiverName;
  final String? receiverPhone;

  final PricingEstimateResponse? estimate;
  final Widget? nextScreen;

  /// True when the customer chose Schedule on Fare Estimation.
  final bool isScheduled;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) =>
        VehicleSelectionProvider(estimate: estimate, isScheduled: isScheduled),
    child: Consumer<VehicleSelectionProvider>(
      builder: (context, provider, _) => Scaffold(
        backgroundColor: colorbackground,
        appBar: OfficeFlowAppBar(
          title: 'vehicle_selection_title'.tr(),
          subtitle: 'vehicle_selection_subtitle'.tr(),
        ),
        body: provider.estimate == null
            ? const _EmptyEstimate()
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  MovezoLayout.pageHorizontalPadding,
                  8,
                  MovezoLayout.pageHorizontalPadding,
                  24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _VehicleMap(route: provider.estimate!.route),
                    const SizedBox(height: 23),
                    _TripSummary(estimate: provider.estimate!),
                    const SizedBox(height: 23),
                    // _CapacityShare(provider: provider),
                    // const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'available_vehicles'.tr(),
                            style: TextStyle(
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.w700,
                              fontFamily: Fonts.satoshiBold,
                            ),
                          ),
                        ),
                        if (provider.showPickupModePill)
                          _PickupModePill(
                            mode: provider.defaultPickupMode!,
                            onChange: () =>
                                _choosePickupMode(context, provider),
                          ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    if (provider.hidesVehiclesForStops) ...[
                      Text(
                        'vehicle_stops_limit_note'.tr(
                          args: ['${provider.estimate!.route.stops.length}'],
                        ),
                        key: const ValueKey('vehicle-stops-limit-note'),
                        style: officeText(12, FontWeight.w400),
                      ),
                      const SizedBox(height: 10),
                    ],
                    ...provider.vehicles.map(
                      (vehicle) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _VehicleCard(
                              vehicle: vehicle,
                              selected:
                                  provider.selectedVehicleId == vehicle.id,
                              lowestFare: provider.isLowestFare(vehicle),
                              onTap: () => provider.selectVehicle(vehicle.id),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        bottomNavigationBar: provider.selectedVehicle == null
            ? null
            : SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (estimate != null && request != null)
                      CouponRow(request: request!, files: requestFiles),
                    // Shifting bookings (no estimate) have their own terms.
                    if (estimate != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          MovezoLayout.pageHorizontalPadding,
                          8,
                          MovezoLayout.pageHorizontalPadding,
                          4,
                        ),
                        child: LegalConsentRow(
                          lead: 'legal_goods_confirm'.tr(),
                          documents: const [LegalDocument.prohibitedGoods],
                          tail: '.',
                          value: provider.goodsDeclared,
                          onChanged: provider.setGoodsDeclared,
                          error: provider.showDeclarationError
                              ? 'legal_goods_required'.tr()
                              : null,
                        ),
                      ),
                    if (provider.isScheduled && request?.scheduledAt != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          'scheduled_fare_fixed'.tr(),
                          key: const ValueKey('vehicle-scheduled-fare-label'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                      ),
                    OfficePrimaryButton(
                      key: const ValueKey('vehicle-find-driver'),
                      label:
                          provider.isScheduled && request?.scheduledAt != null
                          ? (provider.isFindingDriver ||
                                    provider.isStartingBooking
                                ? 'scheduled_booking'.tr()
                                : 'scheduled_book_for'.tr(
                                    args: [
                                      DeliverySlots.range(request!.scheduledAt),
                                    ],
                                  ))
                          : provider.isFindingDriver ||
                                provider.isStartingBooking
                          ? 'Finding Driver...'
                          : 'Find Driver',
                      isLoading: provider.isStartingBooking,
                      onPressed:
                          provider.isFindingDriver || provider.isStartingBooking
                          ? () {}
                          : () async {
                              if (estimate == null && nextScreen != null) {
                                AppNavigator.pushRoute(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => nextScreen!,
                                  ),
                                );
                                return;
                              }
                              if (!provider.requireGoodsDeclaration()) return;
                              // The slot may have closed while choosing.
                              final slot = request?.scheduledAt;
                              if (provider.isScheduled &&
                                  slot != null &&
                                  !DeliverySlots.isOpen(slot)) {
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text('v_schedule_lead'.tr()),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                return;
                              }
                              // An earlier booking may still be searching.
                              provider.setStartingBooking(true);
                              final goOn = await confirmSecondBooking(context);
                              provider.setStartingBooking(false);
                              if (!goOn || !context.mounted) return;
                              // P-02: ask Instant / Wait & Save first unless
                              // the customer saved a default.
                              if (await provider.needsPickupModeChoice()) {
                                if (!context.mounted) return;
                                if (!await _choosePickupMode(
                                  context,
                                  provider,
                                )) {
                                  return;
                                }
                              }
                              if (!context.mounted) return;
                              // Wait & Save is quoted again, so it carries the
                              // promo code the customer applied.
                              final flexRequest = request?.withPromoCode(
                                provider.promoCode ?? '',
                              );
                              if (provider.pickupMode ==
                                      PickupMode.waitAndSave &&
                                  provider.flexAvailable &&
                                  flexRequest != null) {
                                provider.setStartingBooking(true);
                                await runFlexBooking(
                                  context,
                                  request: flexRequest,
                                  vehicleClass: provider.selectedVehicle!.id,
                                  vehicleName: provider.selectedVehicle?.name,
                                  files: requestFiles,
                                  receiverName: receiverName,
                                  receiverPhone: receiverPhone,
                                );
                                provider.setStartingBooking(false);
                                return;
                              }
                              final customerSocket = context
                                  .read<FindingDriverProvider>();
                              customerSocket.prepareBooking(
                                provider.estimate!,
                                vehicleClass: provider.selectedVehicle?.id,
                                vehicleName: provider.selectedVehicle?.name,
                                receiverName: receiverName,
                                receiverPhone: receiverPhone,
                                senderName: context
                                    .read<HomeProvider>()
                                    .pickupContactName,
                                senderPhone: context
                                    .read<HomeProvider>()
                                    .pickupContactPhone,
                                request: request,
                              );
                              provider.setStartingBooking(true);
                              final socketReady = await customerSocket
                                  .connect();
                              if (!context.mounted) return;
                              if (!socketReady) {
                                provider.setStartingBooking(false);
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        customerSocket.socketError ??
                                            'connection_failed'.tr(),
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                return;
                              }
                              final success = await provider.chooseVehicle();
                              provider.setStartingBooking(false);
                              if (success) {
                                customerSocket.setLoadId(provider.loadId);
                                // Kept so Book Again can repeat it.
                                final booked = request;
                                if (booked != null) {
                                  unawaited(
                                    BookingMemory.remember(
                                      request: booked,
                                      vehicleClass:
                                          provider.selectedVehicle!.id,
                                      loadId: provider.loadId,
                                      receiverName: receiverName,
                                      receiverPhone: receiverPhone,
                                      senderName:
                                          customerSocket.bookingSenderName,
                                      senderPhone:
                                          customerSocket.bookingSenderPhone,
                                    ),
                                  );
                                }
                              }
                              if (!context.mounted) return;
                              if (!success) {
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        provider.findDriverError ??
                                            'Unable to find driver',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                return;
                              }
                              // A scheduled job is not searched for now: say it
                              // is added and show it under My Orders → Upcoming.
                              if (provider.isScheduled &&
                                  request?.scheduledAt != null) {
                                customerSocket.cancelSearch();
                                final quote = provider.selectedVehicle?.quote;
                                await _showScheduledJobAdded(
                                  context,
                                  request!.scheduledAt,
                                  fare: quote == null
                                      ? null
                                      : FareSummary.fromQuote(quote).payable,
                                  orderReference: provider.orderReference,
                                  loadId: provider.loadId,
                                  pickupAddress: request!.pickup.address,
                                  dropAddress: request!.drop.address,
                                  distanceKm: request!.distanceKm,
                                );
                                return;
                              }
                              AppNavigator.pushRoute(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      nextScreen ?? const FindingDriverScreen(),
                                ),
                              );
                            },
                    ),
                  ],
                ),
              ),
      ),
    ),
  );
}

/// Shows the Booking Scheduled sheet, then returns to the dashboard:
/// View Booking opens the booking's details over My Orders → Upcoming,
/// My Bookings shows that tab, and close goes Home.
Future<void> _showScheduledJobAdded(
  BuildContext context,
  DateTime scheduledAt, {
  double? fare,
  String? orderReference,
  String? loadId,
  String? pickupAddress,
  String? dropAddress,
  double? distanceKm,
}) async {
  final action = await showScheduledJobAddedDialog(
    context,
    scheduledAt,
    fare: fare,
    orderReference: orderReference,
    pickupAddress: pickupAddress,
    dropAddress: dropAddress,
    distanceKm: distanceKm,
  );
  if (!context.mounted) return;
  final dashboard = context.read<DashboardProvider>();
  if (action == ScheduledBookedAction.close) {
    dashboard.updateIndex(0);
  } else {
    dashboard.showUpcomingOrders();
  }
  AppNavigator.popToFirst(context);
  if (action == ScheduledBookedAction.viewBooking && loadId != null) {
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailsScreen(
          orderLabel: orderReference ?? loadId,
          statusLabel: 'upcoming_status_scheduled'.tr(),
          loadId: loadId,
        ),
      ),
    );
  }
}

/// Opens the P-02 Instant / Wait & Save sheet; false when dismissed.
Future<bool> _choosePickupMode(
  BuildContext context,
  VehicleSelectionProvider provider,
) async {
  final vehicle = provider.selectedVehicle;
  // Flex 15 needs 3 successful referrals. The server still decides at
  // booking; this only locks the card when the count is known and short.
  FlexReferralLock? lock;
  try {
    final summary = await ReferralService().loadMine();
    if (summary.successfulKnown && summary.successfulReferrals < 3) {
      lock = (done: summary.successfulReferrals, needed: 3);
    }
  } catch (_) {
    // Unknown: leave the card open and let the server decide.
  }
  if (!context.mounted) return false;
  final choice = await showPickupModeSheet(
    context,
    vehicleImageUrl: vehicle?.imageUrl ?? '',
    initialMode: lock != null && provider.pickupMode == PickupMode.waitAndSave
        ? PickupMode.instant
        : provider.pickupMode,
    initialMakeDefault: provider.defaultPickupMode != null,
    referralLock: lock,
  );
  if (choice == null) return false;
  await provider.setPickupMode(choice.mode, makeDefault: choice.makeDefault);
  return true;
}

/// Saved default (P-02): "Instant" / "Wait & Save" with a Change action.
class _PickupModePill extends StatelessWidget {
  const _PickupModePill({required this.mode, required this.onChange});

  final PickupMode mode;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: vehicleChipColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          mode.labelKey.tr(),
          style: officeText(11, FontWeight.w700, vehicleChipTextColor),
        ),
      ),
      TextButton(
        onPressed: onChange,
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          foregroundColor: colorsecondary,
        ),
        child: Text(
          'pickup_mode_change'.tr(),
          style: officeText(12, FontWeight.w700, colorsecondary),
        ),
      ),
    ],
  );
}

class _EmptyEstimate extends StatelessWidget {
  const _EmptyEstimate();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: MovezoLayout.pageHorizontalPadding,
        vertical: 24,
      ),
      child: Text(
        'vehicle_pricing_unavailable'.tr(),
        textAlign: TextAlign.center,
      ),
    ),
  );
}

class _VehicleMap extends StatefulWidget {
  const _VehicleMap({required this.route});

  final PricingRoute route;

  @override
  State<_VehicleMap> createState() => _VehicleMapState();
}

class _VehicleMapState extends State<_VehicleMap> with WidgetsBindingObserver {
  GoogleMapController? _controller;
  late List<LatLng> _routePoints;
  bool _mapReady = false;
  bool _routeSettled = false;
  Timer? _loadingTimeout;

  /// Null until checked (and in tests without the location plugin).
  _LocationAccess? _locationAccess;

  PricingRoute get route => widget.route;
  bool get _isLoading => !_mapReady || !_routeSettled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _routePoints = const [];
    _loadRoadRoute();
    _checkLocationAccess();
    // Never leave the skeleton up if tiles or routing stall.
    _loadingTimeout = Timer(const Duration(seconds: 8), () {
      if (mounted && _isLoading) {
        setState(() {
          _mapReady = true;
          _routeSettled = true;
        });
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check after the customer returns from Settings.
    if (state == AppLifecycleState.resumed) _checkLocationAccess();
  }

  Future<void> _checkLocationAccess() async {
    try {
      final _LocationAccess access;
      if (!await Geolocator.isLocationServiceEnabled()) {
        access = _LocationAccess.serviceOff;
      } else {
        access = switch (await Geolocator.checkPermission()) {
          LocationPermission.always ||
          LocationPermission.whileInUse => _LocationAccess.granted,
          LocationPermission.deniedForever => _LocationAccess.deniedForever,
          _ => _LocationAccess.denied,
        };
      }
      if (mounted) setState(() => _locationAccess = access);
    } catch (_) {
      // Location plugin unavailable; the route map works without it.
    }
  }

  Future<void> _enableLocation() async {
    try {
      switch (_locationAccess) {
        case _LocationAccess.serviceOff:
          await Geolocator.openLocationSettings();
        case _LocationAccess.deniedForever:
          await Geolocator.openAppSettings();
        default:
          await Geolocator.requestPermission();
          await _checkLocationAccess();
      }
    } catch (_) {
      // Settings could not be opened; the banner stays.
    }
  }

  LatLng get _pickup => LatLng(route.pickup.lat, route.pickup.lng);
  LatLng get _drop => LatLng(route.drop.lat, route.drop.lng);

  /// Pickup, every intermediate stop in order, then the final drop.
  List<LatLng> get _allPoints => [
    _pickup,
    ...route.stops.map((stop) => LatLng(stop.lat, stop.lng)),
    _drop,
  ];

  Future<void> _loadRoadRoute() async {
    try {
      final points = await GoogleRoutesService().routeThrough(
        points: _allPoints,
      );
      if (!mounted || points.length < 2) return;
      setState(() => _routePoints = points);
    } catch (_) {
      // Keep markers visible, but never present a direct segment as a road.
    } finally {
      if (mounted) setState(() => _routeSettled = true);
    }
  }

  Future<void> _showCompleteRoute(GoogleMapController controller) async {
    final points = _allPoints;
    final latitudes = points.map((point) => point.latitude);
    final longitudes = points.map((point) => point.longitude);
    final southWest = LatLng(
      latitudes.reduce((a, b) => a < b ? a : b),
      longitudes.reduce((a, b) => a < b ? a : b),
    );
    final northEast = LatLng(
      latitudes.reduce((a, b) => a > b ? a : b),
      longitudes.reduce((a, b) => a > b ? a : b),
    );
    if (southWest == northEast) {
      await controller.animateCamera(CameraUpdate.newLatLngZoom(_pickup, 15));
      return;
    }
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(southwest: southWest, northeast: northEast),
        56,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _loadingTimeout?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pickup = LatLng(route.pickup.lat, route.pickup.lng);
    final drop = LatLng(route.drop.lat, route.drop.lng);
    final center = LatLng(
      (pickup.latitude + drop.latitude) / 2,
      (pickup.longitude + drop.longitude) / 2,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 320,
        child: Stack(
          children: [
            Positioned.fill(
              child: GoogleMap(
                initialCameraPosition: CameraPosition(target: center, zoom: 12),
                onMapCreated: (controller) async {
                  _controller = controller;
                  await _showCompleteRoute(controller);
                  if (mounted) setState(() => _mapReady = true);
                },
                zoomControlsEnabled: false,
                myLocationEnabled: _locationAccess == _LocationAccess.granted,
                myLocationButtonEnabled: false,
                mapToolbarEnabled: false,
                markers: {
                  Marker(
                    markerId: const MarkerId('pickup'),
                    position: pickup,
                    infoWindow: InfoWindow(
                      title: 'recent_pickup'.tr(),
                      snippet: route.pickup.address,
                    ),
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueBlue,
                    ),
                  ),
                  for (final (index, stop) in route.stops.indexed)
                    Marker(
                      markerId: MarkerId('stop-$index'),
                      position: LatLng(stop.lat, stop.lng),
                      infoWindow: InfoWindow(
                        title: '${index + 1}',
                        snippet: stop.address,
                      ),
                      icon: BitmapDescriptor.defaultMarkerWithHue(
                        BitmapDescriptor.hueOrange,
                      ),
                    ),
                  Marker(
                    markerId: const MarkerId('drop'),
                    position: drop,
                    infoWindow: InfoWindow(
                      title: 'recent_drop'.tr(),
                      snippet: route.drop.address,
                    ),
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueRed,
                    ),
                  ),
                },
                polylines: _routePoints.length < 2
                    ? const <Polyline>{}
                    : {
                        Polyline(
                          polylineId: const PolylineId('pickup-to-drop'),
                          points: _routePoints,
                          color: colorsecondary,
                          width: 5,
                          geodesic: false,
                          startCap: Cap.roundCap,
                          endCap: Cap.roundCap,
                          jointType: JointType.round,
                        ),
                      },
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_isLoading,
                child: AnimatedOpacity(
                  opacity: _isLoading ? 1 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: const _MapSkeleton(),
                ),
              ),
            ),
            if (!_isLoading &&
                _locationAccess != null &&
                _locationAccess != _LocationAccess.granted)
              Positioned(
                left: 10,
                right: 10,
                top: 10,
                child: _LocationPermissionBanner(onEnable: _enableLocation),
              ),
          ],
        ),
      ),
    );
  }
}

enum _LocationAccess { granted, denied, deniedForever, serviceOff }

/// Shimmer placeholder shown until the map and its road route are ready.
class _MapSkeleton extends StatelessWidget {
  const _MapSkeleton();

  @override
  Widget build(BuildContext context) => Shimmer.fromColors(
    baseColor: Colors.grey.shade300,
    highlightColor: Colors.grey.shade100,
    child: Container(color: Colors.white),
  );
}

/// Non-blocking prompt: the route map works without location access, which
/// only adds the customer's own position.
class _LocationPermissionBanner extends StatelessWidget {
  const _LocationPermissionBanner({required this.onEnable});

  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) => Material(
    color: colorWhite,
    elevation: 2,
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      child: Row(
        children: [
          Icon(Icons.location_off_outlined, size: 18, color: colorsecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'map_location_needed'.tr(),
              style: officeText(12, FontWeight.w600, vehicleTitleColor),
            ),
          ),
          TextButton(
            onPressed: onEnable,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: colorsecondary,
            ),
            child: Text(
              'map_location_enable'.tr(),
              style: officeText(12, FontWeight.w700, colorsecondary),
            ),
          ),
        ],
      ),
    ),
  );
}

class _TripSummary extends StatelessWidget {
  const _TripSummary({required this.estimate});

  final PricingEstimateResponse estimate;

  @override
  Widget build(BuildContext context) => OfficeCard(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    // child: Row(
    //   children: [
    //     Expanded(
    //       child: Column(
    //         crossAxisAlignment: CrossAxisAlignment.start,
    //         children: [
    //           Text(
    //             '•  ${estimate.route.pickup.address}',
    //             maxLines: 1,
    //             overflow: TextOverflow.ellipsis,
    //             style: officeText(10, FontWeight.w700),
    //           ),
    //           Text(
    //             '•  ${estimate.route.drop.address}',
    //             maxLines: 1,
    //             overflow: TextOverflow.ellipsis,
    //             style: officeText(10, FontWeight.w700),
    //           ),
    //         ],
    //       ),
    //     ),
    //     const SizedBox(width: 8),
    //     Column(
    //       crossAxisAlignment: CrossAxisAlignment.end,
    //       children: [
    //         Text('Estimated Distance', style: officeText(8, FontWeight.w400)),
    //         Text(
    //           '${_compactNumber(estimate.route.estimatedDistanceKm)} KM',
    //           style: officeText(10, FontWeight.w700),
    //         ),
    //         if (estimate.route.scheduledAt != null)
    //           Text(
    //             _scheduleLabel(estimate.route.scheduledAt!),
    //             style: officeText(8, FontWeight.w400),
    //           ),
    //       ],
    //     ),
    //   ],
    // ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: _RouteTimeline(
            points: [
              (
                label: 'recent_pickup'.tr(),
                address: estimate.route.pickup.address,
                marker: const RoutePointMarker.pickup(size: 18),
              ),
              for (final (index, stop) in estimate.route.stops.indexed)
                (
                  label: '${'stop'.tr()} ${index + 1}',
                  address: stop.address,
                  marker: RoutePointMarker.stop(index + 1, size: 18),
                ),
              (
                label: 'recent_drop'.tr(),
                address: estimate.route.drop.address,
                marker: const RoutePointMarker.drop(size: 18),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              "label_est_distance".tr(),
              style: TextStyle(fontSize: Fonts.sizeRegular, color: colorLabel),
            ),
            Text(
              '${_compactNumber(estimate.route.estimatedDistanceKm)} KM',
              style: const TextStyle(
                fontSize: Fonts.sizeBold,
                fontWeight: FontWeight.bold,
                fontFamily: Fonts.fontFamily,
              ),
            ),
            if (estimate.route.scheduledAt != null)
              Text(
                _scheduleLabel(estimate.route.scheduledAt!),
                style: TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: colorLabel,
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Pickup → stops → drop: a small label ("Pickup", "Stop 1", "Drop") above a
/// single-line address, with a vertical dotted line joining the markers.
class _RouteTimeline extends StatelessWidget {
  const _RouteTimeline({required this.points});

  final List<({String label, String address, Widget marker})> points;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (index, point) in points.indexed)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 18,
                child: Column(
                  children: [
                    point.marker,
                    if (index != points.length - 1)
                      const Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          child: MovezoDashedLine(
                            axis: Axis.vertical,
                            color: Color(0xFFD1D5DB),
                            thickness: 2,
                            dashLength: 3,
                            gapLength: 3,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: index == points.length - 1 ? 0 : 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        point.label,
                        style: TextStyle(
                          fontSize: Fonts.sizeRegular,
                          color: colorLabel,
                        ),
                      ),
                      Text(
                        point.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: Fonts.sizeBold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _VehicleCard extends StatefulWidget {
  const _VehicleCard({
    required this.vehicle,
    required this.selected,
    required this.lowestFare,
    required this.onTap,
  });

  final VehicleModel vehicle;
  final bool selected;
  final bool lowestFare;
  final VoidCallback onTap;

  @override
  State<_VehicleCard> createState() => _VehicleCardState();
}

class _VehicleCardState extends State<_VehicleCard> {
  static const _selectionDuration = Duration(milliseconds: 360);
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final unavailable = widget.vehicle.quote.hasNoDriversNearby;
    return Opacity(
      opacity: unavailable ? 0.55 : 1,
      child: InkWell(
        onTap: unavailable ? null : widget.onTap,
        onHighlightChanged: (pressed) {
          if (_pressed == pressed) return;
          setState(() => _pressed = pressed);
        },
        borderRadius: BorderRadius.circular(12),
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        child: AnimatedScale(
          key: ValueKey('vehicle-card-transition-${widget.vehicle.id}'),
          scale: _pressed ? 0.985 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            key: ValueKey('vehicle-card-${widget.vehicle.id}'),
            duration: _selectionDuration,
            curve: Curves.easeInOutCubic,
            padding: EdgeInsets.all(widget.selected ? 16 : 12),
            decoration: BoxDecoration(
              // The selected card is plain white: only its blue border marks
              // it (no blue tint behind the vehicle).
              color: unavailable ? vehicleUnavailableCardColor : colorWhite,
              border: Border.all(
                color: widget.selected
                    ? colorsecondary
                    : vehicleCardBorderColor,
                width: widget.selected ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: AnimatedCrossFade(
              duration: _selectionDuration,
              alignment: Alignment.center,
              sizeCurve: Curves.easeInOutCubic,
              firstCurve: Curves.easeInOutCubic,
              secondCurve: Curves.easeInOutCubic,
              crossFadeState: widget.selected
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: _CompactVehicleContent(vehicle: widget.vehicle),
              secondChild: _SelectedVehicleContent(
                vehicle: widget.vehicle,
                lowestFare: widget.lowestFare,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactVehicleContent extends StatelessWidget {
  const _CompactVehicleContent({required this.vehicle});

  final VehicleModel vehicle;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 64,
    child: Row(
      children: [
        SizedBox(
          width: 93,
          height: 54,
          child: _VehicleVisual(vehicle: vehicle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      vehicle.name,
                      overflow: TextOverflow.ellipsis,
                      style: officeText(12, FontWeight.w700, vehicleTitleColor),
                    ),
                  ),
                  // The (i) button is only on the selected vehicle.
                  // if (vehicle.quote.savings.youSave > 0) ...[
                  //   const SizedBox(width: 4),
                  //   const _SavingsBadge(),
                  // ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                vehicle.capacityLabel,
                style: officeText(10, FontWeight.w400, vehicleBodyColor),
              ),
              const SizedBox(height: 3),
              Text(
                vehicle.dimensionLabel,
                overflow: TextOverflow.ellipsis,
                style: officeText(10, FontWeight.w400, vehicleBodyColor),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 84,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _FarePrice(
                text: _money(vehicle.quote),
                style: officeText(14, FontWeight.w700, vehicleTitleColor),
              ),
              _DriverAvailability(quote: vehicle.quote),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SelectedVehicleContent extends StatelessWidget {
  const _SelectedVehicleContent({
    required this.vehicle,
    required this.lowestFare,
  });

  final VehicleModel vehicle;
  final bool lowestFare;

  @override
  Widget build(BuildContext context) {
    final quote = vehicle.quote;
    final chips = vehicle.highlightChips(lowestFare: lowestFare);
    return SizedBox(
      height: 122,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 132,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            vehicle.name,
                            overflow: TextOverflow.ellipsis,
                            style: officeText(
                              13,
                              FontWeight.w700,
                              vehicleTitleColor,
                            ),
                          ),
                        ),
                        VehicleInfoButton(
                          vehicleClass: vehicle.id,
                          imageUrl: vehicle.imageUrl,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      vehicle.capacityLabel,
                      style: officeText(8, FontWeight.w400, vehicleBodyColor),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      vehicle.dimensionLabel,
                      overflow: TextOverflow.ellipsis,
                      style: officeText(8, FontWeight.w400, vehicleBodyColor),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: 86,
                  child: _VehicleVisual(vehicle: vehicle),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 72,
                height: 86,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _SelectedFare(quote: quote),
                          _DriverAvailability(quote: quote),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          if (chips.isNotEmpty)
            Row(
              children: chips
                  .map(
                    (tag) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 5),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: vehicleChipColor,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            tag,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: officeText(
                              11,
                              FontWeight.w600,
                              vehicleChipTextColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }
}

/// Selected card's fare: with a coupon the discounted amount, the original
/// struck through above it.
class _SelectedFare extends StatelessWidget {
  const _SelectedFare({required this.quote});

  final VehicleQuote quote;

  @override
  Widget build(BuildContext context) {
    // `quote.total` is what the backend says is payable (promo code already
    // taken off); the saving, when it sends one, is only shown.
    final discount = quote.promoDiscount;
    final style = officeText(15, FontWeight.w700, vehicleTitleColor);
    if (discount <= 0) return _FarePrice(text: _money(quote), style: style);
    return Column(
      key: const ValueKey('vehicle-discounted-fare'),
      mainAxisSize: MainAxisSize.min,
      children: [
        _FarePrice(
          text: _moneyValue(quote.total + discount, quote.currency),
          style: officeText(
            11,
            FontWeight.w500,
            vehicleBodyColor,
          ).copyWith(decoration: TextDecoration.lineThrough),
        ),
        _FarePrice(text: _money(quote), style: style),
      ],
    );
  }
}

/// Fare amount kept on a single line; long amounts (e.g. ₹10,32,331) scale
/// down to the price column instead of wrapping digits onto a second line.
class _FarePrice extends StatelessWidget {
  const _FarePrice({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, softWrap: false, style: style),
  );
}

/// Nearest-driver ETA ("3 min away") or "No drivers nearby" under the fare,
/// shown only when the pricing estimate carries driver availability.
class _DriverAvailability extends StatelessWidget {
  const _DriverAvailability({required this.quote});

  final VehicleQuote quote;

  @override
  Widget build(BuildContext context) {
    final eta = quote.etaMinutes;
    final String label;
    final Color color;
    if (quote.hasNoDriversNearby) {
      label = 'vehicle_no_drivers'.tr();
      color = vehicleUnavailableTextColor;
    } else if (eta != null) {
      label = 'vehicle_eta_min_away'.tr(args: ['${eta < 1 ? 1 : eta}']);
      color = vehicleEtaColor;
    } else {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: officeText(8, FontWeight.w600, color),
        ),
      ),
    );
  }
}

class _VehicleVisual extends StatelessWidget {
  const _VehicleVisual({required this.vehicle});

  final VehicleModel vehicle;

  @override
  Widget build(BuildContext context) =>
      VehicleImage(imageUrl: vehicle.imageUrl, semanticLabel: vehicle.name);
}

// class _SavingsBadge extends StatelessWidget {
//   const _SavingsBadge();
//
//   @override
//   Widget build(BuildContext context) => Container(
//     padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
//     decoration: BoxDecoration(
//       color: vehicleSavingBackgroundColor,
//       borderRadius: BorderRadius.circular(3),
//     ),
//     child: Text(
//       'Save by Pooling',
//       style: officeText(9, FontWeight.w500, vehicleSavingColor),
//     ),
//   );
// }

String _money(VehicleQuote quote) => _moneyValue(quote.total, quote.currency);

String _moneyValue(double value, String currency) =>
    NumberFormat.simpleCurrency(
      locale: 'en_IN',
      name: currency,
      decimalDigits: value == value.roundToDouble() ? 0 : 2,
    ).format(value);

String _compactNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

String _scheduleLabel(DateTime scheduledAt) {
  final local = scheduledAt.toLocal();
  final now = DateTime.now();
  final isToday =
      local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  final time = DeliverySlots.isSlotStart(local)
      ? DeliverySlots.range(local)
      : DateFormat('hh:mm a').format(local);
  return '${isToday ? 'Today' : DateFormat('dd MMM').format(local)} • $time';
}
