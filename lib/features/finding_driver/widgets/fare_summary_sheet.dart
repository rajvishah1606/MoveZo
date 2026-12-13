import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_dashed_line.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';

const _sheetBackground = Color(0xFFF3F5F9);
const _titleColor = Color(0xFF1F2937);
const _mutedColor = Color(0xFF64748B);
const _savingsColor = Color(0xFF16A34A);

/// One labelled amount on the Fare Summary (`labelKey` is a translation key).
class FareLine {
  const FareLine(this.labelKey, this.amount);

  final String labelKey;
  final double amount;
}

/// The full fare for the selected vehicle, built only from its
/// pricing-estimate quote:
/// * [charges] — every non-zero `breakdown` charge (base, distance, fuel,
///   toll, platform, weight, goods/fragile handling, loaders, protection),
///   plus "Taxes & other charges" for whatever part of [tripFare] the
///   breakdown does not itemise, so the lines always add up.
/// * [savings] — each non-zero discount (smart return, capacity share, eco
///   delivery), or the quote's single `savings.youSave` when the discounts
///   are not itemised.
/// * [tripFare] = [netFare] + savings; [netFare] = quote `total`;
///   [payable] = [netFare] rounded to the rupee.
class FareSummary {
  const FareSummary({
    required this.charges,
    required this.tripFare,
    required this.savings,
    required this.netFare,
    required this.payable,
  });

  final List<FareLine> charges;
  final double tripFare;
  final List<FareLine> savings;
  final double netFare;
  final double payable;

  double get totalSavings => savings.fold(0, (sum, line) => sum + line.amount);

  factory FareSummary.fromQuote(VehicleQuote quote) {
    final breakdown = quote.breakdown;
    final net = quote.total;

    final discounts = breakdown.discounts;
    var savings = [
      for (final line in [
        FareLine('fare_discount_smart_return', discounts.smartReturn),
        FareLine('fare_discount_capacity_share', discounts.capacityShare),
        FareLine('fare_discount_eco_delivery', discounts.ecoDelivery),
      ])
        if (line.amount > 0) line,
    ];
    // The scheduled saving is already inside the lower base fare: taking it
    // off again would turn up as made-up "Taxes & other charges".
    final otherSavings = _paise(quote.savings.youSave - discounts.scheduled);
    if (savings.isEmpty && otherSavings > 0) {
      savings = [FareLine('fare_summary_savings', otherSavings)];
    }
    final saved = savings.fold<double>(0, (sum, line) => sum + line.amount);
    final tripFare = net + saved;

    final charges = [
      for (final line in [
        FareLine('fare_line_base', breakdown.baseFare),
        FareLine('fare_line_distance', breakdown.distanceFare),
        FareLine('fare_line_fuel', breakdown.fuel),
        FareLine('fare_line_toll', breakdown.toll),
        FareLine('fare_line_platform', breakdown.commission),
        FareLine('fare_line_weight', breakdown.weightCharge),
        FareLine('fare_line_goods_handling', breakdown.goodsHandlingCharge),
        FareLine('fare_line_fragile_handling', breakdown.fragileHandlingCharge),
        FareLine('fare_line_loader', breakdown.loaderCharge),
        FareLine('fare_line_protection', breakdown.protectionCharge),
      ])
        if (line.amount > 0) line,
      // Always listed, ₹0 when the stops are free.
      FareLine('extra_stops_fee', breakdown.extraStopCharge),
    ];
    final itemised = charges.fold<double>(0, (sum, line) => sum + line.amount);
    final remainder = _paise(tripFare - itemised);
    // Only when some charges are itemised; a negative remainder means the
    // breakdown overlaps the total, so it is not "explained" with a row.
    if (charges.isNotEmpty && remainder >= 0.01) {
      charges.add(FareLine('fare_line_taxes_other', remainder));
    }

    return FareSummary(
      charges: charges,
      tripFare: tripFare,
      savings: savings,
      netFare: net,
      payable: net.roundToDouble(),
    );
  }

  static double _paise(double value) => (value * 100).roundToDouble() / 100;
}

