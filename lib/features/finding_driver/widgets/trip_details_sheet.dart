import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/constants/vehicle_policy.dart';
import '../../../core/utils/vehicle_category.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../vehicle selection/model/vehicle_spec.dart';
import 'trip_cards.dart';

/// "2 Wheeler" for an API vehicle class: the Vehicle Specs name, else its
/// category.
String tripVehicleName(String? vehicleClass) =>
    VehicleSpec.nameKeyFor(vehicleClass ?? '')?.tr() ??
    vehicleCategoryLabel(vehicleClass) ??
    '';

/// View Details (Figma iPhone 17 - 174): the vehicle with its load limits,
/// the route, and what the fare covers.
Future<void> showTripDetailsSheet(
  BuildContext context, {
  required String? vehicleClass,
  required List<TripPoint> points,
}) => showMovezoModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: const Color(0xFFF1F3FB),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (context) =>
      _TripDetails(vehicleClass: vehicleClass, points: points),
);

class _TripDetails extends StatelessWidget {
  const _TripDetails({required this.vehicleClass, required this.points});

  final String? vehicleClass;
  final List<TripPoint> points;

  @override
  Widget build(BuildContext context) {
    final spec = VehicleSpec.forClass(vehicleClass ?? '');
    final freeMinutes = VehiclePolicy.freeWaitingMinutes(vehicleClass);
    final name = tripVehicleName(vehicleClass);
    final notes = [
      if (freeMinutes != null) 'trip_note_free_time'.tr(args: ['$freeMinutes']),
      'trip_note_extra_time'.tr(),
      'trip_note_route_change'.tr(),
      'trip_note_toll'.tr(),
      'trip_note_parking'.tr(),
      'trip_note_overloading'.tr(),
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 25),
        child: SingleChildScrollView(
          key: const ValueKey('trip-details-sheet'),
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            25,
            MovezoLayout.pageHorizontalPadding,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (name.isEmpty ? 'view_details'.tr() : name)
                              .localizeDigits(context),
                          style: tripText(
                            16,
                            weight: FontWeight.w700,
                            color: colorsecondary,
                          ),
                        ),
                        if (spec != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            'trip_vehicle_limits'
                                .tr(
                                  namedArgs: {
                                    'kg': '${spec.maxWeightKg}',
                                    'l': '${spec.lengthCm}',
                                    'w': '${spec.widthCm}',
                                    'h': '${spec.heightCm}',
                                  },
                                )
                                .localizeDigits(context),
                            style: tripText(14, color: const Color(0xFF75787E)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  TripSquareButton(
                    key: const ValueKey('trip-details-close'),
                    size: 32,
                    borderColor: const Color(0xFF8F8F96),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onTap: () => Navigator.pop(context),
                    child: const Icon(
                      Icons.close,
                      size: 16,
                      color: tripTextColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TripCard(
                padding: const EdgeInsets.fromLTRB(13, 16, 13, 16),
                child: TripRoute(points: points),
              ),
              const SizedBox(height: 12),
              TripCard(
                padding: const EdgeInsets.fromLTRB(7, 10, 12, 10),
                child: Column(
                  children: [
                    for (final note in notes)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1.5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '•',
                              style: tripText(
                                12.5,
                                color: tripMutedColor,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                note.localizeDigits(context),
                                style: tripText(
                                  12.5,
                                  color: tripMutedColor,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
