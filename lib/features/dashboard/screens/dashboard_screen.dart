import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import '../../../core/constants/common_font.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/features/profile/screens/profile_screen.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/services/push/notification_tap_router.dart';
import '../../home/screens/home_screen.dart';
import '../../order/screens/orders_screen.dart';
import '../../support/screens/support_screen.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../order/provider/orders_provider.dart';
import '../provider/dashboard_provider.dart';
import '../widgets/open_search_reminder.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  /// A tapped notification opens once the dashboard is showing.
  final _notificationTaps = NotificationTapRouter.instance;

  @override
  void initState() {
    super.initState();
    _notificationTaps.dashboardShown();
    WidgetsBinding.instance.addPostFrameCallback((_) => _watchBookings());
  }

  FindingDriverProvider? _bookings;
  DashboardProvider? _tabs;
  String? _bookingState;
  int? _tab;

  /// Keeps Home and My Orders current: both reload when the live booking
  /// changes state, and My Orders also when it is opened.
  void _watchBookings() {
    if (!mounted) return;
    final bookings = context.read<FindingDriverProvider?>();
    _bookingState = _stateOf(bookings);
    _bookings = bookings?..addListener(_onBookingChanged);
    _tabs = context.read<DashboardProvider>()..addListener(_onTabChanged);
    _tab = _tabs?.currentIndex;
  }

  static String _stateOf(FindingDriverProvider? bookings) =>
      '${bookings?.tripId} ${bookings?.bookingStatus}';

  void _onBookingChanged() {
    final state = _stateOf(_bookings);
    if (state == _bookingState) return;
    _bookingState = state;
    _reloadOrders();
  }

  void _onTabChanged() {
    final tab = _tabs?.currentIndex;
    if (tab == 1 && _tab != 1) _reloadOrders();
    _tab = tab;
  }

  void _reloadOrders() {
    if (!mounted) return;
    unawaited(
      context.read<OrdersProvider?>()?.loadOrders(refresh: true) ??
          Future<void>.value(),
    );
  }

  @override
  void dispose() {
    _notificationTaps.dashboardClosed();
    _bookings?.removeListener(_onBookingChanged);
    _tabs?.removeListener(_onTabChanged);
    super.dispose();
  }

  // Pages to swap within the Dashboard workspace frame
  @override
  Widget build(BuildContext context) {
    final dashboardWatcher = context.watch<DashboardProvider>();

    return OpenSearchReminder(
      child: Scaffold(
        body: IndexedStack(
          index: dashboardWatcher.currentIndex,
          children: [
            const HomeScreen(),
            const OrdersScreen(),
            const SupportScreen(),
            const ProfileScreen(),
          ],
        ),
        bottomNavigationBar: Container(
          padding: EdgeInsets.only(
            left: MovezoLayout.pageHorizontalPadding,
            right: MovezoLayout.pageHorizontalPadding,
            top: 20,
            bottom: MediaQuery.of(context).padding.bottom + 20,
          ),
          decoration: movezoBottomSurfaceDecoration,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                context,
                index: 0,
                selectedIcon: CommonImages.homeselected,
                unselectedIcon: CommonImages.home,
                label: 'home'.tr(),
                activeWatcher: dashboardWatcher,
              ),
              _buildNavItem(
                context,
                index: 1,
                selectedIcon: CommonImages.orderselected,
                unselectedIcon: CommonImages.order,
                label: 'my_orders'.tr(),
                activeWatcher: dashboardWatcher,
              ),
              _buildNavItem(
                context,
                index: 2,
                selectedIcon: CommonImages.support,
                unselectedIcon: CommonImages.support,
                label: 'support'.tr(),
                activeWatcher: dashboardWatcher,
              ),
              _buildNavItem(
                context,
                index: 3,
                selectedIcon: CommonImages.profileselected,
                unselectedIcon: CommonImages.profile,
                label: 'profile'.tr(),
                activeWatcher: dashboardWatcher,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context, {
    required int index,
    required String selectedIcon,
    required String unselectedIcon,
    required String label,
    required DashboardProvider activeWatcher,
  }) {
    final bool isActive = activeWatcher.currentIndex == index;

    return GestureDetector(
      onTap: () => activeWatcher.updateIndex(index),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: isActive ? primaryGradient : null,
          color: isActive ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            SvgPicture.asset(
              isActive ? selectedIcon : unselectedIcon,
              width: 24,
              height: 24,
            ),
            if (isActive) ...[
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: colorWhite,
                  fontWeight: FontWeight.bold,
                  fontSize: Fonts.sizeBold,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
