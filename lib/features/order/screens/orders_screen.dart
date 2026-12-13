import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../finding_driver/widgets/trip_cards.dart';
import '../../profile/provider/profile_provider.dart';
import '../order_navigation.dart';
import '../provider/orders_provider.dart';
import '../widgets/trip_order_card.dart';

enum OrdersTab { active, scheduled }

/// My Orders (cards from Figma iPhone 17 - 175) under two tabs: Active
/// (searching or on the way, with past orders below) and Scheduled (booked for
/// a later slot).
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final ScrollController _scrollController = ScrollController();

  /// Null until the customer picks a tab: the first one with orders shows.
  OrdersTab? _tab;

  DashboardProvider? _dashboard;
  FindingDriverProvider? _booking;

  /// The live booking the list was last loaded for.
  (String?, int?, CustomerBookingStage)? _bookingState;

  /// The order being opened, so a second tap does nothing.
  bool _isOpening = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadMoreIfNeeded);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _dashboard = context.read<DashboardProvider>()
        ..addListener(_openUpcomingIfRequested);
      _booking = context.read<FindingDriverProvider>()
        ..addListener(_reloadOnBookingChange);
      _bookingState = _stateOf(_booking!);
      _openUpcomingIfRequested();
      context.read<OrdersProvider>().loadOrders();
      // A pickup without a sender shows the customer's own name and mobile.
      ProfileProvider.ensureLoaded(context);
    });
  }

  @override
  void dispose() {
    _dashboard?.removeListener(_openUpcomingIfRequested);
    _booking?.removeListener(_reloadOnBookingChange);
    _scrollController
      ..removeListener(_loadMoreIfNeeded)
      ..dispose();
    super.dispose();
  }

  static (String?, int?, CustomerBookingStage) _stateOf(
    FindingDriverProvider booking,
  ) => (booking.loadId, booking.tripId, booking.bookingStage);

  /// A driver accepted, or the booking moved on or ended: list it as it is.
  void _reloadOnBookingChange() {
    final booking = _booking;
    if (booking == null || !mounted) return;
    final state = _stateOf(booking);
    if (state == _bookingState) return;
    _bookingState = state;
    context.read<OrdersProvider>().loadOrders(refresh: true);
  }

  /// A scheduled job was just booked: show the Scheduled tab.
  Future<void> _openUpcomingIfRequested() async {
    final dashboard = _dashboard;
    if (dashboard == null || !dashboard.upcomingRequested) return;
    dashboard.takeUpcomingRequest();
    if (mounted) _select(OrdersTab.scheduled);
    await context.read<OrdersProvider>().loadOrders(refresh: true);
  }

  void _select(OrdersTab tab) {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    setState(() => _tab = tab);
  }

  void _loadMoreIfNeeded() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 300) {
      context.read<OrdersProvider>().loadMoreHistory();
    }
  }

  Future<void> _open(ShipmentOrder order) async {
    if (_isOpening) return;
    setState(() => _isOpening = true);
    try {
      await openShipmentOrder(context, order);
    } finally {
      if (mounted) setState(() => _isOpening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<OrdersProvider>();
    return Scaffold(
      backgroundColor: colorbackground,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => orders.loadOrders(refresh: true),
          child: Stack(
            children: [
              _list(orders),
              if (_isOpening)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(minHeight: 2),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(OrdersProvider orders) {
    final active = orders.activeOrders;
    final scheduled = orders.upcomingOrders;
    final past = orders.pastOrders;
    final nothingLoaded = active.isEmpty && scheduled.isEmpty && past.isEmpty;
    final tab =
        _tab ??
        (active.isEmpty && past.isEmpty && scheduled.isNotEmpty
            ? OrdersTab.scheduled
            : OrdersTab.active);
    final isActiveTab = tab == OrdersTab.active;
    final first = isActiveTab ? active : scheduled;
    final below = isActiveTab ? past : const <ShipmentOrder>[];
    return CustomScrollView(
      key: const ValueKey('orders-panel'),
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _TabsHeader(
            selected: tab,
            counts: {
              OrdersTab.active: active.length,
              OrdersTab.scheduled: scheduled.length,
            },
            onChanged: _select,
          ),
        ),
        if (first.isEmpty && below.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: orders.isLoading && nothingLoaded
                ? const Center(child: CircularProgressIndicator())
                : _Empty(
                    message: nothingLoaded && orders.errorMessage != null
                        ? orders.errorMessage!
                        : 'orders_${tab.name}_empty'.tr(),
                  ),
          )
        else ...[
          if (first.isNotEmpty) _cards(first),
          if (below.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                key: const ValueKey('orders-past-heading'),
                padding: const EdgeInsets.fromLTRB(
                  MovezoLayout.pageHorizontalPadding,
                  6,
                  MovezoLayout.pageHorizontalPadding,
                  6,
                ),
                child: Text(
                  'orders_past'.tr(),
                  style: tripText(15, weight: FontWeight.w700),
                ),
              ),
            ),
            _cards(below),
          ],
          SliverToBoxAdapter(child: _footer(orders)),
        ],
      ],
    );
  }

  Widget _cards(List<ShipmentOrder> list) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(
      MovezoLayout.pageHorizontalPadding,
      6,
      MovezoLayout.pageHorizontalPadding,
      0,
    ),
    sliver: SliverList.builder(
      itemCount: list.length,
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TripOrderCard(
          order: list[index],
          onOpen: () => _open(list[index]),
        ),
      ),
    ),
  );

  Widget _footer(OrdersProvider orders) {
    if (orders.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (orders.hasMore && orders.errorMessage != null) {
      return Center(
        child: TextButton(
          onPressed: orders.loadMoreHistory,
          child: Text(orders.errorMessage!),
        ),
      );
    }
    return const SizedBox(height: 16);
  }
}

/// The Active / Scheduled switch, kept at the top while scrolling.
class _TabsHeader extends SliverPersistentHeaderDelegate {
  const _TabsHeader({
    required this.selected,
    required this.counts,
    required this.onChanged,
  });

  final OrdersTab selected;

  /// Shown beside the tab's name when not zero.
  final Map<OrdersTab, int> counts;
  final ValueChanged<OrdersTab> onChanged;

  static const _height = 66.0;
  static const _labels = {
    OrdersTab.active: 'orders_tab_active',
    OrdersTab.scheduled: 'orders_tab_scheduled',
  };

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  bool shouldRebuild(_TabsHeader old) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      ColoredBox(
        color: colorbackground,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            12,
            MovezoLayout.pageHorizontalPadding,
            10,
          ),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final tab in OrdersTab.values)
                  Expanded(child: _tab(context, tab)),
              ],
            ),
          ),
        ),
      );

  Widget _tab(BuildContext context, OrdersTab tab) {
    final isSelected = tab == selected;
    final count = counts[tab] ?? 0;
    final name = _labels[tab]!.tr();
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        key: ValueKey('orders-tab-${tab.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(tab),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            gradient: isSelected ? primaryGradient : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              (count == 0 ? name : '$name ($count)').localizeDigits(context),
              maxLines: 1,
              style: tripText(
                13,
                weight: FontWeight.w700,
                color: isSelected ? Colors.white : tripTextColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('orders-empty'),
    padding: const EdgeInsets.symmetric(
      horizontal: MovezoLayout.pageHorizontalPadding,
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.local_shipping_outlined, size: 40, color: Colors.grey),
        const SizedBox(height: 10),
        Text(
          message,
          textAlign: TextAlign.center,
          style: tripText(12.5, color: Colors.grey),
        ),
      ],
    ),
  );
}
