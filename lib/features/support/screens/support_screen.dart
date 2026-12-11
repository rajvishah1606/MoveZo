import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/common_images.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../../../routes/app_navigator.dart';
import '../model/support_catalog.dart';
import '../../../core/widgets/legal_consent.dart';
import '../../referral/screens/refer_earn_screen.dart';
import '../widgets/support_widgets.dart';
import 'raise_query_screen.dart';
import 'support_category_screen.dart';
import 'support_faq_screen.dart';
import 'support_tickets_screen.dart';

void openSupportFaqs(BuildContext context) => AppNavigator.pushRoute(
  context,
  MaterialPageRoute(builder: (_) => const SupportFaqScreen()),
);

/// Opens My Support Tickets, then refreshes the hub's open-ticket count.
Future<void> openSupportTickets(BuildContext context) async {
  final tickets = maybeSupportTickets(context);
  await AppNavigator.pushRoute(
    context,
    MaterialPageRoute(builder: (_) => const SupportTicketsScreen()),
  );
  tickets?.loadOpenCount();
}

/// Opens what a support issue row does: the Raise Query form, or My Support
/// Tickets.
void openSupportIssue(
  BuildContext context,
  SupportCategory category,
  SupportIssue issue,
) {
  if (issue.action == SupportIssueAction.tickets) {
    openSupportTickets(context);
    return;
  }
  AppNavigator.pushRoute(
    context,
    MaterialPageRoute(
      builder: (_) => RaiseQueryScreen(category: category, issue: issue),
    ),
  );
}

/// Help & Support (Figma iPhone 17 – 134): the dashboard Support tab.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    // "N Open" on My Support Tickets.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybeSupportTickets(context)?.loadOpenCount();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Issues whose title, description or category matches the search.
  List<(SupportCategory, SupportIssue)> get _matches {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return const [];
    final seen = <String>{};
    return [
      for (final category in supportCategories)
        for (final issue in category.issues)
          if (issue.action == SupportIssueAction.raiseQuery &&
              [
                issue.titleKey.tr(),
                issue.subtitleKey.tr(),
                category.titleKey.tr(),
              ].any((text) => text.toLowerCase().contains(query)) &&
              seen.add('${category.id}/${issue.id}'))
            (category, issue),
    ];
  }

  void _openCategory(SupportCategory category) => AppNavigator.pushRoute(
    context,
    MaterialPageRoute(
      builder: (_) => SupportCategoryScreen(category: category),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final searching = _searchController.text.trim().isNotEmpty;
    final matches = _matches;
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: 'help_support'.tr(),
        subtitle: 'support_subtitle'.tr(),
        subtitleMaxLines: 2,
        showBackButton: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          8,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        children: [
          SupportBanner(
            title: 'support_need_help'.tr(),
            subtitle: 'support_need_help_sub'.tr(),
            image: CommonImages.support_services,
            backgroundImage: CommonImages.helpSupportBanner,
          ),
          const SizedBox(height: 12),
          SupportCard(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: MovezoTextField(
              key: const ValueKey('support-search'),
              controller: _searchController,
              textInputAction: TextInputAction.search,
              // Typed text and hint share one size and are centred with the
              // icons, so the icon, hint and text sit on the same line.
              style: supportText(12, FontWeight.w400, supportTitle),
              textAlignVertical: TextAlignVertical.center,
              decoration: supportSearchDecoration(
                hint: 'support_search_hint'.tr(),
                suffix: searching
                    ? IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        icon: const SupportImage(
                          CommonImages.clear,
                          size: 14,
                          color: supportMuted,
                        ),
                        onPressed: _searchController.clear,
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (searching)
            ..._searchResults(matches)
          else ...[
            Text(
              'support_categories'.tr(),
              style: supportText(12, FontWeight.w700),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.25,
              children: [
                for (final category in supportCategories)
                  _CategoryTile(
                    category: category,
                    onTap: () => _openCategory(category),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _MyTicketsTile(onTap: () => openSupportTickets(context)),
            const SizedBox(height: 8),
            SupportCard(
              key: const ValueKey('support-refer-earn'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              onTap: () => AppNavigator.pushRoute(
                context,
                MaterialPageRoute(builder: (_) => const ReferEarnScreen()),
              ),
              child: Row(
                children: [
                  Image.asset(CommonImages.referral, width: 32, height: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'refer_earn_title'.tr(),
                          style: supportText(12, FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'refer_earn_support_subtitle'.tr(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: supportText(10, FontWeight.w400, supportMuted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: supportTitle,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // View-only legal links (T&C touchpoint: Help & Support footer).
            const LegalLinksFooter(),
          ],
        ],
      ),
    );
  }

  List<Widget> _searchResults(List<(SupportCategory, SupportIssue)> matches) {
    if (matches.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            'support_search_empty'.tr(),
            textAlign: TextAlign.center,
            style: supportText(11, FontWeight.w400, supportMuted),
          ),
        ),
      ];
    }
    return [
      for (final (category, issue) in matches) ...[
        SupportListTile(
          image: issue.image,
          title: issue.titleKey.tr(),
          subtitle: category.titleKey.tr(),
          onTap: () => openSupportIssue(context, category, issue),
        ),
        const SizedBox(height: 8),
      ],
    ];
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.onTap});

  final SupportCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SupportCard(
    key: ValueKey('support-category-${category.id}'),
    onTap: onTap,
    padding: const EdgeInsets.all(8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SupportIconBadge(category.image, size: 28),
        const Spacer(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                category.titleKey.tr(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: supportText(10, FontWeight.w500),
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: supportTitle),
          ],
        ),
      ],
    ),
  );
}

/// My Support Tickets row with the "N Open" count once it is known.
class _MyTicketsTile extends StatelessWidget {
  const _MyTicketsTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tickets = maybeSupportTickets(context);
    Widget tile(int? open) => SupportListTile(
      key: const ValueKey('support-my-tickets'),
      image: CommonImages.ticket,
      title: 'support_my_tickets'.tr(),
      subtitle: 'support_my_tickets_subtitle'.tr(),
      trailingLabel: open == null || open == 0
          ? null
          : 'support_tickets_open_count'.tr(args: ['$open']),
      onTap: onTap,
    );
    if (tickets == null) return tile(null);
    return ListenableBuilder(
      listenable: tickets,
      builder: (context, _) => tile(tickets.openCount),
    );
  }
}
