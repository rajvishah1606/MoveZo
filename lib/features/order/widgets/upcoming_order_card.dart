import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/utils/image_url_resolver.dart';
import '../../../core/utlis/localization_extension.dart';
import '../provider/orders_provider.dart';
import 'order_card_parts.dart';

const _title = Color(0xFF1F1F1F);
const _muted = Color(0xFF6B7280);
const _blue = Color(0xFF2347E8);
const _panel = Color(0xFFF5F5F6);

/// A scheduled job that has not started (My Orders → Upcoming), as in the
/// supplied design: order ID with a peach "Accepted Scheduled" pill; the
/// driver (photo, name, rating, trips, vehicle) with Call and Chat; pickup
/// and drop; then a grey panel with the Pick-Up Time, Trip Distance, the
/// progress track and Booked / Assigned / In Transit / Delivered.
///
/// Tapping the card opens the trip details.
class UpcomingOrderCard extends StatelessWidget {
  const UpcomingOrderCard({
    super.key,
    required this.order,
    this.onTap,
    this.framed = false,
  });

  final ShipmentOrder order;
  final VoidCallback? onTap;
  final bool framed;

  /// "Sat, 6 Dec  •  12:00 PM".
  static String when(DateTime time) =>
      DateFormat('EEE, d MMM  •  hh:mm a').format(time.toLocal());

  /// "02:15 PM" today; "6 Dec, 02:15 PM" on another day.
  static String pickupTime(DateTime time, {DateTime? now}) {
    final local = time.toLocal();
    final today = now ?? DateTime.now();
    final sameDay =
        local.year == today.year &&
        local.month == today.month &&
        local.day == today.day;
    return DateFormat(sameDay ? 'hh:mm a' : 'd MMM, hh:mm a').format(local);
  }

  String? get _distance {
    final left = order.distanceLeft?.trim();
    if (left != null && left.isNotEmpty) return left;
    final km = order.raw['distanceKm'] ?? order.raw['estimatedDistanceKm'];
    final value = km is num ? km : num.tryParse('$km');
    if (value == null || value <= 0) return null;
    return '${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)}KM';
  }

  @override
  Widget build(BuildContext context) {
    final slot = order.scheduledAt!;
    final distance = _distance;
    return OrderCardFrame(
      framed: framed,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Order ID and status.
          Row(
            children: [
              Expanded(
                child: Text(
                  order.id.localizeDigits(context),
                  key: const ValueKey('upcoming-order-id'),
                  style: const TextStyle(
                    fontSize: Fonts.sizeBold + 1,
                    fontWeight: FontWeight.w700,
                    color: _title,
                    fontFamily: Fonts.helveticaBold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(child: OrderStatusPill(order: order)),
            ],
          ),
          const SizedBox(height: 14),
          // Driver and contact buttons.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _DriverPhoto(url: order.driverAvatar),
              const SizedBox(width: 12),
              Expanded(child: _DriverInfo(order: order)),
              if (order.hasDriver) ...[
                const SizedBox(width: 8),
                OrderDriverActions(order: order),
              ],
            ],
          ),
          const SizedBox(height: 14),
          _Route(order: order),
          const SizedBox(height: 14),
          // Pick-up time, distance, progress and the four steps.
          Container(
            key: const ValueKey('upcoming-when'),
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _Metric(
                        label: 'upcoming_pickup_time'.tr(),
                        value: pickupTime(slot).localizeDigits(context),
                      ),
                    ),
                    if (distance != null)
                      _Metric(
                        label: 'upcoming_trip_distance'.tr(),
                        value: distance.localizeDigits(context),
                        alignEnd: true,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                OrderProgressTrack(progress: order.progress),
                const SizedBox(height: 12),
                OrderMilestones(step: order.step, nodeSize: 22),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: alignEnd
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: Fonts.sizeRegular,
          color: _muted,
          fontFamily: Fonts.helveticaRegular,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        style: const TextStyle(
          fontSize: Fonts.sizeBold + 1,
          fontWeight: FontWeight.w700,
          color: _blue,
          fontFamily: Fonts.helveticaBold,
        ),
      ),
    ],
  );
}

class _DriverPhoto extends StatelessWidget {
  const _DriverPhoto({required this.url});

