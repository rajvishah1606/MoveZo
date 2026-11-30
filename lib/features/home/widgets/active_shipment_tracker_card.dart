import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/core/constants/color_constant.dart';
import 'package:movezo/core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/utils/image_url_resolver.dart';
import 'package:movezo/core/utlis/eta_format.dart';

class ActiveShipmentTrackerCard extends StatelessWidget {
  const ActiveShipmentTrackerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Driver & Order Info Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      ImageUrlResolver.resolve(
                        'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=100',
                      ),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'driver_label'.tr(),
                        style: TextStyle(
                          fontSize: Fonts.sizeRegular,
                          color: colorLightBlack,
                          fontFamily: Fonts.helveticaRegular,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            "Mahesh Y.",
                            style: TextStyle(
                              fontSize: Fonts.sizeBold,
                              color: Color(0xFF1F1F1F),
                              fontFamily: Fonts.helveticaBold,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                            size: 16,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            "4.8".localizeDigits(context),
                            style: const TextStyle(
                              fontSize: Fonts.sizeBold,
                              color: Color(0xFF1F1F1F),
                              fontFamily: Fonts.helveticaBold,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            " (240 Trips)".localizeDigits(context),
                            style: TextStyle(
                              fontSize: Fonts.sizeRegular,
                              color: Color(0xFF1F1F1F),
                              fontFamily: Fonts.helveticaRegular,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "vehicle_info_sample".tr(),
                        style: TextStyle(
                          fontSize: Fonts.sizeRegular,
                          color: Color(0xFF1F1F1F),
                          fontFamily: Fonts.helveticaRegular,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "ORD-458921".localizeDigits(context),
                    style: const TextStyle(
                      fontSize: Fonts.sizeBold,
                      color: Color(0xFF1F1F1F),
                      fontFamily: Fonts.helveticaBold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Color(0xFF28AD00).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      "in_transit".tr(),
                      style: TextStyle(
                        color: Color(0xFF28AD00),
                        fontSize: Fonts.sizeBold,
                        fontFamily: Fonts.helveticaBold,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),

          // 2. Route Timeline & Contact Action Buttons
          Row(
            children: [
              Expanded(
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      SizedBox(
                        width: 12,
                        child: Column(
                          children: [
                            const SizedBox(height: 4),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: colorsecondary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Expanded(
                              child: Container(
                                width: 1.5,
                                color: Colors.grey.shade300,
                              ),
                            ),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(height: 22),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "warehouse_sample".tr(),
                              style: const TextStyle(
                                fontSize: Fonts.sizeBold,
                                color: Color(0xFF1D1D1D),
                                fontFamily: Fonts.helveticaBold,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "hub_sample".tr(),
                              style: const TextStyle(
                                fontSize: Fonts.sizeBold,
                                color: Color(0xFF1D1D1D),
                                fontFamily: Fonts.helveticaBold,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Today • 03:45 PM".localizeDigits(context),
                              style: TextStyle(
                                fontSize: Fonts.sizeRegular,
                                color: colorLightBlack,
                                fontFamily: Fonts.helveticaRegular,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Action Buttons (Call & Chat)
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: primaryGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      onPressed: () {},
                      icon: const AppImageIcon(
                        CommonImages.phone,
                        color: Colors.white,
                        size: 20,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF18181B),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      onPressed: () {},
                      icon: const AppImageIcon(
                        CommonImages.chat_Square,
                        color: Colors.white,
                        size: 20,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),

          // 3. ETA & Remaining Distance Summary
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "eta_label".tr(),
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: colorLightBlack,
                      fontFamily: Fonts.helveticaRegular,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    EtaFormat.approxText("02:15 PM").localizeDigits(context),
                    style: TextStyle(
                      fontSize: Fonts.sizeBold,
                      color: Color(0xFF1648FF),
                      fontFamily: Fonts.helveticaBold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "1h 45m left".localizeDigits(context),
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: colorLightBlack,
                      fontFamily: Fonts.helveticaRegular,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "distance_label".tr(),
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: colorLightBlack,
                      fontFamily: Fonts.helveticaRegular,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "2KM".localizeDigits(context),
                    style: TextStyle(
                      fontSize: Fonts.sizeBold,
                      color: Color(0xFF1648FF),
                      fontFamily: Fonts.helveticaBold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'left_label'.tr(),
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: colorLightBlack,
                      fontFamily: Fonts.helveticaRegular,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 4. Custom Progress Line with Pin Indicator
          Stack(
            alignment: Alignment.centerLeft,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: 0.35,
                  backgroundColor: Color(0xFFE2E8F0),
                  valueColor: AlwaysStoppedAnimation<Color>(colorsecondary),
                  minHeight: 4,
                ),
              ),
              FractionallySizedBox(
                widthFactor: 0.35,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: colorsecondary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 5. Milestone Nodes
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMilestoneStatusNode(
                "status_booked".tr(),
                isCompleted: true,
              ),
              _buildMilestoneStatusNode(
                "status_assigned".tr(),
                isCompleted: true,
              ),
              _buildMilestoneStatusNode(
                "status_transit".tr(),
                isCompleted: false,
              ),
              _buildMilestoneStatusNode(
                "status_delivered".tr(),
                isCompleted: false,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMilestoneStatusNode(String text, {required bool isCompleted}) {
    return Row(
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: isCompleted ? colorsecondary : Colors.transparent,
            shape: BoxShape.circle,
            border: isCompleted
                ? null
                : Border.all(color: Colors.grey.shade400, width: 2),
          ),
          child: isCompleted
              ? const Icon(Icons.check_rounded, color: Colors.white, size: 12)
              : null,
        ),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: Fonts.sizeBold,
            fontWeight: FontWeight.w600,
            color: isCompleted ? const Color(0xFF1E293B) : Colors.grey.shade500,
          ),
        ),
      ],
    );
  }
}
