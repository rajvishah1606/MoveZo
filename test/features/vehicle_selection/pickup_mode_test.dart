import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/vehicle selection/model/pickup_mode.dart';
import 'package:movezo/features/vehicle selection/provider/vehicle_selection_provider.dart';

PricingEstimateResponse _estimate(String vehicleClass) =>
    PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'est',
        'vehicles': [
          {'estimateId': 'est', 'vehicleClass': vehicleClass, 'total': 87},
        ],
      },
    });

/// A provider with [vehicleClass] picked, once its saved default has loaded.
Future<VehicleSelectionProvider> _selected(
  VehicleSelectionProvider provider,
  String vehicleClass,
) async {
  addTearDown(provider.dispose);
  await Future<void>.delayed(Duration.zero);
  provider.selectVehicle(vehicleClass);
  return provider;
}

void main() {
  test('only two-wheelers are offered Wait & Save', () async {
    for (final vehicleClass in ['pickup_8ft', 'tata_ace', 'three_wheeler']) {
      final provider = await _selected(
        VehicleSelectionProvider(
          estimate: _estimate(vehicleClass),
          loadPickupModeDefault: () async => 'wait_and_save',
          savePickupModeDefault: (_) async {},
        ),
        vehicleClass,
      );
      expect(provider.flexAvailable, isFalse, reason: vehicleClass);
      expect(provider.shouldAskPickupMode, isFalse, reason: vehicleClass);
      expect(provider.showPickupModePill, isFalse, reason: vehicleClass);
    }
  });

  test('asks every time until a default is saved', () async {
    String? stored;
    final provider = await _selected(
      VehicleSelectionProvider(
        estimate: _estimate('two_wheeler_ev'),
        loadPickupModeDefault: () async => null,
        savePickupModeDefault: (value) async => stored = value,
      ),
      'two_wheeler_ev',
    );

    expect(provider.shouldAskPickupMode, isTrue);

    await provider.setPickupMode(PickupMode.instant, makeDefault: false);
    expect(provider.pickupMode, PickupMode.instant);
    expect(provider.shouldAskPickupMode, isTrue);
    expect(stored, isNull);

    await provider.setPickupMode(PickupMode.waitAndSave, makeDefault: true);
    expect(provider.shouldAskPickupMode, isFalse);
    expect(provider.defaultPickupMode, PickupMode.waitAndSave);
    expect(stored, 'wait_and_save');
  });

  test('a saved default skips the sheet and is used for the booking', () async {
    final provider = await _selected(
      VehicleSelectionProvider(
        estimate: _estimate('two_wheeler_ev'),
        loadPickupModeDefault: () async => 'wait_and_save',
        savePickupModeDefault: (_) async {},
      ),
      'two_wheeler_ev',
    );

    expect(provider.shouldAskPickupMode, isFalse);
    expect(provider.pickupMode, PickupMode.waitAndSave);
  });

  test('unchecking the default on Change clears it', () async {
    String? stored = 'instant';
    final provider = await _selected(
      VehicleSelectionProvider(
        estimate: _estimate('two_wheeler_ev'),
        loadPickupModeDefault: () async => stored,
        savePickupModeDefault: (value) async => stored = value,
      ),
      'two_wheeler_ev',
    );

    await provider.setPickupMode(PickupMode.instant, makeDefault: false);
    expect(provider.shouldAskPickupMode, isTrue);
    expect(stored, isNull);
  });

  test(
    'scheduled bookings never show the Instant / Wait & Save choice',
    () async {
      for (final saved in [null, 'wait_and_save']) {
        final provider = await _selected(
          VehicleSelectionProvider(
            estimate: _estimate('two_wheeler_ev'),
            isScheduled: true,
            loadPickupModeDefault: () async => saved,
            savePickupModeDefault: (_) async {},
          ),
          'two_wheeler_ev',
        );

        expect(provider.shouldAskPickupMode, isFalse);
        expect(provider.showPickupModePill, isFalse);
      }
    },
  );

  test('instant bookings with a saved default show the pill', () async {
    final provider = await _selected(
      VehicleSelectionProvider(
        estimate: _estimate('two_wheeler_ev'),
        loadPickupModeDefault: () async => 'instant',
        savePickupModeDefault: (_) async {},
      ),
      'two_wheeler_ev',
    );

    expect(provider.showPickupModePill, isTrue);
  });
}
