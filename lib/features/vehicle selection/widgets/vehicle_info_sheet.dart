import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_info_button.dart';
import 'package:provider/provider.dart';
import '../provider/vehicle_selection_provider.dart';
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

/// Bundled artwork for a vehicle class, or null when the app has none (the
/// API artwork is used then).
String? vehicleSheetAsset(String vehicleClass) {
  final key = vehicleClass.trim().toLowerCase();
  bool has(List<String> words) => words.any(key.contains);
  if (has(['three_wheeler', 'threewheeler', 'rickshaw'])) return null;
  if (has(['pickup'])) return CommonImages.vehiclePickupTruck;
  if (has(['cycle'])) return CommonImages.vehicleCycle;
  if (has(['bike', 'scooter', 'two_wheeler', 'twowheeler'])) {
    return CommonImages.vehicleBike;
  }
  if (has(['mini_truck', 'tata_ace', 'ace'])) {
    return CommonImages.vehicleMiniTruck;
  }
  return null;
}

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
        semanticLabel: spec.nameKey.tr(),
        onTap: () {
          final route = context
              .read<VehicleSelectionProvider?>()
              ?.estimate
              ?.route;
          showVehicleInfoSheet(
            context,
            vehicleClass,
            spec,
            imageUrl: imageUrl,
            pickupAddress: route?.pickup.address ?? '',
            dropAddress: route?.drop.address ?? '',
          );
        },
      ),
    );
  }
}

Future<void> showVehicleInfoSheet(
  BuildContext context,
  String vehicleClass,
  VehicleSpec spec, {
  String imageUrl = '',
  String pickupAddress = '',
  String dropAddress = '',
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  builder: (_) => _VehicleInfoSheet(
    vehicleClass: vehicleClass,
    spec: spec,
    imageUrl: imageUrl,
    pickupAddress: pickupAddress,
    dropAddress: dropAddress,
  ),
);

class _VehicleInfoSheet extends StatelessWidget {
  const _VehicleInfoSheet({
    required this.vehicleClass,
    required this.spec,
    required this.imageUrl,
    required this.pickupAddress,
    required this.dropAddress,
  });

  final String vehicleClass;
  final VehicleSpec spec;
  final String imageUrl;
  final String pickupAddress;
  final String dropAddress;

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
                                asset: vehicleSheetAsset(vehicleClass),
                                spec: spec,
                                title: spec.nameKey.tr(),
                                subtitle: '$weight · $size',
                              ),
                              const SizedBox(height: 12),
                              if (pickupAddress.isNotEmpty ||
                                  dropAddress.isNotEmpty) ...[
                                _RouteCard(
                                  pickup: pickupAddress,
                                  drop: dropAddress,
                                ),
                                const SizedBox(height: 12),
                              ],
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
                              const SizedBox(height: 12),
                              const _NotesCard(),
                            ],
                          ),
                        ),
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
    required this.asset,
    required this.spec,
    required this.title,
    required this.subtitle,
  });

  final String imageUrl;
  final String? asset;
  final VehicleSpec spec;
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
          height: 220,
          color: _panelBlue,
          child: CustomPaint(
            painter: _GridPainter(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
              // Multiply drops the artwork's white backdrop into the blue
              // panel. Our bundled artwork is used when the app has it for
              // this class, else the API image. The width and height of the
              // load space are called out beside it.
              child: Column(
                children: [
                  _WidthBracket(
                    label: 'vehicle_spec_cm'
                        .tr(args: ['${spec.widthCm}'])
                        .localizeDigits(context),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: asset != null
                              ? Image.asset(
                                  asset!,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                  color: _panelBlue,
                                  colorBlendMode: BlendMode.multiply,
                                  semanticLabel: title,
                                )
                              : VehicleImage(
                                  imageUrl: imageUrl,
                                  semanticLabel: title,
                                  color: _panelBlue,
                                  colorBlendMode: BlendMode.multiply,
                                ),
                        ),
                        const SizedBox(width: 10),
                        _HeightBracket(
                          label: 'vehicle_spec_cm'
                              .tr(args: ['${spec.heightCm}'])
                              .localizeDigits(context),
                        ),
                      ],
                    ),
                  ),
                ],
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

