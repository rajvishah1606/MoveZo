import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/core/constants/color_constant.dart';

import '../../../core/constants/common_font.dart';

class QuickActionShortcutsMatrix extends StatelessWidget {
  const QuickActionShortcutsMatrix({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = context.locale;
    final List<Map<String, dynamic>> shortcuts = [
      {
        "title": "book_shipment",
        "subtitle": "Post a new delivery",
        "icon": Icons.add,
        "iconBg": primaryGradient,
        "iconColor": Colors.white,
      },
      {
        "title": "quick_estimate",
        "subtitle": "Get fare instantly",
        "icon": Icons.calculate_outlined,
        "iconBg": const Color(0xFFEFF1FD),
        "iconColor": Colors.black87,
      },
      {
        "title": "my_shipments",
        "subtitle": "Track & Manage",
        "icon": Icons.inventory_2_outlined,
        "iconBg": const Color(0xFFEFF1FD),
        "iconColor": Colors.black87,
      },
      {
        "title": "repeat_order",
        "subtitle": "Book Again",
        "icon": Icons.autorenew,
        "iconBg": const Color(0xFFEFF1FD),
        "iconColor": Colors.black87,
      },
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: List.generate(shortcuts.length, (index) {
          final item = shortcuts[index];

          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: 30,
                        width: 30,
                        decoration: BoxDecoration(
                          color: item["iconBg"] is Color
                              ? item["iconBg"]
                              : null,
                          gradient: item["iconBg"] is Gradient
                              ? item["iconBg"]
                              : null,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          item["icon"],
                          size: 18,
                          color: item["iconColor"],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        (item["title"] as String).tr(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: Fonts.sizeBold,
                          fontFamily: Fonts.helveticaBold,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F1F1F),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          item["subtitle"],
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: const TextStyle(
                            fontSize: Fonts.sizeRegular,
                            fontFamily: Fonts.helveticaRegular,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF4F4F53),
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Vertical Divider
                if (index != shortcuts.length - 1)
                  Container(
                    height: 60,
                    width: 1,
                    color: const Color(0xFFE5E7EB),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
