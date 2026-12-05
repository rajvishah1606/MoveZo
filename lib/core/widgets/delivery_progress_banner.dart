import 'dart:async';

import 'package:flutter/material.dart';

import '../../routes/app_navigator.dart';
import '../constants/common_font.dart';
import '../services/push/status_notifier.dart';

/// A delivery update shown at the top of the open app with its progress bar.
/// iOS cannot draw a bar in its own notification banner, so this takes the
/// banner's place there.
class DeliveryProgressBanner {
  static const visibleFor = Duration(seconds: 6);

  OverlayEntry? _entry;
  Timer? _timer;

  /// Replaces any banner already showing. False when there is no screen to
  /// show it on.
  bool show(PhoneNotification notification, {VoidCallback? onTap}) {
    final overlay = AppNavigator.navigatorKey.currentState?.overlay;
    if (overlay == null) return false;
    hide();
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: 12,
        right: 12,
        top: 0,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Dismissible(
              key: UniqueKey(),
              direction: DismissDirection.up,
              onDismissed: (_) => hide(),
              child: DeliveryProgressCard(
                notification: notification,
                onTap: () {
                  hide();
                  onTap?.call();
                },
              ),
            ),
          ),
        ),
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(visibleFor, hide);
    return true;
  }

  void hide() {
    _timer?.cancel();
    _timer = null;
    _entry
      ?..remove()
      ..dispose();
    _entry = null;
  }
}

/// Title, message, progress bar and "Step n of 5 · Stage".
class DeliveryProgressCard extends StatelessWidget {
  const DeliveryProgressCard({
    super.key,
    required this.notification,
    this.onTap,
  });

  final PhoneNotification notification;
  final VoidCallback? onTap;

  static const _blue = Color(0xFF1648FF);
  static const _muted = Color(0xFF6F6F6F);

  @override
  Widget build(BuildContext context) {
    final step = notification.step ?? 0;
    final steps = notification.steps;
    return Material(
      key: const ValueKey('delivery-progress-banner'),
      color: Colors.white,
      elevation: 8,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(0xFFEEF1FF),
                    child: Icon(
                      Icons.local_shipping_outlined,
                      size: 20,
                      color: _blue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification.title,
                          style: const TextStyle(
                            color: Color(0xFF1F1F1F),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            fontFamily: Fonts.satoshiBold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          notification.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // The step label says the same, so no "50" is read out.
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: steps == 0 ? 0 : step / steps,
                    minHeight: 6,
                    color: _blue,
                    backgroundColor: const Color(0xFFE2E4EA),
                  ),
                ),
              ),
              if (notification.stepLabel != null) ...[
                const SizedBox(height: 6),
                Text(
                  notification.stepLabel!,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
