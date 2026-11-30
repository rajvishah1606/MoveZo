import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movezo/core/services/current_location_service.dart';
import 'package:movezo/features/office_shifting/provider/office_shifting_provider.dart';
import 'package:movezo/features/office_shifting/services/office_shifting_api.dart';

void main() {
  group('OfficeShiftingProvider', () {
    late OfficeShiftingProvider provider;

    setUp(() {
      provider = OfficeShiftingProvider();
    });

    tearDown(() {
      provider.dispose();
    });

    test('starts with empty user-entered fields and no selected options', () {
      expect(provider.companyNameController.text, isEmpty);
      expect(provider.fromController.text, isEmpty);
      expect(provider.moveDate, isNull);
      expect(provider.moveTime, isEmpty);
      expect(provider.pickupLiftAvailable, isFalse);
      expect(provider.dropLiftAvailable, isFalse);
      expect(provider.isBusinessAccount, isFalse);
      expect(provider.isEcoDelivery, isFalse);
      expect(provider.isSmartReturnSaver, isFalse);
      expect(provider.pickupFlexibilityHours, 2);
      expect(provider.isGstinVerified, isFalse);
    });

    test('updates preference selections', () {
      provider.setBusinessAccount(false);
      provider.setEcoDelivery(true);
      provider.setSmartReturnSaver(false);
      provider.setPickupFlexibility(4);

      expect(provider.isBusinessAccount, isFalse);
      expect(provider.isEcoDelivery, isTrue);
      expect(provider.isSmartReturnSaver, isFalse);
      expect(provider.pickupFlexibilityHours, 4);
    });

    test('CA-60: 15 valid characters are checked once automatically', () async {
      final checked = <String>[];
      Future<({bool verified, String legalName, String companyName})> check(
        String gstin,
      ) async {
        checked.add(gstin);
        return (
          verified: true,
          legalName: 'Movezo Pvt Ltd',
          companyName: 'Movezo',
        );
      }

      provider.gstinController.text = '24ABCDE1234F1Z';
      await provider.onGstinEdited(check);
      expect(checked, isEmpty);
      expect(provider.gstinStatus, OfficeGstinStatus.none);

      provider.gstinController.text = '24abcde1234f1z5';
      await provider.onGstinEdited(check);
      expect(checked, ['24ABCDE1234F1Z5']);
      expect(provider.gstinStatus, OfficeGstinStatus.verified);
      expect(provider.gstinLegalName, 'Movezo Pvt Ltd');
      expect(provider.isGstinVerified, isTrue);

      // Same value again: never asked twice.
      await provider.onGstinEdited(check);
      expect(checked, hasLength(1));

      // Editing clears the result.
      provider.gstinController.text = '24ABCDE1234F1Z';
      await provider.onGstinEdited(check);
      expect(provider.gstinStatus, OfficeGstinStatus.none);
      expect(provider.isGstinVerified, isFalse);
    });

    test('CA-60: a failure offers Verify to retry', () async {
      var verified = false;
      Future<({bool verified, String legalName, String companyName})> check(
        String _,
      ) async => (verified: verified, legalName: '', companyName: '');

      provider.gstinController.text = '24ABCDE1234F1Z5';
      await provider.onGstinEdited(check);
      expect(provider.gstinStatus, OfficeGstinStatus.failed);

      // Typing events for the same value do not re-check.
      verified = true;
      await provider.onGstinEdited(check);
      expect(provider.gstinStatus, OfficeGstinStatus.failed);

      await provider.verifyGstin(check);
      expect(provider.gstinStatus, OfficeGstinStatus.verified);
    });

    test(
      'CA-60: a saved verified GSTIN is never checked; Change clears it',
      () async {
        var calls = 0;
        Future<({bool verified, String legalName, String companyName})> check(
          String _,
        ) async {
          calls++;
          return (verified: true, legalName: '', companyName: '');
        }

        provider.useSavedGstin('24ABCDE1234F1Z5');
        await provider.onGstinEdited(check);
        expect(calls, 0);
        expect(provider.gstinStatus, OfficeGstinStatus.saved);
        expect(provider.isGstinVerified, isTrue);

        provider.changeGstin();
        expect(provider.gstinController.text, isEmpty);
        expect(provider.gstinStatus, OfficeGstinStatus.none);
      },
    );

    test(
      'verified GSTIN turns business account on and fills company name',
      () async {
        Future<({bool verified, String legalName, String companyName})> check(
          String _,
        ) async => (
          verified: true,
          legalName: 'Movezo Pvt Ltd',
          companyName: 'Movezo',
        );

        expect(provider.isBusinessAccount, isFalse);
        provider.gstinController.text = '24ABCDE1234F1Z5';
        await provider.onGstinEdited(check);
        expect(provider.isBusinessAccount, isTrue);
        expect(provider.companyNameController.text, 'Movezo');
        expect(provider.invoiceWithoutGstin, isFalse);

        provider.setBusinessAccount(false);
        expect(provider.invoiceWithoutGstin, isTrue);
      },
    );

    test('a typed company name is kept; failures change nothing', () async {
      provider.companyNameController.text = 'My Co';
      provider.useSavedGstin('24ABCDE1234F1Z5', companyName: 'Movezo');
      expect(provider.companyNameController.text, 'My Co');
      expect(provider.isBusinessAccount, isTrue);

      provider.changeGstin();
      provider.setBusinessAccount(false);
      provider.gstinController.text = '27ABCDE1234F1Z5';
      await provider.onGstinEdited(
        (_) async => (verified: false, legalName: '', companyName: ''),
      );
      expect(provider.isBusinessAccount, isFalse);
      // No verified GSTIN, so no "without your GSTIN" note.
      expect(provider.invoiceWithoutGstin, isFalse);
    });

    test('CA-60: a value edited mid-check is checked after', () async {
      final checked = <String>[];
      final first =
          Completer<({bool verified, String legalName, String companyName})>();
      Future<({bool verified, String legalName, String companyName})> check(
        String gstin,
      ) {
        checked.add(gstin);
        if (checked.length == 1) return first.future;
        return Future.value((verified: true, legalName: '', companyName: ''));
      }

      provider.gstinController.text = '24ABCDE1234F1Z5';
      final running = provider.onGstinEdited(check);
      provider.gstinController.text = '27ABCDE1234F1Z5';
      await provider.onGstinEdited(check);
      first.complete((verified: true, legalName: 'Old', companyName: ''));
      await running;

      expect(checked, ['24ABCDE1234F1Z5', '27ABCDE1234F1Z5']);
      expect(provider.gstinStatus, OfficeGstinStatus.verified);
      expect(provider.gstinLegalName, isEmpty);
    });

    test('retains scope, site, and survey selections', () {
      provider.changeInventory('Workstations', 2);
      provider.setItServiceRequired(false);
      provider.setMoveDate(DateTime(2026, 5, 17, 15, 30));
      provider.setMoveTime('2:00 PM – 4:00 PM');
      provider.setSurveyType('video');
      provider.setSurveyDate(DateTime(2026, 5, 18));
      provider.setSurveyTime('4:00 PM – 6:00 PM');

      expect(provider.inventory['Workstations'], 2);
      expect(provider.itServiceRequired, isFalse);
      expect(provider.moveDate, DateTime(2026, 5, 17));
      expect(provider.moveTime, '2:00 PM – 4:00 PM');
      expect(provider.surveyType, 'video');
      expect(provider.surveyDate, DateTime(2026, 5, 18));
      expect(provider.surveyTime, '4:00 PM – 6:00 PM');
    });

    test('inventory quantities cannot become negative', () {
      provider.changeInventory('Server', -10);
      expect(provider.inventory['Server'], 0);
    });

    test(
      'custom inventory starts empty and only contains user-added items',
      () {
        expect(provider.customInventory, isEmpty);

        provider.addCustomInventoryItem(
          title: ' Conference table ',
          description: ' Large wooden table ',
          image: XFile('/tmp/conference-table.jpg'),
        );

        expect(provider.customInventory, hasLength(1));
        expect(provider.customInventory.single.title, 'Conference table');
        expect(
          provider.customInventory.single.description,
          'Large wooden table',
        );
        expect(
          provider.customInventory.single.image.name,
          'conference-table.jpg',
        );

        provider.removeCustomInventoryItem(provider.customInventory.single);
        expect(provider.customInventory, isEmpty);
      },
    );

    test('stores pickup and drop addresses with map coordinates', () {
      provider.setFromLocation(
        'New pickup',
        23.1,
        72.5,
        pin: '380009',
        city: 'Ahmedabad',
        state: 'Gujarat',
      );
      provider.setToLocation(
        'New drop',
        19.1,
        72.9,
        pin: '380054',
        city: 'Ahmedabad',
        state: 'Gujarat',
      );

      expect(provider.fromController.text, 'New pickup');
      expect(provider.fromLatitude, 23.1);
      expect(provider.fromLongitude, 72.5);
      expect(provider.toController.text, 'New drop');
      expect(provider.toLatitude, 19.1);
      expect(provider.toLongitude, 72.9);
      expect(provider.fromPin, '380009');
      expect(provider.toCity, 'Ahmedabad');
      expect(provider.toState, 'Gujarat');
    });

    test(
      'creates generic booking before sending office-only locations',
      () async {
        final api = _RecordingOfficeShiftingApi();
        final flow = OfficeShiftingProvider(api: api);
        addTearDown(flow.dispose);
        flow.setFromLocation(
          'Swastik Char Rasta, Ahmedabad',
          23.0225,
          72.5714,
          pin: '380009',
          city: 'Ahmedabad',
          state: 'Gujarat',
        );
        flow.setToLocation(
          'SG Highway, Ahmedabad',
          23.0488,
          72.516,
          pin: '380054',
          city: 'Ahmedabad',
          state: 'Gujarat',
        );
        flow.pickupOfficeFlatNo = '101';
        flow.pickupBuildingTower = 'Tower A';
        flow.pickupFloorNumber = 2;
        flow.dropOfficeFlatNo = '201';
        flow.dropBuildingTower = 'Tower B';
        flow.dropFloorNumber = 3;
        flow.setMoveDate(DateTime(2026, 9, 25));
        flow.setMoveTime('10:00 AM – 12:00 PM');
        flow.siteContactController.text = 'Receiver';
        flow.sitePhoneController.text = '9876543210';

        expect(await flow.submitSiteConfiguration(), isTrue);
        expect(api.calls, ['create', 'pickup', 'drop', 'site', 'inventory']);
        expect(api.createdPickup.keys, {
          'address',
          'pin',
          'city',
          'state',
          'lat',
          'lng',
        });
        expect(api.createdPickup, isNot(contains('officeFlatNo')));
        expect(api.createdDrop, isNot(contains('buildingAccessTime')));
        expect(api.pickupBody['officeFlatNo'], '101');
        expect(api.pickupBody['floorNumber'], 2);
        expect(api.dropBody['officeFlatNo'], '201');
        expect(api.dropBody['buildingAccessTime'], 'business_hours');
        expect(api.moveDate, contains('T'));
        expect(api.moveDate, endsWith('Z'));
        expect(api.preferredMoveDate, '2026-09-25');
        expect(api.preferredTimeSlot, '10:00-12:00');
      },
    );

    test('prefills pickup from the shared current-location service', () async {
      final flow = OfficeShiftingProvider(
        currentLocationService: _FakeCurrentLocationService(
          data: const CurrentLocationData(
            latitude: 23.1,
            longitude: 72.6,
            address: 'CG Road, Ahmedabad',
            city: 'Ahmedabad',
            pin: '380009',
            state: 'Gujarat',
          ),
        ),
      );
      addTearDown(flow.dispose);

      expect(await flow.loadCurrentLocation(), isTrue);
      expect(flow.fromController.text, 'CG Road, Ahmedabad');
      expect(flow.fromLatitude, 23.1);
      expect(flow.fromLongitude, 72.6);
      expect(flow.isLocatingCurrentLocation, isFalse);
      expect(flow.currentLocationError, isNull);
    });

    test('keeps a location error until pickup is chosen manually', () async {
      final flow = OfficeShiftingProvider(
        currentLocationService: _FakeCurrentLocationService(
          error: const CurrentLocationException('Location services are off.'),
        ),
      );
      addTearDown(flow.dispose);

      expect(await flow.loadCurrentLocation(), isFalse);
      expect(flow.fromController.text, isEmpty);
      expect(flow.currentLocationError, 'Location services are off.');

      flow.setFromLocation('SG Highway', 23.0, 72.5);
      expect(flow.currentLocationError, isNull);
      expect(await flow.loadCurrentLocation(), isTrue);
      expect(flow.fromController.text, 'SG Highway');
    });

    test('schedules a survey with a custom date and exact time', () async {
      final api = _RecordingOfficeShiftingApi();
      final flow = OfficeShiftingProvider(api: api);
      addTearDown(flow.dispose);
      flow.bookingId = 'booking-1';
      flow.setSurveyType('home');
      flow.setSurveyDate(DateTime(2027, 2, 9, 18));
      flow.setSurveyTime('10:15 AM', code: '10:15');

      expect(flow.surveyStartDateTime, DateTime(2027, 2, 9, 10, 15));
      expect(await flow.scheduleSurvey(), isTrue);
      expect(api.survey, {
        'type': 'home_visit',
        'date': '2027-02-09',
        'slot': '10:15',
      });

      flow.setSurveyTime('2:00 PM – 4:00 PM');
      expect(await flow.scheduleSurvey(), isTrue);
      expect(api.survey['slot'], '14:00-16:00');
    });

    test('sends a custom picked date and exact time', () async {
      final api = _RecordingOfficeShiftingApi();
      final flow = OfficeShiftingProvider(api: api);
      addTearDown(flow.dispose);
      flow.setMoveDate(DateTime(2027, 1, 3));
      flow.setMoveTime('3:45 PM', code: '15:45');
      flow.siteContactController.text = 'Receiver';
      flow.sitePhoneController.text = '9876543210';

      expect(flow.moveStartDateTime, DateTime(2027, 1, 3, 15, 45));
      expect(await flow.submitSiteConfiguration(), isTrue);
      expect(api.preferredMoveDate, '2027-01-03');
      expect(api.preferredTimeSlot, '15:45');
      expect(
        api.moveDate,
        DateTime(2027, 1, 3, 15, 45).toUtc().toIso8601String(),
      );
    });
  });
}

