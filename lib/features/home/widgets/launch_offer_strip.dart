import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../order/provider/orders_provider.dart';

/// Launch Offer (owner rule 28 Nov 2026): 20% off the first 3 completed
/// bookings, capped per vehicle, not on trucks. The server applies it to the
/// quote; this strip only tells the customer it is there.
abstract final class LaunchOfferRule {
  static const percent = 20;
  static const bookings = 3;

  /// Maximum rupees off one booking, by vehicle (rate card C-06).
  static const caps = [
    ('launch_cap_bicycle', 15),
    ('launch_cap_two_wheeler', 25),
    ('launch_cap_three_wheeler_ev', 40),
    ('launch_cap_three_wheeler_cargo', 75),
    ('launch_cap_tata_ace', 100),
    ('launch_cap_pickup', 125),
  ];
}

/// Home strip from Figma CA-185 (106:37093): black, ticket art, one line and
/// "Details". Hidden — with no blank space — once the customer has 3
/// completed bookings.
class LaunchOfferStrip extends StatelessWidget {
  const LaunchOfferStrip({super.key});

  @override
  Widget build(BuildContext context) {
    OrdersProvider? orders;
    try {
      orders = context.watch<OrdersProvider>();
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    if (orders.isLoading && orders.history.isEmpty) {
      return const SizedBox.shrink();
    }
    final completed = orders.history
        .where((order) => order.status == OrderStatus.delivered)
        .length;
    final left = LaunchOfferRule.bookings - completed;
    if (left <= 0) return const SizedBox.shrink();
    final title = completed == 0
        ? 'launch_strip_first'.tr(
            args: ['${LaunchOfferRule.percent}', '${LaunchOfferRule.bookings}'],
          )
        : 'launch_strip_left'.tr(
            args: ['$left', '${LaunchOfferRule.bookings}'],
          );
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Material(
        color: const Color(0xFF000002),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: const ValueKey('home-launch-offer'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => showLaunchOfferSheet(context, bookingsLeft: left),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/launch_offer_20_ticket.png',
                  width: 44,
                  height: 34,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                Text(
                  'launch_details'.tr(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF7EA1FF),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma CA-01 offer sheet, with the owner rule instead of the old coupon
/// copy: no code to copy, the offer applies automatically.
Future<void> showLaunchOfferSheet(
  BuildContext context, {
  required int bookingsLeft,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (sheetContext) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      key: const ValueKey('launch-offer-sheet'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF000002),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.asset(
              'assets/images/launch_offer_20_ticket.png',
              height: 150,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'launch_sheet_title'.tr(args: ['${LaunchOfferRule.percent}']),
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F1F1F),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'launch_sheet_terms'.tr(args: ['${LaunchOfferRule.bookings}']),
            style: const TextStyle(fontSize: 12, color: Color(0xFF75787E)),
          ),
          const SizedBox(height: 14),
          // Figma CA-186 progress pattern: green on grey.
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: bookingsLeft / LaunchOfferRule.bookings,
              minHeight: 6,
              color: const Color(0xFF00A73A),
              backgroundColor: const Color(0xFFE4E4EA),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'launch_strip_left'.tr(
              args: ['$bookingsLeft', '${LaunchOfferRule.bookings}'],
            ),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF00A73A),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'launch_caps_title'.tr(),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final (key, cap) in LaunchOfferRule.caps)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      key.tr(),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                  Text(
                    'launch_cap_value'.tr(args: ['$cap']),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Text(
            'launch_sheet_auto'.tr(),
            style: const TextStyle(fontSize: 12, color: Color(0xFF75787E)),
          ),
        ],
      ),
    ),
  ),
);
