import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/livetracking/model/vehicle_number.dart';

void main() {
  test('reads the socket vehicle first', () {
    expect(
      vehicleNumberFrom(
        {'id': 8, 'registrationNumber': ' gj01ab1234 '},
        {
          'vehicle': {'registrationNumber': 'MH02CD5678'},
        },
      ),
      'GJ01AB1234',
    );
  });

  test('accepts the alternate plate keys', () {
    expect(vehicleNumberFrom({'numberPlate': 'GJ05XY1'}), 'GJ05XY1');
    expect(vehicleNumberFrom({'vehicleNumber': 'GJ05XY2'}), 'GJ05XY2');
  });

  test('falls back to the trip payload when the socket has no plate', () {
    final socketVehicle = {'id': 8, 'vehicleClass': 'pickup_8ft'};
    expect(
      vehicleNumberFrom(socketVehicle, {
        'assignedVehicle': {'registrationNo': 'MH02CD5678'},
      }),
      'MH02CD5678',
    );
    expect(
      vehicleNumberFrom(socketVehicle, {
        'trip': {
          'vehicle': {'plateNumber': 'KA01EF9'},
        },
      }),
      'KA01EF9',
    );
    expect(
      vehicleNumberFrom(socketVehicle, {'vehicleNumber': 'DL3C1'}),
      'DL3C1',
    );
  });

  test('returns null when no plate is present', () {
    expect(vehicleNumberFrom({'id': 8, 'vehicleClass': 'pickup_8ft'}), isNull);
    expect(vehicleNumberFrom(null), isNull);
  });
}
