import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'dart:ui' as ui;
import '../../../core/constants/common_font.dart';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/services/google_routes_service.dart';
import '../../../features/address/model/recent_address_model.dart';
import '../../../routes/app_navigator.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../fare estimation/screens/fare_estimation_screen.dart';
import '../provider/home_provider.dart';

class AddStopsScreen extends StatefulWidget {
  const AddStopsScreen({super.key});

  @override
  State<AddStopsScreen> createState() => _AddStopsScreenState();
}

class _AddStopsScreenState extends State<AddStopsScreen> {
  bool _validationSubmitted = false;
  GoogleMapController? _mapController;
  List<LatLng> _routePoints = const [];
  bool _isLoadingRoute = false;
  final Map<int, BitmapDescriptor> _numberedStopIcons = {};

  @override
  void initState() {
    super.initState();
    _createNumberedStopIcons();
  }

  Future<void> _createNumberedStopIcons() async {
    for (var number = 1; number <= HomeProvider.maximumStops; number++) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(72, 88);
      final paint = Paint()..color = const Color(0xFFE83B4E);
      canvas.drawCircle(const Offset(36, 36), 28, paint);
      final pointer = Path()
        ..moveTo(22, 55)
        ..lineTo(36, 78)
        ..lineTo(50, 55)
        ..close();
      canvas.drawPath(pointer, paint);
      final painter = TextPainter(
        text: TextSpan(
          text: '$number',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(36 - painter.width / 2, 36 - painter.height / 2),
      );
      final image = await recorder.endRecording().toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data != null) {
        _numberedStopIcons[number] = BitmapDescriptor.bytes(
          data.buffer.asUint8List(),
          width: 36,
          height: 44,
        );
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _selectStop(RouteStop stop) async {
    final result = await AppNavigator.pushRoute<SelectedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => PlaceSearchScreen(
          title: 'search_stop'.tr(),
          purpose: RecentAddressType.drop,
          returnSelection: true,
        ),
      ),
    );
    if (result == null || !mounted) return;
    context.read<HomeProvider>().updateRouteStop(
      stop.id,
      address: result.address,
      latitude: result.latitude,
      longitude: result.longitude,
      pin: result.pincode,
      name: result.name,
      phone: result.phone,
      city: result.city,
    );
    await _loadRoute();
  }

  Future<void> _loadRoute() async {
    if (!mounted) return;
    final provider = context.read<HomeProvider>();
    final points = <LatLng>[
      if (provider.pickupLatitude != null && provider.pickupLongitude != null)
        LatLng(provider.pickupLatitude!, provider.pickupLongitude!),
      ...provider.routeStops
          .where((stop) => stop.latitude != null && stop.longitude != null)
          .map((stop) => LatLng(stop.latitude!, stop.longitude!)),
    ];
    setState(() {
      _routePoints = const [];
      _isLoadingRoute = points.length > 1;
    });
    if (points.length > 1) {
      try {
        final roadPoints = await GoogleRoutesService().routeThrough(
          points: points,
        );
        if (mounted && roadPoints.length > 1) {
          setState(() => _routePoints = roadPoints);
        }
      } catch (_) {
        // Keep markers visible, but never misrepresent a direct segment as a road.
      } finally {
        if (mounted) setState(() => _isLoadingRoute = false);
      }
    }
    await _fitMarkers();
  }

