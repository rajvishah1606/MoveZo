import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/utlis/localization_extension.dart';
import '../../livetracking/widgets/map_pin_icons.dart';
import 'trip_cards.dart';

/// The Finding Driver map: the pickup area with a radar around the vehicle
/// pin and the "Searching for Movezo partner...." card over its lower edge.
///
/// The map is a still preview (its camera stays on the pickup, so the radar
/// always sits on the right place and the page scrolls freely over it).
class SearchMap extends StatefulWidget {
  const SearchMap({
    required this.pickup,
    required this.vehicleClass,
    required this.overlay,
    this.showRadar = true,
    super.key,
  });

  /// Null until the pickup is known.
  final LatLng? pickup;
  final String? vehicleClass;

  /// The card over the bottom of the map.
  final Widget? overlay;
  final bool showRadar;

  static const height = 242.0;

  /// Map space the overlay card covers.
  static const _overlaySpace = 76.0;

  @override
  State<SearchMap> createState() => _SearchMapState();
}

class _SearchMapState extends State<SearchMap>
    with SingleTickerProviderStateMixin {
  static const _fallback = LatLng(23.0225, 72.5714);

  GoogleMapController? _controller;
  ui.Image? _vehicle;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void initState() {
    super.initState();
    _loadVehicle();
  }

  void _loadVehicle() {
    final vehicleClass = widget.vehicleClass;
    unawaited(
      MapPinIcons.vehicleImage(vehicleClass).then((image) {
        if (mounted && vehicleClass == widget.vehicleClass) {
          setState(() => _vehicle = image);
        }
      }),
    );
  }

  @override
  void didUpdateWidget(SearchMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vehicleClass != widget.vehicleClass) _loadVehicle();
    final pickup = widget.pickup;
    if (pickup != null && pickup != oldWidget.pickup) {
      unawaited(_controller?.moveCamera(CameraUpdate.newLatLng(pickup)));
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overlay = widget.overlay;
    final bottom = overlay == null ? 0.0 : SearchMap._overlaySpace;
    return SizedBox(
      height: SearchMap.height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          children: [
            Positioned.fill(
              child: GoogleMap(
                onMapCreated: (controller) => _controller = controller,
                initialCameraPosition: CameraPosition(
                  target: widget.pickup ?? _fallback,
                  zoom: 16.5,
                ),
                // Keeps the pickup (and the Google logo) clear of the card.
                padding: EdgeInsets.only(bottom: bottom),
                scrollGesturesEnabled: false,
                zoomGesturesEnabled: false,
                rotateGesturesEnabled: false,
                tiltGesturesEnabled: false,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                compassEnabled: false,
                mapToolbarEnabled: false,
              ),
            ),
            if (widget.pickup != null)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: bottom,
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (context, _) => CustomPaint(
                        painter: _RadarPainter(
                          progress: widget.showRadar ? _pulse.value : null,
                          vehicle: _vehicle,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (overlay != null)
              Positioned(left: 12, right: 12, bottom: 12, child: overlay),
          ],
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({required this.progress, required this.vehicle});

  /// Null draws the pin without the radar.
  final double? progress;
  final ui.Image? vehicle;

  static const _blue = Color(0xFF1648FF);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final value = progress;
    if (value != null) {
      for (final offset in const [0.0, 0.5]) {
        final wave = (value + offset) % 1;
        canvas.drawCircle(
          center,
          16 + 34 * wave,
          Paint()..color = _blue.withValues(alpha: 0.20 * (1 - wave)),
        );
      }
      canvas
        ..drawCircle(center, 27, Paint()..color = _blue.withValues(alpha: 0.18))
        ..drawCircle(
          center,
          14,
          Paint()..color = _blue.withValues(alpha: 0.28),
        );
    }
    paintVehiclePin(
      canvas,
      tip: center.translate(0, 4),
      width: 26,
      vehicle: vehicle,
    );
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.progress != progress || old.vehicle != vehicle;
}

/// "Searching for Movezo partner...." with a bar that fills over the
/// driver-acceptance [window]. [onWindowEnd] is called once when it is full.
class SearchingDriverCard extends StatefulWidget {
  const SearchingDriverCard({
    required this.startedAt,
    this.window = const Duration(minutes: 3),
    this.now = DateTime.now,
    this.onWindowEnd,
    this.label,
    super.key,
  });

  /// Search start; counts from when the card first appears if null.
  final DateTime? startedAt;
  final Duration window;
  final VoidCallback? onWindowEnd;

  /// Replaces "Searching for Movezo partner....".
  final String? label;

  /// Clock, overridable in tests.
  final DateTime Function() now;

  @override
  State<SearchingDriverCard> createState() => _SearchingDriverCardState();
}

class _SearchingDriverCardState extends State<SearchingDriverCard> {
  static const _blue = Color(0xFF1648FF);

  late DateTime _fallbackStart;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _fallbackStart = widget.now();
    _startTicker();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (_progress >= 1) {
        _ticker?.cancel();
        widget.onWindowEnd?.call();
      }
    });
  }

  @override
  void didUpdateWidget(covariant SearchingDriverCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new search (Search again, Change Vehicle) restarts the bar.
    if (oldWidget.startedAt != widget.startedAt) _startTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  double get _progress {
    final elapsed = widget.now().difference(widget.startedAt ?? _fallbackStart);
    return (elapsed.inMilliseconds / widget.window.inMilliseconds).clamp(
      0.0,
      1.0,
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('finding-driver-accept-countdown'),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Icon(Icons.search, size: 20, color: _blue),
            const SizedBox(width: 6),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  (widget.label ?? 'searching_movezo_partner'.tr())
                      .localizeDigits(context),
                  maxLines: 1,
                  style: tripText(15, color: tripMutedColor),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: _progress),
              duration: const Duration(seconds: 1),
              builder: (context, value, _) => LinearProgressIndicator(
                key: const ValueKey('finding-driver-accept-progress'),
                value: value,
                minHeight: 4,
                color: _blue,
                backgroundColor: const Color(0xFFDCE3FF),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
