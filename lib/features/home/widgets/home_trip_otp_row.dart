import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../order/provider/orders_provider.dart';
import '../../order/trip_otp.dart';

/// The active trip's OTPs on Home: the Pickup OTP the customer gives the
/// driver at pickup, then the Drop OTP the receiver gives at drop. They come
/// from the customer websocket (`pickup:otp`, `delivery:otp`, or a code on a
/// status event), which this row connects if it is not already. Nothing is
/// generated here. Only while the socket has not delivered a code does it
/// fall back to what Live Tracking uses (the pickup OTP endpoint, which
/// returns the trip's existing code, and the trip snapshot). A code that is
/// not known yet shows `-----`; tapping an OTP checks again.
class HomeTripOtpRow extends StatefulWidget {
  const HomeTripOtpRow({super.key, required this.order});

  final ShipmentOrder order;

  /// Statuses from the pickup onward (the Drop OTP stage).
  static const pastPickup = {
    'picked_up',
    'in_transit',
    'at_stop',
    'arrived_at_drop',
    'at_drop',
    'reached_destination',
    'unloading',
  };

  @override
  State<HomeTripOtpRow> createState() => _HomeTripOtpRowState();
}

class _HomeTripOtpRowState extends State<HomeTripOtpRow> {
  static const _checkEvery = Duration(seconds: 15);
  Timer? _timer;
  bool _checking = false;

  bool get _toDrop =>
      HomeTripOtpRow.pastPickup.contains(widget.order.rawStatus.toLowerCase());

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_checkEvery, (_) => unawaited(_check()));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final socket = context.read<FindingDriverProvider>();
      if (!socket.isSocketConnected && !socket.isConnecting) {
        unawaited(socket.connect());
      }
      _check();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Fetches whichever OTP this stage needs and does not have yet. A code
  /// already known is never requested again.
  Future<void> _check({bool force = false}) async {
    final tripId = widget.order.tripId;
    if (!mounted || _checking || tripId == null) return;
    final orders = context.read<OrdersProvider>();
    final socket = context.read<FindingDriverProvider>();
    _checking = true;
    try {
      if (_toDrop) {
        if (force || socket.deliveryOtpForTrip(tripId) == null) {
          // Not pushed by the socket (yet): ask the trip snapshot.
          final details = await orders.fetchTripDetails(tripId);
          if (mounted && details != null) socket.applyTripSnapshot(details);
        }
      } else if (widget.order.hasDriver &&
          !orders.isGeneratingPickupOtp &&
          !orders.pickupOtpVerifiedForTrip(tripId) &&
          (force ||
              pickupOtpFor(tripId, socket: socket, orders: orders) == null)) {
        await orders.generatePickupOtp(tripId);
      }
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripId = widget.order.tripId;
    final orders = context.watch<OrdersProvider>();
    final socket = context.watch<FindingDriverProvider>();
    // The same choice Live Tracking makes, so both always show one code.
    final pickup = pickupOtpFor(tripId, socket: socket, orders: orders);
    final drop = socket.deliveryOtpForTrip(tripId);
    final toDrop = _toDrop;
    // Pickup OTP until the pickup is done; the Drop OTP after it.
    final showPickup = !toDrop && widget.order.hasDriver;
    if (!showPickup && !toDrop) return const SizedBox.shrink();
    // Intermediate stops have no OTP: after pickup, nothing is shown until
    // they are all done.
    if (toDrop && socket.tripId == tripId && socket.hasPendingStops) {
      return const SizedBox.shrink();
    }
    return Row(
      key: const ValueKey('home-trip-otps'),
      children: [
        if (showPickup)
          Expanded(
            child: _OtpTile(
              key: const ValueKey('home-pickup-otp'),
              label: 'pickup_otp_label'.tr(),
              value: orders.isGeneratingPickupOtp && pickup == null
                  ? '•••••'
                  : pickup,
              onTap: () => _check(force: true),
            ),
          ),
        if (toDrop)
          Expanded(
            child: _OtpTile(
              key: const ValueKey('home-drop-otp'),
              label: 'drop_otp_label'.tr(),
              value: drop,
              onTap: () => _check(force: true),
            ),
          ),
      ],
    );
  }
}

class _OtpTile extends StatelessWidget {
  const _OtpTile({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            '$label  ',
            style: const TextStyle(
              fontSize: Fonts.sizeRegular,
              color: Color(0xFF4F4F53),
            ),
          ),
          Text(
            (value ?? '-----').localizeDigits(context),
            style: const TextStyle(
              fontSize: Fonts.sizeBold,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              color: Color(0xFF1648FF),
            ),
          ),
        ],
      ),
    ),
  );
}
