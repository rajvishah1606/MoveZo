import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movezo/core/services/published_content.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_request.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_response.dart';
import 'package:movezo/features/flex15/model/flex_models.dart';
import 'package:movezo/features/flex15/provider/flex_booking_provider.dart';
import 'package:movezo/features/flex15/provider/flex_status_provider.dart';
import 'package:movezo/features/flex15/service/flex_api.dart';

class _FakeApi extends FlexApi {
  _FakeApi({this.eligible = true, this.needsTerms = false});

  bool eligible;
  bool needsTerms;
  final calls = <String>[];
  String state = 'MATCHING';

  /// The server still wants an online payment for Send now.
  bool sendNowWantsPayment = false;

  /// Fails the next choose-vehicle call.
  bool failChoose = false;

  @override
  Future<PricingEstimateResponse> estimate(
    PricingEstimateRequest request, {
    List<XFile> files = const [],
  }) async {
    calls.add('estimate:${request.asFlex().toMultipartFields()['isFlex']}');
    return PricingEstimateResponse.fromApi({
      'data': {
        'estimateId': 'est_1',
        'vehicles': [
          {'vehicleClass': 'two_wheeler_ev', 'total': 180},
        ],
      },
    });
  }

  @override
  Future<FlexEligibility> eligibility({
    required String estimateId,
    required String vehicleClass,
  }) async {
    calls.add('eligibility');
    final locked = needsTerms;
    return FlexEligibility.fromApi({
      'data': {
        'eligible': eligible && !locked,
        'reasons': locked ? [FlexEligibility.termsRequiredReason] : [],
        'customerTermsVersion': '1.0',
      },
    });
  }

  @override
  Future<void> acceptTerms(String version) async {
    calls.add('terms:$version');
    needsTerms = false;
  }

  @override
  Future<FlexLoadSelection> chooseVehicle({
    required String estimateId,
    required String vehicleClass,
    double searchRadiusKm = 10,
  }) async {
    calls.add('choose');
    if (failChoose) {
      failChoose = false;
      throw const FormatException('No drivers');
    }
    return FlexLoadSelection.fromApi({
      'data': {
        'load': {'id': 315, 'windowEndsAt': '2026-11-23T10:15:00.000Z'},
        'driverSearch': {'paymentRequired': true},
      },
    });
  }

  @override
  Future<FlexLoadStatus> status(String loadId) async => FlexLoadStatus.fromApi({
    'data': {'state': state, 'pairId': null},
  });

  @override
  Future<FlexSendNow> sendNow(String loadId) async {
    calls.add('sendNow');
    return FlexSendNow.fromApi({
      'data': sendNowWantsPayment
          ? {'orderId': 'order_now', 'amount': 800}
          : {'completed': true},
    });
  }
}

final _now = DateTime(2026, 11, 23);