  void _continueToVehicleFlow() {
    final provider = context.read<HomeProvider>();
    final incomplete = provider.routeStops.any(
      (stop) =>
          stop.address.isEmpty ||
          stop.latitude == null ||
          stop.longitude == null,
    );
    if (incomplete) {
      setState(() => _validationSubmitted = true);
      return;
    }
    final destination = provider.routeStops.last;
    final pickupLatitude = provider.pickupLatitude;
    final pickupLongitude = provider.pickupLongitude;
    // No two stops in a row, and the drop at least 1 km from the pickup.
    final route = [
      if (pickupLatitude != null && pickupLongitude != null)
        (pickupLatitude, pickupLongitude),
      for (final stop in provider.routeStops) (stop.latitude!, stop.longitude!),
    ];
    bool same((double, double) a, (double, double) b) =>
        InputValidators.isSamePlace(a.$1, a.$2, b.$1, b.$2);
    String? routeError;
    for (var i = 1; i < route.length; i++) {
      if (same(route[i - 1], route[i])) routeError = 'v_stop_same';
    }
    if (pickupLatitude != null &&
        pickupLongitude != null &&
        InputValidators.isDropTooClose(
          pickupLatitude,
          pickupLongitude,
          destination.latitude!,
          destination.longitude!,
        )) {
      routeError = 'v_drop_too_close';
    }
    if (routeError != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(routeError.tr())));
      return;
    }
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => FareEstimationScreen(
          pickupAddress: provider.pickupLocationController.text,
          pickupLatLng:
              provider.pickupLatitude != null &&
                  provider.pickupLongitude != null
              ? LatLng(provider.pickupLatitude!, provider.pickupLongitude!)
              : null,
          pickupPin: provider.pickupPin,
          dropAddress: destination.address,
          dropLatLng: LatLng(destination.latitude!, destination.longitude!),
          dropPin: destination.pin,
          stops: provider.routeStops
              .take(provider.routeStops.length - 1)
              .map(
                (stop) => PricingPoint(
                  address: stop.address,
                  pin: stop.pin,
                  lat: stop.latitude!,
                  lng: stop.longitude!,
                ),
              )
              .toList(growable: false),
        ),
      ),
    );
  }

  Future<void> _fitMarkers() async {
    final controller = _mapController;
    if (controller == null || !mounted) return;
    final provider = context.read<HomeProvider>();
    final points = <LatLng>[
      if (provider.pickupLatitude != null && provider.pickupLongitude != null)
        LatLng(provider.pickupLatitude!, provider.pickupLongitude!),
      ...provider.routeStops
          .where((stop) => stop.latitude != null && stop.longitude != null)
          .map((stop) => LatLng(stop.latitude!, stop.longitude!)),
    ];
    if (points.isEmpty) return;
    if (points.length == 1) {
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(points.first, 14),
      );
      return;
    }
    final latitudes = points.map((point) => point.latitude);
    final longitudes = points.map((point) => point.longitude);
    final bounds = LatLngBounds(
      southwest: LatLng(
        latitudes.reduce((a, b) => a < b ? a : b),
        longitudes.reduce((a, b) => a < b ? a : b),
      ),
      northeast: LatLng(
        latitudes.reduce((a, b) => a > b ? a : b),
        longitudes.reduce((a, b) => a > b ? a : b),
      ),
    );
    await controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 48));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HomeProvider>();
    final stops = provider.routeStops;
    final pickup =
        provider.pickupLatitude != null && provider.pickupLongitude != null
        ? LatLng(provider.pickupLatitude!, provider.pickupLongitude!)
        : const LatLng(23.0225, 72.5714);
    final markers = <Marker>{
      Marker(
        markerId: const MarkerId('pickup'),
        position: pickup,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      ),
      for (var index = 0; index < stops.length; index++)
        if (stops[index].latitude != null && stops[index].longitude != null)
          Marker(
            markerId: MarkerId('stop-${stops[index].id}'),
            position: LatLng(stops[index].latitude!, stops[index].longitude!),
            icon:
                _numberedStopIcons[index + 1] ??
                BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
            infoWindow: InfoWindow(title: 'Stop ${index + 1}'),
          ),
    };
    final polylines = _routePoints.length > 1
        ? <Polyline>{
            Polyline(
              polylineId: const PolylineId('all-stops-route'),
              points: _routePoints,
              color: const Color(0xFF2455F5),
              width: 6,
            ),
          }
        : <Polyline>{};

    return Scaffold(
      backgroundColor: const Color(0xFFF8F8FA),
      body: SafeArea(
        child: Column(
          children: [
            Material(
              color: Colors.white,
              elevation: 2,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  MovezoLayout.pageHorizontalPadding,
                  8,
                  MovezoLayout.pageHorizontalPadding,
                  18,
                ),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        onPressed: () => AppNavigator.pop(context),
                        icon: const Icon(Icons.arrow_back),
                      ),
                    ),
                    _PickupTile(
                      address: provider.pickupLocationController.text,
                      name: provider.user?.fullName ?? '',
                      phone: provider.user?.phone ?? '',
                    ),
                    const SizedBox(height: 8),
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: stops.length,
                      onReorderItem: (oldIndex, newIndex) {
                        provider.reorderRouteStops(oldIndex, newIndex);
                        _loadRoute();
                      },
                      itemBuilder: (context, index) {
                        final stop = stops[index];
                        return Column(
                          key: ValueKey(stop.id),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _StopRow(
                              stop: stop,
                              number: index + 1,
                              onTap: () => _selectStop(stop),
                              onRemove: () {
                                provider.removeRouteStop(stop.id);
                                _loadRoute();
                              },
                            ),
                            if (_validationSubmitted &&
                                (stop.address.isEmpty ||
                                    stop.latitude == null ||
                                    stop.longitude == null))
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 28,
                                  bottom: 8,
                                ),
                                child: Text(
                                  'select_stop_validation'.tr(),
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                    fontSize: Fonts.sizeRegular,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    if (stops.length < HomeProvider.maximumStops)
                      TextButton.icon(
                        onPressed: provider.addRouteStop,
                        icon: const Icon(Icons.add_circle, size: 20),
                        label: Text(
                          'add_stop'.tr().toUpperCase(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: MovezoLayout.pageHorizontalPadding,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: pickup,
                      zoom: 14,
                    ),
                    markers: markers,
                    polylines: polylines,
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    compassEnabled: false,
                    onMapCreated: (controller) {
                      _mapController = controller;
                      _loadRoute();
                    },
                  ),
                ),
              ),
            ),
            if (_isLoadingRoute) const LinearProgressIndicator(minHeight: 2),
            SafeArea(
              top: false,
              child: Container(
                decoration: movezoBottomSurfaceDecoration,
                padding: const EdgeInsets.symmetric(
                  horizontal: MovezoLayout.pageHorizontalPadding,
                  vertical: 20,
                ),
                child: Container(
                  width: double.infinity,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: primaryGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: TextButton(
                    onPressed: _continueToVehicleFlow,
                    child: Text(
                      'select_vehicle'.tr(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickupTile extends StatelessWidget {
  const _PickupTile({
    required this.address,
    required this.name,
    required this.phone,
  });
  final String address;
  final String name;
  final String phone;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(
          width: 28,
          child: Column(
            children: [
              Icon(Icons.circle, color: Color(0xFF25B46B), size: 11),
              SizedBox(height: 3),
              SizedBox(
                height: 30,
                child: VerticalDivider(color: Color(0xFFD6D6D6)),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE5E5E5)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                              if (name.isNotEmpty) name,
                              if (phone.isNotEmpty) phone,
                            ].join(' · ').isEmpty
                            ? 'Pickup location'
                            : [
                                if (name.isNotEmpty) name,
                                if (phone.isNotEmpty) phone,
                              ].join(' · '),
                        style: const TextStyle(
                          fontSize: Fonts.sizeBold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: Fonts.sizeRegular),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.drag_handle, color: Colors.black54),
              ],
            ),
          ),
        ),
        const SizedBox(width: 28),
      ],
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.stop,
    required this.number,
    required this.onTap,
    required this.onRemove,
  });

  final RouteStop stop;
  final int number;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE43D4F),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$number',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: Fonts.sizeBold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFFE5E5E5)),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: stop.address.isEmpty
                          ? Text(
                              'Where is your Stop $number?',
                              maxLines: 1,
                              style: const TextStyle(
                                color: Color(0xFFC5C5C8),
                                fontSize: Fonts.sizeRegular,
                              ),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (stop.name.isNotEmpty ||
                                    stop.phone.isNotEmpty)
                                  Text(
                                    [
                                      if (stop.name.isNotEmpty) stop.name,
                                      if (stop.phone.isNotEmpty) stop.phone,
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF344563),
                                      fontSize: Fonts.sizeBold,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                Text(
                                  stop.address,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF344563),
                                    fontSize: Fonts.sizeRegular,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    ReorderableDragStartListener(
                      index: number - 1,
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(
                          Icons.drag_handle,
                          color: Colors.black54,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 36,
            child: IconButton(
              onPressed: onRemove,
              icon: const AppImageIcon(
                CommonImages.clear,
                color: Colors.black54,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