  final String url;

  static const _size = 46.0;

  @override
  Widget build(BuildContext context) {
    final resolved = ImageUrlResolver.resolve(url);
    final placeholder = SvgPicture.asset(
      'assets/images/driver_placeholder.svg',
      width: _size,
      height: _size,
      fit: BoxFit.cover,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: _size,
        height: _size,
        child: resolved.isEmpty
            ? placeholder
            : Image.network(
                resolved,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}

class _DriverInfo extends StatelessWidget {
  const _DriverInfo({required this.order});

  final ShipmentOrder order;

  @override
  Widget build(BuildContext context) {
    final vehicle = Text(
      order.vehicleInfoKey.localizeDigits(context),
      key: const ValueKey('order-card-vehicle'),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: Fonts.sizeRegular,
        color: _muted,
        fontFamily: Fonts.helveticaRegular,
      ),
    );
    if (!order.hasDriver) {
      // Booked, driver not chosen yet.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'order_driver_not_assigned'.tr(),
            style: const TextStyle(
              fontSize: Fonts.sizeBold,
              fontWeight: FontWeight.w700,
              color: _title,
              fontFamily: Fonts.helveticaBold,
            ),
          ),
          const SizedBox(height: 2),
          vehicle,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                order.driverName,
                key: const ValueKey('order-card-driver-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: Fonts.sizeBold + 1,
                  fontWeight: FontWeight.w700,
                  color: _title,
                  fontFamily: Fonts.helveticaBold,
                ),
              ),
            ),
            const SizedBox(width: 4),
            SvgPicture.asset(
              'assets/images/verified_badge.svg',
              key: const ValueKey('upcoming-verified'),
              width: 16,
              height: 16,
            ),
          ],
        ),
        if (order.rating > 0 || order.totalTrips > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                if (order.rating > 0) ...[
                  SvgPicture.asset(
                    'assets/images/rating_star.svg',
                    key: const ValueKey('upcoming-star'),
                    width: 15,
                    height: 15,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    order.rating.toStringAsFixed(1).localizeDigits(context),
                    style: const TextStyle(
                      fontSize: Fonts.sizeBold,
                      fontWeight: FontWeight.w700,
                      color: _title,
                      fontFamily: Fonts.helveticaBold,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                if (order.totalTrips > 0)
                  Flexible(
                    child: Text(
                      'order_trips_count'
                          .tr(args: ['${order.totalTrips}'])
                          .localizeDigits(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: Fonts.sizeRegular,
                        color: _muted,
                        fontFamily: Fonts.helveticaRegular,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        vehicle,
      ],
    );
  }
}

/// Blue pickup dot above a red drop dot joined by a dotted line, with bold
/// place names (stops in between) and the trip time underneath.
class _Route extends StatelessWidget {
  const _Route({required this.order});

  final ShipmentOrder order;

  @override
  Widget build(BuildContext context) {
    final points = [
      (order.pickupLocationKey, _blue),
      for (final stop in order.stopLocations) (stop, const Color(0xFFF59E0B)),
      (order.dropoffLocationKey, const Color(0xFFEF4444)),
    ];
    final duration = order.timeLeft?.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < points.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 16,
                  child: Column(
                    children: [
                      const SizedBox(height: 6),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: points[i].$2,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (i < points.length - 1)
                        Expanded(
                          child: Container(
                            width: 1.5,
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            color: const Color(0xFFD1D5DB),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i < points.length - 1 ? 8 : 0,
                    ),
                    child: Text(
                      points[i].$1,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: Fonts.sizeBold + 1,
                        fontWeight: FontWeight.w600,
                        color: _title,
                        fontFamily: Fonts.helveticaBold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (duration != null && duration.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              duration.localizeDigits(context),
              style: const TextStyle(
                fontSize: Fonts.sizeRegular,
                color: _muted,
                fontFamily: Fonts.helveticaRegular,
              ),
            ),
          ),
      ],
    );
  }
}
