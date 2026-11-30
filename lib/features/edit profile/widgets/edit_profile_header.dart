import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/common_font.dart';

class EditProfileHeader extends StatelessWidget {
  const EditProfileHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.chevron_left, size: 28),
          style: IconButton.styleFrom(backgroundColor: Colors.white),
        ),
        const Spacer(),
        Column(
          children: [
            Text(
              "edit_profile".tr(),
              style: TextStyle(
                color: Color(0xFF1F1F1F),
                fontWeight: FontWeight.w700,
                fontFamily: Fonts.helveticaBold,
                fontSize: Fonts.sizeBold,
              ),
            ),
            Text(
              "profile_subtitle".tr(),
              style: TextStyle(
                color: Color(0xFF1F1F1F),
                fontWeight: FontWeight.w400,
                fontFamily: Fonts.helveticaRegular,
                fontSize: Fonts.sizeRegular,
              ),
            ),
          ],
        ),
        const Spacer(),
        const SizedBox(width: 48),
      ],
    );
  }
}
