import 'package:flutter/foundation.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../model/recent_address_model.dart';
import '../../../core/services/api_error_message.dart';

class RecentAddressProvider extends ChangeNotifier {
  RecentAddressProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;
  final List<RecentAddressModel> _addresses = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<RecentAddressModel> get addresses => List.unmodifiable(_addresses);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<bool> fetch({RecentAddressType? type, int limit = 5}) async {
    if (_isLoading) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final query = <String, String>{
        'limit': limit.clamp(1, 20).toString(),
        if (type != null) 'type': type.name,
      };
      final url = Uri.parse(
        ApiEndpoints.recentAddresses,
      ).replace(queryParameters: query).toString();
      final response = await _apiService.get(url, requiresAuth: true);
      _addresses
        ..clear()
        ..addAll(_list(response).map(RecentAddressModel.fromJson));
      return true;
    } catch (error) {
      _errorMessage = _message(error);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> record(RecentAddressModel address) async {
    _errorMessage = null;
    try {
      await _apiService.post(
        ApiEndpoints.recentAddresses,
        address.toApiJson(),
        requiresAuth: true,
      );
      await fetch(type: address.type);
      return true;
    } catch (error) {
      _errorMessage = _message(error);
      notifyListeners();
      return false;
    }
  }

  Future<bool> remove(String id) async {
    try {
      await _apiService.delete(
        ApiEndpoints.recentAddress(id),
        requiresAuth: true,
      );
      _addresses.removeWhere((address) => address.id == id);
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _message(error);
      notifyListeners();
      return false;
    }
  }

  Future<bool> clear({RecentAddressType? type}) async {
    try {
      final url = type == null
          ? ApiEndpoints.recentAddresses
          : Uri.parse(
              ApiEndpoints.recentAddresses,
            ).replace(queryParameters: {'type': type.name}).toString();
      await _apiService.delete(url, requiresAuth: true);
      _addresses.clear();
      notifyListeners();
      return true;
    } catch (error) {
      _errorMessage = _message(error);
      notifyListeners();
      return false;
    }
  }

  List<Map<String, dynamic>> _list(dynamic value) {
    if (value is List) {
      return value.whereType<Map>().map(_map).toList();
    }
    if (value is Map) {
      for (final key in const [
        'recentAddresses',
        'addresses',
        'items',
        'data',
        'result',
      ]) {
        final list = _list(value[key]);
        if (list.isNotEmpty || value[key] is List) return list;
      }
    }
    return [];
  }

  Map<String, dynamic> _map(Map value) =>
      value.map((key, value) => MapEntry(key.toString(), value));

  String _message(Object error) =>
      error is ApiException ? error.message : userFacingError(error);
}
