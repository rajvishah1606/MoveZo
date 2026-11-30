import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/api_error_message.dart';
import '../model/flex_models.dart';
import '../service/flex_api.dart';

/// Tracks one Flex load: polls `GET /flex/loads/{id}` (REST is the source of
/// truth; the window is never ended by a client timer) and runs Send now.
class FlexStatusProvider extends ChangeNotifier {
  FlexStatusProvider({
    required this.loadId,
    this.initialWindowEndsAt,
    FlexApi? api,
    this.pollInterval = const Duration(seconds: 5),
  }) : _api = api ?? FlexApi();

  final String loadId;
  final DateTime? initialWindowEndsAt;
  final Duration pollInterval;
  final FlexApi _api;

  FlexLoadStatus? _status;
  String? _error;
  bool _sendingNow = false;
  bool _sentNow = false;
  bool _loading = false;
  bool _disposed = false;
  Timer? _timer;

  FlexLoadStatus? get status => _status;
  String? get error => _error;
  bool get isSendingNow => _sendingNow;

  /// Send now was accepted and matching is stopped.
  bool get sentNow => _sentNow;

  /// Server window end, falling back to the one from choose-vehicle.
  DateTime? get windowEndsAt => _status?.windowEndsAt ?? initialWindowEndsAt;

  /// Send now is offered only while the server says matching is open.
  bool get canSendNow =>
      !_sentNow && !_sendingNow && (_status?.isWindowOpen ?? false);

  void start() {
    unawaited(refresh());
    _timer?.cancel();
    _timer = Timer.periodic(pollInterval, (_) => refresh());
  }

  Future<void> refresh() async {
    if (_loading || _disposed) return;
    _loading = true;
    try {
      _status = await _api.status(loadId);
      _error = null;
    } catch (e) {
      _error = userFacingError(e);
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// Switches the booking to Instant at the normal fare. False when the
  /// server did not switch it; [error] then says why.
  Future<bool> sendNow() async {
    if (!canSendNow) return false;
    _sendingNow = true;
    _error = null;
    _notify();
    try {
      final result = await _api.sendNow(loadId);
      if (result.paymentRequired) {
        _error = 'flex_send_now_unavailable';
        return false;
      }
      _sentNow = true;
      await refresh();
      return true;
    } catch (e) {
      _error = userFacingError(e);
      return false;
    } finally {
      _sendingNow = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
