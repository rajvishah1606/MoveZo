import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/api_error_message.dart';
import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../model/flex_models.dart';
import '../service/flex_api.dart';

enum FlexBookingStep { idle, quoting, ready, booking, booked }

/// Customer Flex 15 booking: Flex quote → eligibility → rules → choose
/// vehicle. Flex is paid online (Wallet or Razorpay), chosen before the
/// eligibility check passes.
class FlexBookingProvider extends ChangeNotifier {
  FlexBookingProvider({FlexApi? api}) : _api = api ?? FlexApi();

  final FlexApi _api;
  FlexBookingStep _step = FlexBookingStep.idle;

  PricingEstimateResponse? _estimate;
  FlexEligibility? _eligibility;
  String? _vehicleClass;
  String? _paymentMethod;
  String? _loadId;
  DateTime? _windowEndsAt;
  String? _error;
  bool _disposed = false;

  FlexBookingStep get step => _step;
  bool get isBusy =>
      _step == FlexBookingStep.quoting || _step == FlexBookingStep.booking;
  PricingEstimateResponse? get estimate => _estimate;
  FlexEligibility? get eligibility => _eligibility;
  String? get loadId => _loadId;

  /// `WALLET` or `RAZORPAY` once the customer chose online payment.
  String? get paymentMethod => _paymentMethod;
  DateTime? get windowEndsAt => _windowEndsAt;
  String? get error => _error;

  /// The Flex quote for the selected vehicle, once eligible.
  VehicleQuote? get quote => _estimate?.vehicles
      .where((v) => v.vehicleClass == _vehicleClass)
      .firstOrNull;

  /// Steps 1-2: Flex quote then eligibility for [vehicleClass].
  /// Returns the eligibility (locked or not) or null on a request failure.
  Future<FlexEligibility?> prepare({
    required PricingEstimateRequest request,
    required String vehicleClass,
    List<XFile> files = const [],
  }) async {
    if (isBusy) return null;
    _begin(FlexBookingStep.quoting);
    try {
      final estimate = await _api.estimate(request, files: files);
      if (estimate.estimateId.isEmpty ||
          !estimate.vehicles.any((v) => v.vehicleClass == vehicleClass)) {
        throw const FormatException(
          'Flex 15 is not available for this vehicle.',
        );
      }
      _estimate = estimate;
      _vehicleClass = vehicleClass;
      _eligibility = await _api.eligibility(
        estimateId: estimate.estimateId,
        vehicleClass: vehicleClass,
        onlinePayment: _paymentMethod != null,
      );
      _step = FlexBookingStep.ready;
      return _eligibility;
    } catch (e) {
      _fail(e);
      return null;
    } finally {
      _notify();
    }
  }

  /// The customer chose online payment ([method] `WALLET` or `RAZORPAY`):
  /// checks eligibility again with `onlinePayment=true`.
  Future<FlexEligibility?> selectPaymentMethod(String method) async {
    final estimate = _estimate;
    final vehicle = _vehicleClass;
    if (isBusy || estimate == null || vehicle == null) return null;
    _begin(FlexBookingStep.quoting);
    try {
      _paymentMethod = method;
      _eligibility = await _api.eligibility(
        estimateId: estimate.estimateId,
        vehicleClass: vehicle,
        onlinePayment: true,
      );
      _step = FlexBookingStep.ready;
      return _eligibility;
    } catch (e) {
      _paymentMethod = null;
      _fail(e);
      _step = FlexBookingStep.ready;
      return null;
    } finally {
      _notify();
    }
  }

  /// Step 3: accept the current customer rules version, then re-check.
  Future<FlexEligibility?> acceptRules() async {
    final estimate = _estimate;
    final eligibility = _eligibility;
    final vehicle = _vehicleClass;
    if (isBusy || estimate == null || eligibility == null || vehicle == null) {
      return null;
    }
    _begin(FlexBookingStep.booking);
    try {
      // The customer accepts what GET /flex/terms returns now: its slug and
      // version are the ones sent.
      final terms = await _api.terms();
      if (terms == null) {
        _error = 'flex_terms_pending'.tr();
        _step = FlexBookingStep.ready;
        return null;
      }
      await _api.acceptTerms(terms);
      _eligibility = await _api.eligibility(
        estimateId: estimate.estimateId,
        vehicleClass: vehicle,
        onlinePayment: _paymentMethod != null,
      );
      _step = FlexBookingStep.ready;
      return _eligibility;
    } catch (e) {
      _fail(e);
      _step = FlexBookingStep.ready;
      return null;
    } finally {
      _notify();
    }
  }

  /// Step 4: create the Flex load. Returns its ID, or null on failure.
  Future<String?> book() async {
    final estimate = _estimate;
    final vehicle = _vehicleClass;
    if (isBusy || estimate == null || vehicle == null) return null;
    if (_eligibility?.eligible != true) return null;
    final method = _paymentMethod;
    if (method == null) return null;
    _begin(FlexBookingStep.booking);
    try {
      if (_loadId == null) {
        final selection = await _api.chooseVehicle(
          estimateId: estimate.estimateId,
          vehicleClass: vehicle,
          paymentMethod: method,
        );
        if (selection.loadId.isEmpty) {
          throw const FormatException('Could not create the booking.');
        }
        _loadId = selection.loadId;
        _windowEndsAt = selection.windowEndsAt;
      }
      _step = FlexBookingStep.booked;
      return _loadId;
    } catch (e) {
      _fail(e);
      _step = FlexBookingStep.ready;
      return null;
    } finally {
      _notify();
    }
  }

  void _begin(FlexBookingStep step) {
    _step = step;
    _error = null;
    _notify();
  }

  void _fail(Object e) {
    _error = userFacingError(e);
    if (_step == FlexBookingStep.quoting) _step = FlexBookingStep.idle;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
