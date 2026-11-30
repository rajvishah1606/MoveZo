import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/widgets/movezo_confirm_dialog.dart';
import 'booking_memory.dart';

/// Whether one of the customer's latest bookings from this phone is still
/// looking for a driver (`GET /loads/{id}`). A check that fails says no: it
/// must never block a booking.
Future<bool> hasOpenDriverSearch({ApiService? apiService}) async {
  final loadIds = await BookingMemory.latestLoadIds(3);
  if (loadIds.isEmpty) return false;
  final api = apiService ?? ApiService();
  final searching = await Future.wait(
    loadIds.map((loadId) async {
      try {
        final response = await api
            .get(ApiEndpoints.load(loadId), requiresAuth: true)
            .timeout(const Duration(seconds: 5));
        final data = response is Map ? response['data'] ?? response : null;
        return data is Map &&
            '${data['status']}'.trim().toLowerCase() == 'searching_driver';
      } catch (error) {
        AppLogger.debug('Unable to check load $loadId: $error');
        return false;
      }
    }),
  );
  return searching.contains(true);
}

/// Warns before a second booking while an earlier one is still searching.
/// True to go on with the new booking.
Future<bool> confirmSecondBooking(
  BuildContext context, {
  ApiService? apiService,
}) async {
  if (!await hasOpenDriverSearch(apiService: apiService)) return true;
  if (!context.mounted) return false;
  return showMovezoConfirmDialog(
    context,
    title: 'open_search_title'.tr(),
    message: 'open_search_body'.tr(),
    cancelLabel: 'go_back'.tr(),
    confirmLabel: 'open_search_book'.tr(),
    cancelKey: const ValueKey('open-search-back'),
    confirmKey: const ValueKey('open-search-book'),
  );
}
