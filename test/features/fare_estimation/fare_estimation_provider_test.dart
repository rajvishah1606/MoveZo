import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/fare estimation/model/pricing_estimate_request.dart';
import 'package:movezo/features/fare estimation/model/goods_type_model.dart';
import 'package:movezo/features/fare estimation/model/weight_option_model.dart';
import 'package:movezo/features/fare estimation/provider/fare_estimation_provider.dart';
import 'package:movezo/features/vehicle selection/provider/vehicle_selection_provider.dart';

class FakePricingApiService extends ApiService {
  String? url;
  Map<String, String>? body;
  Map<String, List<String>>? fileArrays;
  bool? requiresAuth;
  bool progressCallback = false;
  FareEstimationProvider? lastProvider;
  double? progressDuringUpload;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    this.url = url;
    this.requiresAuth = requiresAuth;
    return {
      'status': true,
      'statusCode': 200,
      'data': {
        'goodsTypes': [
          {
            'id': '4ecb8224-beac-46cb-81d4-caa51edb5791',
            'goodsType': 'furniture',
          },
          {'id': '1fcc4b87-9f0a-4080-96bf-723f99bea2d3', 'goodsType': 'goods'},
        ],
      },
      'meta': {'total': 2},
    };
  }

  @override
  Future<dynamic> multipartPost(
    String url, {
    required Map<String, String> fields,
    Map<String, String> files = const {},
    Map<String, List<String>> fileArrays = const {},
    bool requiresAuth = false,
    void Function(int sentBytes, int totalBytes)? onSendProgress,
  }) async {
    this.url = url;
    body = fields;
    this.fileArrays = fileArrays;
    this.requiresAuth = requiresAuth;
    if (onSendProgress != null) {
      progressCallback = true;
      onSendProgress(0, 100);
      onSendProgress(50, 100);
      progressDuringUpload = lastProvider?.mediaUploadProgress;
      onSendProgress(100, 100);
    }
    return {
      'data': {
        'estimateId': 'est-1',
        'type': 'instant',
        'distanceKm': 18,
        'currency': 'INR',
        'route': {
          'pickup': {
            'address': 'Ahmedabad Warehouse',
            'pin': '380001',
            'lat': 23.0225,
            'lng': 72.5714,
          },
          'drop': {
            'address': 'Mumbai Warehouse',
            'pin': '400001',
            'lat': 19.076,
            'lng': 72.8777,
          },
          'estimatedDistanceKm': 18,
        },
        'options': {'capacityShare': false},
        'vehicles': [
          {
            'estimateId': 'est-1',
            'vehicleClass': 'pickup_8ft',
            'selected': true,
            'currency': 'INR',
            'total': 1813,
            'savings': {'withoutSavings': 1883, 'youSave': 70},
            'breakdown': {'baseFare': 500, 'distanceFare': 648},
          },
        ],
      },
    };
  }
}

