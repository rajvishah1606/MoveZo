import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/common_font.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../livetracking/model/driver_phone.dart';
import '../provider/orders_provider.dart';

/// Under a running order on Home and My Orders: the partner's name and
/// number (not the customer's own sender/receiver details), and the OTP the
/// customer has to give right now — the pickup OTP until pickup, then the
/// drop OTP once it arrives (live from `delivery:otp`, kept on the phone).
class ActiveOrderOtpLine extends StatefulWidget {
  const ActiveOrderOtpLine({super.key, required this.order});

  final ShipmentOrder order;

  @override
  State<ActiveOrderOtpLine> createState() => _ActiveOrderOtpLineState();
}

class _ActiveOrderOtpLineState extends State<ActiveOrderOtpLine> {
  /// Trips whose pickup OTP this app already asked for at the pickup, so a
  /// rebuild never asks again (asking can issue a new code).
  static final Set<int> _pickupOtpRequested = {};

  /// The server issues the pickup OTP only once the partner is at the
  /// pickup (`400 DRIVER_NOT_AT_PICKUP` before that).
  static const _atPickupStatuses = {
    'arrived',
    'at_pickup',
    'arrived_pickup',
    'arrived_at_pickup',
    'loading',
  };

  Timer? _refresh;

  /// The order list is otherwise reloaded only on resume or tab change, so
  /// the card would miss "arrived at pickup" (when the pickup OTP becomes
  /// available). Live Tracking polls every 10 s; this card every 15 s.
  static const _refreshEvery = Duration(seconds: 15);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
    _refresh = Timer.periodic(_refreshEvery, (_) {
      if (!mounted) return;
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) return;
      unawaited(
        _maybe<OrdersProvider>(listen: false)?.loadOrders(refresh: true),
      );
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(ActiveOrderOtpLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order.rawStatus != widget.order.rawStatus) _prepare();
  }

  /// The provider above this card, or null where there is none (widget
  /// tests that build the card alone).
  T? _maybe<T>({bool listen = true}) {
    try {
      return Provider.of<T>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  bool get _beforePickup =>
      ShipmentOrder.assignedStatuses.contains(widget.order.rawStatus);

  void _prepare() {
    if (!mounted) return;
    final tripId = widget.order.tripId;
    if (tripId == null || !widget.order.hasDriver) return;
    final tracking = _maybe<FindingDriverProvider>(listen: false);
    final orders = _maybe<OrdersProvider>(listen: false);
    if (tracking == null || orders == null) return;
    // Live drop OTP needs the customer socket, also while only Home is open.
    if (!tracking.isSocketConnected && !tracking.isConnecting) {
      unawaited(tracking.connect());
    }
    unawaited(tracking.restoreDeliveryOtp(tripId));
    if (_atPickupStatuses.contains(widget.order.rawStatus) &&
        orders.pickupOtpForTrip(tripId) == null &&
        !orders.pickupOtpVerifiedForTrip(tripId) &&
        _pickupOtpRequested.add(tripId)) {
      unawaited(orders.generatePickupOtp(tripId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final tripId = order.tripId;
    if (!order.hasDriver || tripId == null) return const SizedBox.shrink();
    final dropOtp = _maybe<FindingDriverProvider>()?.deliveryOtpForTrip(tripId);
    final orders = _maybe<OrdersProvider>();
    final pickupOtp =
        orders != null &&
            _beforePickup &&
            !orders.pickupOtpVerifiedForTrip(tripId)
        ? orders.pickupOtpForTrip(tripId)
        : null;
    final phone = driverPhoneFrom(null, order.raw);
    final (otpLabel, otp) = dropOtp != null
        ? ('order_card_drop_otp', dropOtp)
        : pickupOtp != null
        ? ('order_card_pickup_otp', pickupOtp)
        : (null, null);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              phone == null
                  ? 'order_card_partner'.tr(args: [order.driverName])
                  : 'order_card_partner_contact'.tr(
                      args: [order.driverName, phone],
                    ),
              key: const ValueKey('order-card-partner-contact'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: Fonts.fontFamily,
                fontSize: 12,
                color: Color(0xFF4B5563),
              ),
            ),
          ),
          if (otp != null && otpLabel != null)
            Container(
              key: ValueKey('order-card-$otpLabel'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${otpLabel.tr()} $otp',
                style: const TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1648FF),
                  letterSpacing: 1,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
