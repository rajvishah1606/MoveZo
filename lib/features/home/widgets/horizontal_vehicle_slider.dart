import 'package:flutter/material.dart';
import '../../../core/constants/common_font.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../../core/utlis/localization_extension.dart';
import '../provider/home_provider.dart';

class HorizontalVehicleSlider extends StatelessWidget {
  const HorizontalVehicleSlider({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = context.locale;
    final homeState = context.watch<HomeProvider>();

    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: homeState.vehicles.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final item = homeState.vehicles[index];
          final bool isSelected = homeState.selectedVehicleIndex == index;

          return GestureDetector(
            onTap: () => homeState.selectVehicle(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 82,
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFEFF6FF) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF2563EB)
                      : Colors.grey.shade200,
                  width: isSelected ? 2 : 1,
                ),
              ),
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    item.icon,
                    color: isSelected
                        ? const Color(0xFF2563EB)
                        : Colors.grey.shade700,
                    size: 28,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.title.tr(),
                    style: const TextStyle(
                      fontSize: Fonts.sizeBold,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.capacity.tr().localizeDigits(
                      context,
                    ), // FIXED: Added .tr() before digit localization
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: Colors.grey.shade500,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
