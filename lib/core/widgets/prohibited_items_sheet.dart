import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../constants/color_constant.dart';
import '../constants/common_font.dart';

/// The items a customer may not send (Figma "Restricted Items" 3:15017),
/// opened from "Prohibited Goods Policy" next to Find Driver. The full
/// policy stays one tap away through [onReadPolicy].
const prohibitedItemKeys = [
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
  'restricted_tobacco_alcohol',
  'restricted_illegal_goods',
  'restricted_narcotics',
];

Future<void> showProhibitedItemsSheet(
  BuildContext context, {
  VoidCallback? onReadPolicy,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (sheetContext) => ProhibitedItemsSheet(
    onReadPolicy: onReadPolicy == null
        ? null
        : () {
            Navigator.pop(sheetContext);
            onReadPolicy();
          },
  ),
);

class ProhibitedItemsSheet extends StatelessWidget {
  const ProhibitedItemsSheet({super.key, this.onReadPolicy});

  final VoidCallback? onReadPolicy;

  @override
  Widget build(BuildContext context) {
    final half = (prohibitedItemKeys.length / 2).ceil();
    Widget column(Iterable<String> keys) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final key in keys)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  ', style: TextStyle(color: Color(0xFF333333))),
                  Expanded(
                    child: Text(
                      key.tr(),
                      style: const TextStyle(
                        fontFamily: Fonts.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF333333),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const ValueKey('prohibited-items-sheet'),
        padding: const EdgeInsets.fromLTRB(25, 20, 25, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'restricted_title'.tr(),
                        style: const TextStyle(
                          fontFamily: Fonts.helveticaBold,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F1F1F),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'restricted_subtitle'.tr(),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF75787E),
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  key: const ValueKey('prohibited-items-close'),
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFEFEFEF)),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: Color(0xFF1F1F1F),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Figma warning banner: red danger circle, text, illustration.
            Container(
              height: 62,
              decoration: BoxDecoration(
                color: const Color(0xFFFDE3E8),
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF383C),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.error_outline_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'restricted_banner'.tr(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: Fonts.fontFamily,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF4F4F53),
                      ),
                    ),
                  ),
                  // Cropped from the left so the warning text keeps room
                  // for all its lines on narrow phones.
                  Image.asset(
                    'assets/images/restricted_items_banner.png',
                    height: 62,
                    width: 130,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                column(prohibitedItemKeys.take(half)),
                const SizedBox(width: 12),
                column(prohibitedItemKeys.skip(half)),
              ],
            ),
            if (onReadPolicy != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('prohibited-items-policy'),
                  onPressed: onReadPolicy,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text('restricted_read_policy'.tr()),
                ),
              ),
            const SizedBox(height: 10),
            SizedBox(
              height: 45,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: primaryGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: TextButton(
                  key: const ValueKey('prohibited-items-ok'),
                  onPressed: () => Navigator.pop(context),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'restricted_ok'.tr(),
                        style: const TextStyle(
                          fontFamily: Fonts.helveticaBold,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