class _RecordingOfficeShiftingApi extends OfficeShiftingApi {
  final List<String> calls = [];
  Map<String, dynamic> createdPickup = {};
  Map<String, dynamic> createdDrop = {};
  Map<String, dynamic> pickupBody = {};
  Map<String, dynamic> dropBody = {};
  String moveDate = '';
  String preferredTimeSlot = '';
  String preferredMoveDate = '';
  Map<String, String> survey = {};

  @override
  Future<void> scheduleSurvey(
    String bookingId, {
    required String surveyType,
    required String surveyDate,
    required String preferredTimeSlot,
  }) async {
    survey = {
      'type': surveyType,
      'date': surveyDate,
      'slot': preferredTimeSlot,
    };
  }

  @override
  Future<String> createBooking({
    required Map<String, dynamic> pickup,
    required Map<String, dynamic> drop,
    required String moveDate,
  }) async {
    calls.add('create');
    createdPickup = pickup;
    createdDrop = drop;
    this.moveDate = moveDate;
    return '123';
  }

  @override
  Future<void> saveLocation(
    String bookingId, {
    required bool pickup,
    required Map<String, dynamic> body,
  }) async {
    calls.add(pickup ? 'pickup' : 'drop');
    if (pickup) {
      pickupBody = body;
    } else {
      dropBody = body;
    }
  }

  @override
  Future<void> saveSiteDetails(
    String bookingId, {
    required String preferredTimeSlot,
    required String preferredMoveDate,
    required String fullName,
    required String phone,
    required String instructions,
  }) async {
    this.preferredTimeSlot = preferredTimeSlot;
    this.preferredMoveDate = preferredMoveDate;
    calls.add('site');
  }

  @override
  Future<void> saveInventory(
    String bookingId,
    Map<String, int> inventory,
  ) async {
    calls.add('inventory');
  }
}

class _FakeCurrentLocationService extends CurrentLocationService {
  _FakeCurrentLocationService({this.data, this.error});

  final CurrentLocationData? data;
  final CurrentLocationException? error;

  @override
  Future<CurrentLocationData> resolve() async {
    if (error != null) throw error!;
    return data!;
  }
}
