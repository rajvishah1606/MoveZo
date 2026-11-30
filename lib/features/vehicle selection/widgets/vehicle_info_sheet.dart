import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/vehicle_category.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../../../core/widgets/vehicle_image.dart';
import '../model/vehicle_spec.dart';

const _sheetBackground = Color(0xFFF5F6F8);
const _panelBlue = Color(0xFFDCE7FF);
const _gridLine = Color(0x141648FF);
const _titleColor = Color(0xFF1F1F1F);
const _mutedColor = Color(0xFF4F4F53);

TextStyle _style(double size, FontWeight weight, [Color color = _titleColor]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: Fonts.sizeFor(size, weight),
      fontWeight: weight,
      color: color,
      height: 1.3,
    );

/// The (i) next to a vehicle name. Renders nothing when the Vehicle Specs
/// tab has no row for [vehicleClass].
class VehicleInfoButton extends StatelessWidget {
  const VehicleInfoButton({
    required this.vehicleClass,
    this.imageUrl = '',
    super.key,
  });

  final String vehicleClass;

  /// API vehicle artwork (`imageUrl`) shown in the sheet header.
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final spec = VehicleSpec.forClass(vehicleClass);
    if (spec == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 5),
      child: MovezoInfoButton.custom(
        size: 12,
        semanticLabel: (twoWheelerNameKey(vehicleClass) ?? spec.nameKey).tr(),
        onTap: () => showVehicleInfoSheet(
          context,
          vehicleClass,
          spec,
          imageUrl: imageUrl,
        ),
      ),
    );
  }
}

Future<void> showVehicleInfoSheet(
  BuildContext context,
  String vehicleClass,
  VehicleSpec spec, {
  String imageUrl = '',
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  builder: (_) => _VehicleInfoSheet(
    vehicleClass: vehicleClass,
    spec: spec,
    imageUrl: imageUrl,
  ),
);

class _VehicleInfoSheet extends StatelessWidget {
  const _VehicleInfoSheet({
    required this.vehicleClass,
    required this.spec,
    required this.imageUrl,
  });

  final String vehicleClass;
  final VehicleSpec spec;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final size = 'vehicle_spec_size'
        .tr(args: ['${spec.lengthCm}', '${spec.widthCm}', '${spec.heightCm}'])
        .localizeDigits(context);
    final weight = 'vehicle_spec_weight'
        .tr(args: ['${spec.maxWeightKg}'])
        .localizeDigits(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 20, bottom: 12),
            child: Material(
              color: colorWhite,
              shape: const CircleBorder(),
              elevation: 2,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context),
                child: const SizedBox(
                  width: 44,
                  height: 44,
                  child: AppImageIcon(
                    CommonImages.clear,
                    size: 22,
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
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: movezoBottomSurfaceShadows,
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              _HeaderCard(
                                imageUrl: imageUrl,
                                title:
                                    (twoWheelerNameKey(vehicleClass) ??
                                            spec.nameKey)
                                        .tr(),
                                subtitle: '$weight · $size',
                              ),
                              const SizedBox(height: 12),
                              _DetailsCard(
                                rows: [
                                  (
                                    'vehicle_spec_fleet_includes'.tr(),
                                    spec.fleetKey.tr(),
                                  ),
                                  (
                                    'vehicle_spec_good_for'.tr(),
                                    spec.goodForKey.tr(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      MovezoSheetPrimaryButton(
                        label: 'vehicle_spec_done'.tr(),
                        onPressed: () => Navigator.pop(context),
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
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.imageUrl,
    required this.title,
    required this.subtitle,
  });

  final String imageUrl;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: colorWhite,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        Container(
          height: 190,
          color: _panelBlue,
          child: CustomPaint(
            painter: _GridPainter(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              // Multiply drops the artwork's white backdrop into the blue
              // panel, as in the design. The API artwork has no known
              // load-space geometry, so the size stays in the subtitle.
              child: VehicleImage(
                imageUrl: imageUrl,
                semanticLabel: title,
                color: _panelBlue,
                colorBlendMode: BlendMode.multiply,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: _style(20, FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: _style(15, FontWeight.w500, _mutedColor),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const step = 24.0;
    final paint = Paint()
      ..color = _gridLine
      ..strokeWidth = 1;
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: colorWhite,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, (label, value)) in rows.indexed) ...[
          if (index > 0) const SizedBox(height: 14),
          Text(label, style: _style(13, FontWeight.w700)),
          const SizedBox(height: 4),
          Text(value, style: _style(13, FontWeight.w400, _mutedColor)),
        ],
      ],
    ),
  );
}
