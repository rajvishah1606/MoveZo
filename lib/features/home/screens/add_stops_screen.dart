import 'package:movezo/core/widgets/movezo_close_button.dart';
import 'package:movezo/core/widgets/movezo_button.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'dart:ui' as ui;
import '../../../core/widgets/route_point_marker.dart';
import '../../../core/widgets/route_rail.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../../../core/widgets/movezo_details_input_field.dart';
import '../../../core/constants/common_font.dart';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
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
  final Map<String, BitmapDescriptor> _markerIcons = {};

  static const _pickupColor = RoutePointMarker.pickupColor;
  static const _stopColor = RoutePointMarker.stopColor;
  static const _dropColor = RoutePointMarker.dropColor;

  @override
  void initState() {
    super.initState();
    _createMarkerIcons();
  }

  /// Marker key: P1..P4 (pickups), S1..S2 (stops), D (final drop).
  static String _iconKey(RouteStopKind kind, int ordinal) => switch (kind) {
    RouteStopKind.pickup => 'P$ordinal',
    RouteStopKind.stop => 'S$ordinal',
    RouteStopKind.drop => 'D',
  };

  Future<void> _createMarkerIcons() async {
    final specs = <String, Color>{
      for (var n = 1; n <= 1 + HomeProvider.maxExtraPickups; n++)
        'P$n': _pickupColor,
      for (var n = 1; n <= HomeProvider.maxIntermediateStops; n++)
        'S$n': _stopColor,
      'D': _dropColor,
    };
    for (final entry in specs.entries) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(72, 88);
      final paint = Paint()..color = entry.value;
      canvas.drawCircle(const Offset(36, 36), 28, paint);
      final pointer = Path()
        ..moveTo(22, 55)
        ..lineTo(36, 78)
        ..lineTo(50, 55)
        ..close();
      canvas.drawPath(pointer, paint);
      final painter = TextPainter(
        text: TextSpan(
          text: entry.key == 'D' ? 'D' : entry.key.substring(1),
          style: const TextStyle(
            color: Colors.white,
            fontSize: Fonts.sizeDisplay,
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
        _markerIcons[entry.key] = BitmapDescriptor.bytes(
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
    // Every intermediate stop asks what happens there.
    if (!mounted) return;
    final provider = context.read<HomeProvider>();
    final saved = provider.routeStops.firstWhere((s) => s.id == stop.id);
    if (saved.kind == RouteStopKind.stop) {
      final action = await showMovezoModalBottomSheet<StopAction>(
        context: context,
        builder: (_) => _StopActionSheet(current: provider.stopActionOf(saved)),
      );
      if (action != null && mounted) {
        provider.setStopAction(stop.id, action);
      }
    }
  }

  Future<void> _editDetails(RouteStop stop, String label) async {
    final saved = await showMovezoModalBottomSheet<_StopDetails>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StopDetailsSheet(stop: stop, title: label),
    );
    if (saved == null || !mounted) return;
    context.read<HomeProvider>().updateRouteStopDetails(
      stop.id,
      name: saved.name,
      phone: saved.phone,
      floor: saved.floor,
      instructions: saved.instructions,
    );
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
    // The estimate takes no floor or instructions for the final drop, so they
    // go to the crew in the note.
    final dropDetails = [
      destination.floor,
      destination.instructions,
    ].where((text) => text.isNotEmpty).join(', ');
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
          initialReceiverName: destination.name,
          initialReceiverPhone: destination.phone,
          initialNote: dropDetails.isEmpty
              ? ''
              : 'drop_note_prefix'.tr(args: [dropDetails]),
          stops: provider.routeStops
              .take(provider.routeStops.length - 1)
              .map(
                (stop) => PricingPoint(
                  address: stop.address,
                  pin: stop.pin,
                  lat: stop.latitude!,
                  lng: stop.longitude!,
                  action: provider.stopActionOf(stop).name,
                  receiverName: stop.name,
                  receiverPhone: stop.phone,
                  floor: stop.floor,
                  instructions: stop.instructions,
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

  /// 1-based position of the entry among entries of its own kind. Pickups
  /// start at 2 because the main pickup is Pickup 1.
  static int _ordinal(List<RouteStop> stops, int index) {
    final kind = stops[index].kind;
    final position = stops.take(index).where((s) => s.kind == kind).length + 1;
    return kind == RouteStopKind.pickup ? position + 1 : position;
  }

  static String _label(List<RouteStop> stops, int index) =>
      switch (stops[index].kind) {
        RouteStopKind.pickup => 'route_pickup_n'.tr(
          args: ['${_ordinal(stops, index)}'],
        ),
        RouteStopKind.stop => 'route_stop_n'.tr(
          args: ['${_ordinal(stops, index)}'],
        ),
        RouteStopKind.drop => 'route_final_drop'.tr(),
      };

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
        icon:
            _markerIcons['P1'] ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        infoWindow: InfoWindow(title: 'route_pickup_n'.tr(args: ['1'])),
      ),
      for (var index = 0; index < stops.length; index++)
        if (stops[index].latitude != null && stops[index].longitude != null)
          Marker(
            markerId: MarkerId('stop-${stops[index].id}'),
            position: LatLng(stops[index].latitude!, stops[index].longitude!),
            icon:
                _markerIcons[_iconKey(
                  stops[index].kind,
                  _ordinal(stops, index),
                )] ??
                BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
            infoWindow: InfoWindow(title: _label(stops, index)),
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
                    _RouteRow(
                      color: RoutePointMarker.pickupColor,
                      first: true,
                      child: _PickupTile(
                        address: provider.pickupLocationController.text,
                        name: provider.user?.fullName ?? '',
                        phone: provider.user?.phone ?? '',
                        label: 'route_pickup_n'.tr(args: ['1']),
                      ),
                    ),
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
                        return _RouteRow(
                          key: ValueKey(stop.id),
                          color: _StopRow.colorOf(stop.kind),
                          badge: switch (stop.kind) {
                            RouteStopKind.drop => 'D',
                            _ => '${_ordinal(stops, index)}',
                          },
                          last: index == stops.length - 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _StopRow(
                                stop: stop,
                                label: _label(stops, index),
                                reorderIndex: index,
                                onTap: () => _selectStop(stop),
                                onEdit: () =>
                                    _editDetails(stop, _label(stops, index)),
                                onRemove: () {
                                  provider.removeRouteStop(stop.id);
                                  _loadRoute();
                                },
                              ),
                              if (stop.kind == RouteStopKind.stop)
                                _StopActionBar(
                                  action: provider.stopActionOf(stop),
                                  onChanged: (action) =>
                                      provider.setStopAction(stop.id, action),
                                ),
                              if (_validationSubmitted &&
                                  (stop.address.isEmpty ||
                                      stop.latitude == null ||
                                      stop.longitude == null))
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 4,
                                    top: 8,
                                  ),
                                  child: Text(
                                    'select_stop_validation'.tr(),
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.error,
                                      fontSize: Fonts.sizeRegular,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (provider.canAddIntermediateStop)
                          _AddButton(
                            label: 'add_stop'.tr(),
                            onPressed: provider.addIntermediateStop,
                          ),
                      ],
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
                child: MovezoButton(
                  label: 'select_vehicle'.tr(),
                  onPressed: _continueToVehicleFlow,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One place of the route: its marker centred on the place's box, joined by
/// the app's dashed line.
class _RouteRow extends StatelessWidget {
  const _RouteRow({
    required this.color,
    required this.child,
    this.badge,
    this.first = false,
    this.last = false,
    super.key,
  });

  /// Height of every place's box.
  static const double boxHeight = 54;

  final Color color;
  final Widget child;

  /// The stop's number, or D for the drop; without it the place is a dot.
  final String? badge;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: RouteRailRow(
      color: color,
      lineHeight: boxHeight,
      first: first,
      last: last,
      marker: badge == null
          ? null
          : Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Text(
                badge!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: Fonts.sizeRegular,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
      child: Padding(padding: const EdgeInsets.only(left: 8), child: child),
    ),
  );
}

class _PickupTile extends StatelessWidget {
  const _PickupTile({
    required this.address,
    required this.name,
    required this.phone,
    required this.label,
  });
  final String address;
  final String name;
  final String phone;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: _RouteRow.boxHeight),
            padding: const EdgeInsets.only(left: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE5E5E5)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                              if (name.isNotEmpty) name,
                              if (phone.isNotEmpty) phone,
                            ].join(' · ').isEmpty
                            ? label
                            : [
                                if (name.isNotEmpty) name,
                                if (phone.isNotEmpty) phone,
                              ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: Fonts.sizeBold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: Fonts.sizeRegular),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(
                    Icons.drag_handle,
                    color: Colors.black54,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 36),
      ],
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    icon: const Icon(Icons.add_circle, size: 20),
    label: Text(
      label.toUpperCase(),
      style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black),
    ),
  );
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.stop,
    required this.label,
    required this.reorderIndex,
    required this.onTap,
    required this.onEdit,
    required this.onRemove,
  });

  final RouteStop stop;
  final String label;
  final int reorderIndex;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  static Color colorOf(RouteStopKind kind) => switch (kind) {
    RouteStopKind.pickup => RoutePointMarker.pickupColor,
    RouteStopKind.stop => RoutePointMarker.stopColor,
    RouteStopKind.drop => RoutePointMarker.dropColor,
  };

  @override
  Widget build(BuildContext context) {
    final isDrop = stop.kind == RouteStopKind.drop;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              constraints: const BoxConstraints(minHeight: _RouteRow.boxHeight),
              padding: const EdgeInsets.only(left: 14),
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
                            'route_where_is'.tr(args: [label]),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFC5C5C8),
                              fontSize: Fonts.sizeRegular,
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    label,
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
                                  [
                                    if (stop.floor.isNotEmpty) stop.floor,
                                    stop.address,
                                  ].join(', '),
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
                  ),
                  if (stop.address.isNotEmpty)
                    IconButton(
                      onPressed: onEdit,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: Colors.black54,
                        size: 18,
                      ),
                    ),
                  ReorderableDragStartListener(
                    index: reorderIndex,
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
          child: isDrop
              ? null
              : IconButton(
                  onPressed: onRemove,
                  icon: const AppImageIcon(
                    CommonImages.clear,
                    color: Colors.black54,
                    size: 20,
                  ),
                ),
        ),
      ],
    );
  }
}

