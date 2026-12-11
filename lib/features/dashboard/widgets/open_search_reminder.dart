import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/push/status_notifier.dart';
import '../../../core/widgets/movezo_confirm_dialog.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../order/rebook/open_search_check.dart';

/// Tells the customer that their last booking is still looking for a driver:
/// a popup when the app is opened or comes back, and a search status on the
/// phone from the moment the search starts until it ends.
class OpenSearchReminder extends StatefulWidget {
  const OpenSearchReminder({required this.child, super.key});

  final Widget child;

  @override
  State<OpenSearchReminder> createState() => _OpenSearchReminderState();
}

class _OpenSearchReminderState extends State<OpenSearchReminder>
    with WidgetsBindingObserver {
  bool _wasAway = false;
  bool _showing = false;
  FindingDriverProvider? _booking;

  /// The load whose search status this screen put up.
  String? _statusFor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _booking = context.read<FindingDriverProvider?>()
        ?..addListener(_onBooking);
      _onBooking();
      unawaited(_remind());
    });
  }

  /// Follows the live booking. Starting the status here, while the app is
  /// open, is what lets iOS keep it on the Lock Screen.
  void _onBooking() {
    final booking = _booking;
    if (booking == null) return;
    final loadId = booking.loadId;
    if (booking.isSearching && loadId != null) {
      if (loadId != _statusFor) _showStatus(loadId);
    } else if (_statusFor != null) {
      _statusFor = null;
      final stage = booking.bookingStage;
      unawaited(
        StatusNotifier.instance.endSearch(
          assigned:
              stage == CustomerBookingStage.assigned ||
              stage == CustomerBookingStage.inTransit,
        ),
      );
    }
  }

  void _showStatus(String loadId) {
    _statusFor = loadId;
    unawaited(StatusNotifier.instance.showSearch(loadId));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _booking?.removeListener(_onBooking);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _wasAway = true;
      unawaited(_notify());
    } else if (state == AppLifecycleState.resumed && _wasAway) {
      // Not after a mere interruption such as the notification shade.
      _wasAway = false;
      unawaited(_remind());
    }
  }

  Future<void> _notify() async {
    final loadId = await openDriverSearchLoadId();
    // The customer may be back already.
    if (loadId == null || !_wasAway) return;
    _showStatus(loadId);
  }

  Future<void> _remind() async {
    final loadId = await openDriverSearchLoadId();
    if (loadId == null) {
      // Accepted or ended while the app was away.
      _statusFor = null;
      return StatusNotifier.instance.endSearch();
    }
    if (!mounted) return;
    _showStatus(loadId);
    // Another screen on top (Finding Driver itself) gets no popup.
    if (_showing || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return;
    }
    // Listen again, so an acceptance reaches the open app.
    final booking = context.read<FindingDriverProvider?>();
    if (booking != null) {
      if (booking.loadId == null) booking.setLoadId(loadId);
      unawaited(booking.connect());
    }
    _showing = true;
    await showMovezoConfirmDialog(
      context,
      title: 'search_reminder_title'.tr(),
      message: 'search_reminder_body'.tr(),
      confirmLabel: 'search_reminder_ok'.tr(),
      confirmKey: const ValueKey('search-reminder-ok'),
    );
    _showing = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
