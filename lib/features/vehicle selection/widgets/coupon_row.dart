import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../fare estimation/model/pricing_estimate_request.dart';
import '../provider/vehicle_selection_provider.dart';

const _green = Color(0xFF16A34A);
const _blue = Color(0xFF1F3BFF);

String _rupees(double v) =>
    '₹${v == v.roundToDouble() ? v.toInt() : v.toStringAsFixed(2)}';

/// "Apply Coupon" on Vehicle Selection. The code is sent to the backend with
/// the pricing estimate (`promoCode`); the vehicle totals that come back are
/// already discounted, so the app only shows them.
class CouponRow extends StatelessWidget {
  const CouponRow({required this.request, this.files = const [], super.key});

  /// The estimate request behind this screen, re-sent with the code.
  final PricingEstimateRequest request;
  final List<XFile> files;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleSelectionProvider>();
    final code = provider.promoCode;
    final saving = provider.selectedVehicle?.quote.promoDiscount ?? 0;
    final busy = provider.isApplyingPromo;

    final Widget body;
    if (code == null) {
      body = _tile(
        key: const ValueKey('coupon-apply-row'),
        icon: Icons.local_offer_outlined,
        iconColor: _blue,
        title: 'coupon_apply'.tr(),
        trailing: busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.chevron_right_rounded),
        onTap: busy ? null : () => _openPopup(context),
      );
    } else {
      body = _tile(
        key: const ValueKey('coupon-applied-row'),
        icon: Icons.verified_rounded,
        iconColor: _green,
        title: saving > 0
            ? 'coupon_saved'.tr(args: [code, _rupees(saving)])
            : 'coupon_applied'.tr(args: [code]),
        trailing: busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : TextButton(
                key: const ValueKey('coupon-remove'),
                onPressed: () =>
                    provider.removePromoCode(request: request, files: files),
                child: Text('coupon_remove'.tr()),
              ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        MovezoLayout.pageHorizontalPadding,
        8,
        MovezoLayout.pageHorizontalPadding,
        4,
      ),
      child: body,
    );
  }

  Widget _tile({
    required Key key,
    required IconData icon,
    required Color iconColor,
    required String title,
    required Widget trailing,
    VoidCallback? onTap,
  }) => Material(
    key: key,
    color: colorWhite,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            trailing,
          ],
        ),
      ),
    ),
  );

  Future<void> _openPopup(BuildContext context) {
    final provider = context.read<VehicleSelectionProvider>();
    return showDialog<void>(
      context: context,
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: _CouponPopup(request: request, files: files),
      ),
    );
  }
}

class _CouponPopup extends StatefulWidget {
  const _CouponPopup({required this.request, required this.files});

  final PricingEstimateRequest request;
  final List<XFile> files;

  @override
  State<_CouponPopup> createState() => _CouponPopupState();
}

class _CouponPopupState extends State<_CouponPopup> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final provider = context.read<VehicleSelectionProvider>();
    final ok = await provider.applyPromoCode(
      _controller.text,
      request: widget.request,
      files: widget.files,
    );
    if (ok && mounted) Navigator.pop(context);
  }

  /// `coupon_bg.png`: its size, and where its close button is drawn.
  static const _cardSize = Size(1122, 1402);
  static const _closeCenter = Offset(1003, 127);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleSelectionProvider>();
    final error = provider.promoError;
    final busy = provider.isApplyingPromo;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFBFD0F8)),
    );
    return Dialog(
      key: const ValueKey('coupon-popup'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final scale = width / _cardSize.width;
            // Scrolls when the keyboard leaves less room than the card needs.
            return SingleChildScrollView(
              child: SizedBox(
                width: width,
                height: _cardSize.height * scale,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Image.asset(
                        CommonImages.couponBackground,
                        fit: BoxFit.fill,
                      ),
                    ),
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(30, 28, 30, 36),
                        child: Column(
                          children: [
                            // Takes the room the text and field leave.
                            Expanded(
                              child: Image.asset(
                                CommonImages.applyCoupon,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                            ),
                            Text(
                              'coupon_apply'.tr(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: Fonts.fontFamily,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF14213D),
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              key: const ValueKey('coupon-field'),
                              controller: _controller,
                              enabled: !busy,
                              textAlign: TextAlign.center,
                              textCapitalization: TextCapitalization.characters,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[A-Za-z0-9# _-]'),
                                ),
                                LengthLimitingTextInputFormatter(30),
                              ],
                              decoration: InputDecoration(
                                hintText: 'coupon_hint'.tr(),
                                filled: true,
                                fillColor: colorWhite,
                                isDense: true,
                                // The backend's own message for a refused
                                // code; our key for an empty field.
                                errorText: error == 'promo_code_empty'
                                    ? error!.tr()
                                    : error,
                                errorMaxLines: 2,
                                border: border,
                                enabledBorder: border,
                              ),
                              onSubmitted: (_) => _apply(),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: FilledButton(
                                key: const ValueKey('coupon-apply-button'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _blue,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: busy ? null : _apply,
                                child: busy
                                    ? const SizedBox.square(
                                        dimension: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text('coupon_apply_button'.tr()),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // The close button is part of the artwork.
                    Positioned(
                      left: _closeCenter.dx * scale - 24,
                      top: _closeCenter.dy * scale - 24,
                      width: 48,
                      height: 48,
                      child: Semantics(
                        button: true,
                        label: MaterialLocalizations.of(
                          context,
                        ).closeButtonLabel,
                        child: GestureDetector(
                          key: const ValueKey('coupon-close'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.pop(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
