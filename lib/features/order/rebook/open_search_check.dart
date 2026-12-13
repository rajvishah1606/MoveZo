import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/widgets/movezo_confirm_dialog.dart';
import 'booking_memory.dart';

/// A booking that is still looking for a driver: its id, the server's copy
/// and what this phone remembers about it.
typedef OpenDriverSearch = ({
  String loadId,
  Map<String, dynamic> load,
  Map<String, dynamic> booking,
});

/// The newest of the customer's latest bookings from this phone that is still
/// looking for a driver (`GET /loads/{id}`), else null. A check that fails
/// says none: it must never block a booking.
Future<OpenDriverSearch?> openDriverSearch({ApiService? apiService}) async {
  final loadIds = await BookingMemory.latestLoadIds(3);
  if (loadIds.isEmpty) return null;
  final api = apiService ?? ApiService();
  final loads = await Future.wait(
    loadIds.map((loadId) async {
      try {
        final response = await api
            .get(ApiEndpoints.load(loadId), requiresAuth: true)
            .timeout(const Duration(seconds: 5));
        final data = response is Map ? response['data'] ?? response : null;
        final searching =
            data is Map &&
            '${data['status']}'.trim().toLowerCase() == 'searching_driver';
        return searching ? Map<String, dynamic>.from(data) : null;
      } catch (error) {
        AppLogger.debug('Unable to check load $loadId: $error');
        return null;
      }
    }),
  );
  final index = loads.indexWhere((load) => load != null);
  if (index < 0) return null;
  final loadId = loadIds[index];
  return (
    loadId: loadId,
    load: loads[index]!,
    booking: await BookingMemory.byLoadId({loadId}) ?? const {},
  );
}

Future<String?> openDriverSearchLoadId({ApiService? apiService}) async =>
    (await openDriverSearch(apiService: apiService))?.loadId;

Future<bool> hasOpenDriverSearch({ApiService? apiService}) async =>
    await openDriverSearchLoadId(apiService: apiService) != null;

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
