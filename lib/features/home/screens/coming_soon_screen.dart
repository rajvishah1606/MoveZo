import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../../../routes/app_navigator.dart';

/// Phase 1 placeholder page for Other Services that are not live yet.
///
/// Notify me calls [onNotify] (the caller shows the toast) and closes the
/// page; Not now and back just close it.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({
    required this.titleKey,
    required this.imagePath,
    required this.onNotify,
    super.key,
  });

  /// Localization key of the service name, e.g. `marketplace`.
  final String titleKey;
  final String imagePath;
  final VoidCallback onNotify;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: colorbackground,
    appBar: CommonAppBar(title: titleKey),
    body: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: MovezoLayout.pageHorizontalPadding,
        vertical: 40,
      ),
      child: Column(
        children: [
          Container(
            width: 140,
            height: 140,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFF2F2F2)),
            ),
            child: Image.asset(
              imagePath,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 30),
          Text(
            'coming_soon_title'.tr(args: [titleKey.tr()]),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: Fonts.fontFamily,
              fontSize: Fonts.sizeHeading,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F1F1F),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'coming_soon_body'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: Fonts.fontFamily,
              fontSize: Fonts.sizeRegular,
              fontWeight: FontWeight.w400,
              color: Color(0xFF4F4F53),
              height: 1.45,
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: Container(
      decoration: movezoBottomSurfaceDecoration,
      padding: const EdgeInsets.fromLTRB(
        MovezoLayout.pageHorizontalPadding,
        20,
        MovezoLayout.pageHorizontalPadding,
        10,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MovezoSheetPrimaryButton(
            key: const ValueKey('coming-soon-notify'),
            label: 'coming_soon_notify_me'.tr(),
            onPressed: () {
              onNotify();
              AppNavigator.pop(context);
            },
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              key: const ValueKey('coming-soon-not-now'),
              onPressed: () => AppNavigator.pop(context),
              child: Text(
                'coming_soon_not_now'.tr(),
                style: const TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: Fonts.sizeRegular,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF4F4F53),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
