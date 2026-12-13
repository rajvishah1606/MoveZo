import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/utlis/delivery_slot.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_dashed_line.dart';
import '../../../core/widgets/route_point_marker.dart';
import '../../finding_driver/widgets/fare_summary_sheet.dart';
import '../../finding_driver/widgets/trip_cards.dart';
import '../../livetracking/model/driver_phone.dart';
import '../../livetracking/model/vehicle_number.dart';
import '../../livetracking/widgets/trip_driver_card.dart';
import '../model/order_details.dart';
import '../model/trip_fare.dart';
import '../provider/orders_provider.dart';
import 'order_card_parts.dart';
import '../../finding_driver/widgets/trip_details_sheet.dart';

// The two cards Order Details and Payment share.

/// The driver with the order's status, the route, the time, Call / Chat and
/// the OTP the driver needs next. Without a driver only the order and route.
class OrderDriverCard extends StatelessWidget {
  const OrderDriverCard({
    required this.details,
    required this.trip,
    required this.order,
    required this.tripId,
    required this.otp,
    required this.driver,
    required this.vehicle,
    this.showContactButtons = true,
    super.key,
  });

  final OrderDetails details;
  final Map<String, dynamic>? trip;
  final ShipmentOrder? order;
  final int? tripId;
  final String? otp;
  final Map<String, dynamic>? driver;
  final Map<String, dynamic>? vehicle;

  /// Off once the shipment is delivered.
  final bool showContactButtons;

  @override
  Widget build(BuildContext context) {
    final profile = orderProfile(context);
    final name = details.driverName;
    final raw = trip?['driver'] is Map ? trip!['driver'] as Map : driver;
    final plate = details.registration ?? vehicleNumberFrom(vehicle, trip);
    final rating = raw?['rating'] ?? raw?['averageRating'];
    final time = details.dropTime ?? details.pickupTime;
    final timeLabel =
        details.dropTimeLabelKey ??
        (details.dropTime == null ? details.pickupTimeLabelKey : null);
    final booked =
        order ?? (trip == null ? null : ShipmentOrder.fromJson(trip!));
    // "Today • 03:45 PM"; only a scheduled slot keeps its label.
    final when =
        time == null || (booked != null && timeLabel != 'trip_time_scheduled')
        ? (booked == null ? '' : orderTimeLabel(booked))
        : [
            if (timeLabel != null) timeLabel.tr(),
            timeLabel == 'trip_time_scheduled'
                ? DeliverySlots.describe(time)
                : DateFormat('d MMM, h:mm a', 'en').format(time),
          ].join(' • ');
    return TripCard(
      key: const ValueKey('order-details-driver-card'),
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TripDriverHeader(
            name: name ?? 'order_driver_not_assigned'.tr(),
            avatar:
                (raw?['profileImage'] ??
                        raw?['avatar'] ??
                        order?.driverAvatar ??
                        '')
                    .toString(),
            rating: name == null
                ? 0
                : double.tryParse('${rating ?? ''}') ?? order?.rating ?? 0,
            trips: name == null ? 0 : order?.totalTrips ?? 0,
            vehicle: [
              ?plate,
              tripVehicleName(details.vehicleLabel),
            ].where((part) => part.isNotEmpty).join(' • '),
            orderLabel: details.orderLabel,
            status: details.statusLabel,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 11),
            child: Divider(height: 1, color: Color(0xFFEDEDED)),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    TripPlace(
                      address: details.pickupAddress ?? '',
                      contact:
                          tripContact(
                            details.senderName,
                            details.senderPhone,
                          ) ??
                          tripContact(profile?.fullName, profile?.phone),
                      color: RoutePointMarker.pickupColor,
                      first: true,
                      connected: true,
                    ),
                    for (final (index, address)
                        in details.stopAddresses.indexed)
                      TripPlace(
                        address: address,
                        contact: switch (details.stopContacts.elementAtOrNull(
                          index,
                        )) {
                          final contact? => tripContact(
                            contact.name,
                            contact.phone,
                          ),
                          null => null,
                        },
                        color: tripStopColor,
                        connected: true,
                      ),
                    TripPlace(
                      address: details.dropAddress ?? '',
                      contact: tripContact(
                        details.receiverName,
                        details.receiverPhone,
                      ),
                      color: tripDropColor,
                    ),
                  ],
                ),
              ),
              if (name != null && showContactButtons) ...[
                const SizedBox(width: 10),
                TripContactButtons(
                  onCall: () => callTripDriver(
                    context,
                    driverPhoneFrom(driver, trip) ?? details.driverPhone,
                  ),
                  onChat: () => chatWithTripDriver(
                    context,
                    tripId: tripId,
                    driverName: name,
                    orderLabel: details.orderLabel,
                  ),
                ),
              ],
            ],
          ),
          if (when.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              when.localizeDigits(context),
              key: const ValueKey('order-details-time'),
              style: tripText(10.5, color: tripMutedColor),
            ),
          ],
          if (otp != null) ...[
            const SizedBox(height: 10),
            TripOtpBoxes(
              key: const ValueKey('order-details-otp'),
              label: 'otp_label'.tr(),
              code: otp,
            ),
          ],
        ],
      ),
    );
  }
}

/// One line of the fare card. The [strong] total sits under a dashed line.
typedef _FareRow = ({String label, String value, bool strong});

_FareRow _fare(String label, String value, {bool strong = false}) =>
    (label: label, value: value, strong: strong);

