import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/core/constants/color_constant.dart';
import 'package:movezo/core/utils/app_logger.dart';

import '../../drop_location/screens/drop_location_screen.dart';

class VehicleSubmitActionRow extends StatelessWidget {
  const VehicleSubmitActionRow({super.key, this.onCalendarTap});

  final VoidCallback? onCalendarTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 54,
            child: Container(
              decoration: BoxDecoration(
                gradient: primaryGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ElevatedButton.icon(
                onPressed: () {
                  AppNavigator.pushRoute(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const DropLocationScreen(),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const AppImageIcon(
                  CommonImages.search_icon,
                  color: Colors.white,
                ),
                label: Text(
                  "find_vehicle".tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          height: 54,
          width: 54,
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(12),
          ),
          child: IconButton(
            icon: const AppImageIcon(
              CommonImages.calendar_icon,
              color: Colors.white,
            ),
            onPressed: () async {
              final DateTime? pickedDate = await showDatePicker(
                context: context,
                initialEntryMode: DatePickerEntryMode.calendarOnly,
                initialDate: DateTime.now(),
                firstDate: DateTime.now(),
                lastDate: DateTime(2100),
              );

              if (pickedDate != null) {
                AppLogger.debug(pickedDate);
              }
            },
          ),
        ),
      ],
    );
  }
}
