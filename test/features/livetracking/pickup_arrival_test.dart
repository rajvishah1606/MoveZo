import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';
import 'package:movezo/features/livetracking/utils/pickup_arrival.dart';

void main() {
  final start = DateTime(2026, 11, 26, 12);

  DateTime? update(
    PickupArrivalTracker tracker,
    String status, {
    int tripId = 3,
    int minute = 0,
    DateTime? server,
  }) => tracker.update(
    tripId: tripId,
    status: status,
    serverArrivedAt: server,
    now: start.add(Duration(minutes: minute)),
  );

  test('only the arrived status starts the wait', () {
    final tracker = PickupArrivalTracker();
    expect(update(tracker, 'assigned'), isNull);
    expect(update(tracker, 'arriving_pickup'), isNull);
    expect(update(tracker, 'arrived', minute: 1), isNotNull);
  });

  test('keeps the first time and clears past the pickup', () {
    final tracker = PickupArrivalTracker();
    expect(update(tracker, 'arrived'), start);
    expect(update(tracker, 'at_pickup', minute: 2), start);
    expect(update(tracker, 'loading', minute: 3), isNull);
  });

  test('another trip restarts the wait; server time wins', () {
    final tracker = PickupArrivalTracker();
    update(tracker, 'arrived');
    expect(
      update(tracker, 'arrived', tripId: 4, minute: 3),
      start.add(const Duration(minutes: 3)),
    );
    final server = start.subtract(const Duration(minutes: 1));
    expect(update(tracker, 'arrived', server: server), server);
  });

  test('polled snapshots advance the status within the pickup leg', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    Map<String, dynamic> trip(String status) => {
      'id': 3,
      'status': status,
      'uiStatus': 'assigned',
      'location': {'latitude': 23.0, 'longitude': 72.48},
    };

    provider.applyTripSnapshot(trip('assigned'));
    provider.applyTripSnapshot(trip('arrived'));
    expect(provider.bookingStatus, 'arrived');
    provider.applyTripSnapshot(trip('arriving_pickup'));
    expect(provider.bookingStatus, 'arrived');
  });
}
