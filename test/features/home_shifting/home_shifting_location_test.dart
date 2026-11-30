import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/services/current_location_service.dart';
import 'package:movezo/features/home_shifting/provider/home_shifting_provider.dart';

void main() {
  test('Home Shifting uses the shared current-location fallback', () async {
    final provider = HomeShiftingProvider(
      currentLocationService: _FakeCurrentLocationService(
        const CurrentLocationData(
          latitude: 23.0225,
          longitude: 72.5714,
          address: 'Current location (23.022500, 72.571400)',
        ),
      ),
    );
    addTearDown(provider.dispose);

    expect(await provider.loadCurrentLocation(), isTrue);
    expect(provider.pickupLocation?.latitude, 23.0225);
    expect(provider.pickupLocation?.longitude, 72.5714);
    expect(
      provider.pickupController.text,
      'Current location (23.022500, 72.571400)',
    );
    expect(provider.currentLocationError, isNull);
  });

  test('starting a new Home Shifting flow clears the previous booking', () {
    final provider = HomeShiftingProvider();
    addTearDown(provider.dispose);

    provider.bookingId = 'completed-booking';
    provider.receiverController.text = 'Previous receiver';
    provider.phoneController.text = '9876543210';
    provider.dropController.text = 'Previous drop';
    provider.selectedVehicleClass = 'pickup';
    provider.errorMessage = 'Home Shifting booking can no longer be edited.';

    provider.startNewBooking();

    expect(provider.bookingId, isNull);
    expect(provider.receiverController.text, isEmpty);
    expect(provider.phoneController.text, isEmpty);
    expect(provider.dropController.text, isEmpty);
    expect(provider.selectedVehicleClass, isNull);
    expect(provider.errorMessage, isNull);
  });
}

class _FakeCurrentLocationService extends CurrentLocationService {
  _FakeCurrentLocationService(this.data);

  final CurrentLocationData data;

  @override
  Future<CurrentLocationData> resolve() async => data;
}
