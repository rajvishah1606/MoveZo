import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/api_error_message.dart';

class DisputeProvider extends ChangeNotifier {
  DisputeProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;
  bool _isSubmitting = false;
  String? _errorMessage;

  String? _lastReference;
  DateTime? _lastSubmittedAt;

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  /// Ticket/dispute reference from the last successful submit, when the
  /// server returns one (`id`, `disputeId`, `ticketId`, `reference`, ...).
  String? get lastReference => _lastReference;

  /// When the last successful submit was created (server time if returned).
  DateTime? get lastSubmittedAt => _lastSubmittedAt;

  Future<bool> submit({
    required int tripId,
    required String reason,
    required String description,
    List<XFile> files = const [],
  }) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    _lastReference = null;
    _lastSubmittedAt = null;
    notifyListeners();
    try {
      final response = await _apiService.multipartPost(
        ApiEndpoints.disputes,
        fields: {
          'tripId': '$tripId',
          'reason': reason,
          'description': description.trim(),
        },
        fileArrays: {
          if (files.isNotEmpty)
            'files': files.map((file) => file.path).toList(growable: false),
        },
        requiresAuth: true,
      );
      _readSubmission(response);
      return true;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (error) {
      _errorMessage = userFacingError(error);
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void _readSubmission(dynamic response) {
    Map<String, dynamic> asMap(dynamic value) =>
        value is Map ? Map<String, dynamic>.from(value) : const {};
    final root = asMap(response);
    final data = asMap(root['data']);
    final record = [
      data,
      asMap(data['dispute']),
      asMap(data['ticket']),
      asMap(root['dispute']),
    ].firstWhere((map) => map.isNotEmpty, orElse: () => root);
    for (final key in const [
      'ticketNumber',
      'ticketId',
      'reference',
      'referenceNumber',
      'disputeNumber',
      'disputeId',
      'id',
    ]) {
      final value = record[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) {
        _lastReference = value;
        break;
      }
    }
    _lastSubmittedAt =
        DateTime.tryParse(record['createdAt']?.toString() ?? '')?.toLocal() ??
        DateTime.now();
  }
}
