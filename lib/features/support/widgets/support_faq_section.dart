import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../model/support_catalog.dart';
import '../model/support_faq.dart';
import '../provider/support_faq_provider.dart';
import 'support_widgets.dart';

const _answerFill = Color(0xFFEEF2FF);

/// Lower-case, underscore-separated form of a category label so API values
/// like "Bookings & Orders" and `bookings_orders` compare equal.
String _normalise(String? value) => (value ?? '')
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
    .replaceAll(RegExp(r'^_+|_+$'), '');

/// FAQs for [category]: the ones the API tags with that category, or every
/// FAQ when none is tagged for it (the list is not always categorised).
List<SupportFaq> faqsForCategory(
  Iterable<SupportFaq> faqs,
  SupportCategory category,
) {
  final wanted = {_normalise(category.apiCategory), _normalise(category.id)};
  final tagged = faqs
      .where((faq) => wanted.contains(_normalise(faq.category)))
      .toList();
  return tagged.isNotEmpty ? tagged : faqs.toList();
}

/// "FAQs" heading and accordion shown under a category's issues (Figma
/// iPhone 17 – 141): white cards with the question and a chevron; opening one
/// shows its answer in a pale-blue box. Several can be open at once. Nothing
/// is drawn while loading, when there are no FAQs or when loading fails, so
/// the page never shows an error for an optional section.
class SupportFaqSection extends StatefulWidget {
  const SupportFaqSection({required this.category, this.provider, super.key});

  final SupportCategory category;

  /// Injected in tests; otherwise the section loads its own.
  final SupportFaqProvider? provider;

  @override
  State<SupportFaqSection> createState() => _SupportFaqSectionState();
}

class _SupportFaqSectionState extends State<SupportFaqSection> {
  late final SupportFaqProvider _provider =
      widget.provider ?? SupportFaqProvider();
  final _open = <int>{};

  @override
  void initState() {
    super.initState();
    _provider.load();
  }

  @override
  void dispose() {
    if (widget.provider == null) _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _provider,
    builder: (context, _) {
      final faqs = faqsForCategory(_provider.items, widget.category);
      if (faqs.isEmpty) return const SizedBox.shrink();
      return Column(
        key: const ValueKey('support-faq-section'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 22),
          Text('support_faqs'.tr(), style: supportText(13, FontWeight.w700)),
          const SizedBox(height: 12),
          for (final faq in faqs) ...[
            _FaqTile(
              faq: faq,
              expanded: _open.contains(faq.id),
              onTap: () => setState(() {
                _open.contains(faq.id)
                    ? _open.remove(faq.id)
                    : _open.add(faq.id);
              }),
            ),
            const SizedBox(height: 8),
          ],
        ],
      );
    },
  );
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({
    required this.faq,
    required this.expanded,
    required this.onTap,
  });

  final SupportFaq faq;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SupportCard(
    key: ValueKey('support-faq-${faq.id}'),
    // A plain tap target (no InkWell) so opening a FAQ does not flash the
    // grey ripple / highlight over the card.
    padding: EdgeInsets.zero,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    faq.question,
                    style: supportText(12, FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 22,
                  color: supportTitle,
                ),
              ],
            ),
            if (expanded) ...[
              const SizedBox(height: 10),
              Container(
                key: ValueKey('support-faq-answer-${faq.id}'),
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _answerFill,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  faq.answer,
                  style: supportText(11, FontWeight.w400, supportTitle),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
