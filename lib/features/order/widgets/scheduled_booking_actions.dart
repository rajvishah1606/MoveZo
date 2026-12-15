import 'package:movezo/core/widgets/movezo_button.dart';
import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_error_message.dart';
import '../../../core/services/api_service.dart';
import '../../dashboard/navigation/dashboard_navigation.dart';
import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../fare estimation/screens/schedule_pickup_screen.dart';
import '../../finding_driver/widgets/cancel_booking_sheets.dart';
import '../provider/orders_provider.dart';

/// Change slot and Cancel for a scheduled booking that has not started.
/// Cancel is free until the partner arrives (`POST /loads/{id}/cancel`); a
/// new slot is a schedule-only edit (`PATCH /loads/{id}` with `scheduledAt`,
/// no new estimate needed). The server decides and its message is shown.
class ScheduledBookingActions extends StatefulWidget {
  const ScheduledBookingActions({
    required this.order,
    this.trip,
    this.apiService,
    super.key,
  });

  final ShipmentOrder order;

  /// Trip details, when loaded: carry `customerCanCancel` and the load id.
  final Map<String, dynamic>? trip;
  final ApiService? apiService;

  @override
  State<ScheduledBookingActions> createState() =>
      _ScheduledBookingActionsState();
}

class _ScheduledBookingActionsState extends State<ScheduledBookingActions> {
  late final ApiService _api = widget.apiService ?? ApiService();
  bool _busy = false;

  static String? _loadIdIn(Map<String, dynamic>? data) {
    if (data == null) return null;
    final load = data['load'];
    final id = data['loadId'] ?? (load is Map ? load['id'] : null);
    final text = id?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  /// The booking id, from the trip details, else the order's list data, else
  /// by reading the trip once more.
  Future<String?> _loadId() async {
    final known = _loadIdIn(widget.trip) ?? _loadIdIn(widget.order.raw);
    if (known != null) return known;
    final tripId = widget.order.tripId;
    if (tripId == null) return null;
    return _loadIdIn(
      await context.read<OrdersProvider>().fetchTripDetails(tripId),
    );
  }

  bool get _cancellable => widget.trip?['customerCanCancel'] != false;

  /// The pickup time can change only until a driver accepts.
  bool get _slotEditable {
    final trip = widget.trip;
    return !widget.order.hasDriver &&
        !const {
          'assigned',
          'driver_assigned',
        }.contains(widget.order.rawStatus.toLowerCase()) &&
        trip?['acceptedAt'] == null &&
        trip?['driverAcceptedAt'] == null &&
        trip?['driver'] == null &&
        trip?['assignedDriverId'] == null;
  }

  /// The server refused because the booking moved on (accepted, or picked up).
  static bool _isConflict(Object error) =>
      error is ApiException &&
      (error.statusCode == 409 ||
          error.message.toLowerCase().contains('before it is matched'));

  /// Reloads the bookings, says why and leaves the now outdated page.
  Future<void> _refreshAfterConflict(String messageKey) async {
    await context.read<OrdersProvider>().loadOrders(refresh: true);
    if (!mounted) return;
    _say(messageKey.tr());
    Navigator.of(context).maybePop();
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  String _errorText(Object error) =>
      error is ApiException ? error.message : userFacingError(error);

  Future<void> _changeSlot() async {
    if (_busy) return;
    final slot = await pickDeliverySlot(
      context,
      initial: widget.order.scheduledAt,
      pickupAddress: widget.order.pickupLocationKey,
      dropAddress: widget.order.dropoffLocationKey,
    );
    if (slot == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final loadId = await _loadId();
      if (loadId == null) {
        throw ApiException(statusCode: 0, message: 'booking_not_ready'.tr());
      }
      await _api.patch(ApiEndpoints.load(loadId), {
        'scheduledAt': PricingEstimateRequest.localIso(slot),
      }, requiresAuth: true);
      if (!mounted) return;
      await context.read<OrdersProvider>().loadOrders(refresh: true);
      if (!mounted) return;
      _say('scheduled_slot_changed'.tr());
      Navigator.of(context).maybePop();
    } catch (error) {
      if (!mounted) return;
      if (_isConflict(error)) {
        await _refreshAfterConflict('scheduled_slot_locked');
      } else {
        _say(_errorText(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    if (_busy) return;
    final picked = await showCancelReasonSheet(
      context,
      // No driver yet: the driver reasons make no sense.
      searching: !widget.order.hasDriver,
      free: true,
    );
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final loadId = await _loadId();
      if (loadId == null) {
        throw ApiException(statusCode: 0, message: 'booking_not_ready'.tr());
      }
      final note = picked.note?.trim() ?? '';
      await _api.post(ApiEndpoints.cancelLoad(loadId), {
        'reason': note.isEmpty ? picked.reason : '${picked.reason}: $note',
      }, requiresAuth: true);
      if (!mounted) return;
      unawaited(context.read<OrdersProvider>().loadOrders(refresh: true));
      await showCancelSuccessDialog(context);
      if (!mounted) return;
      DashboardNavigation.returnToHome(context);
    } catch (error) {
      if (!mounted) return;
      if (_isConflict(error)) {
        await _refreshAfterConflict('cancel_no_longer_possible');
      } else {
        _say(_errorText(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          if (_slotEditable)
            Expanded(
              child: MovezoButton(
                key: const ValueKey('scheduled-change-slot'),
                label: 'scheduled_change_slot'.tr(),
                onPressed: _busy ? null : _changeSlot,
                outlined: true,
              ),
            ),
          if (_slotEditable && _cancellable) const SizedBox(width: 12),
          if (_cancellable)
            Expanded(
              child: MovezoButton(
                key: const ValueKey('scheduled-cancel'),
                label: 'scheduled_cancel_free'.tr(),
                onPressed: _busy ? null : _cancel,
                color: const Color(0xFFDC2626),
              ),
            ),
        ],
      ),
    ),
  );
}
