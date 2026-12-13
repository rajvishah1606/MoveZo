import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../finding_driver/widgets/trip_cards.dart';
import '../provider/vehicle_selection_provider.dart';
import 'vehicle_info_sheet.dart';

/// A vehicle with its limits and fare (Figma iPhone 17 - 51 and 166): a row,
/// or a larger blue-bordered card with its highlights once selected. Used by
/// Vehicle Selection and Change Vehicle.
class VehicleOptionCard extends StatelessWidget {
  const VehicleOptionCard({
    required this.vehicle,
    required this.isSelected,
    required this.isLowest,
    required this.onTap,
    this.isCurrent = false,
    super.key,
  });

  final VehicleModel vehicle;

  /// Marks the vehicle the booking already has.
  final bool isCurrent;
  final bool isSelected;
  final bool isLowest;
  final VoidCallback? onTap;

  static const _labelColor = Color(0xFF75787E);

  @override
  Widget build(BuildContext context) {
    final unavailable = vehicle.quote.hasNoDriversNearby;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Opacity(
        opacity: unavailable ? 0.55 : 1,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: isSelected ? 12 : 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  gradient: isSelected
                      ? const LinearGradient(
                          colors: [Color(0xFFE4E7FF), Colors.white],
                          stops: [0, 0.5],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF1648FF)
                        : const Color(0xFFEDEDED),
                    width: isSelected ? 1.4 : 1,
                  ),
                ),
                child: isSelected ? _expanded(context) : _compact(context),
              ),
              if (isSelected)
                const Positioned(
                  top: -4,
                  right: -2,
                  child: CircleAvatar(
                    radius: 8.5,
                    backgroundColor: Color(0xFF1648FF),
                    child: Icon(Icons.check, size: 12, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _image(double width, double height) => SizedBox(
    width: width,
    height: height,
    child: TripVehicleImage(
      vehicleClass: vehicle.id,
      imageUrl: vehicle.imageUrl,
    ),
  );

  Widget _name(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              vehicle.name.localizeDigits(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tripText(12.5, weight: FontWeight.w700),
            ),
          ),
          VehicleInfoButton(
            vehicleClass: vehicle.id,
            imageUrl: vehicle.imageUrl,
          ),
        ],
      ),
      if (!isSelected && vehicle.quote.savings.capacityShareDiscount > 0)
        _badge(
          vehicle.poolingLabel,
          background: vehicleSavingBackgroundColor,
          color: vehicleSavingColor,
        ),
      if (isCurrent)
        _badge(
          'change_current'.tr(),
          background: const Color(0xFFE9ECFF),
          color: colorsecondary,
        ),
    ],
  );

  Widget _badge(
    String text, {
    required Color background,
    required Color color,
  }) => Container(
    margin: const EdgeInsets.only(right: 6),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(3),
    ),
    child: Text(
      text,
      style: tripText(9.5, weight: FontWeight.w700, color: color),
    ),
  );

  Widget _limits(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final line in [vehicle.capacityLabel, vehicle.dimensionLabel])
        Text(
          line.localizeDigits(context),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tripText(9.5, color: _labelColor, height: 1.35),
        ),
    ],
  );

  Widget _fare(BuildContext context) => SizedBox(
    width: 66,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          (vehicle.quote.hasNoDriversNearby
                  ? 'vehicle_no_drivers'
                  : 'change_vehicle_est')
              .tr(),
          textAlign: TextAlign.center,
          maxLines: 2,
          style: tripText(8.5, color: _labelColor),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            tripMoney(vehicle.quote.total).localizeDigits(context),
            style: tripText(isSelected ? 15 : 13.5, weight: FontWeight.w700),
          ),
        ),
        if (vehicle.quote.etaMinutes case final eta?
            when !vehicle.quote.hasNoDriversNearby)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'vehicle_eta_min_away'
                  .tr(args: ['${eta < 1 ? 1 : eta}'])
                  .localizeDigits(context),
              style: tripText(8.5, color: vehicleEtaColor),
            ),
          ),
      ],
    ),
  );

  Widget _compact(BuildContext context) => Row(
    children: [
      _image(72, 46),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _name(context),
            const SizedBox(height: 1),
            _limits(context),
          ],
        ),
      ),
      const SizedBox(width: 6),
      _fare(context),
    ],
  );

  Widget _expanded(BuildContext context) {
    final chips = vehicle.highlightChips(lowestFare: isLowest);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _name(context),
                  const SizedBox(height: 4),
                  _limits(context),
                ],
              ),
            ),
            Expanded(flex: 5, child: _image(double.infinity, 66)),
            const SizedBox(width: 6),
            _fare(context),
          ],
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (index, chip) in chips.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDE1FF),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      chip,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tripText(
                        9.5,
                        weight: FontWeight.w700,
                        color: colorsecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
