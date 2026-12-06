import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../routes/app_navigator.dart';
import '../model/support_ticket.dart';
import '../provider/support_ticket_provider.dart';
import '../widgets/support_ticket_widgets.dart';
import '../widgets/support_widgets.dart';
import 'support_ticket_detail_screen.dart';

/// The app-wide [SupportTicketProvider], when one is registered.
SupportTicketProvider? maybeSupportTickets(BuildContext context) {
  try {
    return context.read<SupportTicketProvider>();
  } on ProviderNotFoundException {
    return null;
  }
}

/// My Support Tickets: the customer's tickets (`GET /support/tickets`),
/// filterable by status, newest first, paginated.
class SupportTicketsScreen extends StatefulWidget {
  const SupportTicketsScreen({this.provider, super.key});

  /// Injectable for tests; otherwise the app-wide provider (or a local one).
  final SupportTicketProvider? provider;

  @override
  State<SupportTicketsScreen> createState() => _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends State<SupportTicketsScreen> {
  final _scroll = ScrollController();
  late final SupportTicketProvider? _shared = maybeSupportTickets(context);
  late final SupportTicketProvider _provider =
      widget.provider ?? _shared ?? SupportTicketProvider();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 300) _provider.loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _provider.loadTickets(status: _provider.filter);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    if (widget.provider == null && _shared == null) _provider.dispose();
    super.dispose();
  }

  void _open(SupportTicket ticket) => AppNavigator.pushRoute(
    context,
    MaterialPageRoute(
      builder: (_) => SupportTicketDetailScreen(
        ticketId: ticket.id,
        initial: ticket,
        provider: _provider,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: colorbackground,
    appBar: CommonAppBar(
      title: 'support_requests_title'.tr(),
      subtitle: 'support_requests_sub'.tr(),
      subtitleMaxLines: 2,
    ),
    body: ListenableBuilder(
      listenable: _provider,
      builder: (context, _) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              MovezoLayout.pageHorizontalPadding,
              8,
              MovezoLayout.pageHorizontalPadding,
              8,
            ),
            child: SupportBanner(
              title: 'support_need_help'.tr(),
              subtitle: 'support_need_help_sub'.tr(),
              image: CommonImages.support_services,
              backgroundImage: CommonImages.supportRequestBanner,
              light: true,
            ),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(
                MovezoLayout.pageHorizontalPadding,
                0,
                MovezoLayout.pageHorizontalPadding,
                16,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _StatusFilter(
                    selected: _provider.filter,
                    onChanged: (status) =>
                        _provider.loadTickets(status: status),
                  ),
                  const SizedBox(height: 12),
                  Expanded(child: _buildList()),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildList() {
    final state = _provider;
    if (state.isLoading && state.tickets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    final tickets = state.tickets;
    return RefreshIndicator(
      onRefresh: () => state.loadTickets(status: state.filter),
      child: ListView.separated(
        key: const ValueKey('support-tickets-list'),
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        itemCount: tickets.isEmpty ? 1 : tickets.length + 1,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, color: Color(0xFFF0F0F2)),
        itemBuilder: (context, index) {
          if (tickets.isEmpty) {
            return Padding(
              padding: const EdgeInsets.only(top: 96),
              child: Column(
                key: const ValueKey('support-tickets-empty'),
                children: [
                  const Icon(
                    Icons.confirmation_number_outlined,
                    size: 40,
                    color: supportMuted,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    state.listError ?? 'support_tickets_empty'.tr(),
                    textAlign: TextAlign.center,
                    style: supportText(11, FontWeight.w400, supportMuted),
                  ),
                  if (state.listError != null)
                    TextButton(
                      onPressed: () => state.loadTickets(status: state.filter),
                      child: supportButtonText('retry'.tr()),
                    ),
                ],
              ),
            );
          }
          if (index == tickets.length) {
            if (state.isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (state.listError != null && state.hasMore) {
              return Center(
                child: TextButton(
                  onPressed: state.loadMore,
                  child: supportButtonText(state.listError!),
                ),
              );
            }
            return const SizedBox.shrink();
          }
          final ticket = tickets[index];
          return SupportTicketCard(
            key: ValueKey('support-ticket-${ticket.id}'),
            ticket: ticket,
            onTap: () => _open(ticket),
          );
        },
      ),
    );
  }
}

/// All / Open / Under Review / In Progress / Resolved / Rejected / Closed.
class _StatusFilter extends StatefulWidget {
  const _StatusFilter({required this.selected, required this.onChanged});

  final SupportTicketStatus? selected;
  final ValueChanged<SupportTicketStatus?> onChanged;

  @override
  State<_StatusFilter> createState() => _StatusFilterState();
}

class _StatusFilterState extends State<_StatusFilter> {
  final Map<String, GlobalKey> _tabKeys = {};

  /// Smoothly scrolls the tapped tab to the centre of the row.
  void _centre(String id) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tabContext = _tabKeys[id]?.currentContext;
      if (!mounted || tabContext == null) return;
      Scrollable.ensureVisible(
        tabContext,
        alignment: 0.5,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final options = <SupportTicketStatus?>[null, ...SupportTicketStatus.values];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final status = options[index];
          final isSelected = status == selected;
          final id = status?.apiValue ?? 'all';
          return KeyedSubtree(
            key: _tabKeys.putIfAbsent(id, GlobalKey.new),
            child: GestureDetector(
              key: ValueKey('support-filter-$id'),
              onTap: () {
                widget.onChanged(status);
                _centre(id);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: isSelected ? primaryGradient : null,
                  // Unselected tabs are plain text: no border or fill.
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  (status?.labelKey ?? 'support_tickets_all').tr(),
                  style: supportText(
                    11,
                    FontWeight.w600,
                    isSelected ? Colors.white : supportTitle,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
