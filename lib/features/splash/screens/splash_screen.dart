import 'package:movezo/routes/app_navigator.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:movezo/core/widgets/movezo_logo.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../login/screens/login_screen.dart';
import '../provider/splash_provider.dart';
import '../widgets/benefit_arc.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SplashProvider(),
      child: Consumer<SplashProvider>(
        builder: (context, provider, child) {
          final currentItem = provider.onboardingPages[provider.currentPage];
          final title = currentItem.titleKey.tr();
          final subtitle = currentItem.subtitleKey.tr();
          // The word shown in blue, per language.
          final highlightedTitle =
              (provider.currentPage == 1
                      ? 'ob_title_2_highlight'
                      : 'ob_title_3_highlight')
                  .tr();

          // Text and cards sit on the onboarding photos (white backgrounds),
          // so this screen keeps its light design in dark mode.
          return Scaffold(
            backgroundColor: colorWhite,
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxPhoneWidth),
                child: SafeArea(
                  child: Stack(
                    children: [
                      /// IMAGE ONLY
                      PageView.builder(
                        controller: provider.pageController,
                        itemCount: provider.onboardingPages.length,
                        onPageChanged: provider.updatePage,
                        itemBuilder: (context, index) {
                          return Image.asset(
                            provider.onboardingPages[index].imagePath,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            alignment: Alignment.center,
                            filterQuality: FilterQuality.high,
                          );
                        },
                      ),

                      /// CONTENT (FIXED)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: MovezoLayout.pageHorizontalPadding,
                        ),
                        child: Column(
                          children: [
                            if (provider.currentPage == 0) ...[
                              const SizedBox(height: 40),
                              const Center(child: MovezoLogo()),
                            ] else ...[
                              const SizedBox(height: 50),
                              Align(
                                alignment: Alignment.topLeft,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Each title line stays whole: the text
                                    // only breaks where the title has a line
                                    // break, and scales down a little when a
                                    // line is wider than the screen.
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.topLeft,
                                      child: RichText(
                                        textScaler: MediaQuery.textScalerOf(
                                          context,
                                        ).clamp(maxScaleFactor: 1.15),
                                        text: TextSpan(
                                          style: TextStyle(
                                            fontSize: 30,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: Fonts.satoshiBold,
                                            height: 34 / 30,
                                            color: Colors.black,
                                          ),
                                          children: _highlightText(
                                            title,
                                            highlightedTitle,
                                            _lightPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    RichText(
                                      textScaler: MediaQuery.textScalerOf(
                                        context,
                                      ).clamp(maxScaleFactor: 1.15),
                                      text: TextSpan(
                                        style: TextStyle(
                                          fontSize: Fonts.sizeRegular,
                                          color: const Color(0xFF4C4C4C),
                                          height: 14 / Fonts.sizeRegular,
                                          fontWeight: FontWeight.w400,
                                          fontFamily: Fonts.satoshiRegular,
                                        ),
                                        children: provider.currentPage == 2
                                            ? _highlightText(
                                                subtitle,
                                                'ob_subtitle_3_highlight'.tr(),
                                                _lightSecondary,
                                                italic: true,
                                              )
                                            : [TextSpan(text: subtitle)],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 25),
                              if (provider.currentPage == 1)
                                const _LogisticsBenefitsOverlay(),
                              if (provider.currentPage == 2)
                                const _DeliveryBenefitsOverlay(),
                            ],

                            const Spacer(),

                            /// PAGE INDICATOR
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                provider.onboardingPages.length,
                                (index) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4.5,
                                  ),
                                  width: provider.currentPage == index
                                      ? 22
                                      : 12,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: provider.currentPage == index
                                        ? _lightPrimary
                                        : Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 19),

                            /// BUTTON
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF1648FF),
                                      Color(0xFF262AC1),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: () {
                                    provider.nextPage(context, () {
                                      AppNavigator.pushReplacementRoute(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => const LoginScreen(),
                                        ),
                                      );
                                    });
                                  },
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        currentItem.buttonTextKey.tr(),
                                        style: TextStyle(
                                          color: colorWhite,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        Icons.arrow_forward,
                                        color: colorWhite,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 19),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// On desktop/web the onboarding keeps the phone layout instead of stretching
/// the artwork and cards across the whole window.
const double _maxPhoneWidth = 480;

/// The light-mode blues: this screen keeps its light design in dark mode.
const _lightPrimary = Color(0xFF1E40AF);
const _lightSecondary = Color(0xFF1648FF);

List<InlineSpan> _highlightText(
  String text,
  String highlightedText,
  Color color, {
  bool italic = false,
}) {
  final start = highlightedText.isEmpty ? -1 : text.indexOf(highlightedText);
  if (start < 0) return [TextSpan(text: text)];
  final end = start + highlightedText.length;
  final style = TextStyle(color: color, fontWeight: FontWeight.w700);
  return [
    if (start > 0) TextSpan(text: text.substring(0, start)),
    // Satoshi ships no italic face, so skew the glyphs for a real slant.
    if (italic)
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: Transform(
          transform: Matrix4.skewX(-0.2),
          alignment: Alignment.bottomCenter,
          child: Text(
            text.substring(start, end),
            style: style.copyWith(
              fontSize: Fonts.sizeRegular,
              height: 14 / Fonts.sizeRegular,
              fontFamily: Fonts.satoshiBold,
            ),
          ),
        ),
      )
    else
      TextSpan(text: text.substring(start, end), style: style),
    if (end < text.length) TextSpan(text: text.substring(end)),
  ];
}

class _LogisticsBenefitsOverlay extends StatelessWidget {
  const _LogisticsBenefitsOverlay();

  // Figma `iPhone 17 - 13`, relative to the top-left of the 352px content
  // column and Easy Booking's top: three 50px cards of 119 / 137 / 137px.
  static const _bookingWidth = 119.0;
  static const _bookingRight = 70.0;
  static const _trackingWidth = 137.0;
  static const _trackingTop = 81.0;
  static const _safeWidth = 137.0;
  // Safe & Reliable hangs 7px past the right page gutter.
  static const _safeRight = -7.0;
  static const _safeTop = 141.0;
  static const _cardHeight = 50.0;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: BenefitArc.maxOverlayWidth),
        child: SizedBox(
          height: _safeTop + _cardHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final bookingLeft = width - _bookingRight - _bookingWidth;
              final safeLeft = width - _safeRight - _safeWidth;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // The arc leaves 8px above the Real-time card, passes
                  // through Easy Booking's middle and meets Safe & Reliable
                  // 9px above it. It is beneath the cards.
                  Positioned.fill(
                    child: BenefitArc(
                      start: const Offset(53, _trackingTop - 8),
                      through: Offset(bookingLeft + _bookingWidth / 2, 21),
                      end: Offset(safeLeft + 106, _safeTop - 9),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: _bookingRight,
                    child: _BenefitCard(
                      width: _bookingWidth,
                      icon: CommonImages.Smart_Logistics,
                      title: 'splash_easy_booking'.tr(),
                      subtitle: 'splash_easy_booking_subtitle'.tr(),
                    ),
                  ),
                  Positioned(
                    top: _trackingTop,
                    left: 0,
                    child: _BenefitCard(
                      width: _trackingWidth,
                      icon: CommonImages.Smart_Logistics,
                      title: 'splash_realtime_tracking'.tr(),
                      subtitle: 'splash_realtime_tracking_subtitle'.tr(),
                    ),
                  ),
                  Positioned(
                    top: _safeTop,
                    right: _safeRight,
                    child: _BenefitCard(
                      width: _safeWidth,
                      icon: CommonImages.Smart_Logistics,
                      title: 'splash_safe_reliable'.tr(),
                      subtitle: 'splash_safe_reliable_subtitle'.tr(),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A Figma benefit card: 10px padding, a 23px blue tile holding a 15px
/// icon, 4px to the text, a 10px title over up to two 8px lines.
class _BenefitCard extends StatelessWidget {
  const _BenefitCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final double width;
  final String icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 23,
            height: 23,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _lightSecondary,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Image.asset(
              icon,
              width: 15,
              height: 15,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Shrinks a little rather than cutting a long title (e.g. in
                // Hindi or Gujarati).
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1F1F1F),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 8,
                    height: 1,
                    color: Color(0xFF1F1F1F),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryBenefitsOverlay extends StatelessWidget {
  const _DeliveryBenefitsOverlay();

  /// Figma `iPhone 17 - 14`: 85px-wide items.
  static const _itemWidth = 85.0;

  /// The least room kept for a divider between two items.
  static const _minDividerGap = 16.0;

  @override
  Widget build(BuildContext context) {
    // Items are spread across the column with 1px dividers centred between
    // them, 10px in from the page gutter.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 85px, or narrower on a small phone so the row never overflows.
          final itemWidth = ((constraints.maxWidth - 2 * _minDividerGap) / 3)
              .clamp(0.0, _itemWidth);
          return Row(
            // The tiles line up at the top whatever their labels wrap to.
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FeatureItem(
                width: itemWidth,
                icon: CommonImages.On_time_Delivery,
                iconSize: 26,
                label: 'ob_feature_on_time'.tr(),
              ),
              const Expanded(child: _FeatureDivider()),
              _FeatureItem(
                width: itemWidth,
                icon: CommonImages.rupees,
                iconSize: 23,
                label: 'ob_feature_best_price'.tr(),
              ),
              const Expanded(child: _FeatureDivider()),
              _FeatureItem(
                width: itemWidth,
                icon: CommonImages.support_services,
                iconSize: 26,
                label: 'ob_feature_support'.tr(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FeatureDivider extends StatelessWidget {
  const _FeatureDivider();

  @override
  Widget build(BuildContext context) {
    // 4px below the top of the 50px tiles.
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Center(
        child: Container(width: 1, height: 74, color: const Color(0xFFE7E7E7)),
      ),
    );
  }
}

class _FeatureItem extends StatelessWidget {
  const _FeatureItem({
    required this.width,
    required this.icon,
    required this.iconSize,
    required this.label,
  });

  final double width;
  final String icon;
  final double iconSize;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(
        children: [
          // A 50px tile, the label 10px below it.
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1F000000),
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Image.asset(
              icon,
              color: _lightSecondary,
              width: iconSize,
              height: iconSize,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: Fonts.sizeRegular,
              height: 1.05,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F1F1F),
            ),
          ),
        ],
      ),
    );
  }
}
