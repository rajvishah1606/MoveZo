import '../../../core/utlis/dob_format.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:flutter/material.dart';
import '../../../core/utils/image_url_resolver.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../edit profile/screens/edit_profile_screen.dart';
import '../../profile/provider/profile_provider.dart';

class MyProfileScreen extends StatelessWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<ProfileProvider>();

    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: "my_profile",
        subtitle: "profile_subtitle",
        actionIcon: CommonImages.editPen,
        onActionTap: () {
          context.read<ProfileProvider>().initControllers();
          AppNavigator.pushRoute(
            context,
            MaterialPageRoute(builder: (_) => const EditProfileScreen()),
          );
        },
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: MovezoLayout.pageHorizontalPadding,
          ),
          child: Column(
            children: [
              // const SizedBox(height: 16),
              // _buildHeader(context),
              // const SizedBox(height: 24),
              _buildLargeAvatar(context),
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildStaticDataField(
                            context,
                            "first_name".tr(),
                            profileState.firstName,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildStaticDataField(
                            context,
                            "last_name".tr(),
                            profileState.lastName,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildStaticDataField(
                      context,
                      "phone".tr(),
                      profileState.phone.localizeDigits(context),
                    ),
                    const SizedBox(height: 16),
                    _buildStaticDataField(
                      context,
                      "dob".tr(),
                      DobFormat.display(
                        profileState.dob,
                      ).localizeDigits(context),
                      icon: Icons.calendar_month_outlined,
                    ),
                    const SizedBox(height: 16),
                    _buildStaticDataField(
                      context,
                      "email".tr(),
                      profileState.email,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLargeAvatar(BuildContext context) {
    final imageUrl = ImageUrlResolver.resolve(
      context.watch<ProfileProvider>().profileImage,
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF2563EB), width: 2),
      ),
      child: CircleAvatar(
        radius: 54,
        backgroundImage: imageUrl.isEmpty ? null : NetworkImage(imageUrl),
        child: imageUrl.isEmpty
            ? const AppImageIcon(
                CommonImages.user,
                color: Color(0xFF64748B),
                size: 54,
              )
            : null,
      ),
    );
  }

  Widget _buildStaticDataField(
    BuildContext context,
    String label,
    String value, {
    IconData? icon,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color(0xFFEFEFEF)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Color(0xFF4F4F53),
                  fontWeight: FontWeight.w400,
                  fontFamily: Fonts.satoshiRegular,
                  fontSize: Fonts.sizeRegular,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: colorregulartext,
                  fontWeight: FontWeight.w400,
                  fontFamily: Fonts.satoshiRegular,
                  fontSize: Fonts.sizeRegular,
                ),
              ),
            ],
          ),
          if (icon != null) Icon(icon, color: Colors.grey.shade400, size: 20),
        ],
      ),
    );
  }
}
