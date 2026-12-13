import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../finding_driver/widgets/fare_summary_sheet.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utils/image_url_resolver.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../finding_driver/widgets/shipment_help_sheet.dart';
import '../model/order_details.dart';
import '../model/trip_fare.dart';
import '../provider/orders_provider.dart';
import '../widgets/scheduled_booking_actions.dart';
import '../../../core/widgets/route_point_marker.dart';
import '../../../core/widgets/route_timeline.dart';
import 'package:movezo/core/utils/vehicle_category.dart';
import '../../../core/utlis/delivery_slot.dart';

// Colours and sizes of the Finding Driver cards, which open this page.
const _titleColor = Color(0xFF1F2937);
const _mutedColor = Color(0xFF6B7280);

TextStyle _style(double size, FontWeight weight, [Color color = _titleColor]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.35,
    );

/// P-12 full-screen Order details, opened from the Finding Driver and Live
/// Tracking menus. Before a trip exists (searching) it reads the load.
class OrderDetailsScreen extends StatefulWidget {
  const OrderDetailsScreen({
    required this.orderLabel,
    required this.statusLabel,
    this.tripId,
    this.loadId,
    this.order,
    super.key,
  });

  final String orderLabel;
  final String statusLabel;
  final int? tripId;

  /// Used while searching, when there is no [tripId] yet.
  final String? loadId;
  final ShipmentOrder? order;

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  Map<String, dynamic>? _trip;
  bool _loading = false;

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
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadLoad());
    }
  }

  Future<void> _loadLoad() async {
    final load = await context.read<FindingDriverProvider>().fetchLoadDetails();
    if (!mounted) return;
    setState(() {
      _trip = load ?? _trip;
      _loading = false;
    });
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
  }

  @override
  Widget build(BuildContext context) {
    final socket = context.watch<FindingDriverProvider>();
    // The kept estimate belongs to this order only while it is the socket's
    // current booking.
    final sameBooking =
        socket.tripId == null ||
        widget.tripId == null ||
        socket.tripId == widget.tripId;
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
    );
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: details.orderLabel.isEmpty
            ? 'order_details_heading'.tr()
            : 'order_details_title'.tr(args: [details.orderLabel]),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          8,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        children: [
          Row(
            children: [
              _StatusChip(label: details.statusLabel),
              if (_loading) ...[
                const SizedBox(width: 10),
                const SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'order_details_route'.tr(),
            children: [
              RouteTimeline(
                points: [
                  _routePoint(
                    marker: const RoutePointMarker.pickup(),
                    label: 'recent_pickup'.tr(),
                    contact: [details.senderName, details.senderPhone],
                    address: details.pickupAddress,
                    time: details.pickupTime,
                    timeLabelKey: details.pickupTimeLabelKey,
                  ),
                  for (final (index, address) in details.stopAddresses.indexed)
                    _routePoint(
                      marker: RoutePointMarker.stop(index + 1),
                      label: '${'stop'.tr()} ${index + 1}',
                      contact: [
                        details.stopContacts.elementAtOrNull(index)?.name,
                        details.stopContacts.elementAtOrNull(index)?.phone,
                      ],
                      address: address,
                    ),
                  _routePoint(
                    marker: const RoutePointMarker.drop(),
                    label: 'recent_drop'.tr(),
                    contact: [details.receiverName, details.receiverPhone],
                    address: details.dropAddress,
                    time: details.dropTime,
                    timeLabelKey: details.dropTimeLabelKey,
                  ),
                ],
              ),
            ],
          ),
          _Section(
            title: 'order_details_goods'.tr(),
            children: [
              _Row(
                'order_details_goods_type'.tr(),
                _titleCase(details.goodsType),
              ),
              _Row(
                'order_details_weight'.tr(),
                details.weightKg == null
                    ? null
                    : 'vehicle_spec_weight'.tr(
                        args: [_number(details.weightKg!)],
                      ),
              ),
              _Row(
                'order_details_fragile'.tr(),
                details.fragile == null
                    ? null
                    : (details.fragile! ? 'yes' : 'no').tr(),
              ),
              if (details.photoUrls.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 64,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: details.photoUrls.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, index) => ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        ImageUrlResolver.resolve(details.photoUrls[index]),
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
                ),
              ],
            ],
          ),
          if (details.destinationChanges.isNotEmpty)
            _Section(
              title: 'destination_changes_title'.tr(),
              children: [
                for (final change in details.destinationChanges) ...[
                  _Row(
                    change.newAddress ?? '',
                    change.charge == null ? null : '+${_money(change.charge)}',
                  ),
                  if (change.previousAddress != null)
                    _SubRow(
                      'destination_change_from'.tr(
                        namedArgs: {'address': change.previousAddress!},
                      ),
                      change.fareAmount == null
                          ? ''
                          : _money(change.fareAmount)!,
                    ),
                ],
              ],
            ),
          _Section(
            title: 'order_details_vehicle_driver'.tr(),
            children: [
              _Row(
                'order_details_vehicle'.tr(),
                _vehicleName(details.vehicleLabel),
              ),
              _Row('order_details_number_plate'.tr(), details.registration),
              _Row('driver_label'.tr(), details.driverName),
              if (details.driverPhone != null)
                _Row('order_details_driver_phone'.tr(), details.driverPhone),
            ],
          ),
          if (details.apiFare.hasAny)
            _ApiFareSection(fare: details.apiFare, total: details.total)
          else if (details.estimateFare != null &&
              details.estimateFare!.charges.isNotEmpty)
            _EstimateFareSection(fare: details.estimateFare!)
          else
            _Section(
              title: 'fare_breakdown'.tr(),
              children: [
                // Only the charges the server sent; no "₹0" placeholders.
                for (final (label, amount) in [
                  ('order_details_base_fare', details.baseFare),
                  ('order_details_distance', details.distanceFare),
                  ('order_details_loader', details.loaderCharge),
                  ('order_details_insurance', details.insurance),
                ])
                  if (amount != null && amount != 0)
                    _Row(label.tr(), _money(amount)),
                if ((details.discount ?? 0) != 0)
                  _Row(
                    'order_details_discount'.tr(),
                    '− ${_money(details.discount)}',
                  ),
                const Divider(height: 20, color: Color(0xFFE5E7EB)),
                _Row('total_fare'.tr(), _money(details.total), bold: true),
              ],
            ),
          _Section(
            title: 'payment'.tr(),
            children: [
              _Row(
                'order_details_payment_method'.tr(),
                details.paymentMethod == null
                    ? 'payment_pay_after_delivery'.tr()
                    : _titleCase(details.paymentMethod),
              ),
              if (details.paymentStatus != null)
                _Row(
                  'order_details_payment_status'.tr(),
                  _titleCase(details.paymentStatus),
                ),
            ],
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
          Container(
            decoration: movezoBottomSurfaceDecoration,
            padding: const EdgeInsets.symmetric(
              horizontal: MovezoLayout.pageHorizontalPadding,
              vertical: 20,
            ),
            child: SafeArea(
              top: false,
              child: OutlinedButton.icon(
                onPressed: () =>
                    showShipmentHelpSheet(context, tripId: widget.tripId),
                icon: const AppImageIcon(
                  CommonImages.support_services,
                  tint: false,
                ),
                label: Text('order_details_help'.tr()),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  foregroundColor: colorsecondary,
                  side: BorderSide(color: colorsecondary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: _style(16, FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _money(double? value) {
  if (value == null) return null;
  return '₹${_number(value)}';
}

/// Fare rows from the trip API's `fareDetails`. Only rows the API sent are
/// shown; tax shows its type and rate (e.g. "GST (18%)") with the CGST /
/// SGST / IGST split underneath when provided.
class _ApiFareSection extends StatelessWidget {
  const _ApiFareSection({required this.fare, required this.total});

  final TripFare fare;
  final double? total;

  @override
  Widget build(BuildContext context) {
    final taxName = fare.taxType ?? 'order_details_tax'.tr();
    final taxLabel = fare.taxRatePercent == null
        ? taxName
        : '$taxName (${_number(fare.taxRatePercent!)}%)';
    return _Section(
      title: 'fare_breakdown'.tr(),
      children: [
        if (fare.tripFareBesideStops != null)
          _Row(
            'order_details_trip_fare'.tr(),
            _money(fare.tripFareBesideStops),
          ),
        // Always listed, ₹0 when the stops are free.
        _Row(
          (fare.extraStopsCount ?? 0) > 0
              ? '${'extra_stops_fee'.tr()} (${fare.extraStopsCount})'
              : 'extra_stops_fee'.tr(),
          _money(fare.extraStopsFee ?? 0),
        ),
        if (fare.hasDestinationChangeCharge)
          _Row(
            'destination_change_charge'.tr(),
            _money(fare.destinationChangeCharge),
          ),
        // Savings are already inside the total; this row only explains it.
        if (fare.hasCoupon)
          _Row(
            fare.couponRowLabel(
                  (code) => 'coupon_row'.tr(namedArgs: {'code': code}),
                ) ??
                'coupon_row_plain'.tr(),
            '− ${_money(fare.couponAmount)}',
          ),
        if (fare.movezoFee != null)
          _Row('order_details_movezo_fee'.tr(), _money(fare.movezoFee)),
        if (fare.fareWithoutTax != null)
          _Row(
            'order_details_fare_without_tax'.tr(),
            _money(fare.fareWithoutTax),
          ),
        if (fare.taxAmount != null) _Row(taxLabel, _money(fare.taxAmount)),
        for (final (label, value) in [
          ('CGST', fare.cgst),
          ('SGST', fare.sgst),
          ('IGST', fare.igst),
        ])
          if (value != null && value > 0) _SubRow(label, _money(value)!),
        const Divider(height: 20, color: Color(0xFFE5E7EB)),
        _Row('total_fare'.tr(), _money(total), bold: true),
        if (fare.isEstimated)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'order_details_fare_estimated'.tr(),
              style: _style(12, FontWeight.w400, _mutedColor),
            ),
          ),
      ],
    );
  }
}

/// Fare rows from the booking's pricing estimate: every charge, the trip
/// fare, each saving, then the net fare. The rows add up to the total.
class _EstimateFareSection extends StatelessWidget {
  const _EstimateFareSection({required this.fare});

  final FareSummary fare;

  @override
  Widget build(BuildContext context) => _Section(
    title: 'fare_breakdown'.tr(),
    children: [
      for (final line in fare.charges)
        _Row(line.labelKey.tr(), _money(line.amount)),
      const Divider(height: 20, color: Color(0xFFE5E7EB)),
      _Row('fare_summary_trip_fare'.tr(), _money(fare.tripFare)),
      for (final line in fare.savings)
        _Row(line.labelKey.tr(), '− ${_money(line.amount)}'),
      const Divider(height: 20, color: Color(0xFFE5E7EB)),
      _Row('fare_summary_payable'.tr(), _money(fare.payable), bold: true),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          'order_details_fare_estimated'.tr(),
          style: _style(12, FontWeight.w400, _mutedColor),
        ),
      ),
    ],
  );
}

class _SubRow extends StatelessWidget {
  const _SubRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
    child: Row(
      children: [
        Text(label, style: _style(13, FontWeight.w400, _mutedColor)),
        const Spacer(),
        Text(value, style: _style(13, FontWeight.w400, _mutedColor)),
      ],
    ),
  );
}

String _number(double value) => value == value.roundToDouble()
    ? intl.NumberFormat.decimalPattern('en_IN').format(value.toInt())
    : value.toStringAsFixed(2);

/// Customer-facing category (e.g. "Two Wheeler") for an API class.
String? _vehicleName(String? vehicleClass) =>
    vehicleCategoryLabel(vehicleClass);

String? _titleCase(String? value) {
  if (value == null || value.isEmpty) return value;
  return value
      .replaceAll('_', ' ')
      .split(' ')
      .where((word) => word.isNotEmpty)
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFE7EDFF),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(label, style: _style(12, FontWeight.w700, colorsecondary)),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: colorWhite,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _style(17, FontWeight.w700)),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.bold = false});

  final String label;
  final String? value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final labelText = Text(
      label,
      style: bold
          ? _style(16, FontWeight.w700)
          : _style(14, FontWeight.w400, _mutedColor),
    );
    final valueText = Text(
      value ?? 'order_details_unavailable'.tr(),
      textAlign: TextAlign.end,
      style: _style(
        bold ? 17 : 14,
        bold ? FontWeight.w700 : FontWeight.w600,
        value == null ? _mutedColor : _titleColor,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      // Long text wraps instead of pushing off the card: a total keeps its
      // amount at the end, other values get the room the label leaves.
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: bold
              ? [
                  Expanded(child: labelText),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .5,
                    ),
                    child: valueText,
                  ),
                ]
              : [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .55,
                    ),
                    child: labelText,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: valueText),
                ],
        ),
      ),
    );
  }
}

/// A route box titled with the contact ("Name · Mobile") under its
/// Pickup / Drop label, or with the label alone when no contact is known.
RouteTimelinePoint _routePoint({
  required Widget marker,
  required String label,
  required String? address,
  List<String?> contact = const [],
  DateTime? time,
  String? timeLabelKey,
}) {
  final who = contact.whereType<String>().join(' · ');
  return RouteTimelinePoint(
    marker: marker,
    label: who.isEmpty ? null : label,
    title: who.isEmpty ? label : who,
    address: address ?? 'order_details_unavailable'.tr(),
    caption: time == null
        ? null
        : [
            if (timeLabelKey != null) timeLabelKey.tr(),
            timeLabelKey == 'trip_time_scheduled'
                ? DeliverySlots.describe(time)
                : intl.DateFormat('d MMM, h:mm a').format(time),
          ].join(' · '),
    captionKey: ValueKey('order-details-time-$label'),
  );
}
