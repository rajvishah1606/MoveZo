import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../provider/home_provider.dart';
import '../../profile/provider/profile_provider.dart';
import '../../../core/utils/image_url_resolver.dart';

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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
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
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: primaryGradient,
              ),
              child: SizedBox(
                width: 40,
                height: 40,
                child: ClipOval(
                  child: _HomeProfileImage(imageUrl: profile.profileImage),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HomeProfileImage extends StatelessWidget {
  const _HomeProfileImage({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = ImageUrlResolver.resolve(imageUrl);
    if (resolvedUrl.isEmpty) return _fallback();
    return Image.network(
      resolvedUrl,
      width: 40,
      height: 40,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _fallback(),
    );
  }

  /// Vector person glyph: the bundled User.png is only 40 px, so it blurred
  /// when drawn at 24 dp on high-density screens.
  Widget _fallback() => ColoredBox(
    color: Colors.white,
    child: Center(
      child: SvgPicture.asset(
        'assets/images/profile.svg',
        width: 24,
        height: 24,
        colorFilter: const ColorFilter.mode(Color(0xFF64748B), BlendMode.srcIn),
      ),
    ),
  );
}
