import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../features/profile/screens/legal_information_screen.dart';
import '../../routes/app_navigator.dart';
import '../constants/color_constant.dart';
import '../constants/common_font.dart';
import '../services/published_content.dart';
import 'prohibited_items_sheet.dart';

/// Legal documents the customer app links to (T&C touchpoints sheet).
///
/// Terms, Privacy and Flex 15 load their own content. Cancellation, refund,
/// prohibited goods and grievance load their legal document by slug and,
/// until the admin publishes it, the customer Terms that include it.
enum LegalDocument {
  termsOfService('terms_and_conditions', 'terms_content_pending'),
  privacy('privacy_policy', 'privacy_content_pending'),
  cancellation('legal_cancellation_policy', 'legal_content_pending'),
  refund('legal_refund_policy', 'legal_content_pending'),
  prohibitedGoods('legal_prohibited_goods', 'legal_content_pending'),
  homeShiftingTerms('legal_home_shifting_terms', 'legal_content_pending'),
  grievance('legal_grievance_officer', 'legal_content_pending'),
  flexTerms('flex_full_terms', 'flex_terms_pending');

  const LegalDocument(this.titleKey, this.bodyKey);

  final String titleKey;
  final String bodyKey;

  Future<List<PublishedContent>> Function()? get loader => switch (this) {
    termsOfService => PublishedContentApi().termsAndConditions,
    privacy => PublishedContentApi().privacyPolicies,
    flexTerms => PublishedContentApi().flexTerms,
    // Own document when published, else the Terms that contain it.
    cancellation => () => PublishedContentApi().legalDocumentOrTerms(
      'cancellation',
    ),
    refund => () => PublishedContentApi().legalDocumentOrTerms('refund'),
    prohibitedGoods => () => PublishedContentApi().legalDocumentOrTerms(
      'prohibited-goods',
    ),
    grievance => () => PublishedContentApi().legalDocumentOrTerms('grievance'),
    // Home shifting is not part of the launch.
    homeShiftingTerms => null,
  };
}

/// Opens [document] in the shared legal page. Prohibited goods first shows
/// the Figma list of restricted items, with the full policy behind a link.
Future<void> openLegalDocument(BuildContext context, LegalDocument document) =>
    document == LegalDocument.prohibitedGoods
    ? showProhibitedItemsSheet(
        context,
        onReadPolicy: () => _openLegalPage(context, document),
      )
    : _openLegalPage(context, document);

Future<void> _openLegalPage(BuildContext context, LegalDocument document) =>
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => LegalInformationScreen(
          titleKey: document.titleKey,
          bodyKey: document.bodyKey,
          loadDocuments: document.loader,
        ),
      ),
    );

TextStyle _linkStyle(double size) => TextStyle(
  fontFamily: Fonts.fontFamily,
  fontSize: size,
  fontWeight: FontWeight.w600,
  color: colorsecondary,
  decoration: TextDecoration.underline,
  decorationColor: colorsecondary,
);

List<InlineSpan> _spans(
  BuildContext context,
  String lead,
  List<LegalDocument> documents,
  double size,
  String joiner,
  String tail,
) => [
  TextSpan(text: lead),
  for (final (i, doc) in documents.indexed) ...[
    if (i > 0) TextSpan(text: joiner),
    TextSpan(
      text: doc.titleKey.tr(),
      style: _linkStyle(size),
      recognizer: TapGestureRecognizer()
        ..onTap = () => openLegalDocument(context, doc),
    ),
  ],
  if (tail.isNotEmpty) TextSpan(text: tail),
];

/// "☐ I agree to the {link} and {link}" — a required-consent checkbox. The
/// document names open the document without toggling the box. [error] shows
/// in red under the row (e.g. after a submit attempt without ticking).
class LegalConsentRow extends StatelessWidget {
  const LegalConsentRow({
    required this.lead,
    required this.documents,
    required this.value,
    required this.onChanged,
    this.tail = '',
    this.error,
    this.fontSize = 12,
    super.key,
  });

  /// Text before the first link, e.g. "I agree to the ".
  final String lead;
  final List<LegalDocument> documents;
  final String tail;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? error;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: Checkbox(
              key: const ValueKey('legal-consent-checkbox'),
              value: value,
              activeColor: colorsecondary,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: (v) => onChanged(v ?? false),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: fontSize,
                    color: const Color(0xFF4F4F53),
                    height: 1.4,
                  ),
                  children: _spans(
                    context,
                    lead,
                    documents,
                    fontSize,
                    'legal_and'.tr(),
                    tail,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(left: 36, top: 2),
          child: Text(
            error!,
            key: const ValueKey('legal-consent-error'),
            style: TextStyle(
              fontFamily: Fonts.fontFamily,
              fontSize: 11,
              color: Colors.red.shade700,
            ),
          ),
        ),
    ],
  );
}

/// Read-only inline notice with document links, no checkbox.
class LegalNotice extends StatelessWidget {
  const LegalNotice({
    required this.lead,
    required this.documents,
    this.tail = '',
    this.fontSize = 11,
    this.textAlign = TextAlign.start,
    super.key,
  });

  final String lead;
  final List<LegalDocument> documents;
  final String tail;
  final double fontSize;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      style: TextStyle(
        fontFamily: Fonts.fontFamily,
        fontSize: fontSize,
        color: const Color(0xFF6B6F76),
        height: 1.4,
      ),
      children: _spans(
        context,
        lead,
        documents,
        fontSize,
        'legal_and'.tr(),
        tail,
      ),
    ),
    textAlign: textAlign,
  );
}

/// "Terms · Privacy · Refund Policy · Grievance Officer" footer of Help &
/// Support: view-only links.
class LegalLinksFooter extends StatelessWidget {
  const LegalLinksFooter({super.key});

  static const documents = [
    LegalDocument.termsOfService,
    LegalDocument.privacy,
    LegalDocument.refund,
    LegalDocument.grievance,
  ];

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 6,
    runSpacing: 4,
    children: [
      for (final (i, doc) in documents.indexed) ...[
        if (i > 0) const Text('·', style: TextStyle(color: Color(0xFF9E9E9E))),
        InkWell(
          key: ValueKey('legal-footer-${doc.name}'),
          onTap: () => openLegalDocument(context, doc),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(doc.titleKey.tr(), style: _linkStyle(11)),
          ),
        ),
      ],
    ],
  );
}
