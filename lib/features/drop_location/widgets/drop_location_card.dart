import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:movezo/core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../provider/drop_location_provider.dart';

class DropLocationCard extends StatelessWidget {
  final DropLocationProvider provider;

  const DropLocationCard({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.grey.shade300, width: 1.5),
            ),
            child: const AppImageIcon(
              CommonImages.map_icon,
              color: Colors.black,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "label_to".tr(),
                  style: TextStyle(
                    fontSize: Fonts.sizeRegular,
                    color: Color(0xFF4F4F53),
                    fontWeight: FontWeight.w400,
                    fontFamily: Fonts.helveticaRegular,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  provider.currentDropLocation.localizeDigits(context),
                  style: TextStyle(
                    fontSize: Fonts.sizeRegular,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF1F1F1F),
                    fontFamily: Fonts.helveticaRegular,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
