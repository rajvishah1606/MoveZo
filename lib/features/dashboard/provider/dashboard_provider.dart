import 'package:flutter/material.dart';

class DashboardProvider extends ChangeNotifier {
  int _currentIndex = 0;
  int get currentIndex => _currentIndex;

  bool _upcomingRequested = false;

  /// My Orders should open on its Upcoming tab (set by [showUpcomingOrders],
  /// cleared by [takeUpcomingRequest]).
  bool get upcomingRequested => _upcomingRequested;

  /// Opens My Orders on Upcoming (after a scheduled job is booked).
  void showUpcomingOrders() {
    _upcomingRequested = true;
    updateIndex(1);
  }

  bool takeUpcomingRequest() {
    final requested = _upcomingRequested;
    _upcomingRequested = false;
    return requested;
  }

  void updateIndex(int index) {
    _currentIndex = index;
    notifyListeners();
  }
}
