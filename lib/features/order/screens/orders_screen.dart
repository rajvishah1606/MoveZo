import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../order_navigation.dart';
import '../provider/orders_provider.dart';
import '../widgets/active_tracking_card.dart';
import '../widgets/completed_invoice_card.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import 'order_details_screen.dart';
import '../../../routes/app_navigator.dart';
import '../../profile/provider/profile_provider.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final ScrollController _scrollController = ScrollController();
  _OrdersTab _tab = _OrdersTab.active;

  DashboardProvider? _dashboard;

  /// A scheduled job was just booked: open on Upcoming.
  void _openUpcomingIfRequested() {
    final dashboard = _dashboard;
    if (dashboard == null || !dashboard.upcomingRequested) return;
    dashboard.takeUpcomingRequest();
    if (mounted) setState(() => _tab = _OrdersTab.upcoming);
    context.read<OrdersProvider>().loadOrders(refresh: true);
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadMoreIfNeeded);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _dashboard = context.read<DashboardProvider>()
        ..addListener(_openUpcomingIfRequested);
      _openUpcomingIfRequested();
      context.read<OrdersProvider>().loadOrders();
      // GST Invoice labels depend on the customer's verified GSTIN.
      ProfileProvider.ensureLoaded(context);
    });
  }

  void _loadMoreIfNeeded() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter < 300) {
      context.read<OrdersProvider>().loadMoreHistory();
    }
  }

  @override
  void dispose() {
    _dashboard?.removeListener(_openUpcomingIfRequested);
    _scrollController
      ..removeListener(_loadMoreIfNeeded)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ordersState = context.watch<OrdersProvider>();

    return Scaffold(
      backgroundColor: colorbackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            _buildStickyHeadlineSection(),
            const SizedBox(height: 16),
            Expanded(child: _buildOrdersList(ordersState)),
          ],
        ),
      ),
    );
  }

  /// Orders shown under the selected tab: Upcoming = scheduled jobs not
  /// started, Active = trips on the way, Finished = delivered, Cancelled.
  List<ShipmentOrder> _ordersFor(_OrdersTab tab, List<ShipmentOrder> all) =>
      switch (tab) {
        // Scheduled jobs that have not started live under Upcoming.
        _OrdersTab.active =>
          all
              .where((o) => o.status == OrderStatus.inTransit && !o.isUpcoming)
              .toList(),
        _OrdersTab.finished =>
          all.where((o) => o.status == OrderStatus.delivered).toList(),
        _OrdersTab.upcoming =>
          all.where((o) => o.isUpcoming).toList()
            ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!)),
        _OrdersTab.cancelled =>
          all.where((o) => o.status == OrderStatus.cancelled).toList(),
      };

  String _emptyKey(_OrdersTab tab) => switch (tab) {
    _OrdersTab.active => 'orders_empty',
    _OrdersTab.finished => 'orders_finished_empty',
    _OrdersTab.upcoming => 'orders_upcoming_empty',
    _OrdersTab.cancelled => 'orders_cancelled_empty',
  };

  Widget _buildOrdersList(OrdersProvider state) {
    if (state.isLoading && state.ordersHistory.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    final orders = _ordersFor(_tab, state.ordersHistory);
    // History pages load lazily.
    final showFooterRow =
        state.isLoadingMore || (state.hasMore && state.errorMessage != null);

    // One white panel: tabs on top, then the orders separated by dividers
    // (design "My Orders", 2026-11-21). Each list item paints its own slice
    // of the panel so long histories still build lazily.
    final itemCount = 1 + (orders.isEmpty ? 1 : orders.length) + 1;
    return RefreshIndicator(
      onRefresh: () => state.loadOrders(refresh: true),
      child: ListView.builder(
        key: const ValueKey('orders-panel'),
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          0,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _PanelSlice(
              top: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 4),
                child: _OrdersTabs(
                  selected: _tab,
                  onChanged: (tab) => setState(() => _tab = tab),
                ),
              ),
            );
          }
          if (index == itemCount - 1) {
            return _PanelSlice(
              bottom: true,
              child: showFooterRow
                  ? _buildFooterRow(state)
                  : const SizedBox(height: 8),
            );
          }
          if (orders.isEmpty) {
            return _PanelSlice(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  key: const ValueKey('orders-empty'),
                  children: [
                    const Icon(
                      Icons.local_shipping_outlined,
                      size: 40,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _tab == _OrdersTab.active
                          ? state.errorMessage ?? _emptyKey(_tab).tr()
                          : _emptyKey(_tab).tr(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: Fonts.sizeRegular,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          final orderIndex = index - 1;
          final orderItem = orders[orderIndex];
          return _PanelSlice(
            child: Column(
              children: [
                if (orderIndex > 0)
                  const Divider(height: 1, thickness: 1, color: _dividerColor),
                _tab == _OrdersTab.upcoming
                    // Same design as Shipments; opens the trip details.
                    ? ActiveTrackingCard(
                        order: orderItem,
                        framed: false,
                        onTap: () => _openUpcomingDetails(orderItem),
                      )
                    : orderItem.status == OrderStatus.inTransit
                    // Supplied design (2026-12-07): driver / unassigned badge,
                    // order ID + status, route with price, ETA, progress.
                    ? ActiveTrackingCard(
                        order: orderItem,
                        framed: false,
                        onTap: () => _openOrder(orderItem),
                      )
                    : CompletedInvoiceCard(
                        order: orderItem,
                        framed: false,
                        compact: true,
                        onTap: () => _openOrder(orderItem),
                      ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFooterRow(OrdersProvider state) {
    if (state.isLoadingMore) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: CircularProgressIndicator(),
        ),
      );
    }
    return Center(
      child: TextButton(
        onPressed: state.loadMoreHistory,
        child: Text(state.errorMessage ?? 'orders_load_more_failed'.tr()),
      ),
    );
  }

  Future<void> _openOrder(ShipmentOrder order) =>
      openShipmentOrder(context, order);

  /// Trip details of a scheduled job (it has no live tracking yet).
  Future<void> _openUpcomingDetails(ShipmentOrder order) =>
      AppNavigator.pushRoute(
        context,
        MaterialPageRoute(
          builder: (_) => OrderDetailsScreen(
            orderLabel: order.id,
            statusLabel: 'upcoming_status_scheduled'.tr(),
            tripId: order.tripId,
            order: order,
          ),
        ),
      );

  Widget _buildStickyHeadlineSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: MovezoLayout.pageHorizontalPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              "my_orders".tr(),
              style: const TextStyle(
                fontSize: Fonts.sizeBold,
                fontWeight: FontWeight.w700,
                color: Colors.black,
                fontFamily: Fonts.helveticaBold,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              "all_shipment_history".tr(),
              style: const TextStyle(
                fontSize: Fonts.sizeRegular,
                color: Colors.grey,
                fontWeight: FontWeight.w400,
                fontFamily: Fonts.helveticaRegular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const Color _dividerColor = Color(0xFFEEEEEE);

enum _OrdersTab { upcoming, active, finished, cancelled }

/// One horizontal slice of the white My Orders panel; [top] / [bottom] round
/// the matching corners.
class _PanelSlice extends StatelessWidget {
  const _PanelSlice({
    required this.child,
    this.top = false,
    this.bottom = false,
  });

  final Widget child;
  final bool top;
  final bool bottom;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(
        top: top ? const Radius.circular(16) : Radius.zero,
        bottom: bottom ? const Radius.circular(16) : Radius.zero,
      ),
    ),
    child: child,
  );
}

/// Upcoming / Active / Finished / Cancelled; the selected tab is a blue gradient pill.
class _OrdersTabs extends StatelessWidget {
  const _OrdersTabs({required this.selected, required this.onChanged});

  final _OrdersTab selected;
  final ValueChanged<_OrdersTab> onChanged;

  static const _labels = {
    _OrdersTab.upcoming: 'orders_tab_upcoming',
    _OrdersTab.active: 'orders_tab_active',
    _OrdersTab.finished: 'orders_tab_finished',
    _OrdersTab.cancelled: 'orders_tab_cancelled',
  };

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final tab in _OrdersTab.values)
        Expanded(
          child: GestureDetector(
            key: ValueKey('orders-tab-${tab.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(tab),
            child: Container(
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: tab == selected ? primaryGradient : null,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _labels[tab]!.tr(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: Fonts.sizeBold,
                  fontFamily: Fonts.helveticaBold,
                  fontWeight: FontWeight.w700,
                  color: tab == selected
                      ? Colors.white
                      : const Color(0xFF1F1F1F),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
