import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../constants/common_font.dart';
import '../constants/common_images.dart';
import 'movezo_bottom_sheet.dart';

/// Translation keys of the restricted items (Figma "Restricted Items"), in
/// reading order: the first ten fill the left column, the rest the right.
const restrictedItemKeys = [
  'restricted_pornographic',
  'restricted_dry_ice',
  'restricted_body_parts',
  'restricted_explosives',
  'restricted_firearms',
  'restricted_flammables',
  'restricted_livestock',
  'restricted_pets',
  'restricted_dangerous',
  'restricted_hazardous',
  'restricted_radioactive',
  'restricted_jewellery',
  'restricted_currency',
  'restricted_gems',
  'restricted_gambling',
  'restricted_lottery',
  'restricted_extinguishers',
  'restricted_cigarettes_alcohol',
  'restricted_illegal',
  'restricted_narcotics',
];

const _red = Color(0xFFEF4444);
const _title = Color(0xFF1F1F1F);
const _muted = Color(0xFF6B7280);

/// The "Restricted Items" sheet behind the Prohibited Goods Policy link:
/// what an order must not contain.
Future<void> showProhibitedItemsSheet(BuildContext context) =>
    showMovezoModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const ProhibitedItemsSheet(),
    );

class ProhibitedItemsSheet extends StatelessWidget {
  const ProhibitedItemsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final half = restrictedItemKeys.length ~/ 2;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          key: const ValueKey('prohibited-items-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'restricted_title'.tr(),
                          style: const TextStyle(
                            fontFamily: Fonts.fontFamily,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: _title,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'restricted_subtitle'.tr(),
                          style: const TextStyle(
                            fontFamily: Fonts.fontFamily,
                            fontSize: 14,
                            color: _muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  InkWell(
                    key: const ValueKey('prohibited-items-close'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: const Icon(Icons.close, size: 20, color: _title),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const _WarningBanner(),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _ItemColumn(
                      keys: restrictedItemKeys.sublist(0, half),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ItemColumn(keys: restrictedItemKeys.sublist(half)),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const ValueKey('prohibited-items-ok'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.pop(context),
                  child: Ink(
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF1648FF), Color(0xFF262AC1)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'restricted_ok'.tr(),
                          style: const TextStyle(
                            fontFamily: Fonts.fontFamily,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(
                          Icons.arrow_forward,
                          color: Colors.white,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The pink banner picture (`restricted_banner.png`, 372 × 124) with the
/// warning icon and text over its empty left side.
class _WarningBanner extends StatelessWidget {
  const _WarningBanner();

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: AspectRatio(
      aspectRatio: 372 / 124,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            CommonImages.restrictedBanner,
            key: const ValueKey('prohibited-items-banner'),
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
          ),
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: 0.58,
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: _red,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.priority_high,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'restricted_banner'.tr(),
                      style: const TextStyle(
                        fontFamily: Fonts.fontFamily,
                        fontSize: 15,
                        height: 1.3,
                        color: Color(0xFF4B4B52),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ItemColumn extends StatelessWidget {
  const _ItemColumn({required this.keys});

  final List<String> keys;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final key in keys)
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  ', style: TextStyle(fontSize: 14, color: _title)),
              Expanded(
                child: Text(
                  key.tr(),
                  key: ValueKey(key),
                  style: const TextStyle(
                    fontFamily: Fonts.fontFamily,
                    fontSize: 14,
                    height: 1.25,
                    color: _title,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
