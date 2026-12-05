import 'package:image_picker/image_picker.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/published_content.dart';
import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../model/flex_models.dart';

/// Customer Flex 15 endpoints (`/api/v2`), all authenticated.
class FlexApi {
  FlexApi({ApiService? apiService}) : _api = apiService ?? ApiService();

  final ApiService _api;

  /// The Flex 15 terms document: shown to the customer and accepted by its
  /// slug and published version.
  static const termsSlug = 'flex-15';

  /// Version of this app build, stored with the terms acceptance.
  static const appVersion = '1.0.0';

  /// `POST /pricing/estimate` with `isFlex: true`.
  Future<PricingEstimateResponse> estimate(
    PricingEstimateRequest request, {
    List<XFile> files = const [],
  }) async {
    final response = await _api.multipartPost(
      ApiEndpoints.pricingEstimate,
      fields: request.asFlex().toMultipartFields(),
      fileArrays: {
        if (files.isNotEmpty) 'files': files.map((f) => f.path).toList(),
      },
      requiresAuth: true,
    );
    return PricingEstimateResponse.fromApi(response);
  }

  Future<FlexEligibility> eligibility({
    required String estimateId,
    required String vehicleClass,
  }) async => FlexEligibility.fromApi(
    await _api.get(
      ApiEndpoints.flexEligibility(
        estimateId: estimateId,
        vehicleClass: vehicleClass,
      ),
      requiresAuth: true,
    ),
  );

  /// The published Flex 15 terms (text and version), or null while they
  /// cannot be read.
  Future<PublishedContent?> publishedTerms() async {
    try {
      final documents = await PublishedContentApi(apiService: _api).flexTerms();
      return documents.firstOrNull;
    } catch (_) {
      return null;
    }
  }

  Future<void> acceptTerms(String version) =>
      _api.post(ApiEndpoints.flexTermsAccept, {
        'documentSlug': termsSlug,
        'documentVersion': version,
        'appVersion': appVersion,
      }, requiresAuth: true);

  /// `POST /loads/choose-vehicle`. The partner is paid directly (cash or
  /// their UPI), so nothing is paid in the app.
  Future<FlexLoadSelection> chooseVehicle({
    required String estimateId,
    required String vehicleClass,
    double searchRadiusKm = 10,
  }) async => FlexLoadSelection.fromApi(
    await _api.post(ApiEndpoints.chooseLoadVehicle, {
      'estimateId': estimateId,
      'vehicleClass': vehicleClass,
      'paymentMethod': 'CASH',
      'searchRadiusKm': searchRadiusKm,
    }, requiresAuth: true),
  );

  Future<FlexLoadStatus> status(String loadId) async => FlexLoadStatus.fromApi(
    await _api.get(ApiEndpoints.flexLoad(loadId), requiresAuth: true),
  );

  /// Stops matching and switches the booking to Instant at the normal fare.
  Future<FlexSendNow> sendNow(String loadId) async => FlexSendNow.fromApi(
    await _api.post(
      ApiEndpoints.flexSendNow(loadId),
      const {},
      requiresAuth: true,
    ),
  );
}