/// The white Fare Breakdown card (Figma iPhone 17 - 176): the trip API's own
/// rows, else the booking's estimate, else the charges the server listed.
/// Only known charges show, and they add up to the total.
class OrderFareCard extends StatelessWidget {
  const OrderFareCard({required this.details, super.key});

  final OrderDetails details;

  /// Rows from the trip API's `fareDetails`; tax shows its type and rate. The
  /// CGST / SGST split is on the invoice.
  List<_FareRow> _tripRows(TripFare fare) {
    final taxName = fare.taxType ?? 'order_details_tax'.tr();
    final stops = fare.extraStopsCount ?? 0;
    return [
      if (fare.tripFareBesideStops != null)
        _fare(
          'order_details_trip_fare'.tr(),
          tripMoney(fare.tripFareBesideStops!),
        ),
      // Always listed, ₹0 when the stops are free.
      _fare(
        'extra_stops_fee'.tr() + (stops > 0 ? ' ($stops)' : ''),
        tripMoney(fare.extraStopsFee ?? 0),
      ),
      if (fare.hasDestinationChangeCharge)
        _fare(
          'destination_change_charge'.tr(),
          tripMoney(fare.destinationChangeCharge!),
        ),
      for (final (label, amount) in fare.otherCharges)
        _fare(label, tripMoney(amount)),
      // Savings are already inside the total; this row only explains it.
      if (fare.hasCoupon)
        _fare(
          fare.couponRowLabel(
                (code) => 'coupon_row'.tr(namedArgs: {'code': code}),
              ) ??
              'coupon_row_plain'.tr(),
          '-${tripMoney(fare.couponAmount!)}',
        ),
      if (fare.movezoFee != null)
        _fare('fare_line_platform'.tr(), tripMoney(fare.movezoFee!)),
      if (fare.taxAmount != null)
        _fare(
          fare.taxRatePercent == null
              ? taxName
              : '$taxName (${_percent(fare.taxRatePercent!)}%)',
          tripMoney(fare.taxAmount!),
        ),
      if (details.total != null)
        _fare('total_fare'.tr(), tripMoney(details.total!), strong: true),
    ];
  }

  static String _percent(double value) =>
      value == value.roundToDouble() ? '${value.toInt()}' : '$value';

  List<_FareRow> _estimateRows(FareSummary fare) => [
    for (final line in fare.charges)
      _fare(line.labelKey.tr(), tripMoney(line.amount)),
    for (final line in fare.savings)
      _fare(line.labelKey.tr(), '-${tripMoney(line.amount)}'),
    _fare('total_fare'.tr(), tripMoney(fare.payable), strong: true),
  ];

  List<_FareRow> _plainRows() => [
    for (final (label, amount) in [
      ('order_details_base_fare', details.baseFare),
      ('order_details_distance', details.distanceFare),
      ('order_details_loader', details.loaderCharge),
      ('order_details_insurance', details.insurance),
    ])
      if (amount != null && amount != 0) _fare(label.tr(), tripMoney(amount)),
    if ((details.discount ?? 0) != 0)
      _fare('order_details_discount'.tr(), '-${tripMoney(details.discount!)}'),
    _fare(
      'total_fare'.tr(),
      details.total == null
          ? 'order_details_unavailable'.tr()
          : tripMoney(details.total!),
      strong: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final quoted = details.estimateFare;
    final fromTrip = details.apiFare.hasAny;
    final fromQuote = !fromTrip && quoted != null && quoted.charges.isNotEmpty;
    final rows = fromTrip
        ? _tripRows(details.apiFare)
        : fromQuote
        ? _estimateRows(quoted)
        : _plainRows();
    final estimated = fromQuote || (fromTrip && details.apiFare.isEstimated);
    final charges = [
      for (final row in rows)
        if (!row.strong) row,
    ];
    final total = rows.where((row) => row.strong).firstOrNull;
    return TripCard(
      key: const ValueKey('order-details-fare'),
      padding: const EdgeInsets.fromLTRB(15, 16, 15, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt, size: 20, color: Colors.black),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'fare_breakdown'.tr(),
                  style: tripText(14, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (charges.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'invoice_charges'.tr(),
              style: tripText(
                12,
                weight: FontWeight.w700,
                color: colorsecondary,
              ),
            ),
            const SizedBox(height: 9),
            for (final (index, row) in charges.indexed)
              Container(
                constraints: const BoxConstraints(minHeight: 35),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                color: index.isEven ? const Color(0xFFF9F9F9) : null,
                child: Row(
                  children: [
                    Expanded(child: Text(row.label, style: tripText(12))),
                    const SizedBox(width: 12),
                    Text(
                      row.value.localizeDigits(context),
                      style: tripText(12),
                    ),
                  ],
                ),
              ),
            const Padding(
              padding: EdgeInsets.only(top: 9),
              child: SizedBox(
                width: double.infinity,
                child: MovezoDashedLine(
                  color: Color(0xFF1F1F1F),
                  thickness: 1,
                  dashLength: 7,
                  gapLength: 6,
                ),
              ),
            ),
          ],
          if (total != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    total.label,
                    style: tripText(13.5, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  total.value.localizeDigits(context),
                  style: tripText(
                    17,
                    weight: FontWeight.w700,
                    color: tripPickupColor,
                  ),
                ),
              ],
            ),
          ],
          if (estimated) ...[
            const SizedBox(height: 8),
            Text(
              'order_details_fare_estimated'.tr(),
              style: tripText(10, color: tripMutedColor),
            ),
          ],
        ],
      ),
    );
  }
}