const _dimensionColor = Color(0xFF1F1F1F);

TextStyle get _dimensionStyle => _style(17, FontWeight.w700);

/// A measuring line across the top, with end ticks and the width in its
/// middle.
class _WidthBracket extends StatelessWidget {
  const _WidthBracket({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 30,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _BracketPainter(horizontal: true)),
        ),
        Container(
          color: _panelBlue,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(label, style: _dimensionStyle),
        ),
      ],
    ),
  );
}

/// A measuring line down the side, with end ticks and the height beside it.
class _HeightBracket extends StatelessWidget {
  const _HeightBracket({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox(
        width: 10,
        child: SizedBox.expand(
          child: CustomPaint(painter: _BracketPainter(horizontal: false)),
        ),
      ),
      const SizedBox(width: 8),
      Text(label, style: _dimensionStyle),
    ],
  );
}

class _BracketPainter extends CustomPainter {
  const _BracketPainter({required this.horizontal});

  final bool horizontal;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _dimensionColor
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    const tick = 6.0;
    if (horizontal) {
      final y = size.height / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      canvas.drawLine(Offset(0, y - tick), Offset(0, y + tick), paint);
      canvas.drawLine(
        Offset(size.width, y - tick),
        Offset(size.width, y + tick),
        paint,
      );
    } else {
      final x = size.width / 2;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(x - tick, 0), Offset(x + tick, 0), paint);
      canvas.drawLine(
        Offset(x - tick, size.height),
        Offset(x + tick, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BracketPainter oldDelegate) =>
      oldDelegate.horizontal != horizontal;
}

/// Pickup above drop, joined by a dashed line, as in the trip sheet.
class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.pickup, required this.drop});

  final String pickup;
  final String drop;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('vehicle-info-route'),
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: colorWhite,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        if (pickup.isNotEmpty)
          _RouteRow(
            marker: const _ArrowBadge(up: true),
            label: 'recent_pickup'.tr(),
            address: pickup,
          ),
        if (pickup.isNotEmpty && drop.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(left: 13),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                height: 18,
                width: 2,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Color(0xFFD1D5DB)),
                ),
              ),
            ),
          ),
        if (drop.isNotEmpty)
          _RouteRow(
            marker: const _ArrowBadge(up: false),
            label: 'recent_drop'.tr(),
            address: drop,
          ),
      ],
    ),
  );
}

class _RouteRow extends StatelessWidget {
  const _RouteRow({
    required this.marker,
    required this.label,
    required this.address,
  });

  final Widget marker;
  final String label;
  final String address;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      marker,
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: _style(13, FontWeight.w700, _mutedColor)),
            const SizedBox(height: 2),
            Text(address, style: _style(13, FontWeight.w400, _mutedColor)),
          ],
        ),
      ),
    ],
  );
}

/// The fare notes, one bullet each (the same copy as the booking summary).
class _NotesCard extends StatelessWidget {
  const _NotesCard();

  @override
  Widget build(BuildContext context) {
    final notes = 'booking_payment_notes'
        .tr()
        .split('\n')
        .map((line) => line.replaceFirst(RegExp(r'^\s*•\s*'), '').trim())
        .where((line) => line.isNotEmpty);
    return Container(
      key: const ValueKey('vehicle-info-notes'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorWhite,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final note in notes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: _style(13, FontWeight.w400, _mutedColor)),
                  Expanded(
                    child: Text(
                      note,
                      style: _style(13, FontWeight.w400, _mutedColor),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Green up-arrow (pickup) / red down-arrow (drop) in a round badge.
class _ArrowBadge extends StatelessWidget {
  const _ArrowBadge({required this.up});

  final bool up;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: up ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
    ),
    child: Icon(
      up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
      size: 18,
      color: Colors.white,
    ),
  );
}
