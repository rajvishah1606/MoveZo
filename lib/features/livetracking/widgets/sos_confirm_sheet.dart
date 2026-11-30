import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';

/// The categories `POST /trips/{id}/sos` accepts.
const sosCategories = ['accident', 'medical', 'safety', 'breakdown', 'other'];

/// Asks the customer to confirm an SOS and say what is wrong, so a pocket tap
/// never raises an alert. Returns the category, or null when nothing is sent.
Future<String?> showSosConfirmSheet(BuildContext context) =>
    showMovezoModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const SosConfirmSheet(),
    );

class SosConfirmSheet extends StatefulWidget {
  const SosConfirmSheet({super.key});

  @override
  State<SosConfirmSheet> createState() => _SosConfirmSheetState();
}

class _SosConfirmSheetState extends State<SosConfirmSheet> {
  static const _red = Color(0xFFDC2626);
  String? _category;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        key: const ValueKey('sos-confirm-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('sos_confirm_title'.tr(), style: Fonts.bold()),
          const SizedBox(height: 6),
          Text('sos_confirm_body'.tr(), style: Fonts.regular()),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final category in sosCategories)
                ChoiceChip(
                  key: ValueKey('sos-category-$category'),
                  label: Text('sos_category_$category'.tr()),
                  selected: _category == category,
                  onSelected: (_) => setState(() => _category = category),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('sos-send'),
              style: FilledButton.styleFrom(backgroundColor: _red),
              onPressed: _category == null
                  ? null
                  : () => Navigator.pop(context, _category),
              child: Text('sos_send'.tr()),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              key: const ValueKey('sos-dont-send'),
              onPressed: () => Navigator.pop(context),
              child: Text('sos_dont_send'.tr()),
            ),
          ),
        ],
      ),
    ),
  );
}
