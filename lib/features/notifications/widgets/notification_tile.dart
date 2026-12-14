import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

import '../../../core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../model/app_notification.dart';

/// Per-category look from the Notifications Figma: label colour, tinted
/// icon disc, icon and the localized label.
class NotificationStyle {
  const NotificationStyle({
    required this.color,
    required this.background,
    required this.icon,
    required this.labelKey,
  });

  final Color color;
  final Color background;
  final IconData icon;
  final String labelKey;

  static NotificationStyle of(NotificationCategory category) =>
      switch (category) {
        NotificationCategory.shipment => const NotificationStyle(
          color: Color(0xFF1648FF),
          background: Color(0xFFEEF1FF),
          icon: Icons.local_shipping_outlined,
          labelKey: 'notification_label_shipment',
        ),
        NotificationCategory.wallet => const NotificationStyle(
          color: Color(0xFF00A73A),
          background: Color(0xFFE7F8EC),
          icon: Icons.account_balance_wallet_outlined,
          labelKey: 'notification_label_wallet',
        ),
        NotificationCategory.promotion => const NotificationStyle(
          color: Color(0xFFF08A24),
          background: Color(0xFFFFF1E3),
          icon: Icons.discount_outlined,
          labelKey: 'notification_label_promotion',
        ),
        NotificationCategory.update => const NotificationStyle(
          color: Color(0xFF8B3DFF),
          background: Color(0xFFF3ECFF),
          icon: Icons.sync,
          labelKey: 'notification_label_update',
        ),
      };
}

/// Shared blue for the unread dot and progress row.
const Color _notificationBlue = Color(0xFF1648FF);
const Color _mutedText = Color(0xFF6F6F6F);
const Color _trackGrey = Color(0xFFE2E4EA);

class NotificationTile extends StatelessWidget {
  const NotificationTile({super.key, required this.notification, this.onTap});

  final AppNotification notification;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = NotificationStyle.of(notification.category);
    return InkWell(
      key: ValueKey('notification-${notification.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: style.background,
                  child: Icon(style.icon, size: 20, color: style.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              style.labelKey.tr(),
                              style: TextStyle(
                                color: style.color,
                                fontSize: Fonts.sizeCaption,
                                fontWeight: FontWeight.w500,
                                fontFamily: Fonts.satoshiMedium,
                              ),
                            ),
                          ),
                          if (notification.createdAt != null)
                            Text(
                              _time(context, notification.createdAt!),
                              style: const TextStyle(
                                color: _mutedText,
                                fontSize: Fonts.sizeCaption,
                              ),
                            ),
                          if (!notification.isRead) ...[
                            const SizedBox(width: 6),
                            Container(
                              key: const ValueKey('notification-unread-dot'),
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: _notificationBlue,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notification.title,
                        style: const TextStyle(
                          color: Color(0xFF1F1F1F),
                          fontSize: Fonts.sizeBold,
                          fontWeight: FontWeight.w700,
                          fontFamily: Fonts.satoshiBold,
                        ),
                      ),
                      if (notification.body.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        _Body(
                          text: notification.body,
                          code: notification.promoCode,
                          codeColor: style.color,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (notification.steps.isNotEmpty) ...[
              const SizedBox(height: 12),
              NotificationProgress(steps: notification.steps),
            ],
          ],
        ),
      ),
    );
  }

  /// "09:41 AM" today, else "12 Nov, 09:41 AM".
  static String _time(BuildContext context, DateTime time) {
    final now = DateTime.now();
    final today =
        time.year == now.year && time.month == now.month && time.day == now.day;
    // Same as the rest of the app: default-locale format, localized digits.
    final text = today
        ? intl.DateFormat('hh:mm a').format(time)
        : intl.DateFormat('d MMM, hh:mm a').format(time);
    return text.localizeDigits(context);
  }
}

/// Body copy with the promo [code] (if any) in bold category colour.
class _Body extends StatelessWidget {
  const _Body({
    required this.text,
    required this.code,
    required this.codeColor,
  });

  final String text;
  final String? code;
  final Color codeColor;

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(
      color: _mutedText,
      fontSize: Fonts.sizeRegular,
      height: 1.35,
    );
    final index = code == null || code!.isEmpty ? -1 : text.indexOf(code!);
    if (index == -1) return Text(text, style: base);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: text.substring(0, index)),
          TextSpan(
            text: code,
            style: TextStyle(color: codeColor, fontWeight: FontWeight.w700),
          ),
          TextSpan(text: text.substring(index + code!.length)),
        ],
      ),
    );
  }
}

/// Track with a filled part up to the last done step, then one circle and
/// label per step (blue check when done, grey ring when not).
class NotificationProgress extends StatelessWidget {
  const NotificationProgress({super.key, required this.steps});

  final List<NotificationStep> steps;

  @override
  Widget build(BuildContext context) {
    final lastDone = steps.lastIndexWhere((s) => s.done);
    // Ends half a step past the last done circle, as in the design.
    final fill = lastDone < 0 ? 0.0 : (lastDone + 1) / steps.length;
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return SizedBox(
              height: 8,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(height: 3, color: _trackGrey),
                  Container(
                    height: 3,
                    width: width * fill,
                    color: _notificationBlue,
                  ),
                  if (fill > 0)
                    Positioned(
                      left: (width * fill - 4).clamp(0, width - 8),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: _notificationBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final step in steps)
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: step.done ? _notificationBlue : Colors.white,
                        border: step.done
                            ? null
                            : Border.all(color: const Color(0xFFB9BCC6)),
                      ),
                      child: step.done
                          ? const Icon(
                              Icons.check,
                              size: 13,
                              color: Colors.white,
                            )
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      step.isKey ? step.label.tr() : step.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: Fonts.sizeCaption,
                        color: step.done
                            ? const Color(0xFF1F1F1F)
                            : const Color(0xFF9A9DA6),
                        fontWeight: step.done
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
