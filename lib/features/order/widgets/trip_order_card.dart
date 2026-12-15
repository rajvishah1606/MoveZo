import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/utlis/delivery_slot.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../finding_driver/widgets/trip_cards.dart';
import '../../finding_driver/widgets/trip_details_sheet.dart';
import '../provider/orders_provider.dart';
import '../rebook/book_again_button.dart';
import 'order_card_parts.dart';

/// Pickup → stops → drop of [order] with the contacts the server sent.
List<TripPoint> orderTripPoints(BuildContext context, ShipmentOrder order) => [
  TripPoint(
    kind: TripPointKind.pickup,
    contact: orderContact(order, 'pickup', profile: orderProfile(context)),
    address: order.pickupLocationKey.tr(),
  ),
  for (final (index, address) in order.stopLocations.indexed)
    TripPoint(
      kind: TripPointKind.stop,
      label: orderStopLabel(order, index),
      contact: orderStopContact(order, index),
      address: address,
    ),
  TripPoint(
    kind: TripPointKind.drop,
    contact: orderContact(order, 'drop'),
    address: order.dropoffLocationKey.tr(),
  ),
];

/// One order on My Orders (Figma iPhone 17 - 175): the vehicle with the order
/// time, its route, and what can be done with it — Track Order while it runs,
/// Book Again once it is over.
class TripOrderCard extends StatelessWidget {
  const TripOrderCard({required this.order, required this.onOpen, super.key});

  final ShipmentOrder order;

  /// Track Order, or the order's details from anywhere on a finished card.
  final VoidCallback onOpen;

  /// "Today, 08:13 pm", "01 Dec 2026, 08:42 pm", or the slot of a scheduled
  /// order.
  String _when(DateTime now) {
    final slot = order.scheduledAt;
    if (order.isUpcoming && slot != null) return DeliverySlots.describe(slot);
    final time = order.time;
    if (time == null) return order.timestamp;
    final today = DateUtils.dateOnly(now);
    final day = DateUtils.dateOnly(time);
    final date = day == today
        ? 'order_today'.tr()
        : day == DateTime(today.year, today.month, today.day - 1)
        ? 'order_yesterday'.tr()
        : DateFormat('dd MMM yyyy', 'en').format(time);
    return '$date, ${DateFormat('hh:mm a', 'en').format(time).toLowerCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final running = order.status == OrderStatus.inTransit;
    final vehicle = tripVehicleName(order.vehicleClass);
    final id = order.tripId ?? order.loadId ?? order.id;
    return GestureDetector(
      key: ValueKey('order-card-$id'),
      onTap: onOpen,
      child: TripCard(
        padding: const EdgeInsets.fromLTRB(15, 14, 15, 15),
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 68,
                  height: 50,
                  child: TripVehicleImage(vehicleClass: order.vehicleClass),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (vehicle.isEmpty ? order.vehicleInfoKey.tr() : vehicle)
                            .localizeDigits(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tripText(14),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _when(DateTime.now()).localizeDigits(context),
                        key: const ValueKey('order-card-time'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tripText(12, color: tripMutedColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (running)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _StateBadge(
                        isUpcoming: order.isUpcoming,
                        isSearching: order.isSearching,
                      ),
                      if (order.price != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          order.price!.localizeDigits(context),
                          key: const ValueKey('order-card-price'),
                          style: tripText(16, weight: FontWeight.w700),
                        ),
                      ],
                    ],
                  )
                else
                  // Booking again can cost a different fare, so the old one is
                  // not shown here; the order's details keep what was paid.
                  Text(
                    '₹0'.localizeDigits(context),
                    key: const ValueKey('order-card-price'),
                    style: tripText(18, weight: FontWeight.w700),
                  ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: Color(0xFFEDEDED)),
            ),
            TripRoute(points: orderTripPoints(context, order)),
            const SizedBox(height: 15),
            if (running)
              SizedBox(
                width: double.infinity,
                child: TripOutlinedButton(
                  key: ValueKey('track-order-$id'),
                  label: (order.isUpcoming ? 'view_details' : 'order_track')
                      .tr(),
                  onPressed: onOpen,
                ),
              )
            else
              Row(
                children: [
                  if (order.status == OrderStatus.cancelled) ...[
                    Expanded(child: _CancelledLabel()),
                    const SizedBox(width: 10),
                  ],
                  Expanded(child: BookAgainButton(order: order, compact: true)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _StateBadge extends StatelessWidget {
  const _StateBadge({required this.isUpcoming, required this.isSearching});

  final bool isUpcoming;

  /// No partner has accepted yet: not "Live".
  final bool isSearching;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: isUpcoming
          ? const Color(0xFFE9ECFF)
          : isSearching
          ? const Color(0xFFFFF4E5)
          : const Color(0xFFDFF3E6),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: isUpcoming
                ? const Color(0xFF1648FF)
                : isSearching
                ? const Color(0xFFEA7A06)
                : const Color(0xFF3FAE49),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          (isUpcoming
                  ? 'orders_tab_scheduled'
                  : isSearching
                  ? 'order_searching'
                  : 'order_live')
              .tr(),
          style: tripText(11),
        ),
      ],
    ),
  );
}

/// The red outlined "Cancelled" beside Book Again (a state, not a button).
class _CancelledLabel extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 44),
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      border: Border.all(color: tripDropColor),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      'orders_tab_cancelled'.tr(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: tripText(14.5, color: tripDropColor),
    ),
  );
}
