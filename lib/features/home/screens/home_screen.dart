import 'package:flutter/material.dart';
import 'package:movezo/core/constants/color_constant.dart';
import 'package:provider/provider.dart';

// Import your newly created custom widgets here:
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/services/notification_permission_service.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import '../../order/provider/orders_provider.dart';
import '../provider/home_provider.dart';
import '../provider/vehicle_banner_provider.dart';
import '../../profile/provider/profile_provider.dart';
import '../widgets/top_identity_header.dart';
import '../widgets/promo_banner_card.dart';
import '../widgets/route_selector_card.dart';
// import '../widgets/services_grid_matrix.dart';
import '../widgets/home_active_order_section.dart';
import '../widgets/secondary_promo_banner_box.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  DashboardProvider? _dashboard;
  int? _lastTab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HomeProvider>().loadUserDetails();
      _askPermissions();
      context.read<VehicleBannerProvider>().loadBanners();
      context.read<ProfileProvider>().fetchProfile();
      context.read<OrdersProvider>().loadOrders();
      _dashboard = _maybeDashboard()?..addListener(_onTabChanged);
      _lastTab = _dashboard?.currentIndex;
    });
  }

  /// Asks for notifications, then looks up the pickup (which asks for
  /// location). One system prompt at a time: a second request made while one
  /// is on screen is rejected.
  Future<void> _askPermissions() async {
    final home = context.read<HomeProvider>();
    await NotificationPermissionService.instance.request();
    if (mounted) await home.getCurrentLocation();
  }

  DashboardProvider? _maybeDashboard() {
    try {
      return context.read<DashboardProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// Home stays alive in the dashboard IndexedStack, so refresh the active
  /// order whenever the customer comes back to the Home tab.
  void _onTabChanged() {
    final tab = _dashboard?.currentIndex;
    if (tab == 0 && _lastTab != 0 && mounted) {
      context.read<OrdersProvider>().loadOrders(refresh: true);
    }
    _lastTab = tab;
  }

  @override
  void dispose() {
    _dashboard?.removeListener(_onTabChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Location Services or the permission may have been enabled in Settings.
    if (state == AppLifecycleState.resumed) {
      context.read<HomeProvider>().retryCurrentLocationIfNeeded();
      context.read<OrdersProvider>().loadOrders(refresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorbackground,
      body: SafeArea(
        // Content shorter than the screen keeps the banner at the bottom.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: MovezoLayout.pageHorizontalPadding,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TopIdentityHeader(),
                        const SizedBox(height: 20),
                        PromoBannerCard(),
                        RouteSelectorCard(),
                        const SizedBox(height: 20),
                        // HorizontalVehicleSlider(),
                        // const SizedBox(height: 16),
                        // VehicleSubmitActionRow(),
                        // const SizedBox(height: 24),
                        // _buildSectionTitle("other_services".tr()),
                        // SizedBox(height: 12),
                        // Other Services is hidden for now.
                        // ServicesGridMatrix(),
                        // const SizedBox(height: 20),
                        // Renders nothing without a running trip.
                        const HomeUpcomingOrderSection(),
                        const HomeActiveOrderSection(),
                        SecondaryPromoBannerBox(),
                        const SizedBox(height: 20),
                        // QuickActionShortcutsMatrix(),
                        // const SizedBox(height: 10),
                        // Row(
                        //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        //   children: [
                        //     _buildSectionTitle("active_shipment".tr()),
                        //     TextButton(
                        //       onPressed: () {},
                        //       child: Row(
                        //         children: [
                        //           Text(
                        //             "view_all".tr(),
                        //             style: TextStyle(
                        //               fontSize: 12,
                        //               color: colorsecondary,
                        //               fontWeight: FontWeight.w700,
                        //               fontFamily: Fonts.helveticaBold
                        //             ),
                        //           ),
                        //           Icon(
                        //             Icons.chevron_right,
                        //             size: 18,
                        //             color: colorsecondary,
                        //           ),
                        //         ],
                        //       ),
                        //     ),
                        //   ],
                        // ),
                        // ActiveShipmentTrackerCard(),
                        // const SizedBox(height: 20),
                        // BottomReferralBox(),
                        // const SizedBox(height: 24),
                      ],
                    ),
                  ),
                  Image.asset(
                    CommonImages.letsMoveBanner,
                    key: const ValueKey('home-lets-move'),
                    width: double.infinity,
                    fit: BoxFit.fitWidth,
                    excludeFromSemantics: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
