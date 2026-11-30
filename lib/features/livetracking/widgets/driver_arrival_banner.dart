import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';

/// Status strip on Live Tracking while the driver is at the pickup: a green
/// "Driver has arrived" with the remaining free wait, then a red "Driver
/// waiting N min" once the free wait is over.
class DriverArrivalBanner extends StatefulWidget {
  const DriverArrivalBanner({
    required this.arrivedAt,
    this.freeWait = defaultFreeWait,
    this.clock = DateTime.now,
    super.key,
  });

  /// Free waiting time at the pickup before the banner turns red, when the
  /// vehicle is unknown: the shortest in the Pricing Policy.
  static const defaultFreeWait = Duration(minutes: 10);

  final DateTime arrivedAt;
  final Duration freeWait;

  /// Overridable in tests.
  final DateTime Function() clock;

  @override
  State<DriverArrivalBanner> createState() => _DriverArrivalBannerState();
}

class _DriverArrivalBannerState extends State<DriverArrivalBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static String _mmss(Duration value) {
    final total = value.inSeconds.clamp(0, 359999);
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = widget.clock().difference(widget.arrivedAt);
    final overdue = elapsed >= widget.freeWait;
    final accent = overdue ? const Color(0xFFDC2626) : const Color(0xFF1E9E3A);
    final background = overdue
        ? const Color(0xFFFDECEC)
        : const Color(0xFFE6F6EA);
    final minutes = elapsed.inMinutes < 1 ? 1 : elapsed.inMinutes;
    return Container(
      key: ValueKey(
        overdue ? 'driver-waiting-banner' : 'driver-arrived-banner',
      ),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Image.asset(
            overdue
                ? CommonImages.waitingClockTime
                : CommonImages.locationGreen,
            width: overdue ? 24 : 20,
            height: 24,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  overdue
                      ? 'driver_waiting_title'.tr(args: ['$minutes'])
                      : 'driver_arrived_title'.tr(),
                  style: Fonts.bold(color: const Color(0xFF1F1F1F)),
                ),
                const SizedBox(height: 2),
                Text(
                  overdue
                      ? 'driver_waiting_sub'.tr()
                      : 'driver_arrived_sub'.tr(),
                  style: Fonts.regular(color: const Color(0xFF4F4F53)),
                ),
              ],
            ),
          ),
          if (!overdue)
            Container(
              key: const ValueKey('driver-arrived-timer'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _mmss(widget.freeWait - elapsed),
                style: Fonts.bold(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}
