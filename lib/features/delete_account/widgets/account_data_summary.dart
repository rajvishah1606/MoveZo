import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/services/published_content.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../routes/app_navigator.dart';
import '../../profile/screens/legal_information_screen.dart';

/// White rounded card used by the Delete Account screen.
class DeleteAccountCard extends StatelessWidget {
  const DeleteAccountCard({
    required this.titleKey,
    required this.children,
    super.key,
  });

  final String titleKey;
  final List<Widget> children;

  static const titleStyle = TextStyle(
    color: Color(0xFF1F1F1F),
    fontSize: Fonts.sizeBold,
    fontWeight: FontWeight.w700,
    fontFamily: Fonts.satoshiBold,
  );

  static const bodyStyle = TextStyle(
    color: Color(0xFF4F4F53),
    fontSize: Fonts.sizeRegular,
    height: 1.45,
  );

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: colorWhite,
      borderRadius: BorderRadius.circular(16),
    ),
    // Material gives list tiles inside the card a surface for ink.
    child: Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titleKey.tr(), style: titleStyle),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    ),
  );
}

/// What deletion removes and what the law makes MoveZo keep, following the
/// published Delete Account instructions v1.3 (28 Nov 2026), with a link to
/// the live published text.
class AccountDataSummary extends StatelessWidget {
  const AccountDataSummary({super.key});

  static const _kept = [
    'delete_account_kept_invoices',
    'delete_account_kept_bookings',
    'delete_account_kept_consents',
  ];

  @override
  Widget build(BuildContext context) {
    String text(String key) => key.tr().localizeDigits(context);
    return Column(
      children: [
        DeleteAccountCard(
          titleKey: 'delete_account_deleted_title',
          children: [
            Text(
              text('delete_account_deleted_body'),
              style: DeleteAccountCard.bodyStyle,
            ),
          ],
        ),
        DeleteAccountCard(
          titleKey: 'delete_account_kept_title',
          children: [
            for (final key in _kept) ...[
              Text(
                text(key),
                style: DeleteAccountCard.bodyStyle.copyWith(
                  color: colorregulartext,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(text('${key}_why'), style: DeleteAccountCard.bodyStyle),
              const SizedBox(height: 10),
            ],
            Text(
              text('delete_account_kept_note'),
              style: DeleteAccountCard.bodyStyle,
            ),
            TextButton(
              key: const ValueKey('delete-account-policy'),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => AppNavigator.pushRoute(
                context,
                MaterialPageRoute(
                  builder: (_) => LegalInformationScreen(
                    titleKey: 'delete_account',
                    bodyKey: 'delete_account_policy_pending',
                    loadDocuments: PublishedContentApi().accountDeletion,
                  ),
                ),
              ),
              child: Text('delete_account_full_policy'.tr()),
            ),
          ],
        ),
      ],
    );
  }
}
