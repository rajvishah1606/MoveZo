import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utils/image_url_resolver.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../finding_driver/widgets/shipment_help_sheet.dart';
import '../../finding_driver/widgets/trip_cards.dart';
import '../../livetracking/widgets/trip_driver_card.dart';
import '../rebook/booked_shipment.dart';
import '../model/order_details.dart';
import '../provider/orders_provider.dart';
import '../trip_otp.dart';
import '../widgets/order_summary_cards.dart';
import '../widgets/scheduled_booking_actions.dart';

/// Order Details (Figma iPhone 17 - 169), opened from the Live Tracking menu
/// and for a scheduled booking: the driver with the route and OTP, the
/// shipment, and the fare. Before a trip exists it reads the load.
class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({
    required this.orderLabel,
    required this.statusLabel,
    this.tripId,
    this.loadId,
    this.order,
    this.fromTracking = false,
    super.key,
  });

  final String orderLabel;
  final String statusLabel;
  final int? tripId;

  /// Used while searching, when there is no [tripId] yet.
  final String? loadId;
  final ShipmentOrder? order;

  /// Opened from Live Tracking: offers "Back to Tracking".
  final bool fromTracking;

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  Map<String, dynamic>? _trip;
  bool _loading = false;

  /// The shipment as booked, for what the trip leaves out.
  List<Map<String, dynamic>> _booked = const [];

  Future<void> _loadBooked() async {
    final loadId = widget.loadId ?? loadIdOf(_trip);
    if (loadId == null || _booked.isNotEmpty) return;
    final booked = await loadBookedShipment(
      loadId,
      fetchLoad: context.read<FindingDriverProvider>().fetchLoad,
      trip: _trip,
    );
    if (mounted) setState(() => _booked = booked);
  }

  @override
  void initState() {
    super.initState();
    _trip = widget.order?.raw.isEmpty ?? true ? null : widget.order!.raw;
    final tripId = widget.tripId;
    if (tripId != null) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load(tripId));
    } else if (widget.loadId != null) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _loadLoad(widget.loadId!),
      );
    }
  }

  /// The list entry of a scheduled booking has no goods or receiver; its load
  /// has. What the load leaves empty is kept from the list.
  Future<void> _loadLoad(String loadId) async {
    final load = await context.read<FindingDriverProvider>().fetchLoad(loadId);
    if (!mounted) return;
    setState(() {
      if (load != null) {
        _trip = {
          ...?_trip,
          for (final MapEntry(:key, :value) in load.entries)
            if (value != null) key: value,
        };
      }
      _loading = false;
    });
    await _loadBooked();
  }

  Future<void> _load(int tripId) async {
    final details = await context.read<OrdersProvider>().fetchTripDetails(
      tripId,
    );
    if (!mounted) return;
    setState(() {
      _trip = details ?? _trip;
      _loading = false;
    });
    await _loadBooked();
  }

  /// The code the driver needs next: the pickup OTP, then the drop OTP once
  /// every stop is done. Null while there is none to give.
  String? _otp(FindingDriverProvider socket, {required bool sameBooking}) {
    final tripId = widget.tripId;
    if (tripId == null || !sameBooking) return null;
    return switch (socket.bookingStage) {
      CustomerBookingStage.inTransit =>
        socket.hasPendingStops ? null : socket.deliveryOtpForTrip(tripId),
      CustomerBookingStage.delivered || CustomerBookingStage.cancelled => null,
      _ => pickupOtpFor(
        tripId,
        socket: socket,
        orders: context.watch<OrdersProvider>(),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final socket = context.watch<FindingDriverProvider>();
    // The kept estimate belongs to this order only while it is the socket's
    // current booking.
    final sameBooking = widget.tripId == null
        ? widget.loadId != null && socket.loadId == widget.loadId
        : socket.tripId == null || socket.tripId == widget.tripId;
    final details = OrderDetails.from(
      orderLabel: widget.orderLabel,
      statusLabel: widget.statusLabel,
      trip: _trip,
      estimate: sameBooking ? socket.estimate : null,
      assignedDriver: sameBooking ? socket.assignedDriver : null,
      assignedVehicle: sameBooking ? socket.assignedVehicle : null,
      socketPaymentStatus: sameBooking ? socket.paymentStatus : null,
      bookingVehicleClass: sameBooking ? socket.bookingVehicleClass : null,
      bookingVehicleName: sameBooking ? socket.bookingVehicleName : null,
      bookingSenderName: sameBooking ? socket.bookingSenderName : null,
      bookingSenderPhone: sameBooking ? socket.bookingSenderPhone : null,
      bookingReceiverName: sameBooking ? socket.bookingReceiverName : null,
      bookingReceiverPhone: sameBooking ? socket.bookingReceiverPhone : null,
      bookingStops: sameBooking ? socket.bookingStops : const [],
      booked: _booked,
    );
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: const CommonAppBar(title: 'order_details_heading'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          6,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          OrderDriverCard(
            details: details,
            trip: _trip,
            order: widget.order,
            tripId: widget.tripId,
            otp: _otp(socket, sameBooking: sameBooking),
            driver: sameBooking ? socket.assignedDriver : null,
            vehicle: sameBooking ? socket.assignedVehicle : null,
          ),
          const SizedBox(height: 14),
          TripCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'trip_shipment_details'.tr(),
                  style: tripText(13, weight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TripSpecTiles(details: details),
                if (details.fragile == true) ...[
                  const SizedBox(height: 12),
                  const _HandlingNote(),
                ],
                if (details.photoUrls.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _GoodsPhotos(urls: details.photoUrls),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          OrderFareCard(details: details),
          if (details.destinationChanges.isNotEmpty) ...[
            const SizedBox(height: 14),
            TripCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'destination_changes_title'.tr(),
                    style: tripText(13, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  for (final change in details.destinationChanges) ...[
                    _Row(
                      change.newAddress ?? '',
                      change.charge == null ? '' : '+${_money(change.charge!)}',
                    ),
                    if (change.previousAddress != null)
                      _Row(
                        'destination_change_from'.tr(
                          namedArgs: {'address': change.previousAddress!},
                        ),
                        change.fareAmount == null
                            ? ''
                            : _money(change.fareAmount!),
                        muted: true,
                      ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          TripCard(
            child: Column(
              children: [
                _Row(
                  'payment'.tr(),
                  details.paymentMethod == null
                      ? 'payment_pay_after_delivery'.tr()
                      : _titleCase(details.paymentMethod!),
                ),
                if (details.paymentStatus != null)
                  _Row(
                    'order_details_payment_status'.tr(),
                    _titleCase(details.paymentStatus!),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // A scheduled booking that has not started can change slot or
          // cancel.
          if (widget.order?.isUpcoming == true)
            Container(
              color: Colors.white,
              child: ScheduledBookingActions(order: widget.order!, trip: _trip),
            ),
          TripBottomBar(
            child: Row(
              children: [
                Expanded(
                  child: TripOutlinedButton(
                    key: const ValueKey('order-details-help'),
                    label: 'support_need_help'.tr(),
                    onPressed: () =>
                        showShipmentHelpSheet(context, tripId: widget.tripId),
                  ),
                ),
                if (widget.fromTracking) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: TripGradientButton(
                      key: const ValueKey('order-details-back-to-tracking'),
                      label: 'trip_back_to_tracking'.tr(),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _money(double value) => tripMoney(value);

String _titleCase(String value) => value
    .replaceAll('_', ' ')
    .split(' ')
    .where((word) => word.isNotEmpty)
    .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
    .join(' ');

/// The orange "Handling Note: Fragile Items Included".
class _HandlingNote extends StatelessWidget {
  const _HandlingNote();

  static const _color = Color(0xFFE8780F);

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('order-details-handling-note'),
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xFFFDF3E7),
      border: Border.all(color: const Color(0xFFF8E3CB)),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Row(
      children: [
        SvgPicture.asset(CommonImages.shipmentHandling, height: 15),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'trip_handling_note'.tr(),
            style: tripText(11, weight: FontWeight.w700, color: _color),
          ),
        ),
      ],
    ),
  );
}

class _GoodsPhotos extends StatelessWidget {
  const _GoodsPhotos({required this.urls});

  final List<String> urls;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 64,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: urls.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, index) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          ImageUrlResolver.resolve(urls[index]),
          width: 64,
          height: 64,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            width: 64,
            height: 64,
            color: const Color(0xFFEDEDED),
            child: const Icon(Icons.image_not_supported_outlined),
          ),
        ),
      ),
    ),
  );
}

/// A label with its value at the end; long text on either side wraps.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.muted = false});

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: tripText(muted ? 10.5 : 12, color: tripMutedColor),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value.localizeDigits(context),
            textAlign: TextAlign.end,
            style: tripText(
              muted ? 10.5 : 12,
              weight: muted ? FontWeight.w500 : FontWeight.w700,
              color: muted ? tripMutedColor : tripTextColor,
            ),
          ),
        ),
      ],
    ),
  );
}
