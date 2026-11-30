import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../model/support_catalog.dart';
import '../widgets/support_faq_section.dart';
import '../widgets/support_widgets.dart';
import 'support_screen.dart';

/// A help category's issues (Figma iPhone 17 – 135).
class SupportCategoryScreen extends StatelessWidget {
  const SupportCategoryScreen({required this.category, super.key});

  final SupportCategory category;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: colorbackground,
    appBar: CommonAppBar(
      title: category.titleKey.tr(),
      // Per-category line, e.g. Bookings: "Get help with your bookings, …".
      subtitle: 'support_cat_${category.id}_sub'.tr(),
      subtitleMaxLines: 2,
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
          title: category.titleKey.tr(),
          subtitle: 'support_need_help_sub'.tr(),
          image: category.image,
          backgroundImage: category.banner,
          light: true,
        ),
        const SizedBox(height: 12),
        for (final issue in category.issues) ...[
          SupportListTile(
            key: ValueKey('support-issue-${issue.id}'),
            image: issue.image,
            title: issue.titleKey.tr(),
            subtitle: issue.subtitleKey.tr(),
            onTap: () => openSupportIssue(context, category, issue),
          ),
          const SizedBox(height: 8),
        ],
        SupportFaqSection(category: category),
      ],
    ),
  );
}