class _StopDetails {
  const _StopDetails({
    required this.name,
    required this.phone,
    required this.floor,
    required this.instructions,
  });
  final String name;
  final String phone;
  final String floor;
  final String instructions;
}

/// Contact person, floor/building and instructions for one location.
class _StopDetailsSheet extends StatefulWidget {
  const _StopDetailsSheet({required this.stop, required this.title});

  final RouteStop stop;
  final String title;

  @override
  State<_StopDetailsSheet> createState() => _StopDetailsSheetState();
}

class _StopDetailsSheetState extends State<_StopDetailsSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.stop.name);
  late final _phone = TextEditingController(
    text: widget.stop.phone.replaceFirst(RegExp(r'^\+?91'), ''),
  );
  late final _floor = TextEditingController(text: widget.stop.floor);
  late final _instructions = TextEditingController(
    text: widget.stop.instructions,
  );

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _floor.dispose();
    _instructions.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _StopDetails(
        name: _name.text,
        phone: _phone.text.isEmpty ? '' : '+91${_phone.text}',
        floor: _floor.text,
        instructions: _instructions.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: const TextStyle(
                              fontFamily: Fonts.fontFamily,
                              fontSize: Fonts.sizeTitle,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1F1F1F),
                            ),
                          ),
                          if (widget.stop.address.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              widget.stop.address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: Fonts.sizeRegular,
                                color: Color(0xFF6B7280),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    MovezoCloseButton(
                      key: const ValueKey('stop-details-close'),
                      onTap: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                MovezoDetailsInputField(
                  icon: CommonImages.user,
                  label: 'route_contact_name'.tr(),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 12),
                MovezoDetailsInputField(
                  icon: CommonImages.phone,
                  label: 'route_contact_phone'.tr(),
                  controller: _phone,
                  isPhone: true,
                  // Optional, but a number that is typed must be valid.
                  validator: (value) =>
                      (value ?? '').isEmpty ||
                          RegExp(r'^[6-9]\d{9}$').hasMatch(value!)
                      ? null
                      : 'route_contact_phone_invalid'.tr(),
                ),
                const SizedBox(height: 12),
                MovezoDetailsInputField(
                  icon: CommonImages.office,
                  label: 'route_floor'.tr(),
                  controller: _floor,
                ),
                const SizedBox(height: 12),
                MovezoDetailsInputField(
                  icon: CommonImages.chat_Square,
                  label: 'route_instructions'.tr(),
                  controller: _instructions,
                  maxLines: 3,
                ),
                const SizedBox(height: 20),
                MovezoSheetPrimaryButton(
                  key: const ValueKey('stop-details-save'),
                  label: 'route_save_details'.tr(),
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StopActionBar extends StatelessWidget {
  const _StopActionBar({required this.action, required this.onChanged});

  final StopAction action;
  final ValueChanged<StopAction> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'stop_action_label'.tr(),
          style: const TextStyle(
            fontSize: Fonts.sizeRegular,
            color: Color(0xFF64748B),
          ),
        ),
        for (final option in StopAction.values)
          ChoiceChip(
            key: ValueKey('stop-action-${option.name}'),
            label: Text('stop_action_${option.name}'.tr()),
            selected: action == option,
            visualDensity: VisualDensity.compact,
            onSelected: (_) => onChanged(option),
          ),
      ],
    ),
  );
}

/// "What happens at this stop?" popup after choosing a stop's
/// address: Pickup or Drop.
class _StopActionSheet extends StatelessWidget {
  const _StopActionSheet({required this.current});

  final StopAction current;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'stop_action_title'.tr(),
            style: const TextStyle(
              fontSize: Fonts.sizeTitle,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          for (final option in StopAction.values) ...[
            InkWell(
              key: ValueKey('stop-action-sheet-${option.name}'),
              borderRadius: BorderRadius.circular(10),
              onTap: () => Navigator.pop(context, option),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: current == option
                      ? const Color(0xFFF5F7FE)
                      : const Color(0xFFF8F8F8),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: current == option
                        ? colorsecondary
                        : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'stop_action_${option.name}'.tr(),
                            style: const TextStyle(
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'stop_action_${option.name}_body'.tr(),
                            style: const TextStyle(
                              fontSize: Fonts.sizeRegular,
                              color: Color(0xFF4F4F53),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      current == option
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: current == option
                          ? colorsecondary
                          : const Color(0xFFBDBDBD),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    ),
  );
}
