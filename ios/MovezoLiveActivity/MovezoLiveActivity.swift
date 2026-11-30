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
/// A lighter blue that stays readable on the black Dynamic Island.
private let islandBlue = Color(red: 120 / 255, green: 150 / 255, blue: 1)
private let ink = Color(red: 31 / 255, green: 31 / 255, blue: 31 / 255)
private let muted = Color(red: 111 / 255, green: 111 / 255, blue: 111 / 255)

/// The delivery's progress bar on the Lock Screen, in Notification Center and
/// in the Dynamic Island.
struct DeliveryLiveActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: DeliveryActivityAttributes.self) { context in
      LockScreenView(state: context.state)
        .padding(16)
        .activityBackgroundTint(Color.white)
        .activitySystemActionForegroundColor(brandBlue)
    } dynamicIsland: { context in
      let state = context.state
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Image(systemName: "truck.box.fill")
            .foregroundColor(islandBlue)
            .padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text("\(state.step)/\(state.steps)")
            .font(.headline)
            .foregroundColor(islandBlue)
            .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 6) {
            Text(state.title).font(.headline)
            Text(state.body).font(.caption).foregroundColor(.secondary)
              .lineLimit(2)
            StageBar(state: state, tint: islandBlue, reached: .white)
          }
          .padding(.horizontal, 4)
        }
      } compactLeading: {
        Image(systemName: "truck.box.fill").foregroundColor(islandBlue)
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
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 8) {
        Image(systemName: "truck.box.fill").foregroundColor(brandBlue)
        Text(state.title).font(.headline).foregroundColor(ink)
        Spacer(minLength: 8)
        Text("\(state.step)/\(state.steps)")
          .font(.subheadline.weight(.bold))
          .foregroundColor(brandBlue)
      }
      Text(state.body)
        .font(.subheadline)
        .foregroundColor(muted)
        .lineLimit(2)
      StageBar(state: state, tint: brandBlue, reached: ink)
    }
  }
}

/// The progress bar with the stage names under it; reached stages stand out.
private struct StageBar: View {
  let state: DeliveryActivityAttributes.ContentState
  let tint: Color
  let reached: Color

  var body: some View {
    VStack(spacing: 4) {
      ProgressView(
        value: Double(min(state.step, state.steps)),
        total: Double(max(state.steps, 1))
      )
      .progressViewStyle(.linear)
      .tint(tint)
      .accessibilityLabel(state.stepLabel)
      HStack(spacing: 2) {
        ForEach(Array(state.stageLabels.enumerated()), id: \.offset) {
          index, label in
          Text(label)
            .font(.system(size: 10, weight: index < state.step ? .bold : .regular))
            .foregroundColor(index < state.step ? reached : .gray)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
        }
      }
    }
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
    .tint(islandBlue)
    .accessibilityLabel(state.stepLabel)
  }
}
