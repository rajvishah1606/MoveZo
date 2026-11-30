import 'package:flutter/foundation.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utils/app_logger.dart';
import '../model/vehicle_banner.dart';

/// Loads the Home promo banners from `GET /vehicle-banners?page=1&limit=20`.
/// Slot 0 (the first Home banner, top) is the API's first banner and slot 1
/// (below services) its second; an empty slot is hidden on Home.
class VehicleBannerProvider extends ChangeNotifier {
  VehicleBannerProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;
  List<VehicleBanner> _banners = const [];
  bool _isLoading = false;
  bool _hasLoaded = false;

  List<VehicleBanner> get banners => _banners;
  bool get isLoading => _isLoading;

  /// The first request finished (success or failure); until then Home shows
  /// banner placeholders.
  bool get hasLoaded => _hasLoaded;

  VehicleBanner? get primaryBanner => _banners.isNotEmpty ? _banners[0] : null;
  VehicleBanner? get secondaryBanner =>
      _banners.length > 1 ? _banners[1] : null;

  Future<void> loadBanners() async {
    if (_isLoading) return;
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _apiService.get(
        ApiEndpoints.vehicleBannersPage(),
        requiresAuth: true,
      );
      // Keep the API order: its first banner is Home's first banner.
      _banners = VehicleBanner.listFromResponse(response);
    } catch (error) {
      // Keep the last banners on failure (none yet → slots stay hidden).
      AppLogger.debug('Failed to load vehicle banners: $error');
    } finally {
      _isLoading = false;
      _hasLoaded = true;
      notifyListeners();
    }
  }
}
