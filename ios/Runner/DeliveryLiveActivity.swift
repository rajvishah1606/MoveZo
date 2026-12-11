import ActivityKit
import Flutter

/// Starts, updates and ends the delivery Live Activity for
/// `lib/core/services/push/live_activity.dart`.
enum DeliveryLiveActivityChannel {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.movezo.app/live_activity", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard #available(iOS 16.2, *) else { return result(false) }
      let arguments = call.arguments as? [String: Any] ?? [:]
      Task { @MainActor in
        switch call.method {
        case "show":
          result(await DeliveryLiveActivity.show(arguments))
        case "end":
          await DeliveryLiveActivity.end(arguments)
          result(true)
        case "endAll":
          await DeliveryLiveActivity.endAll()
          result(true)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
}

@available(iOS 16.2, *)
private enum DeliveryLiveActivity {
  /// How long a finished delivery stays on the Lock Screen.
  static let finishedFor: TimeInterval = 15 * 60

  /// Starts or updates the delivery's activity. False when it cannot be shown:
  /// Live Activities are switched off, or none is running yet and the app is in
  /// the background, where iOS does not allow starting one.
  static func show(_ arguments: [String: Any]) async -> Bool {
    guard let subject = arguments["subject"] as? String,
      let step = arguments["step"] as? Int,
      let steps = arguments["steps"] as? Int
    else { return false }
    var state = DeliveryActivityAttributes.ContentState(
      subject: subject,
      title: arguments["title"] as? String ?? "",
      body: arguments["body"] as? String ?? "",
      step: step,
      steps: steps,
      stepLabel: arguments["stepLabel"] as? String ?? "",
      stageLabels: arguments["stageLabels"] as? [String] ?? [],
      vehicle: arguments["vehicle"] as? String)
    // An update that does not know the vehicle keeps the one already shown.
    state.vehicle = state.vehicle ?? running(arguments).first?.content.state.vehicle
    let content = ActivityContent(state: state, staleDate: nil)
    let finished = step >= steps

    if let activity = running(arguments).first {
      let alert =
        arguments["alert"] as? Bool == true
        ? AlertConfiguration(
          title: "\(state.title)", body: "\(state.body)", sound: .default)
        : nil
      await activity.update(content, alertConfiguration: alert)
      if finished {
        await activity.end(
          content,
          dismissalPolicy: .after(Date().addingTimeInterval(finishedFor)))
      }
      return true
    }

    guard !finished, ActivityAuthorizationInfo().areActivitiesEnabled else {
      return false
    }
    do {
      _ = try Activity.request(
        attributes: DeliveryActivityAttributes(), content: content,
        pushType: nil)
      return true
    } catch {
      NSLog("Live Activity not started: %@", String(describing: error))
      return false
    }
  }

  static func end(_ arguments: [String: Any]) async {
    for activity in running(arguments) {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }

  static func endAll() async {
    for activity in Activity<DeliveryActivityAttributes>.activities {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }

  /// The running activities of `subject`, or of the subject it `replaces`.
  private static func running(
    _ arguments: [String: Any]
  ) -> [Activity<DeliveryActivityAttributes>] {
    let subjects = [arguments["subject"], arguments["replaces"]]
      .compactMap { $0 as? String }
    return Activity<DeliveryActivityAttributes>.activities.filter {
      ($0.activityState == .active || $0.activityState == .stale)
        && subjects.contains($0.content.state.subject)
    }
  }
}
