import 'dart:async';

import 'package:flutter/material.dart';

import '../../routes/app_navigator.dart';
import '../constants/common_font.dart';
import '../services/push/status_notifier.dart';
import '../utils/vehicle_asset.dart';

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

/// The MOVEZO logo, the message, the update as a headline, a progress bar
/// headed by the MOVEZO mark, the step and the vehicle. Mirrors the iOS Live
/// Activity (`ios/MovezoLiveActivity/`).
class DeliveryProgressCard extends StatelessWidget {
  const DeliveryProgressCard({
    super.key,
    required this.notification,
    this.onTap,
  });

  final PhoneNotification notification;
  final VoidCallback? onTap;

  static const _blue = Color(0xFF1648FF);
  static const _navy = Color(0xFF050D2E);
  static const _muted = Color(0xFF6F6F6F);
  static const _track = Color(0xFFE2E4EA);
  static const _head = 20.0;

  @override
  Widget build(BuildContext context) {
    final step = notification.step ?? 0;
    final steps = notification.steps;
    final fraction = steps == 0 ? 0.0 : (step / steps).clamp(0.0, 1.0);
    final vehicle = vehicleAssetFor(notification.vehicleClass);
    return Material(
      key: const ValueKey('delivery-progress-banner'),
      color: Colors.white,
      elevation: 8,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          'assets/images/movezo_mark.png',
                          height: 20,
                        ),
                        const SizedBox(width: 6),
                        Image.asset(
                          'assets/images/movezo_wordmark.png',
                          height: 9,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      notification.body,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: Fonts.sizeRegular,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      notification.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: Fonts.sizeHeading,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        fontFamily: Fonts.satoshiBold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // The step label says the same, so no "50" is read out.
                    ExcludeSemantics(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final filled = (box.maxWidth * fraction).clamp(
                            _head,
                            box.maxWidth,
                          );
                          return SizedBox(
                            height: _head,
                            child: Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                Container(
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: _track,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                Container(
                                  width: filled,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: _blue,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                Positioned(
                                  left: filled - _head,
                                  child: Container(
                                    width: _head,
                                    height: _head,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: _blue,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Image.asset(
                                      'assets/images/movezo_mark.png',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    if (notification.stepLabel != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _blue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          notification.stepLabel!,
                          style: const TextStyle(
                            color: _blue,
                            fontSize: Fonts.sizeRegular,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Unknown vehicle: no picture rather than a wrong one.
              if (vehicle != null) ...[
                const SizedBox(width: 8),
                Image.asset(vehicle, width: 84),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
