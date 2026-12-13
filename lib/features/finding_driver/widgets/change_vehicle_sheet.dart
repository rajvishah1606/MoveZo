import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../vehicle selection/provider/vehicle_selection_provider.dart';
import '../../vehicle selection/widgets/vehicle_option_card.dart';
import '../provider/finding_driver_provider.dart';
import 'trip_cards.dart';

/// Change Vehicle (Figma iPhone 17 - 166), while a driver is still being
/// searched: the vehicles and fares of the booking's own estimate. True once
/// the search runs with the new vehicle.
Future<bool> showChangeVehicleSheet(BuildContext context) async =>
    await showMovezoModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ChangeVehicleSheet(),
    ) ??
    false;

/// Orange one-line notice used on the change screens.
class TripNotice extends StatelessWidget {
  const TripNotice({
    required this.text,
    this.icon = Icons.info_outline,
    super.key,
  });

  final String text;
  final IconData icon;

  static const _color = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFFDF1E2),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Row(
      children: [
        Icon(icon, size: 14, color: _color),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            style: tripText(10, weight: FontWeight.w700, color: _color),
          ),
        ),
      ],
    ),
  );
}

class _ChangeVehicleSheet extends StatefulWidget {
  const _ChangeVehicleSheet();

  @override
  State<_ChangeVehicleSheet> createState() => _ChangeVehicleSheetState();
}

class _ChangeVehicleSheetState extends State<_ChangeVehicleSheet> {
  String? _selected;
  String? _error;
  bool _isSaving = false;

  static const _translatedErrors = {
    'booking_not_ready',
    'change_vehicle_closed',
    'change_vehicle_fare_updated',
    'reprice_failed',
    'cancel_no_longer_possible',
    'cancel_unavailable_pickup_otp_verified',
    'cancel_unavailable_trip_in_progress',
  };

  Future<void> _confirm(
    FindingDriverProvider provider,
    VehicleModel vehicle,
  ) async {
    setState(() {
      _isSaving = true;
      _error = null;
    });
    final ok = await provider.changeVehicle(
      vehicle.quote,
      vehicleName: vehicle.name,
    );
    if (!mounted) return;
    // Cancelled meanwhile: the screen underneath explains it.
    if (ok || provider.bookingStage == CustomerBookingStage.cancelled) {
      Navigator.pop(context, ok);
      return;
    }
    final error = provider.bookingActionError;
    setState(() {
      _isSaving = false;
      _error = error == null
          ? 'booking_action_failed'.tr()
          : _translatedErrors.contains(error)
          ? error.tr()
          : error;
    });
  }

  String _subtitle(PricingShipment? shipment) {
    final weight = shipment?.weightKg ?? 0;
    final goods = (shipment?.goodsType ?? '').replaceAll('_', ' ').trim();
    final details = [
      if (weight > 0)
        '${weight == weight.roundToDouble() ? weight.toInt() : weight} kg',
      if (goods.isNotEmpty) '${goods[0].toUpperCase()}${goods.substring(1)}',
    ].join(' • ');
    return [
      'change_vehicle_subtitle'.tr(),
      if (details.isNotEmpty) '($details)',
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FindingDriverProvider>();
    final vehicles = provider.changeableVehicles.map(VehicleModel.new).toList();
    final current = provider.bookingVehicleClass;
    final selected = vehicles.where((v) => v.id == _selected).firstOrNull;
    final lowest = vehicles.isEmpty
        ? 0.0
        : vehicles.map((v) => v.quote.total).reduce((a, b) => a < b ? a : b);
    return PopScope(
      canPop: !_isSaving,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.83,
        ),
        child: Column(
          key: const ValueKey('change-vehicle-sheet'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                MovezoLayout.pageHorizontalPadding,
                24,
                MovezoLayout.pageHorizontalPadding,
                0,
              ),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'menu_change_vehicle'.tr(),
                              style: tripText(16, weight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _subtitle(
                                provider.estimate?.shipment,
                              ).localizeDigits(context),
                              style: tripText(
                                11,
                                color: const Color(0xFF75787E),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      TripSquareButton(
                        key: const ValueKey('change-vehicle-close'),
                        size: 32,
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).closeButtonTooltip,
                        onTap: _isSaving ? null : () => Navigator.pop(context),
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: tripTextColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TripNotice(text: 'change_vehicle_notice'.tr()),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(
                  MovezoLayout.pageHorizontalPadding,
                  20,
                  MovezoLayout.pageHorizontalPadding,
                  20,
                ),
                itemCount: vehicles.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final vehicle = vehicles[index];
                  final isCurrent = vehicle.id == current;
                  return VehicleOptionCard(
                    key: ValueKey('change-vehicle-${vehicle.id}'),
                    vehicle: vehicle,
                    isCurrent: isCurrent,
                    isSelected: vehicle.id == _selected,
                    isLowest: vehicle.quote.total == lowest,
                    onTap:
                        _isSaving ||
                            isCurrent ||
                            vehicle.quote.hasNoDriversNearby
                        ? null
                        : () => setState(() {
                            _selected = vehicle.id;
                            _error = null;
                          }),
                  );
                },
              ),
            ),
            TripBottomBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_error != null) ...[
                    Text(
                      _error!,
                      key: const ValueKey('change-vehicle-error'),
                      textAlign: TextAlign.center,
                      style: tripText(12, color: const Color(0xFFD92D20)),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TripGradientButton(
                    key: const ValueKey('change-vehicle-confirm'),
                    label: [
                      'change_vehicle_confirm'.tr(),
                      if (selected != null) tripMoney(selected.quote.total),
                    ].join(' • ').localizeDigits(context),
                    isBusy: _isSaving,
                    onPressed: selected == null
                        ? null
                        : () => _confirm(provider, selected),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