PricingEstimateRequest _request() => PricingEstimateRequest(
  vehicleClass: 'pickup_8ft',
  distanceKm: 8,
  pickup: const PricingPoint(
    address: 'a',
    pin: '380001',
    lat: 23.02,
    lng: 72.57,
  ),
  drop: const PricingPoint(address: 'b', pin: '380002', lat: 23.03, lng: 72.58),
  scheduledAt: _now,
  weightKg: 2,
  goodsType: 'parcel',
  fragileItems: false,
  ecoDelivery: false,
  smartReturnSaver: false,
  pickupFlexibilityHours: 1,
  capacityShare: false,
  loaderCount: 0,
  protectShipment: false,
  termsAccepted: true,
  toll: 0,
  flexibleReturn: false,
);
void main() {
  test('Flex quote sends isFlex true and wait15Minutes false', () {
    final fields = _request().asFlex().toMultipartFields();
    expect(fields['isFlex'], 'true');
    expect(fields['wait15Minutes'], 'false');
    expect(_request().toMultipartFields().containsKey('isFlex'), isFalse);
  });

  test('status reads both the new and the earlier field names', () {
    final spec = FlexLoadStatus.fromApi({
      'data': {
        'flexState': 'MATCHED',
        'payablePaise': 6300,
        'matchType': 'PAIR',
      },
    });
    expect(spec.isMatched, isTrue);
    expect(spec.isWindowOpen, isFalse);
    expect(spec.payablePaise, 6300);
    final earlier = FlexLoadStatus.fromApi({
      'data': {'state': 'FLEX_HOLD'},
    });
    expect(earlier.isWindowOpen, isTrue);
    // A proposal is not a match until a partner accepts.
    final proposed = FlexLoadStatus.fromApi({
      'data': {'flexState': 'PROPOSED', 'pairId': 'p1'},
    });
    expect(proposed.isMatched, isFalse);
    expect(proposed.isWindowOpen, isTrue);
    expect(FlexState.parse('SEARCHING'), FlexState.unmatched);
    expect(FlexState.parse('SENT_NOW'), FlexState.sentNow);
  });

  test('books without any payment step', () async {
    final api = _FakeApi();
    final flex = FlexBookingProvider(api: api);
    final eligibility = await flex.prepare(
      request: _request(),
      vehicleClass: 'two_wheeler_ev',
    );
    expect(eligibility!.eligible, isTrue);
    expect(await flex.book(), '315');
    expect(api.calls, ['estimate:true', 'eligibility', 'choose']);
    expect(flex.step, FlexBookingStep.booked);
  });

  test('a failed booking can be retried', () async {
    final api = _FakeApi()..failChoose = true;
    final flex = FlexBookingProvider(api: api);
    await flex.prepare(request: _request(), vehicleClass: 'two_wheeler_ev');
    expect(await flex.book(), isNull);
    expect(flex.error, isNotNull);
    expect(await flex.book(), '315');
  });

  test('rules are accepted then eligibility re-checked', () async {
    final api = _FakeApi(needsTerms: true);
    final flex = FlexBookingProvider(api: api);
    final first = await flex.prepare(
      request: _request(),
      vehicleClass: 'two_wheeler_ev',
    );
    expect(first!.needsTerms, isTrue);
    final second = await flex.acceptRules();
    expect(second!.eligible, isTrue);
    // The server still offers 1.0, which it no longer accepts.
    expect(api.calls, contains('terms:1.3'));
  });

  test('the rules version is never older than the one in force', () {
    String version(Object? server) => FlexEligibility.fromApi({
      'data': {'customerTermsVersion': ?server},
    }).customerTermsVersion;

    expect(version(null), '1.3');
    expect(version(''), '1.3');
    expect(version('1.0'), '1.3');
    expect(version('1.3'), '1.3');
    expect(version('1.4'), '1.4');
    expect(version('1.10'), '1.10');
    expect(version('2.0'), '2.0');
  });

  test('only the locks the customer can read about are listed', () {
    final locked = FlexEligibility.fromApi({
      'data': {
        'eligible': false,
        'reasons': [
          'flex15_expired_or_not_activated',
          'pickup_or_drop_outside_flex_service_area_or_zone_disabled',
          'vehicle_not_supported',
          'parcel_size_not_supported',
          'customer_flex_terms_required',
        ],
      },
    });
    // Agreeing to the rules could not unlock this booking, so none is asked.
    expect(locked.onlyNeedsTerms, isFalse);
    expect(locked.lockReasons, hasLength(4));
    for (final language in ['en', 'hi', 'gu']) {
      final texts =
          jsonDecode(
                File('assets/translations/$language.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
      for (final reason in locked.lockReasons) {
        expect(texts['flex_reason_$reason'], isNotNull, reason: language);
      }
    }
  });

  test('other locks are listed once each, without the rules', () {
    final locked = FlexEligibility.fromApi({
      'data': {
        'eligible': false,
        'reasons': [
          'vehicle_not_supported',
          'vehicle_not_supported',
          'parcel_size_not_supported',
          'customer_flex_terms_required',
        ],
      },
    });
    expect(locked.lockReasons, [
      'vehicle_not_supported',
      'parcel_size_not_supported',
    ]);
  });

  test('the rules are asked for when they are the only lock', () {
    final rulesOnly = FlexEligibility.fromApi({
      'data': {
        'eligible': false,
        'reasons': ['customer_flex_terms_required'],
      },
    });
    expect(rulesOnly.onlyNeedsTerms, isTrue);
    expect(rulesOnly.lockReasons, isEmpty);
  });

  test('the published terms read as plain text', () {
    final documents = PublishedContent.fromLegalDocument({
      'data': {
        'title': 'Flex 15 Terms',
        'effectiveFrom': '2026-11-28',
        'content': {
          'keyPoints': ['You pay the normal fare.'],
          'sections': [
            {
              'heading': 'Your fare',
              'blocks': [
                {'num': '3.1', 'type': 'p', 'text': 'No discount.'},
              ],
            },
          ],
          'footer': ['Movezo Services Private Limited'],
        },
      },
    });
    expect(
      documents.single.content,
      '• You pay the normal fare.\n\nYour fare\n3.1 No discount.\n\n'
      'Movezo Services Private Limited',
    );
    expect(PublishedContent.fromLegalDocument({'data': {}}), isEmpty);
  });

  test('locked quote cannot be booked', () async {
    final flex = FlexBookingProvider(api: _FakeApi(eligible: false));
    await flex.prepare(request: _request(), vehicleClass: 'two_wheeler_ev');
    expect(await flex.book(), isNull);
  });

  test('Send now switches the booking only while matching', () async {
    final api = _FakeApi();
    final status = FlexStatusProvider(loadId: '315', api: api);
    await status.refresh();
    expect(status.canSendNow, isTrue);
    expect(await status.sendNow(), isTrue);
    expect(status.sentNow, isTrue);
    expect(status.canSendNow, isFalse);

    api.state = 'UNMATCHED';
    final expired = FlexStatusProvider(loadId: '315', api: api);
    await expired.refresh();
    expect(expired.canSendNow, isFalse);
    status.dispose();
    expired.dispose();
  });

  test('Send now is not claimed while the server wants payment', () async {
    final api = _FakeApi()..sendNowWantsPayment = true;
    final status = FlexStatusProvider(loadId: '315', api: api);
    await status.refresh();
    expect(await status.sendNow(), isFalse);
    expect(status.sentNow, isFalse);
    expect(status.error, 'flex_send_now_unavailable');
    status.dispose();
  });
}
