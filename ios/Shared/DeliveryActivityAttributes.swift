import ActivityKit

/// The data of the delivery Live Activity, shared by the app (which starts and
/// updates it) and the widget extension (which draws it).
@available(iOS 16.2, *)
struct DeliveryActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    /// `trip-12`, `booking-B1` or `load-L1`. Part of the changing state because
    /// the search for a load becomes a trip.
    var subject: String
    var title: String
    var body: String
    /// Progress through the delivery, `step` of `steps`.
    var step: Int
    var steps: Int
    /// "Step 2 of 5 · Assigned".
    var stepLabel: String
    /// Short name of every stage, in order.
    var stageLabels: [String]
    /// Asset name of the booked vehicle's picture; nil shows none.
    var vehicle: String?
  }
}
