import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_images.dart';

class BottomReferralBox extends StatelessWidget {
  const BottomReferralBox({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 90,
      decoration: BoxDecoration(
        color: colorPrimary,
        borderRadius: BorderRadius.circular(16),
        image: const DecorationImage(
          image: AssetImage(CommonImages.banner3),
          fit: BoxFit.fill,
        ),
      ),
    );
  }
}
