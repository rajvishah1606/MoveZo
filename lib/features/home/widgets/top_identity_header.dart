import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../provider/home_provider.dart';
import '../../profile/provider/profile_provider.dart';

class TopIdentityHeader extends StatelessWidget {
  const TopIdentityHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HomeProvider>();
    final profile = context.watch<ProfileProvider>();

    final user = provider.user;
    final displayName = profile.hasLoaded
        ? profile.fullName
        : user?.fullName ?? '';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  "hello".tr(),
                  style: TextStyle(
                    color: Color(0xFF1F1F1F),
                    fontSize: Fonts.sizeHeading,
                    fontWeight: FontWeight.w700,
                    fontFamily: Fonts.helveticaBold,
                  ),
                ),
                Text(
                  displayName,
                  style: TextStyle(
                    fontSize: Fonts.sizeHeading,
                    fontWeight: FontWeight.w700,
                    fontFamily: Fonts.helveticaBold,
                    foreground: Paint()
                      ..shader = primaryGradient.createShader(
                        const Rect.fromLTWH(0, 0, 150, 30),
                      ),
                  ),
                ),
              ],
            ),
            Text(
              "shipping_query".tr(),
              style: TextStyle(
                color: Color(0xFF75787E),
                fontSize: Fonts.sizeRegular,
                fontWeight: FontWeight.w400,
                fontFamily: Fonts.helveticaRegular,
              ),
            ),
          ],
        ),
        IconButton(
          key: const ValueKey('home-notifications'),
          tooltip: 'my_notifications'.tr(),
          onPressed: () => AppNavigator.push(context, Routes.notifications),
          icon: Image.asset(
            CommonImages.notification,
            color: Colors.grey.shade800,
            width: 24,
            height: 24,
          ),
        ),
      ],
    );
  }
}
