import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/utlis/utlis.dart';
import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../screens/coming_soon_screen.dart';

/// Tile destinations: a tile marked [soon] is not tappable; otherwise a tile
/// with a [route] opens it and one without opens [ComingSoonScreen]. Every
/// tile is marked Soon (2026-11-17); Home / Office Shifting keep their routes
/// for when they launch.
class _ServiceItem {
  const _ServiceItem({
    required this.titleKey,
    required this.imagePath,
    this.route,
    this.soon = false,
  });

  final String titleKey;
  final String imagePath;
  final String? route;

  /// Shows "Soon" text in the top-right corner and a greyed title.
  final bool soon;
}

/// Title colour of a "Soon" tile.
const Color _soonTitleColor = Color(0xFF9E9E9E);

/// "Soon" pill background: design `#C5C8FF80` (`#C5C8FF` at 50% alpha).
const Color _soonBadgeColor = Color(0x80C5C8FF);

/// Light grey fill inside a "Soon" tile so it reads as not yet available.
const Color _soonCardColor = Color(0xFFEEEEEE);

class ServicesGridMatrix extends StatelessWidget {
  const ServicesGridMatrix({
    super.key,
    this.showToast = Utils.showToastMessage,
  });

  /// Fixed tile height: the "Soon" pill strip, 42 px artwork and a two-line
  /// label.
  static const double tileHeight = 108;

  /// Top strip kept free for the "Soon" text so it never covers the artwork.
  static const double soonStripHeight = 14;

  /// Injectable so widget tests do not hit the native toast channel.
  final void Function(String message) showToast;

  void _openComingSoon(BuildContext context, _ServiceItem item) {
    AppNavigator.pushRoute<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ComingSoonScreen(
          titleKey: item.titleKey,
          imagePath: item.imagePath,
          onNotify: () => showToast('coming_soon_notify_toast'.tr()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const servicesList = [
      _ServiceItem(
        titleKey: 'home_shifting',
        imagePath: 'assets/images/other1.png',
        route: Routes.homeShifting,
        soon: true,
      ),
      _ServiceItem(
        titleKey: 'office_shifting',
        imagePath: 'assets/images/other2.png',
        route: Routes.officeShifting,
        soon: true,
      ),
      _ServiceItem(
        titleKey: 'business_logistics',
        imagePath: 'assets/images/other3.png',
        soon: true,
      ),
      _ServiceItem(
        titleKey: 'marketplace',
        imagePath: 'assets/images/other4.png',
        soon: true,
      ),
      _ServiceItem(
        titleKey: 'warehouse',
        imagePath: 'assets/images/other5.png',
        soon: true,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "other_services".tr(),
          style: const TextStyle(
            fontSize: Fonts.sizeBold,
            fontWeight: FontWeight.w700,
            fontFamily: Fonts.helveticaBold,
            color: Color(0xFF1F1F1F),
          ),
        ),
        const SizedBox(height: 16),

        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: servicesList.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 8,
            // Room for a two-line label (e.g. "Business Logistics").
            mainAxisExtent: ServicesGridMatrix.tileHeight,
          ),
          itemBuilder: (context, index) {
            final item = servicesList[index];
            return SizedBox(
              key: ValueKey('service-tile-$index'),
              height: ServicesGridMatrix.tileHeight,
              child: Material(
                color: item.soon ? _soonCardColor : Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  // Soon tiles have no tap action (and no ripple).
                  onTap: item.soon
                      ? null
                      : item.route == null
                      ? () => _openComingSoon(context, item)
                      : () => AppNavigator.push(context, item.route!),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFF2F2F2),
                        width: 1,
                      ),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          top: ServicesGridMatrix.soonStripHeight,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 48,
                                height: 42,
                                child: Image.asset(
                                  item.imagePath,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(
                                        Icons.image_not_supported,
                                        color: Colors.grey,
                                        size: 42,
                                      ),
                                ),
                              ),
                              const SizedBox(height: 6),

                              // Full names wrap onto a second line instead of
                              // being cut off.
                              Flexible(
                                child: Text(
                                  item.titleKey.tr(),
                                  style: TextStyle(
                                    fontSize: Fonts.sizeBold,
                                    height: 1.15,
                                    fontWeight: FontWeight.bold,
                                    color: item.soon
                                        ? _soonTitleColor
                                        : const Color(0xFF1F1F1F),
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (item.soon)
                          // "Soon" pill in the top-right corner, clear of the
                          // artwork.
                          Positioned(
                            top: -2,
                            right: -3,
                            child: _SoonBadge(
                              key: ValueKey('service-soon-$index'),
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
      ],
    );
  }
}

/// "Soon" pill in the top-right corner of a tile.
class _SoonBadge extends StatelessWidget {
  const _SoonBadge({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _soonBadgeColor,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      child: Text(
        'service_soon'.tr(),
        style: const TextStyle(
          color: vehicleChipTextColor,
          fontSize: Fonts.sizeRegular,
          fontWeight: FontWeight.w500,
          height: 1.2,
        ),
      ),
    ),
  );
}
