import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/widgets/app_image_icon.dart';

/// Offer shown by the first Home banner. The code and terms are fixed copy
/// from the supplied design until the backend serves a coupon.
const firstBookingOfferCode = 'FIRST20';

const _bgTop = Color(0xFFD9E3FF);
const _titleColor = Color(0xFF1F1F1F);
const _mutedColor = Color(0xFF6B6B70);
const _blue = Color(0xFF1F3BFF);
const _blueDark = Color(0xFF2A2FD0);
const _dashBlue = Color(0xFFA9B4F5);

TextStyle _style(double size, FontWeight w, [Color c = _titleColor]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: Fonts.sizeFor(size, w),
      fontWeight: w,
      color: c,
      height: 1.25,
    );

/// Resolves true when the customer taps Book Now.
Future<bool?> showFirstBookingOfferPopup(BuildContext context) =>
    showDialog<bool>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => const FirstBookingOfferPopup(),
    );

class FirstBookingOfferPopup extends StatelessWidget {
  const FirstBookingOfferPopup({super.key});

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: firstBookingOfferCode));
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('offer_code_copied'.tr())));
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Container(
          key: const ValueKey('first-booking-offer-popup'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_bgTop, colorWhite],
              stops: [0, 0.5],
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  children: [
                    Image.asset(
                      CommonImages.promoGift,
                      width: double.infinity,
                      fit: BoxFit.fitWidth,
                      filterQuality: FilterQuality.high,
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Material(
                        color: colorWhite,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          key: const ValueKey('first-booking-offer-close'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => Navigator.pop(context),
                          child: const SizedBox(
                            width: 36,
                            height: 36,
                            child: AppImageIcon(
                              CommonImages.clear,
                              size: 18,
                              color: _titleColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
                  child: Column(
                    children: [
                      Text(
                        'offer_flat_off'.tr(),
                        textAlign: TextAlign.center,
                        style: _style(34, FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'offer_on_first_booking'.tr(),
                        textAlign: TextAlign.center,
                        style: _style(16, FontWeight.w400, _mutedColor),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: CustomPaint(
                              painter: _DashedBorderPainter(),
                              child: Container(
                                height: 56,
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.only(left: 18),
                                child: Text(
                                  '#$firstBookingOfferCode',
                                  style: _style(18, FontWeight.w500),
                                ),
                              ),
                            ),
                          ),
                          _GradientButton(
                            key: const ValueKey('first-booking-offer-copy'),
                            width: 138,
                            onTap: () => _copy(context),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.copy_rounded,
                                  size: 20,
                                  color: colorWhite,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'offer_copy_code'.tr(),
                                      style: _style(
                                        15,
                                        FontWeight.w600,
                                        colorWhite,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: _mutedColor,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'offer_min_order'.tr(),
                              textAlign: TextAlign.center,
                              style: _style(12, FontWeight.w400, _mutedColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _GradientButton(
                        key: const ValueKey('first-booking-offer-book'),
                        width: double.infinity,
                        onTap: () => Navigator.pop(context, true),
                        child: Text(
                          'offer_book_now'.tr(),
                          style: _style(18, FontWeight.w700, colorWhite),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Dashed rounded border that is open on the right, where the Copy Code
/// button joins the box (as in the design).
class _DashedBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const r = 12.0;
    final w = size.width + 12; // runs under the button on the right
    final path = Path()
      ..moveTo(w, 0)
      ..lineTo(r, 0)
      ..arcToPoint(
        const Offset(0, r),
        radius: const Radius.circular(r),
        clockwise: false,
      )
      ..lineTo(0, size.height - r)
      ..arcToPoint(
        Offset(r, size.height),
        radius: const Radius.circular(r),
        clockwise: false,
      )
      ..lineTo(w, size.height);
    final paint = Paint()
      ..color = _dashBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    super.key,
    required this.width,
    required this.onTap,
    required this.child,
  });

  final double width;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: 56,
    child: Material(
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_blue, _blueDark],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Center(child: child),
        ),
      ),
    ),
  );
}
