import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/constants/color_constant.dart';
import '../../core/constants/common_font.dart';
import '../../core/utlis/delivery_slot.dart';
import '../../core/widgets/legal_consent.dart';

/// What the customer chose on [showBookingScheduledSheet].
enum BookingScheduledChoice { viewBooking, myBookings }

/// Figma "Booking Scheduled!" (CA-127 family): shown after a scheduled
/// booking is placed. Figma's "Cancelling now will charge ₹20" line is not
/// used — Movezo charges no cancellation fee before the partner arrives.
Future<BookingScheduledChoice?> showBookingScheduledSheet(
  BuildContext context, {
  required String pickup,
  required String drop,
  required double distanceKm,
  required DateTime slotStart,
  required String fare,
}) => showModalBottomSheet<BookingScheduledChoice>(
  context: context,
  isScrollControlled: true,
  isDismissible: false,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (sheetContext) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      key: const ValueKey('booking-scheduled-sheet'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.topRight,
            child: InkWell(
              key: const ValueKey('booking-scheduled-close'),
              borderRadius: BorderRadius.circular(6),
              onTap: () => Navigator.pop(
                sheetContext,
                BookingScheduledChoice.viewBooking,
              ),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFEFEFEF)),
                ),
                child: const Icon(Icons.close_rounded, size: 18),
              ),
            ),
          ),
          Center(
            child: SvgPicture.asset(
              'assets/images/status_badge_success.svg',
              width: 80,
              height: 80,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'booking_scheduled_title'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: Fonts.helveticaBold,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F1F1F),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'booking_scheduled_body'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Color(0xFF75787E)),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _routeLine(pickup, const Color(0xFF1648FF)),
                      const SizedBox(height: 10),
                      _routeLine(drop, const Color(0xFFFF383C)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'label_est_distance'.tr(),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF75787E),
                      ),
                    ),
                    Text(
                      '${distanceKm.toStringAsFixed(distanceKm < 10 ? 1 : 0)} KM',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DeliverySlots.describe(slotStart),
                      key: const ValueKey('booking-scheduled-slot'),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF75787E),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.receipt_long_rounded, color: colorsecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'booking_scheduled_fare'.tr(),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  fare,
                  key: const ValueKey('booking-scheduled-fare'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton.icon(
              onPressed: () =>
                  openLegalDocument(sheetContext, LegalDocument.cancellation),
              icon: const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: Color(0xFF75787E),
              ),
              label: Text(
                'cancel_read_policy'.tr(),
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF75787E),
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 50,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: primaryGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: TextButton(
                key: const ValueKey('booking-scheduled-view'),
                onPressed: () => Navigator.pop(
                  sheetContext,
                  BookingScheduledChoice.viewBooking,
                ),
                child: Text(
                  'booking_scheduled_view'.tr(),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('booking-scheduled-my-bookings'),
            onPressed: () =>
                Navigator.pop(sheetContext, BookingScheduledChoice.myBookings),
            child: Text(
              'booking_scheduled_my_bookings'.tr(),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: colorsecondary,
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

Widget _routeLine(String text, Color dot) => Row(
  children: [
    Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
    ),
    const SizedBox(width: 8),
    Expanded(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    ),
  ],
);
