import 'package:flutter/material.dart';

import '../provider/orders_provider.dart';
import 'order_card_parts.dart';

/// A running order (design "My Orders", 2026-11-21): driver header, route
/// with Call / Chat once a driver is assigned (else the amount) and, with
/// [showProgress], ETA and distance, progress track and four-step tracker.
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
    this.showProgress = true,
    this.footer,
  });

  final ShipmentOrder order;
  final VoidCallback? onTap;
  final bool framed;

  /// The My Orders list: no driver name, picture or order ID in the header.
  final bool compact;

  /// False on the Home active order, which shows only the trip's OTP.
  final bool showProgress;

  /// Extra content at the end (Home: the trip's OTP, with its own divider).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final price = order.price;
    return OrderCardFrame(
      framed: framed,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrderCardHeader(order: order, compact: compact),
          const OrderSectionDivider(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: OrderRouteBlock(order: order, showContacts: true),
              ),
              const SizedBox(width: 12),
              if (order.hasDriver)
                OrderDriverActions(order: order)
              else if (price != null)
                OrderPriceText(price: price),
            ],
          ),
          if (showProgress) ...[
            const OrderSectionDivider(),
            OrderEtaRow(order: order),
            const SizedBox(height: 10),
            OrderProgressTrack(progress: order.progress),
            const SizedBox(height: 12),
            OrderMilestones(step: order.step),
            const SizedBox(height: 8),
          ],
          ?footer,
        ],
      ),
    );
  }
}
