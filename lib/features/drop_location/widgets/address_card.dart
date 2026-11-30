import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:movezo/core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../model/saved_address_model.dart';
import '../provider/drop_location_provider.dart';

class AddressCard extends StatelessWidget {
  final SavedAddressModel address;
  final bool isSelected;
  final DropLocationProvider provider;

  const AddressCard({
    super.key,
    required this.address,
    required this.isSelected,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => provider.selectAddress(address),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? const Color(0xFF2563EB) : Colors.grey.shade100,
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Icon + Title + Name / Phone
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEEF2FF),
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(address.icon, width: 18, height: 18),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      address.titleKey.tr(),
                      style: const TextStyle(
                        fontSize: Fonts.sizeBold,
                        color: Color(0xFF1F1F1F),
                        fontWeight: FontWeight.w700,
                        fontFamily: Fonts.helveticaBold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${address.name} • ${address.phone.localizeDigits(context)}",
                      style: TextStyle(
                        fontSize: Fonts.sizeRegular,
                        color: colorLightBlack,
                        fontWeight: FontWeight.w400,
                        fontFamily: Fonts.helveticaRegular,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Bottom Sub-Box: Address Details
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "label_address".tr(),
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: Color(0xFF4F4F53),
                      fontWeight: FontWeight.w400,
                      fontFamily: Fonts.helveticaRegular,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    address.address.localizeDigits(context),
                    style: const TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: Color(0xFF1F1F1F),
                      fontWeight: FontWeight.w400,
                      fontFamily: Fonts.helveticaRegular,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
