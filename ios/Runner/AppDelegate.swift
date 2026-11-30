import Flutter
import UIKit
import GoogleMaps
import firebase_messaging

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
      GMSServices.provideAPIKey("AIzaSyAyEh9_UR5oRxGSU5bwZ7YU9fsa25TLito")
      // Plugins register after launch with UIScene, but iOS needs the
      // notification delegate before launch finishes.
      FLTFirebaseMessagingPlugin.configureNotificationCenterDelegate()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    DeliveryLiveActivityChannel.register(
      messenger: engineBridge.applicationRegistrar.messenger())
  }
}
