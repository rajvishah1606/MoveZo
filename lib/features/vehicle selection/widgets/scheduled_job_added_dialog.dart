import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/utlis/delivery_slot.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/route_point_marker.dart';
import '../../../core/widgets/route_rail.dart';

const _title = Color(0xFF1F1F1F);
const _muted = Color(0xFF5D5D5D);
const _blue = Color(0xFF1648FF);

/// What the customer chose on the Booking Scheduled sheet.
enum ScheduledBookedAction { viewBooking, myBookings, close }

/// Figma "Booking Scheduled!" sheet (Customer App › Booking Scheduled!,
/// frame iPhone 17 - 160): green tick, the slot, the route with distance and
/// pickup time, the estimated fare, the Free Cancellation Policy link, then
/// View Booking / My Bookings.
Future<ScheduledBookedAction> showScheduledJobAddedDialog(
  BuildContext context,
  DateTime scheduledAt, {
  double? fare,
  String? orderReference,
  String? pickupAddress,
  String? dropAddress,
  double? distanceKm,
}) async =>
    await showMovezoModalBottomSheet<ScheduledBookedAction>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => _BookingScheduledSheet(
        scheduledAt: scheduledAt,
        fare: fare,
        orderReference: orderReference,
        pickupAddress: pickupAddress,
        dropAddress: dropAddress,
        distanceKm: distanceKm,
      ),
    ) ??
    ScheduledBookedAction.close;

class _BookingScheduledSheet extends StatelessWidget {
  const _BookingScheduledSheet({
    required this.scheduledAt,
    this.fare,
    this.orderReference,
    this.pickupAddress,
    this.dropAddress,
    this.distanceKm,
  });

  final DateTime scheduledAt;
  final double? fare;
  final String? orderReference;
  final String? pickupAddress;
  final String? dropAddress;
  final double? distanceKm;

  TextStyle _style(double size, FontWeight weight, [Color color = _title]) =>
      TextStyle(
        fontFamily: Fonts.fontFamily,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.25,
      );

  /// "Sun, 13 Dec • 11:00 AM – 1:00 PM" (or the clock time off-slot).
  String get _slot {
    final local = scheduledAt.toLocal();
    final clock = DateFormat('h:mm a', 'en_US');
    final time = DeliverySlots.isSlotStart(local)
        ? '${clock.format(local)} – '
              '${clock.format(local.add(DeliverySlots.length))}'
        : clock.format(local);
    return '${DateFormat('EEE, d MMM', 'en_US').format(local)} • $time';
  }

  /// "Today • 03:45 PM" / "13 Dec • 11:00 AM".
  String get _pickupTime {
    final local = scheduledAt.toLocal();
    final now = DateTime.now();
    final isToday =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    final day = isToday
        ? 'today'.tr()
        : DateFormat('d MMM', 'en_US').format(local);
    return '$day • ${DateFormat('hh:mm a', 'en_US').format(local)}';
  }

  @override
  Widget build(BuildContext context) {
    final fareValue = fare;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const ValueKey('scheduled-job-added'),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                key: const ValueKey('scheduled-close'),
                borderRadius: BorderRadius.circular(10),
                onTap: () =>
                    Navigator.pop(context, ScheduledBookedAction.close),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFEFEFEF)),
                  ),
                  child: const Icon(Icons.close, size: 20, color: _title),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: 80,
              height: 80,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xFFE3FBE1),
                shape: BoxShape.circle,
              ),
              child: Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: Color(0xFF28B91E),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 22),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'booking_scheduled_title'.tr(),
              textAlign: TextAlign.center,
              style: _style(20, FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              [
                _slot,
                if (orderReference != null)
                  'scheduled_booked_order'.tr(args: [orderReference!]),
              ].join('  •  ').localizeDigits(context),
              key: const ValueKey('scheduled-job-when'),
              textAlign: TextAlign.center,
              style: _style(14, FontWeight.w400, const Color(0xFF75787E)),
            ),
            const SizedBox(height: 22),
            if (pickupAddress != null || dropAddress != null) ...[
              _routeCard(context),
              const SizedBox(height: 12),
            ],
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAFB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  if (fareValue != null)
                    Container(
                      key: const ValueKey('scheduled-job-fare'),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.receipt_long,
                            color: _blue,
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'booking_estimated_fare'.tr(),
                                  style: _style(17, FontWeight.w700),
                                ),
                                Text(
                                  'booking_incl_gst'.tr(),
                                  style: _style(
                                    Fonts.sizeRegular,
                                    FontWeight.w400,
                                    _muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '₹ ${NumberFormat.decimalPattern('en_IN').format(fareValue.round())}'
                                    .localizeDigits(context),
                                style: _style(20, FontWeight.w700),
                              ),
                              Text(
                                'booking_incl_gst'.tr(),
                                style: _style(
                                  Fonts.sizeRegular,
                                  FontWeight.w400,
                                  _muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.info_outline, size: 16, color: _muted),
                        const SizedBox(width: 6),
                        Text.rich(
                          TextSpan(
                            style: _style(
                              Fonts.sizeBold,
                              FontWeight.w400,
                              _muted,
                            ),
                            children: [
                              TextSpan(text: 'booking_read_our'.tr()),
                              TextSpan(
                                text: 'booking_free_cancellation_policy'.tr(),
                                style: const TextStyle(
                                  fontStyle: FontStyle.italic,
                                  decoration: TextDecoration.underline,
                                ),
                                recognizer: TapGestureRecognizer()
                                  ..onTap = () => launchUrl(
                                    Uri.parse(
                                      ApiEndpoints.cancellationPolicyPage,
                                    ),
                                    mode: LaunchMode.externalApplication,
                                  ),
                              ),
                            ],
                          ),
                          key: const ValueKey('scheduled-cancel-policy'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('scheduled-view-booking'),
                borderRadius: BorderRadius.circular(12),
                onTap: () =>
                    Navigator.pop(context, ScheduledBookedAction.viewBooking),
                child: Ink(
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF1648FF), Color(0xFF262AC1)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      'booking_view_booking'.tr(),
                      style: _style(17, FontWeight.w700, Colors.white),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              key: const ValueKey('scheduled-view-upcoming'),
              onPressed: () =>
                  Navigator.pop(context, ScheduledBookedAction.myBookings),
              child: Text(
                'scheduled_my_bookings'.tr(),
                style: _style(17, FontWeight.w500, _blue),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Pickup → drop with Estimated Distance and the pickup time.
  Widget _routeCard(BuildContext context) {
    Widget place(Color dot, String? text, {bool last = false}) => RouteRailRow(
      color: dot,
      lineHeight: Fonts.sizeBold * 1.3,
      first: !last,
      last: last,
      spacing: 14,
      child: Text(
        (text ?? '').split(',').first.localizeDigits(context),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _style(Fonts.sizeBold, FontWeight.w700).copyWith(height: 1.3),
      ),
    );
    final km = distanceKm;
    return Container(
      key: const ValueKey('scheduled-route'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                place(RoutePointMarker.pickupColor, pickupAddress),
                place(RoutePointMarker.dropColor, dropAddress, last: true),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'label_est_distance'.tr(),
                style: _style(Fonts.sizeRegular, FontWeight.w400, _muted),
              ),
              if (km != null)
                Text(
                  '${km.toStringAsFixed(km >= 100 ? 0 : 1)} KM'.localizeDigits(
                    context,
                  ),
                  style: _style(Fonts.sizeBold, FontWeight.w700),
                ),
              Text(
                _pickupTime.localizeDigits(context),
                style: _style(Fonts.sizeRegular, FontWeight.w400, _muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
