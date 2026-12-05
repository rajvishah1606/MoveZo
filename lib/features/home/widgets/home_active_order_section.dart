import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/common_font.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import '../../order/order_navigation.dart';
import '../../order/provider/orders_provider.dart';
import '../../order/widgets/active_tracking_card.dart';
import 'home_trip_otp_row.dart';

/// Home "Active Orders": the customer's current trip from
/// [OrdersProvider.activeOrder], shown with the same card as My Orders.
/// Renders nothing when there is no active order.
class HomeActiveOrderSection extends StatelessWidget {
  const HomeActiveOrderSection({super.key});

  @override
  Widget build(BuildContext context) {
    final order = context.watch<OrdersProvider>().activeOrder;
    if (order == null) return const SizedBox.shrink();

    return Column(
      key: const ValueKey('home-active-orders'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'home_active_orders'.tr(),
                style: const TextStyle(
                  fontSize: Fonts.sizeBold,
                  fontWeight: FontWeight.w700,
                  fontFamily: Fonts.helveticaBold,
                  color: Color(0xFF1F1F1F),
                ),
              ),
            ),
            InkWell(
              key: const ValueKey('home-active-orders-view-all'),
              borderRadius: BorderRadius.circular(6),
              // My Orders is dashboard tab 1.
              onTap: () => context.read<DashboardProvider>().updateIndex(1),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'view_all'.tr(),
                      style: const TextStyle(
                        fontSize: Fonts.sizeBold,
                        fontWeight: FontWeight.w700,
                        fontFamily: Fonts.helveticaBold,
                        color: Color(0xFF1648FF),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: Color(0xFF1648FF),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ActiveTrackingCard(
          order: order,
          compact: true,
          footer: HomeTripOtpRow(order: order),
          onTap: () => openShipmentOrder(context, order),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}
