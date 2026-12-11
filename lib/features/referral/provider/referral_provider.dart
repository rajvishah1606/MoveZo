import 'package:flutter/foundation.dart';

import '../../../core/services/api_error_message.dart';
import '../model/referral_summary.dart';
import '../services/referral_service.dart';

class ReferralProvider extends ChangeNotifier {
  ReferralProvider({ReferralService? service})
    : _service = service ?? ReferralService();

  final ReferralService _service;

  ReferralSummary? _summary;
  bool _isLoading = false;
  String? _error;

  ReferralSummary? get summary => _summary;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _summary = await _service.loadMine();
    } catch (e) {
      _error = userFacingError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
