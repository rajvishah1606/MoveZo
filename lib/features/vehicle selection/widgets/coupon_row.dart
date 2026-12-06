import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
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
        onTap: busy ? null : () => _openSheet(context),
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

  Future<void> _openSheet(BuildContext context) {
    final provider = context.read<VehicleSelectionProvider>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colorWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: _CouponSheet(request: request, files: files),
      ),
    );
  }
}

class _CouponSheet extends StatefulWidget {
  const _CouponSheet({required this.request, required this.files});

  final PricingEstimateRequest request;
  final List<XFile> files;

  @override
  State<_CouponSheet> createState() => _CouponSheetState();
}

class _CouponSheetState extends State<_CouponSheet> {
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleSelectionProvider>();
    final error = provider.promoError;
    final busy = provider.isApplyingPromo;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'coupon_apply'.tr(),
            style: TextStyle(
              fontFamily: Fonts.fontFamily,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('coupon-field'),
            controller: _controller,
            autofocus: true,
            enabled: !busy,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9# _-]')),
              LengthLimitingTextInputFormatter(30),
            ],
            decoration: InputDecoration(
              hintText: 'coupon_hint'.tr(),
              // The backend's own message for a refused code; our key for an
              // empty field.
              errorText: error == 'promo_code_empty' ? error!.tr() : error,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onSubmitted: (_) => _apply(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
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
    );
  }
}
