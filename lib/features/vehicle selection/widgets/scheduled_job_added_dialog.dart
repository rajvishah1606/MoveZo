import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/utlis/delivery_slot.dart';
import '../../order/widgets/upcoming_order_card.dart';

const _blue = Color(0xFF2347E8);
const _blueDark = Color(0xFF1B35B8);

/// "Your scheduled job is added": the calendar picture, the pickup date and
/// time, a short note and a View Upcoming button. Resolves when the button is
/// tapped (the dialog cannot be dismissed any other way).
///
/// Shows the slot, the fixed [fare] and the [orderReference] when known.
/// Returns true for "My bookings", false for "Home".
Future<bool> showScheduledJobAddedDialog(
  BuildContext context,
  DateTime scheduledAt, {
  double? fare,
  String? orderReference,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (dialog) => _ScheduledJobAdded(
        scheduledAt: scheduledAt,
        fare: fare,
        orderReference: orderReference,
        onViewUpcoming: () => Navigator.pop(dialog, true),
        onHome: () => Navigator.pop(dialog, false),
      ),
    ) ??
    true;

class _ScheduledJobAdded extends StatelessWidget {
  const _ScheduledJobAdded({
    required this.scheduledAt,
    required this.onViewUpcoming,
    required this.onHome,
    this.fare,
    this.orderReference,
  });

  final DateTime scheduledAt;
  final VoidCallback onViewUpcoming;
  final VoidCallback onHome;
  final double? fare;
  final String? orderReference;

  @override
  Widget build(BuildContext context) {
    final when = UpcomingOrderCard.when(scheduledAt);
    final slot = DeliverySlots.isSlotStart(scheduledAt)
        ? '${DateFormat('EEE, d MMM').format(scheduledAt.toLocal())}  •  '
              '${DeliverySlots.range(scheduledAt)}'
        : when;
    final fareText = fare == null
        ? null
        : 'scheduled_booked_fare'.tr(
            args: [
              fare!.toStringAsFixed(fare == fare!.roundToDouble() ? 0 : 2),
            ],
          );
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Container(
            key: const ValueKey('scheduled-job-added'),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [const Color(0xFFDCE5FF), colorWhite],
                stops: const [0, 0.55],
              ),
            ),
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  'assets/images/scheduled_job_added.svg',
                  key: const ValueKey('scheduled-job-image'),
                  height: 150,
                ),
                const SizedBox(height: 16),
                Text(
                  'scheduled_booked_title'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F1F1F),
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colorWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD5DEFA)),
                  ),
                  child: Text(
                    slot,
                    key: const ValueKey('scheduled-job-when'),
                    style: const TextStyle(
                      fontFamily: Fonts.fontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _blue,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (fareText != null || orderReference != null) ...[
                  Text(
                    [
                      ?fareText,
                      if (orderReference != null)
                        'scheduled_booked_order'.tr(args: [orderReference!]),
                    ].join('  •  '),
                    key: const ValueKey('scheduled-job-fare'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: Fonts.fontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1F1F1F),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  'scheduled_job_added_body'.tr(args: [when]),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: 14,
                    color: Color(0xFF6B7280),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: Material(
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [_blue, _blueDark],
                        ),
                      ),
                      child: InkWell(
                        key: const ValueKey('scheduled-view-upcoming'),
                        onTap: onViewUpcoming,
                        child: Center(
                          child: Text(
                            'scheduled_my_bookings'.tr(),
                            style: TextStyle(
                              fontFamily: Fonts.fontFamily,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: colorWhite,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                TextButton(
                  key: const ValueKey('scheduled-go-home'),
                  onPressed: onHome,
                  child: Text('scheduled_go_home'.tr()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
