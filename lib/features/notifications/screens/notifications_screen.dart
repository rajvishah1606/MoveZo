import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/services/push/status_notifier.dart';
import '../model/app_notification.dart';
import '../provider/notifications_provider.dart';
import '../widgets/notification_tile.dart';

/// My Notifications (Figma "Notifications"): All / Shipment / Wallet /
/// Promotion / Update tabs over one white card of notification rows.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, this.provider});

  /// Injected in tests; the screen otherwise owns its provider.
  final NotificationsProvider? provider;

  @override
  Widget build(BuildContext context) {
    final injected = provider;
    if (injected != null) {
      return ChangeNotifierProvider.value(
        value: injected,
        child: const _NotificationsView(),
      );
    }
    return ChangeNotifierProvider(
      create: (_) => NotificationsProvider(),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatefulWidget {
  const _NotificationsView();

  @override
  State<_NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<_NotificationsView> {
  final _scrollController = ScrollController();

  /// Reloads the list when something new happens while it is open.
  final _arrivals = StatusNotifier.instance.arrivals;

  void _reload() {
    if (mounted) context.read<NotificationsProvider>().load();
  }

  @override
  void initState() {
    super.initState();
    _arrivals.addListener(_reload);
    _scrollController.addListener(_loadMoreIfNeeded);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    _arrivals.removeListener(_reload);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _markAllRead(NotificationsProvider state) async {
    final ok = await state.markAllRead();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            (ok ? 'notifications_all_read' : 'notifications_mark_failed').tr(),
          ),
        ),
      );
  }

  void _loadMoreIfNeeded() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter < 300) {
      context.read<NotificationsProvider>().loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<NotificationsProvider>();
    final items = state.notifications;

    final Widget content;
    if (state.isLoading && items.isEmpty) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (state.errorMessage != null && items.isEmpty) {
      content = _Message(
        icon: Icons.cloud_off_outlined,
        text: state.errorMessage!,
        action: TextButton(onPressed: state.load, child: Text('retry'.tr())),
      );
    } else if (items.isEmpty) {
      content = _Message(
        icon: Icons.notifications_none_rounded,
        text: 'notifications_empty'.tr(),
      );
    } else {
      content = Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 1, color: Color(0xFFF0F0F0)),
            NotificationTile(
              notification: items[i],
              onTap: () => state.markRead(items[i]),
            ),
          ],
          if (state.isLoadingMore)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: 'my_notifications',
        subtitle: 'my_notifications_subtitle',
        // Mark all as read, only while something is unread.
        actionIconData: state.unreadCount > 0 && !state.isMarkingAll
            ? Icons.done_all_rounded
            : null,
        onActionTap: () => _markAllRead(state),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: state.load,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              MovezoLayout.pageHorizontalPadding,
              16,
              MovezoLayout.pageHorizontalPadding,
              24,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FilterTabs(
                    selected: state.filter,
                    onSelected: state.setFilter,
                  ),
                  content,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// All + one tab per [NotificationCategory]; the selected tab is the
/// primary gradient pill with white text.
class _FilterTabs extends StatelessWidget {
  const _FilterTabs({required this.selected, required this.onSelected});

  final NotificationCategory? selected;
  final ValueChanged<NotificationCategory?> onSelected;

  static const _labels = {
    null: 'notification_tab_all',
    NotificationCategory.shipment: 'notification_tab_shipment',
    NotificationCategory.wallet: 'notification_tab_wallet',
    NotificationCategory.promotion: 'notification_tab_promotion',
    NotificationCategory.update: 'notification_tab_update',
  };

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
      child: Row(
        children: [
          for (final entry in _labels.entries)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: _Tab(
                key: ValueKey('notification-tab-${entry.key?.name ?? 'all'}'),
                label: entry.value.tr(),
                selected: entry.key == selected,
                onTap: () => onSelected(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            gradient: selected ? primaryGradient : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF1F1F1F),
              fontSize: Fonts.sizeRegular,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              fontFamily: Fonts.satoshiMedium,
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
      child: Column(
        children: [
          Icon(icon, size: 44, color: const Color(0xFFB9BCC6)),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF6F6F6F), fontSize: 13),
          ),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}