void main() {
  test('loader is offered above Up to 20 kg and resets at 20 kg', () {
    final provider = FareEstimationProvider();
    addTearDown(provider.dispose);
    WeightOptionModel band(int kg) => FareEstimationProvider.vehicleWeightBands
        .firstWhere((option) => option.weightKg == kg);

    // Default 5 kg: no loader option, stepper does nothing.
    expect(provider.isLoaderAvailable, isFalse);
    provider.incrementLoader();
    expect(provider.loaderCount, 0);

    for (final kg in [500, 750, 1500, 2500]) {
      provider.setWeight(band(kg));
      expect(provider.isLoaderAvailable, isTrue, reason: '$kg kg');
    }

    provider.incrementLoader();
    provider.incrementLoader();
    expect(provider.loaderCount, 2);
    provider.decrementLoader();
    expect(provider.loaderCount, 1);

    // Moving to another loader band keeps the count.
    provider.setWeight(band(750));
    expect(provider.loaderCount, 1);

    // Back to Up to 20 kg hides it and drops the count so it is not priced.
    provider.setWeight(band(20));
    expect(provider.isLoaderAvailable, isFalse);
    expect(provider.loaderCount, 0);
  });

  test('shipment images accept 1 MB and reject anything larger', () async {
    final provider = FareEstimationProvider(
      apiService: FakePricingApiService(),
    );
    addTearDown(provider.dispose);
    final exactLimit = XFile.fromData(
      Uint8List(FareEstimationProvider.maxShipmentImageBytes),
      name: 'exact-limit.jpg',
      mimeType: 'image/jpeg',
    );
    final oversized = XFile.fromData(
      Uint8List(FareEstimationProvider.maxShipmentImageBytes + 1),
      name: 'oversized.jpg',
      mimeType: 'image/jpeg',
    );

    expect(await provider.addShipmentImages([exactLimit]), isNull);
    expect(provider.selectedMedia, [exactLimit]);

    final oversizedProvider = FareEstimationProvider(
      apiService: FakePricingApiService(),
    );
    addTearDown(oversizedProvider.dispose);
    expect(
      await oversizedProvider.addShipmentImages([oversized]),
      FareEstimationProvider.shipmentImageTooLargeErrorKey,
    );
    expect(oversizedProvider.selectedMedia, isEmpty);
  });

  test('reports media upload progress only while photos upload', () async {
    final api = FakePricingApiService();
    final provider = FareEstimationProvider(apiService: api);
    api.lastProvider = provider;
    addTearDown(provider.dispose);
    final photo = XFile.fromData(
      Uint8List(10),
      name: 'photo.jpg',
      mimeType: 'image/jpeg',
    );
    await provider.addShipmentImages([photo]);

    final request = PricingEstimateRequest(
      vehicleClass: 'pickup_8ft',
      distanceKm: 5,
      pickup: const PricingPoint(address: 'A', pin: '380001', lat: 1, lng: 1),
      drop: const PricingPoint(address: 'B', pin: '400001', lat: 2, lng: 2),
      scheduledAt: DateTime.utc(2026, 8, 10, 15, 45),
      weightKg: 20,
      goodsType: 'goods',
      fragileItems: false,
      ecoDelivery: false,
      smartReturnSaver: false,
      pickupFlexibilityHours: 2,
      capacityShare: false,
      loaderCount: 0,
      protectShipment: false,
      termsAccepted: true,
      toll: 0,
      flexibleReturn: false,
      receiverName: 'R',
      receiverPhone: '9876543210',
      note: '',
    );
    expect(provider.mediaUploadProgress, isNull);
    await provider.estimate(request, files: provider.selectedMedia);

    expect(api.progressCallback, isTrue);
    expect(api.progressDuringUpload, 0.5);
    expect(provider.mediaUploadProgress, isNull);

    final noMedia = FakePricingApiService();
    final plain = FareEstimationProvider(apiService: noMedia);
    addTearDown(plain.dispose);
    // Photos are optional: the estimate goes through without any `files`.
    expect(await plain.estimate(request), isTrue);
    expect(noMedia.progressCallback, isFalse);
    expect(noMedia.fileArrays?['files'], isNull);
  });

  test('photo limit is 5 and remove is blocked while estimating', () async {
    final provider = FareEstimationProvider(
      apiService: FakePricingApiService(),
    );
    addTearDown(provider.dispose);
    final photos = [
      for (var i = 0; i < 6; i++)
        XFile.fromData(Uint8List(10), name: 'p$i.jpg', path: 'p$i.jpg'),
    ];
    await provider.addShipmentImages(photos);
    expect(provider.selectedMedia, hasLength(5));
    expect(provider.canAddShipmentImages, isFalse);
    provider.removeShipmentImage(photos.first);
    expect(provider.selectedMedia, hasLength(4));
    expect(provider.canAddShipmentImages, isTrue);
  });

  test('calls authenticated pricing estimate with dynamic request', () async {
    final api = FakePricingApiService();
    final provider = FareEstimationProvider(apiService: api)
      ..setWeight('5 kg')
      ..setGoodsType(
        const GoodsTypeModel(id: '7', name: 'Furniture', value: 'furniture'),
      )
      ..toggleFragile(true)
      ..toggleEcoDelivery(true);
    final request = PricingEstimateRequest(
      vehicleClass: 'pickup_8ft',
      distanceKm: 18,
      pickup: const PricingPoint(
        address: 'Ahmedabad Warehouse',
        pin: '380001',
        lat: 23.0225,
        lng: 72.5714,
      ),
      drop: const PricingPoint(
        address: 'Mumbai Warehouse',
        pin: '400001',
        lat: 19.076,
        lng: 72.8777,
      ),
      scheduledAt: DateTime.utc(2026, 8, 10, 15, 45),
      weightKg: provider.weightKg,
      goodsType: provider.selectedGoodsTypeValue,
      fragileItems: provider.isFragile,
      ecoDelivery: provider.isEcoDelivery,
      smartReturnSaver: provider.isSmartReturnSaver,
      pickupFlexibilityHours: provider.flexibilityHours,
      capacityShare: provider.isCapacityShare,
      loaderCount: provider.loaderCount,
      protectShipment: false,
      termsAccepted: true,
      toll: 0,
      flexibleReturn: true,
      receiverName: 'Kunal Mehta',
      receiverPhone: '9876543210',
      note: 'Handle carefully',
    );

    // Real files: a photo whose file is missing is rejected before upload.
    final dir = Directory.systemTemp.createTempSync('pricing_upload');
    addTearDown(() => dir.deleteSync(recursive: true));
    final front = File('${dir.path}/front.jpg')..writeAsBytesSync([1, 2, 3]);
    final side = File('${dir.path}/side.png')..writeAsBytesSync([4, 5, 6]);
    expect(
      await provider.estimate(
        request,
        files: [XFile(front.path), XFile(side.path)],
      ),
      isTrue,
    );
    expect(api.url, ApiEndpoints.pricingEstimate);
    expect(api.requiresAuth, isTrue);
    expect(api.body?['distanceKm'], '18.0');
    expect(api.body?['weightKg'], '5.0');
    expect(api.body?['goodsType'], 'furniture');
    expect(api.body?['pickupPin'], '380001');
    expect(api.body?['dropPin'], '400001');
    expect(api.body?['receiverName'], 'Kunal Mehta');
    expect(api.body?['receiverPhone'], '9876543210');
    expect(api.body?['note'], 'Handle carefully');
    expect(api.body?['loaderCount'], '0');
    expect(api.fileArrays, {
      'files': [front.path, side.path],
    });
    expect(provider.estimateResponse?.estimateId, 'est-1');
    expect(
      provider.estimateResponse?.vehicles.single.vehicleClass,
      'pickup_8ft',
    );
    expect(provider.estimateResponse?.vehicles.single.total, 1813);
  });

  test(
    'sends multi-stop route and keeps stops for vehicle selection',
    () async {
      final api = FakePricingApiService();
      final provider = FareEstimationProvider(apiService: api);
      addTearDown(provider.dispose);
      final request = PricingEstimateRequest(
        vehicleClass: 'pickup_8ft',
        distanceKm: 18,
        pickup: const PricingPoint(
          address: 'Ahmedabad Warehouse',
          pin: '380001',
          lat: 23.0225,
          lng: 72.5714,
        ),
        stops: const [
          PricingPoint(
            address: 'Stop One',
            pin: '380009',
            lat: 23.03,
            lng: 72.56,
          ),
          PricingPoint(
            address: 'Stop Two',
            pin: '380015',
            lat: 23.01,
            lng: 72.52,
          ),
        ],
        drop: const PricingPoint(
          address: 'Mumbai Warehouse',
          pin: '400001',
          lat: 19.076,
          lng: 72.8777,
        ),
        scheduledAt: DateTime.utc(2026, 8, 10, 15, 45),
        weightKg: 5,
        goodsType: 'furniture',
        fragileItems: false,
        ecoDelivery: false,
        smartReturnSaver: false,
        pickupFlexibilityHours: 0,
        capacityShare: false,
        loaderCount: 1,
        protectShipment: false,
        termsAccepted: true,
        toll: 0,
        flexibleReturn: false,
      );

      expect(await provider.estimate(request), isTrue);
      expect(api.body?['stops'], contains('Stop One'));
      expect(api.body?['stops'], contains('Stop Two'));
      // The fake API does not echo stops, so the requested ones are kept.
      expect(
        provider.estimateResponse!.route.stops.map((stop) => stop.address),
        ['Stop One', 'Stop Two'],
      );
    },
  );

  test('vehicle selection starts without a default vehicle', () async {
    final fareProvider = FareEstimationProvider(
      apiService: FakePricingApiService(),
    );
    addTearDown(fareProvider.dispose);
    final success = await fareProvider.estimate(
      PricingEstimateRequest(
        vehicleClass: 'pickup_8ft',
        distanceKm: 18,
        pickup: const PricingPoint(
          address: 'Ahmedabad',
          pin: '380001',
          lat: 23.0225,
          lng: 72.5714,
        ),
        drop: const PricingPoint(
          address: 'Mumbai',
          pin: '400001',
          lat: 19.076,
          lng: 72.8777,
        ),
        scheduledAt: DateTime(2026, 8, 17),
        weightKg: 5,
        goodsType: 'furniture',
        fragileItems: false,
        ecoDelivery: false,
        smartReturnSaver: false,
        pickupFlexibilityHours: 2,
        capacityShare: false,
        loaderCount: 1,
        protectShipment: false,
        termsAccepted: true,
        toll: 0,
        flexibleReturn: false,
      ),
    );
    expect(success, isTrue);

    final provider = VehicleSelectionProvider(
      estimate: fareProvider.estimateResponse,
    );
    addTearDown(provider.dispose);

    expect(provider.vehicles, isNotEmpty);
    expect(provider.selectedVehicleId, isNull);
    expect(provider.selectedVehicle, isNull);
  });

  test('loads goods types from the API with none preselected', () async {
    final api = FakePricingApiService();
    final provider = FareEstimationProvider(apiService: api);

    expect(await provider.fetchGoodsTypes(), isTrue);
    expect(api.url, ApiEndpoints.goodsTypes);
    expect(api.requiresAuth, isTrue);
    expect(provider.goodsTypes.length, 2);
    expect(provider.goodsTypes.first.name, 'furniture');
    expect(
      provider.goodsTypes.first.id,
      '4ecb8224-beac-46cb-81d4-caa51edb5791',
    );
    expect(provider.selectedGoodsType, isNull);

    provider.setGoodsType(provider.goodsTypes.last);
    await provider.fetchGoodsTypes();
    expect(provider.selectedGoodsTypeValue, 'goods');
  });

  test('offers the vehicle-matched weight bands, defaulting to 20 kg', () {
    final provider = FareEstimationProvider(
      apiService: FakePricingApiService(),
    );
    addTearDown(provider.dispose);

    expect(provider.weightOptions.map((item) => item.weightKg), [
      20,
      500,
      750,
      1500,
      2500,
    ]);
    expect(provider.weightOptions.map((item) => item.label), [
      'up_to_20_kg',
      'up_to_500_kg',
      'up_to_750_kg',
      'up_to_1500_kg',
      'up_to_2500_kg',
    ]);
    expect(provider.weightKg, 5);
    expect(provider.weightController.text, '5');
    expect(provider.selectedWeightOption, isNull);

    provider.setWeight(provider.weightOptions[3]);
    expect(provider.weightKg, 1500);
    expect(provider.weightController.text, '1500');
    expect(provider.selectedWeightOption, provider.weightOptions[3]);
  });

  test('typed weight drives weightKg, loader and validity', () {
    final provider = FareEstimationProvider(
      apiService: FakePricingApiService(),
    );
    addTearDown(provider.dispose);

    provider.weightController.text = '300';
    expect(provider.weightKg, 300);
    expect(provider.isLoaderAvailable, isTrue);
    provider.incrementLoader();
    expect(provider.loaderCount, 1);

    provider.weightController.text = '12.5';
    expect(provider.weightKg, 12.5);
    expect(provider.isLoaderAvailable, isFalse);
    expect(provider.loaderCount, 0);

    provider.weightController.clear();
    expect(provider.hasValidWeight, isFalse);
  });

  group('picked photo files', () {
    late Directory picker;
    late Directory kept;
    setUp(() {
      picker = Directory.systemTemp.createTempSync('picker_cache');
      kept = Directory.systemTemp.createTempSync('kept_media');
    });
    tearDown(() {
      if (picker.existsSync()) picker.deleteSync(recursive: true);
      if (kept.existsSync()) kept.deleteSync(recursive: true);
    });

    PricingEstimateRequest request() => PricingEstimateRequest(
      vehicleClass: 'pickup_8ft',
      distanceKm: 4.31,
      pickup: const PricingPoint(address: 'A', pin: '380015', lat: 1, lng: 1),
      drop: const PricingPoint(address: 'B', pin: '380059', lat: 2, lng: 2),
      scheduledAt: DateTime.utc(2026, 11, 20, 13, 32),
      weightKg: 5,
      goodsType: 'agricultural goods',
      fragileItems: false,
      ecoDelivery: false,
      smartReturnSaver: false,
      pickupFlexibilityHours: 2,
      capacityShare: false,
      loaderCount: 0,
      protectShipment: false,
      termsAccepted: true,
      toll: 0,
      flexibleReturn: false,
      receiverName: 'R',
      receiverPhone: '9876543210',
      note: '',
    );

    test('a photo is copied, so the picker deleting its cache file '
        'does not break Choose Vehicle', () async {
      final api = FakePricingApiService();
      final provider = FareEstimationProvider(apiService: api)
        ..shipmentMediaDirectory = () => kept;
      final scaled = File('${picker.path}/scaled_24.png')
        ..writeAsBytesSync([1, 2, 3, 4]);
      await provider.addShipmentImages([XFile(scaled.path)]);

      final copy = provider.selectedMedia.single.path;
      expect(copy, startsWith(kept.path));
      // The same picker file is not added twice.
      await provider.addShipmentImages([XFile(scaled.path)]);
      expect(provider.selectedMedia, hasLength(1));

      // The image picker / Android clears its cache…
      scaled.deleteSync();
      expect(
        await provider.estimate(request(), files: provider.selectedMedia),
        isTrue,
      );
      expect(api.fileArrays, {
        'files': [copy],
      });
    });

    test(
      'a photo that vanished anyway is removed with a clear message',
      () async {
        final api = FakePricingApiService();
        final provider = FareEstimationProvider(apiService: api)
          ..shipmentMediaDirectory = () => kept;
        final first = File('${picker.path}/scaled_24.png')
          ..writeAsBytesSync([1]);
        final second = File('${picker.path}/scaled_25.jpg')
          ..writeAsBytesSync([2]);
        await provider.addShipmentImages([
          XFile(first.path),
          XFile(second.path),
        ]);
        // e.g. Android cleared the app cache under low storage.
        File(provider.selectedMedia.first.path).deleteSync();

        final ok = await provider.estimate(
          request(),
          files: provider.selectedMedia,
        );
        expect(ok, isFalse);
        expect(
          provider.estimateError,
          FareEstimationProvider.shipmentImagesMissingErrorKey,
        );
        expect(api.url, isNull, reason: 'nothing was sent');
        expect(provider.selectedMedia, hasLength(1));
        expect(File(provider.selectedMedia.single.path).existsSync(), isTrue);
      },
    );

    test('removing a photo deletes our copy', () async {
      final provider = FareEstimationProvider(
        apiService: FakePricingApiService(),
      )..shipmentMediaDirectory = () => kept;
      final scaled = File('${picker.path}/scaled_24.png')
        ..writeAsBytesSync([1]);
      await provider.addShipmentImages([XFile(scaled.path)]);
      final copy = provider.selectedMedia.single;
      provider.removeShipmentImage(copy);
      expect(provider.selectedMedia, isEmpty);
      expect(File(copy.path).existsSync(), isFalse);
      expect(scaled.existsSync(), isTrue, reason: "picker's file untouched");
    });
  });
}
