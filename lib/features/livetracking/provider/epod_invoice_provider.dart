import 'package:flutter/foundation.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../model/epod_bundle.dart';
import '../../../core/services/api_error_message.dart';

class EpodInvoiceProvider extends ChangeNotifier {
  EpodInvoiceProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  EpodBundle? _bundle;
  bool _isLoading = false;
  bool _isDownloading = false;
  bool? _isSubmitted;
  String? _errorMessage;
  bool _disposed = false;

  EpodBundle? get bundle => _bundle;
  bool get isLoading => _isLoading;
  bool get isDownloading => _isDownloading;
  bool? get isSubmitted => _isSubmitted;
  bool get isPending => _isSubmitted == false;
  String? get errorMessage => _errorMessage;

  Future<bool> load(int tripId) async {
    _isLoading = true;
    _errorMessage = null;
    _isSubmitted = null;
    _notify();
    try {
      final response = await _apiService.get(
        ApiEndpoints.tripEpod(tripId),
        requiresAuth: true,
      );
      final submissionState = _submissionState(response);
      if (submissionState == false) {
        _bundle = null;
        _isSubmitted = false;
        return false;
      }
      _bundle = EpodBundle.fromResponse(response);
      _isSubmitted = true;
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        _bundle = null;
        _isSubmitted = false;
        _errorMessage = null;
        return false;
      }
      _errorMessage = error.message;
      return false;
    } catch (error) {
      _errorMessage = userFacingError(error);
      return false;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  bool? _submissionState(dynamic response) {
    if (response is! Map) return null;
    final root = response.map((key, value) => MapEntry(key.toString(), value));
    final rawData = root['data'];
    final data = rawData is Map
        ? rawData.map((key, value) => MapEntry(key.toString(), value))
        : const <String, dynamic>{};
    final value =
        data['epodSubmitted'] ??
        data['ePodSubmitted'] ??
        root['epodSubmitted'] ??
        root['ePodSubmitted'];
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value == null) return null;
    return const {'true', '1', 'yes'}.contains(value.toString().toLowerCase());
  }

  Future<Uint8List?> downloadPdf(int tripId) async {
    _isDownloading = true;
    _errorMessage = null;
    _notify();
    try {
      return await _apiService.getBytes(
        ApiEndpoints.tripEpodPdf(tripId),
        requiresAuth: true,
      );
    } on ApiException catch (error) {
      _errorMessage = error.message;
      return null;
    } catch (error) {
      _errorMessage = userFacingError(error);
      return null;
    } finally {
      _isDownloading = false;
      _notify();
    }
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
