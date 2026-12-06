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

  /// Fallback slug of the Flex 15 terms; the accepted slug and version are
  /// the ones `GET /flex/terms` returns.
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

  /// `GET /flex/eligibility`. [onlinePayment] is true only once the customer
  /// has chosen online payment; otherwise the parameter is left out.
  Future<FlexEligibility> eligibility({
    required String estimateId,
    required String vehicleClass,
    bool onlinePayment = false,
  }) async => FlexEligibility.fromApi(
    await _api.get(
      ApiEndpoints.flexEligibility(
        estimateId: estimateId,
        vehicleClass: vehicleClass,
        onlinePayment: onlinePayment,
      ),
      requiresAuth: true,
    ),
  );

  /// `GET /flex/terms`: the current terms, or null while they cannot be read
  /// (or carry no slug / version to accept).
  Future<FlexTerms?> terms() async {
    try {
      final terms = FlexTerms.fromApi(
        await _api.get(ApiEndpoints.flexTerms, requiresAuth: true),
      );
      return terms.slug.isEmpty || terms.version.isEmpty ? null : terms;
    } catch (_) {
      return null;
    }
  }

  /// The current terms as shown text: from `GET /flex/terms`, or null while
  /// they cannot be read.
  Future<PublishedContent?> publishedTerms() async {
    final terms = await this.terms();
    if (terms == null) return null;
    return PublishedContent(
      id: null,
      title: terms.title,
      content: terms.content,
      version: terms.version,
    );
  }

  /// `POST /flex/terms/accept` with the `documentSlug` and `documentVersion`
  /// that `GET /flex/terms` returned. Only after the customer agrees.
  Future<void> acceptTerms(FlexTerms terms) =>
      _api.post(ApiEndpoints.flexTermsAccept, {
        'documentSlug': terms.slug,
        'documentVersion': terms.version,
        'appVersion': appVersion,
      }, requiresAuth: true);

  /// `POST /loads/choose-vehicle` with the customer's online
  /// [paymentMethod] (`WALLET` or `RAZORPAY`). `isFlex` comes from the
  /// estimate, so it is not sent here.
  Future<FlexLoadSelection> chooseVehicle({
    required String estimateId,
    required String vehicleClass,
    required String paymentMethod,
    double searchRadiusKm = 10,
  }) async => FlexLoadSelection.fromApi(
    await _api.post(ApiEndpoints.chooseLoadVehicle, {
      'estimateId': estimateId,
      'vehicleClass': vehicleClass,
      'paymentMethod': paymentMethod,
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