/// "Fare Summary" sheet opened by View Breakup on Finding Driver: a floating
/// round close button above a light sheet holding one white card with every
/// charge, Trip Fare (incl. Toll & Taxes), each saving, Net Fare and
/// Amount Payable (rounded), grouped by dashed lines.
Future<void> showFareSummarySheet(BuildContext context, VehicleQuote quote) =>
    showFareSummary(context, FareSummary.fromQuote(quote));

/// The same sheet for an already worked out [summary].
Future<void> showFareSummary(BuildContext context, FareSummary summary) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (_) => FareSummarySheet(summary: summary),
    );

class FareSummarySheet extends StatelessWidget {
  const FareSummarySheet({required this.summary, super.key});

  final FareSummary summary;

  String _money(BuildContext context, double value, {bool exact = true}) {
    final showPaise = exact && value != value.roundToDouble();
    return intl.NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: showPaise ? 2 : 0,
    ).format(value).localizeDigits(context);
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
    ),
    child: Column(
      key: const ValueKey('fare-summary-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 20, bottom: 14),
          child: Material(
            color: colorWhite,
            shape: const CircleBorder(),
            elevation: 2,
            child: InkWell(
              key: const ValueKey('fare-summary-close'),
              customBorder: const CircleBorder(),
              onTap: () => Navigator.pop(context),
              child: const SizedBox.square(
                dimension: 52,
                child: AppImageIcon(
                  CommonImages.clear,
                  size: 26,
                  color: _titleColor,
                ),
              ),
            ),
          ),
        ),
        Flexible(
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: _sheetBackground,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'fare_summary_title'.tr(),
                      style: const TextStyle(
                        fontFamily: Fonts.fontFamily,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _titleColor,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(children: _rows(context)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  List<Widget> _rows(BuildContext context) => [
    if (summary.charges.isNotEmpty) ...[
      const SizedBox(height: 8),
      for (final line in summary.charges)
        _row(
          line.labelKey.tr(),
          _money(context, line.amount),
          key: 'fare-summary-${line.labelKey}',
          compact: true,
        ),
      const SizedBox(height: 8),
      const _Divider(),
    ],
    _row(
      'fare_summary_trip_fare'.tr(),
      _money(context, summary.tripFare),
      key: 'fare-summary-trip-fare',
      medium: true,
    ),
    if (summary.savings.isNotEmpty) ...[
      const _Divider(),
      const SizedBox(height: 8),
      for (final line in summary.savings)
        _row(
          line.labelKey.tr(),
          '− ${_money(context, line.amount)}',
          key: 'fare-summary-${line.labelKey}',
          compact: true,
          valueColor: _savingsColor,
        ),
      const SizedBox(height: 8),
    ],
    const _Divider(),
    _row(
      'fare_summary_net_fare'.tr(),
      // Whole rupees, as in the design (₹100.63 → ₹101).
      _money(context, summary.netFare.roundToDouble()),
      key: 'fare-summary-net-fare',
      strong: true,
    ),
    const _Divider(),
    _row(
      'fare_summary_payable'.tr(),
      _money(context, summary.payable, exact: false),
      key: 'fare-summary-payable',
      strong: true,
    ),
  ];

  Widget _row(
    String label,
    String value, {
    required String key,
    bool strong = false,
    bool medium = false,
    bool compact = false,
    Color? valueColor,
  }) {
    final weight = strong
        ? FontWeight.w700
        : medium
        ? FontWeight.w500
        : FontWeight.w400;
    final color = strong || medium ? _titleColor : _mutedColor;
    final size = compact ? 14.0 : 16.0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 7 : 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: Fonts.fontFamily,
                fontSize: size,
                fontWeight: weight,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            key: ValueKey(key),
            style: TextStyle(
              fontFamily: Fonts.fontFamily,
              fontSize: size,
              fontWeight: weight,
              color: valueColor ?? color,
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 1,
    width: double.infinity,
    child: MovezoDashedLine(
      color: Color(0xFFE2E8F0),
      thickness: 1,
      dashLength: 4,
      gapLength: 4,
    ),
  );
}
