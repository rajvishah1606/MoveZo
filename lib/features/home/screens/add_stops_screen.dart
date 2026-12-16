import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/constants/vehicle_policy.dart';
import '../../../core/services/google_routes_service.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_confirm_dialog.dart';
import '../../../core/widgets/route_swap_button.dart';
import '../../../routes/app_navigator.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/booking_route.dart';
import '../widgets/route_place_sheet.dart';
import 'route_place_screen.dart';

/// Add Stop (Figma iPhone 17 - 177): pickup, stops and drop with their
/// contacts, over a map of the route. Home and Vehicle Selection both use it,
/// for instant and scheduled bookings alike. Works on a copy of [initial] and
/// returns the changed [BookingRoute] on Save Details, else null.
class AddStopsScreen extends StatefulWidget {
  const AddStopsScreen({required this.initial, this.goodsType = '', super.key});

  final BookingRoute initial;

  /// Shown after each address once the customer has chosen it.
  final String goodsType;

  @override
  State<AddStopsScreen> createState() => _AddStopsScreenState();
}

class _AddStopsScreenState extends State<AddStopsScreen> {
  static const _maxStops = VehiclePolicy.apiMaxExtraStops;
  static const _rowHeight = 61.0;
  static const _rowGap = 8.0;

  late BookingRoute _route = widget.initial;
  bool _changed = false;
  GoogleMapController? _map;
  List<LatLng> _road = const [];
  int _roadRequest = 0;
  final Map<String, BitmapDescriptor> _pins = {};

