import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/home/model/booking_route.dart';
import 'package:movezo/features/livetracking/model/trip_stop.dart';

void main() {
  test('joinParts leaves out parts already in the line', () {
    expect(
      RoutePlace.joinParts([
        'hsjD-9',
        'QATower',
        'QATower, QATower, Adalaj, Gujarat 382421, India',
      ]),
      'hsjD-9, QATower, Adalaj, Gujarat 382421, India',
    );
    expect(RoutePlace.joinParts(['', ' ', 'A, B']), 'A, B');
  });

  test('a trip stop shows its house number (trip 182)', () {
    final stop = TripStop.fromJson({
      'id': 29,
      'sequence': 1,
      'action': 'drop',
      'location': {
        'address': 'hsj, QATower, Adalaj, Gujarat 382421, India',
        'floor': 'B-12',
      },
    });
    expect(stop.address, 'B-12, hsj, QATower, Adalaj, Gujarat 382421, India');
  });
}
