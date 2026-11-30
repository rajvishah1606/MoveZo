import 'active_order_otp_line.dart';
import 'package:flutter/material.dart';

import '../provider/orders_provider.dart';
import 'order_card_parts.dart';

/// A running order (design "My Orders", 2026-11-21): driver header, route
/// with Call / Chat once a driver is assigned (else the amount), ETA and
/// distance, progress track and the four-step tracker.
///
/// [framed] draws its own white card (Home Active Orders); inside the My
/// Orders panel it is a flat row separated by dividers.
class ActiveTrackingCard extends StatelessWidget {
  const ActiveTrackingCard({
    super.key,
    required this.order,
    this.onTap,
    this.framed = true,
    this.compact = false,
  });

  final ShipmentOrder order;
  final VoidCallback? onTap;
  final bool framed;

  /// Home: no progress bar or Booked / Assigned / In Transit / Delivered row,
  /// so the running order stays small (owner request 30 Nov). My Orders keeps
  /// the full card.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final price = order.price;
    return OrderCardFrame(
      framed: framed,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrderCardHeader(order: order),
          const OrderSectionDivider(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // The partner's contact is shown below, not the customer's
              // own sender / receiver details.
              Expanded(child: OrderRouteBlock(order: order)),
              const SizedBox(width: 12),
              if (order.hasDriver)
                OrderDriverActions(order: order)
              else if (price != null)
                OrderPriceText(price: price),
            ],
          ),
          ActiveOrderOtpLine(order: order),
          const OrderSectionDivider(),
          OrderEtaRow(order: order),
          if (!compact) ...[
            const SizedBox(height: 10),
            OrderProgressTrack(progress: order.progress),
            const SizedBox(height: 12),
            OrderMilestones(step: order.step),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
