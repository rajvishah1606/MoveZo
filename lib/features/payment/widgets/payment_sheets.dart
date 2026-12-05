import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';

/// Which UPI app a tile in the Pay via UPI sheet launches.
enum UpiAppChoice { phonePe, googlePay, paytm, more }

const _blueGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF1648FF), Color(0xFF262AC1)],
);

/// "The shipment is completed" sheet shown by Pay Now: the amount owed to
/// the driver with **Paid in Cash** and, when [onPayViaUpi] is given,
/// **Pay via UPI** actions. Without it the sheet is cash only.
Future<void> showPaymentCompleteSheet(
  BuildContext context, {
  required String amount,
  required VoidCallback onPaidInCash,
  VoidCallback? onPayViaUpi,
}) => showMovezoModalBottomSheet<void>(
  context: context,
  builder: (sheetContext) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'payment_complete_title'.tr(),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F1F1F),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'payment_complete_sub'.tr(),
            style: const TextStyle(
              fontSize: Fonts.sizeRegular,
              color: Color(0xFF626262),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Image.asset(CommonImages.payViaRupee, width: 92, height: 80),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'pay_driver_now'.tr(namedArgs: {'amount': amount}),
                      style: const TextStyle(
                        fontSize: 18,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1F1F1F),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (onPayViaUpi == null ? 'cash_only' : 'cash_or_upi').tr(),
                      style: const TextStyle(
                        fontSize: Fonts.sizeRegular,
                        color: Color(0xFF626262),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _GradientButton(
                  key: const ValueKey('payment-paid-in-cash'),
                  label: 'paid_in_cash'.tr(),
                  icon: const Icon(
                    Icons.payments_outlined,
                    color: Colors.white,
                    size: 24,
                  ),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    onPaidInCash();
                  },
                ),
              ),
              if (onPayViaUpi != null) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: _GradientButton(
                    key: const ValueKey('payment-pay-via-upi'),
                    label: 'pay_via_upi'.tr(),
                    icon: Image.asset(CommonImages.scan, width: 24, height: 24),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      onPayViaUpi();
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  ),
);

/// "Pay via UPI" sheet: the amount, the QR slot, who is paid and quick
/// launchers for the common UPI apps. [qr] is the rendered QR code; without
/// it the slot says the code is unavailable (a made-up code is never drawn
/// on a payment screen).
Future<void> showUpiPaySheet(
  BuildContext context, {
  required String amount,
  required String driverName,
  required ValueChanged<UpiAppChoice> onChooseApp,
  Widget? qr,
}) => showMovezoModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (sheetContext) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetContext).height * .92,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'pay_via_upi'.tr(),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F1F1F),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'pay_via_upi_sub'.tr(),
                        style: const TextStyle(
                          fontSize: Fonts.sizeRegular,
                          color: Color(0xFF626262),
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  key: const ValueKey('upi-sheet-close'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => Navigator.pop(sheetContext),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE9E9EC)),
                    ),
                    child: const Icon(Icons.close, size: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F7F8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    'scan_qr_pay'.tr(),
                    style: const TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: Color(0xFF1F1F1F),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    amount,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1F1F1F),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: 190,
                    height: 190,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child:
                        qr ??
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.qr_code_2,
                              size: 64,
                              color: Color(0xFFBDBDBD),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'upi_qr_unavailable'.tr(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: Fonts.sizeRegular,
                                color: Color(0xFF626262),
                              ),
                            ),
                          ],
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'pay_to'.tr(),
              style: TextStyle(
                fontSize: Fonts.sizeRegular,
                color: colorPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              driverName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1F1F1F),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF3FD),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    'open_any_upi_app'.tr(),
                    style: const TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: Color(0xFF1F1F1F),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final choice in UpiAppChoice.values) ...[
                        Expanded(
                          child: _UpiAppTile(
                            choice: choice,
                            onTap: () {
                              Navigator.pop(sheetContext);
                              onChooseApp(choice);
                            },
                          ),
                        ),
                        if (choice != UpiAppChoice.values.last)
                          const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

class _UpiAppTile extends StatelessWidget {
  const _UpiAppTile({required this.choice, required this.onTap});

  final UpiAppChoice choice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, badge) = switch (choice) {
      UpiAppChoice.phonePe => (
        'Phone pe',
        const _Badge(color: Color(0xFF5F259F), text: 'पे'),
      ),
      UpiAppChoice.googlePay => (
        'Gpay',
        const _Badge(
          color: Color(0xFFF1F3F4),
          text: 'G',
          textColor: Color(0xFF4285F4),
        ),
      ),
      UpiAppChoice.paytm => (
        'Paytm',
        const _Badge(
          color: Color(0xFFE8F3FF),
          text: 'paytm',
          textColor: Color(0xFF00B9F1),
          small: true,
        ),
      ),
      UpiAppChoice.more => (
        'upi_more'.tr(),
        const _Badge(
          color: Color(0xFFE8F3FF),
          text: '•••',
          textColor: Color(0xFF0E1D4A),
        ),
      ),
    };
    return InkWell(
      key: ValueKey('upi-app-${choice.name}'),
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            badge,
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: Fonts.sizeBold,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1F1F1F),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.color,
    required this.text,
    this.textColor = Colors.white,
    this.small = false,
  });

  final Color color;
  final String text;
  final Color textColor;
  final bool small;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Text(
      text,
      style: TextStyle(
        color: textColor,
        fontSize: small ? 9 : 18,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final Widget icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: _blueGradient,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