  @override
  void initState() {
    super.initState();
    _drawPins();
    _loadRoad();
  }

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }

  static RoutePlaceKind _kindAt(BookingRoute route, int index) => index == 0
      ? RoutePlaceKind.pickup
      : index == route.places.length - 1
      ? RoutePlaceKind.drop
      : RoutePlaceKind.stop;

  String _labelAt(int index) => switch (_kindAt(_route, index)) {
    RoutePlaceKind.pickup => 'recent_pickup'.tr(),
    RoutePlaceKind.stop => 'route_stop_n'.tr(args: ['$index']),
    RoutePlaceKind.drop => 'recent_drop'.tr(),
  };

  bool get _canSwap =>
      RouteSwapButton.isShownFor(stopCount: _route.stops.length);

  void _update(BookingRoute route) {
    setState(() {
      _route = route;
      _changed = true;
    });
    _loadRoad();
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );

  Future<RoutePlace?> _openSheet(
    RoutePlace place,
    RoutePlaceKind kind,
    String title,
  ) => showRoutePlaceSheet(context, place: place, kind: kind, title: title);

  Future<void> _edit(int index) async {
    final kind = _kindAt(_route, index);
    var place = _route.places[index];
    // Pickup and drop have their own screen, as everywhere else.
    if (kind != RoutePlaceKind.stop) {
      final saved = await editRoutePlace(context, place: place, kind: kind);
      if (saved != null && mounted) _update(_route.replace(index, saved));
      return;
    }
    // An empty stop starts with the search, like a new stop.
    if (!place.isSet) {
      final found = await searchRoutePlace(context, kind);
      if (found == null || !mounted) return;
      place = place.movedTo(found);
    }
    final saved = await _openSheet(place, kind, _labelAt(index));
    if (saved != null && mounted) _update(_route.replace(index, saved));
  }

  Future<void> _addStop() async {
    if (_route.stops.length >= _maxStops) {
      return _say('trip_stops_limit'.tr(args: ['$_maxStops']));
    }
    final found = await searchRoutePlace(context, RoutePlaceKind.stop);
    if (found == null || !mounted) return;
    final number = _route.stops.length + 1;
    final stop = await _openSheet(
      const RoutePlace().movedTo(found),
      RoutePlaceKind.stop,
      'route_stop_n'.tr(args: ['$number']),
    );
    if (stop == null || !mounted) return;
    _setStops([..._route.stops, stop]);
  }

  void _setStops(List<RoutePlace> stops) => _update(
    BookingRoute(pickup: _route.pickup, stops: stops, drop: _route.drop),
  );

  /// Long press and drag. The positions stay, so the place moved last becomes
  /// the drop.
  void _reorder(int from, int to) {
    final places = [..._route.stops, _route.drop];
    places.insert(to.clamp(0, places.length - 1), places.removeAt(from));
    _update(
      BookingRoute(
        pickup: _route.pickup,
        stops: places.sublist(0, places.length - 1),
        drop: places.last,
      ),
    );
  }

  void _save() {
    final error = _route.errorKey;
    if (error != null) return _say(error.tr());
    AppNavigator.pop(context, _changed ? _route : null);
  }

  Future<void> _leave() async {
    final discard = await showMovezoConfirmDialog(
      context,
      title: 'route_discard_title'.tr(),
      message: 'route_discard_body'.tr(),
      cancelLabel: 'route_keep_editing'.tr(),
      confirmLabel: 'route_discard'.tr(),
      barrierDismissible: true,
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  List<LatLng> get _points => [
    for (final place in _route.places)
      if (place.isSet) LatLng(place.lat!, place.lng!),
  ];

  Future<void> _loadRoad() async {
    final request = ++_roadRequest;
    final points = _points;
    _road = const [];
    if (points.length > 1) {
      try {
        final road = await GoogleRoutesService().routeThrough(points: points);
        // A newer change has its own request.
        if (!mounted || request != _roadRequest) return;
        setState(() => _road = road);
      } catch (_) {
        // The pins stay; a straight line would misrepresent the road.
      }
    }
    if (mounted && request == _roadRequest) await _fitMap();
  }

  Future<void> _fitMap() async {
    final map = _map;
    final points = _points;
    if (map == null || points.isEmpty) return;
    try {
      if (points.length == 1) {
        await map.animateCamera(CameraUpdate.newLatLngZoom(points.first, 14));
        return;
      }
      final lats = points.map((point) => point.latitude);
      final lngs = points.map((point) => point.longitude);
      await map.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(lats.reduce(math.min), lngs.reduce(math.min)),
            northeast: LatLng(lats.reduce(math.max), lngs.reduce(math.max)),
          ),
          48,
        ),
      );
    } catch (_) {
      // The map is not laid out yet, or is already gone.
    }
  }

  /// Pins in the rows' colours: P, the stop's number, D.
  Future<void> _drawPins() async {
    final pins = {
      'P': routePlaceColor(RoutePlaceKind.pickup),
      for (var n = 1; n <= _maxStops; n++)
        '$n': routePlaceColor(RoutePlaceKind.stop),
      'D': routePlaceColor(RoutePlaceKind.drop),
    };
    for (final MapEntry(key: text, value: color) in pins.entries) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final paint = Paint()..color = color;
      canvas
        ..drawCircle(const Offset(36, 36), 28, paint)
        ..drawPath(
          Path()
            ..moveTo(22, 55)
            ..lineTo(36, 78)
            ..lineTo(50, 55)
            ..close(),
          paint,
        );
      final label = TextPainter(
        text: TextSpan(
          text: text,
          style: routeText(
            Fonts.sizeDisplay,
            weight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(36 - label.width / 2, 36 - label.height / 2));
      final image = await recorder.endRecording().toImage(72, 88);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) continue;
      _pins[text] = BitmapDescriptor.bytes(
        data.buffer.asUint8List(),
        width: 36,
        height: 44,
      );
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final places = _route.places;
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: colorbackground,
        appBar: CommonAppBar(
          title: 'add_stop',
          onBack: () => Navigator.maybePop(context),
          actionWidget: _route.stops.isEmpty ? null : _menu(),
        ),
        bottomNavigationBar: RouteSaveBar(
          buttonKey: const ValueKey('add-stops-save'),
          onPressed: _save,
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final row = MediaQuery.textScalerOf(context).scale(_rowHeight);
            // The map takes what the rows leave, as in the design.
            final rows = places.length * (row + _rowGap) - _rowGap;
            final mapHeight = math.max(
              220.0,
              constraints.maxHeight - rows - 11 - 12 - 24 - 8 - 11 - 22,
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                MovezoLayout.pageHorizontalPadding,
                0,
                MovezoLayout.pageHorizontalPadding,
                22,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                decoration: BoxDecoration(
                  color: colorbackgroundForBox,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Stack(
                      children: [
                        Column(
                          children: [
                            _row(0),
                            ReorderableListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              buildDefaultDragHandles: false,
                              itemCount: places.length - 1,
                              onReorderItem: _reorder,
                              itemBuilder: (context, index) =>
                                  ReorderableDelayedDragStartListener(
                                    key: ObjectKey(places[index + 1]),
                                    index: index,
                                    // An empty drop must stay last.
                                    enabled:
                                        _route.stops.isNotEmpty &&
                                        _route.drop.isSet,
                                    child: _row(index + 1),
                                  ),
                            ),
                          ],
                        ),
                        if (_canSwap)
                          Positioned.fill(
                            right: 5,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: RouteSwapButton(
                                key: const ValueKey('add-stops-swap'),
                                onTap: () => _update(_route.reversed),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      key: const ValueKey('add-stops-add'),
                      onTap: _addStop,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.add_circle_outline,
                              size: 16,
                              color: Color(0xFF1648FF),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'trip_add_stops'.tr(),
                              style: routeText(
                                Fonts.sizeRegular,
                                weight: FontWeight.w700,
                                color: const Color(0xFF1648FF),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(height: mapHeight, child: _buildMap()),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _menu() => PopupMenuButton<VoidCallback>(
    key: const ValueKey('add-stops-menu'),
    onSelected: (action) => action(),
    padding: EdgeInsets.zero,
    itemBuilder: (_) => [
      PopupMenuItem(
        value: () => _setStops(const []),
        child: Text('route_remove_all_stops'.tr()),
      ),
    ],
    child: Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        border: Border.all(color: colorAppBarButtonBorder),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Icon(Icons.more_horiz, size: 20, color: Color(0xFF1C274C)),
    ),
  );

  /// One place: its dot on the grey line, and its box.
  Widget _row(int index) {
    final places = _route.places;
    final place = places[index];
    final kind = _kindAt(_route, index);
    final color = routePlaceColor(kind);
    final last = index == places.length - 1;
    final me = context.watch<ProfileProvider?>();
    // The customer is the sender unless somebody else was entered.
    final asMe = kind == RoutePlaceKind.pickup && place.phone.isEmpty;
    final name = asMe ? me?.fullName ?? '' : place.name;
    final phone = asMe ? me?.localMobileNumber ?? '' : place.phone;
    final contact = [
      if (name.isNotEmpty) name,
      if (phone.isNotEmpty) '+91$phone',
    ].join(' • ');
    final label = _labelAt(index);
    return Stack(
      children: [
        // The line from the first dot to the last.
        Positioned(
          left: 5,
          top: index == 0 ? 12 : 0,
          bottom: last ? null : 0,
          height: last ? 12 : null,
          child: const SizedBox(
            width: 2,
            child: ColoredBox(color: Color(0xFFEDECEF)),
          ),
        ),
        Positioned(
          left: 0,
          top: 6,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(left: 22, bottom: last ? 0 : _rowGap),
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: Color(0x1A000000)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('add-stops-row-$index'),
              onTap: () => _edit(index),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _rowHeight),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    5,
                    _canSwap ? RouteSwapButton.size + 6 : 7,
                    5,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  label.localizeDigits(context),
                                  style: routeText(
                                    Fonts.sizeCaption,
                                    weight: FontWeight.w700,
                                    color: color,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                const Icon(
                                  Icons.edit_outlined,
                                  size: 13,
                                  color: Color(0xFF5D5D5D),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              contact.isEmpty
                                  ? 'route_add_contact'.tr()
                                  : contact.localizeDigits(context),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: routeText(
                                Fonts.sizeRegular,
                                color: contact.isEmpty
                                    ? colorPlaceHolder
                                    : routeInkColor,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              !place.isSet
                                  ? 'route_where_is'.tr(args: [label])
                                  : [
                                      place.fullAddress,
                                      if (_goods.isNotEmpty) _goods,
                                    ].join('  • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: routeText(
                                Fonts.sizeCaption,
                                weight: FontWeight.w500,
                                color: const Color(0xFF5D5D5D),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (kind == RoutePlaceKind.stop) ...[
                        const SizedBox(width: 6),
                        RouteIconButton(
                          key: ValueKey('add-stops-remove-$index'),
                          tooltip: 'trip_remove_stop'.tr(),
                          icon: Icons.close_rounded,
                          onTap: () =>
                              _setStops([..._route.stops]..removeAt(index - 1)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// "Clothing" for `clothing`.
  String get _goods {
    final text = widget.goodsType.replaceAll('_', ' ').trim();
    return text.isEmpty ? '' : '${text[0].toUpperCase()}${text.substring(1)}';
  }

  Widget _buildMap() {
    final places = _route.places;
    final points = _points;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: GoogleMap(
        initialCameraPosition: CameraPosition(
          target: points.firstOrNull ?? const LatLng(23.0225, 72.5714),
          zoom: 14,
        ),
        // Panning the map must not scroll the page.
        gestureRecognizers: {
          Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
        },
        markers: {
          for (final (index, place) in places.indexed)
            if (place.isSet)
              Marker(
                markerId: MarkerId('place-$index'),
                position: LatLng(place.lat!, place.lng!),
                icon:
                    _pins[switch (_kindAt(_route, index)) {
                      RoutePlaceKind.pickup => 'P',
                      RoutePlaceKind.stop => '$index',
                      RoutePlaceKind.drop => 'D',
                    }] ??
                    BitmapDescriptor.defaultMarker,
                infoWindow: InfoWindow(title: _labelAt(index)),
              ),
        },
        polylines: {
          if (_road.length > 1)
            Polyline(
              polylineId: const PolylineId('route'),
              points: _road,
              color: const Color(0xFF1648FF),
              width: 5,
            ),
        },
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        compassEnabled: false,
        mapToolbarEnabled: false,
        onMapCreated: (controller) {
          _map = controller;
          _fitMap();
        },
      ),
    );
  }
}
