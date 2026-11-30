import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/common_font.dart';
import '../../order/provider/orders_provider.dart';
import '../../order/widgets/order_card_parts.dart';

/// The trip summary at the top of Support / Dispute, built from the live
/// trip (`GET /trips/{id}`): driver photo, name, rating and trip count,
/// vehicle, order ID and status, pickup → drop with the trip time and the
/// total amount.
class DisputeTripCard extends StatefulWidget {
  const DisputeTripCard({
    required this.tripId,
    this.order,
    this.onDetails,
    super.key,
  });

  final int? tripId;

  /// A trip already in memory (e.g. passed by a test or a caller); the live
  /// trip replaces it once loaded.
  final ShipmentOrder? order;

  /// Called with the `GET /trips/{id}` body once it has loaded.
  final ValueChanged<Map<String, dynamic>>? onDetails;

  @override
  State<DisputeTripCard> createState() => _DisputeTripCardState();
}

class _DisputeTripCardState extends State<DisputeTripCard> {
  ShipmentOrder? _order;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _order = widget.order;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final tripId = widget.tripId;
    if (tripId == null || !mounted) return;
    OrdersProvider provider;
    try {
      provider = context.read<OrdersProvider>();
    } on ProviderNotFoundException {
      return;
    }
    setState(() => _loading = true);
    final details = await provider.fetchTripDetails(tripId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (details != null) _order = ShipmentOrder.fromJson(details);
    });
    if (details != null) widget.onDetails?.call(details);
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return Container(
      key: const ValueKey('dispute-trip-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: order == null
          ? SizedBox(
              height: 96,
              child: Center(
                child: _loading
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : Text(
                        'epod_trip_unavailable'.tr(),
                        style: const TextStyle(fontSize: Fonts.sizeRegular),
                      ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OrderCardHeader(order: order),
                const OrderSectionDivider(),
                OrderRouteBlock(order: order),
                const OrderSectionDivider(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'total_amount'.tr(),
                        style: const TextStyle(
                          fontSize: Fonts.sizeBold,
                          fontWeight: FontWeight.w700,
                          fontFamily: Fonts.helveticaBold,
                        ),
                      ),
                    ),
                    if (order.price != null)
                      OrderPriceText(price: order.price!)
                    else
                      const Text('--'),
                  ],
                ),
              ],
            ),
    );
  }
}
