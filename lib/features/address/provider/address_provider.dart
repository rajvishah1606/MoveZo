import 'package:flutter/material.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../model/address_listmodel.dart';
import '../../../core/services/api_error_message.dart';

class AddressProvider extends ChangeNotifier {
  AddressProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;
  final List<AddressModel> _savedAddresses = [];
  bool _isLoading = false;
  bool _isSaving = false;
  String? _deletingId;
  String? _errorMessage;

  List<AddressModel> get savedAddresses => List.unmodifiable(_savedAddresses);
  int get addressCount => _savedAddresses.length;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get deletingId => _deletingId;
  String? get errorMessage => _errorMessage;

  Future<bool> fetchAddresses() async {
    if (_isLoading) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final response = await _apiService.get(
        ApiEndpoints.customerAddresses,
        requiresAuth: true,
      );
      final items = _addressList(response);
      final addresses = items.map(AddressModel.fromJson).toList();
      _savedAddresses
        ..clear()
        ..addAll(_withSingleDefault(addresses));
      return true;
    } catch (error) {
      _errorMessage = _readableError(error);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Label, place and pincode: what makes two saved addresses the same.
  static String _placeKey(AddressModel address) {
    final json = address.toApiJson();
    return [
      for (final field in const [
        'label',
        'houseApartmentShop',
        'society',
        'address',
        'pincode',
      ])
        '${json[field]}'.trim().toLowerCase(),
    ].join('\u0001');
  }

  /// Whether another saved address has the same label, place and pincode.
  bool isAlreadySaved(AddressModel address) {
    final wanted = _placeKey(address);
    return _savedAddresses.any(
      (item) => item.id != address.id && _placeKey(item) == wanted,
    );
  }

  /// [savedAddresses] with each place and contact once, for picking one.
  /// Saved Addresses still lists every entry, so copies can be deleted.
  List<AddressModel> get distinctAddresses {
    final seen = <String>{};
    return [
      for (final address in _savedAddresses)
        if (seen.add(
          '${_placeKey(address)}\u0001${address.name.trim()}'
          '\u0001${address.phone.trim()}',
        ))
          address,
    ];
  }

  /// Deletes [address] with any identical copies saved earlier, since the
  /// list shows them as one. False when any delete failed.
  Future<bool> deleteAddressAndCopies(AddressModel address) async {
    String key(AddressModel item) =>
        '${_placeKey(item)}\u0001${item.name.trim()}\u0001${item.phone.trim()}';
    final ids = [
      for (final item in _savedAddresses)
        if (item.id != address.id && key(item) == key(address)) item.id,
      address.id,
    ];
    for (final id in ids) {
      if (!await deleteAddress(id)) return false;
    }
    return true;
  }

  /// Saves a new address. One that is already saved is left as it is.
  Future<bool> addAddress(AddressModel address) async {
    if (isAlreadySaved(address)) return true;
    return _save(address, isUpdate: false);
  }

  Future<bool> updateAddress(AddressModel address) async {
    return _save(address, isUpdate: true);
  }

  Future<bool> _save(AddressModel address, {required bool isUpdate}) async {
    if (_isSaving) return false;
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final response = isUpdate
          ? await _apiService.patch(
              ApiEndpoints.customerAddress(address.id),
              address.toApiJson(),
              requiresAuth: true,
            )
          : await _apiService.post(
              ApiEndpoints.customerAddresses,
              address.toApiJson(),
              requiresAuth: true,
            );
      final json = _addressJson(response);
      final parsed = json == null ? address : AddressModel.fromJson(json);
      final saved = parsed.copyWith(isDefault: address.isDefault);
      final index = _savedAddresses.indexWhere((item) => item.id == address.id);
      if (saved.isDefault) {
        for (
          var itemIndex = 0;
          itemIndex < _savedAddresses.length;
          itemIndex++
        ) {
          if (_savedAddresses[itemIndex].id != saved.id) {
            _savedAddresses[itemIndex] = _savedAddresses[itemIndex].copyWith(
              isDefault: false,
            );
          }
        }
      }
      if (isUpdate && index != -1) {
        _savedAddresses[index] = saved;
      } else if (!isUpdate && saved.id.isNotEmpty) {
        _savedAddresses.add(saved);
      } else if (!isUpdate) {
        await fetchAddresses();
      }
      return true;
    } catch (error) {
      _errorMessage = _readableError(error);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  List<AddressModel> _withSingleDefault(List<AddressModel> addresses) {
    var foundDefault = false;
    return addresses.map((address) {
      if (!address.isDefault) return address;
      if (!foundDefault) {
        foundDefault = true;
        return address;
      }
      return address.copyWith(isDefault: false);
    }).toList();
  }

  Future<bool> deleteAddress(String id) async {
    if (_deletingId != null) return false;
    _deletingId = id;
    _errorMessage = null;
    notifyListeners();
    try {
      await _apiService.delete(
        ApiEndpoints.customerAddress(id),
        requiresAuth: true,
      );
      _savedAddresses.removeWhere((address) => address.id == id);
      return true;
    } catch (error) {
      _errorMessage = _readableError(error);
      return false;
    } finally {
      _deletingId = null;
      notifyListeners();
    }
  }

  List<Map<String, dynamic>> _addressList(dynamic value) {
    if (value is List) {
      return value.whereType<Map>().map(_stringMap).toList();
    }
    if (value is Map) {
      for (final key in const ['addresses', 'items', 'data', 'result']) {
        final result = _addressList(value[key]);
        if (result.isNotEmpty || value[key] is List) return result;
      }
    }
    return [];
  }

  Map<String, dynamic>? _addressJson(dynamic value) {
    if (value is! Map) return null;
    final map = _stringMap(value);
    if (map.containsKey('line1') || map.containsKey('label')) return map;
    for (final key in const ['address', 'data', 'result']) {
      final nested = _addressJson(map[key]);
      if (nested != null) return nested;
    }
    return null;
  }

  Map<String, dynamic> _stringMap(Map value) =>
      value.map((key, value) => MapEntry(key.toString(), value));

  String _readableError(Object error) =>
      error is ApiException ? error.message : userFacingError(error);
}
