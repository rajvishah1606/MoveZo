import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectivityProvider extends ChangeNotifier {
  ConnectivityProvider({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity() {
    _subscription = _connectivity.onConnectivityChanged.listen(_update);
    _loadInitialStatus();
  }

  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOffline = false;
  bool _hasChecked = false;

  bool get isOffline => _hasChecked && _isOffline;

  Future<void> _loadInitialStatus() async {
    try {
      _update(await _connectivity.checkConnectivity());
    } catch (_) {
      // Request-level handling remains authoritative if platform status fails.
    }
  }

  void _update(List<ConnectivityResult> results) {
    final offline =
        results.isEmpty ||
        results.every((result) => result == ConnectivityResult.none);
    if (_hasChecked && _isOffline == offline) return;
    _hasChecked = true;
    _isOffline = offline;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
