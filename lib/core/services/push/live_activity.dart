import 'package:flutter/services.dart';

import '../../constants/common_images.dart';
import '../../utils/app_logger.dart';
import '../../utils/vehicle_asset.dart';
import 'status_notifier.dart';

/// The iOS delivery Live Activity: a progress bar on the Lock Screen, in
/// Notification Center and in the Dynamic Island (iOS 16.2 and later). The
/// native side is `ios/Runner/DeliveryLiveActivity.swift`.
class LiveActivity {
  const LiveActivity();

  static const channel = MethodChannel('com.movezo.app/live_activity');

  /// Starts or updates the activity of this delivery, alerting when [alert].
  /// False when it cannot be shown: an older iOS, Live Activities switched
  /// off, or none running yet while the app is in the background.
  Future<bool> show(PhoneNotification notification, {required bool alert}) =>
      _invoke('show', {
        'subject': notification.subject,
        'replaces': notification.replaces,
        'title': notification.title,
        'body': notification.body,
        'step': notification.step,
        'steps': notification.steps,
        'stepLabel': notification.stepLabel,
        'stageLabels': notification.stageLabels,
        'alert': alert,
        'vehicle': _vehicleImage(notification.vehicleClass),
      });

  /// The picture's name in the widget extension's asset catalog.
  static String? _vehicleImage(String? vehicleClass) =>
      switch (vehicleAssetFor(vehicleClass)) {
        CommonImages.vehicleBike => 'VehicleBike',
        CommonImages.vehicleCycle => 'VehicleCycle',
        CommonImages.vehiclePickupTruck => 'VehiclePickupTruck',
        CommonImages.vehicleMiniTruck => 'VehicleMiniTruck',
        CommonImages.vehicleThreeWheeler => 'VehicleThreeWheeler',
        _ => null,
      };

  /// Removes the activity of a delivery that stopped (cancelled, no driver).
  Future<void> end(PhoneNotification notification) => _invoke('end', {
    'subject': notification.subject,
    'replaces': notification.replaces,
  });

  Future<void> endAll() => _invoke('endAll');

  Future<bool> _invoke(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await channel.invokeMethod<bool>(method, arguments) ?? false;
    } on PlatformException catch (error) {
      AppLogger.pretty('Live Activity unavailable', '$error');
    } on MissingPluginException catch (error) {
      AppLogger.pretty('Live Activity unavailable', '$error');
    }
    return false;
  }
}
