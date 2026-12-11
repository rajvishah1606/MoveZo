import ActivityKit
import SwiftUI
import WidgetKit

@main
struct MovezoLiveActivityBundle: WidgetBundle {
  var body: some Widget {
    DeliveryLiveActivityWidget()
  }
}

/// `#1648FF`, the app's blue.
private let brandBlue = Color(red: 22 / 255, green: 72 / 255, blue: 1)
/// `#050D2E`, the navy of the MOVEZO wordmark.
private let navy = Color(red: 5 / 255, green: 13 / 255, blue: 46 / 255)
private let muted = Color(red: 111 / 255, green: 111 / 255, blue: 111 / 255)
private let track = Color(red: 226 / 255, green: 228 / 255, blue: 234 / 255)

/// The delivery's progress on the Lock Screen, in Notification Center and in
/// the Dynamic Island: the MOVEZO logo, the update as a headline, a progress
/// bar whose head is the MOVEZO mark, and the vehicle.
struct DeliveryLiveActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: DeliveryActivityAttributes.self) { context in
      LockScreenView(state: context.state)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .activityBackgroundTint(Color.white)
        .activitySystemActionForegroundColor(brandBlue)
    } dynamicIsland: { context in
      let state = context.state
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Image("MovezoMark")
            .resizable()
            .scaledToFit()
            .frame(height: 22)
            .padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing) {
          StepChip(state: state, dark: true)
            .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
              Text(state.body)
                .font(.caption)
                .foregroundColor(.white.opacity(0.7))
                .lineLimit(1)
              Text(state.title)
                .font(.title3.weight(.heavy))
                .foregroundColor(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
              ProgressTrack(state: state, empty: .white.opacity(0.25))
                .padding(.top, 2)
            }
            if let vehicle = state.vehicle {
              Image(vehicle)
                .resizable()
                .scaledToFit()
                .frame(width: 70)
            }
          }
          .padding(.horizontal, 4)
        }
      } compactLeading: {
        Image("MovezoMark")
          .resizable()
          .scaledToFit()
          .frame(width: 24)
      } compactTrailing: {
        ProgressRing(state: state)
      } minimal: {
        ProgressRing(state: state)
      }
      .keylineTint(brandBlue)
    }
  }
}

private struct LockScreenView: View {
  let state: DeliveryActivityAttributes.ContentState

  var body: some View {
    HStack(alignment: .center, spacing: 8) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 6) {
          Image("MovezoMark")
            .resizable()
            .scaledToFit()
            .frame(height: 20)
          Image("MovezoWordmark")
            .resizable()
            .scaledToFit()
            .frame(height: 9)
        }
        Text(state.body)
          .font(.subheadline)
          .foregroundColor(muted)
          .lineLimit(1)
        Text(state.title)
          .font(.title2.weight(.heavy))
          .foregroundColor(navy)
          .lineLimit(2)
          .minimumScaleFactor(0.8)
        ProgressTrack(state: state, empty: track)
          .padding(.top, 2)
        StepChip(state: state, dark: false)
      }
      if let vehicle = state.vehicle {
        Image(vehicle)
          .resizable()
          .scaledToFit()
          .frame(width: 84)
      }
    }
  }
}

/// "Step 2 of 5 · Assigned", or just "2/5" where there is little room.
private struct StepChip: View {
  let state: DeliveryActivityAttributes.ContentState
  let dark: Bool

  var body: some View {
    Text(dark ? "\(state.step)/\(state.steps)" : state.stepLabel)
      .font(.caption.weight(.semibold))
      .foregroundColor(dark ? .white : brandBlue)
      .lineLimit(1)
      .minimumScaleFactor(0.8)
      .padding(.horizontal, 8)
      .padding(.vertical, 3)
      .background(
        Capsule().fill(dark ? brandBlue : brandBlue.opacity(0.1)))
  }
}

/// The progress bar; its head is the MOVEZO mark on a blue disc.
private struct ProgressTrack: View {
  let state: DeliveryActivityAttributes.ContentState
  let empty: Color
  private let head: CGFloat = 20

  var body: some View {
    GeometryReader { geometry in
      let fraction = min(
        max(Double(state.step) / Double(max(state.steps, 1)), 0), 1)
      let filled = max(head, geometry.size.width * fraction)
      ZStack(alignment: .leading) {
        Capsule().fill(empty).frame(height: 6)
        Capsule().fill(brandBlue).frame(width: filled, height: 6)
        Image("MovezoMark")
          .resizable()
          .scaledToFit()
          .padding(4)
          .frame(width: head, height: head)
          .background(Circle().fill(Color.white))
          .overlay(Circle().stroke(brandBlue, lineWidth: 1.5))
          .offset(x: filled - head)
      }
      .frame(height: head)
    }
    .frame(height: head)
    .accessibilityElement()
    .accessibilityLabel(state.stepLabel)
  }
}

private struct ProgressRing: View {
  let state: DeliveryActivityAttributes.ContentState

  var body: some View {
    ProgressView(
      value: Double(min(state.step, state.steps)),
      total: Double(max(state.steps, 1))
    )
    .progressViewStyle(.circular)
    .tint(brandBlue)
    .accessibilityLabel(state.stepLabel)
  }
}
