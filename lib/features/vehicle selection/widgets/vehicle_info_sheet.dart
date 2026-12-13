import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../../../core/widgets/vehicle_image.dart';
import '../model/vehicle_spec.dart';

const _sheetBackground = Color(0xFFFCFCFD);
// The vehicle panel is white (no blue tint); the faint grey grid and border
// keep it readable against the sheet.
const _panelColor = Color(0xFFFFFFFF);
const _boxColor = Color(0xFF3B82F6);
const _gridLine = Color(0x14000000);
const _titleColor = Color(0xFF1F2A44);
const _mutedColor = Color(0xFF6B7280);
const _doneBlue = Color(0xFF0A5CFF);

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
        semanticLabel: (VehicleSpec.nameKeyFor(vehicleClass) ?? spec.nameKey)
            .tr(),
        onTap: () {
          showVehicleInfoSheet(context, vehicleClass, spec, imageUrl: imageUrl);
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

/// "7" for 7.0, "3.5" for 3.5: whole numbers lose the trailing ".0".
String _trim(double v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? r.round().toString() : r.toString();
}

class _VehicleInfoSheet extends StatelessWidget {
  const _VehicleInfoSheet({
    required this.vehicleClass,
    required this.spec,
    required this.imageUrl,
  });

  final String vehicleClass;
  final VehicleSpec spec;
  final String imageUrl;

  /// Two-wheelers are quoted in cm, everything bigger in feet.
  bool get _inCm => spec.key == 'two_wheeler' || spec.key == 'cycle';

  String _dim(int cm) => _inCm ? '$cm' : _trim(cm / 30.48);
  String get _unit => _inCm ? 'cm' : 'ft';

  @override
  Widget build(BuildContext context) {
    final l = _dim(spec.lengthCm);
    final w = _dim(spec.widthCm);
    final h = _dim(spec.heightCm);
    final sizeText = _inCm
        ? '${l}cm x ${w}cm x $h cm'
        : '${l}ft x ${w}ft x ${h}ft';
    final subtitle = '${spec.maxWeightKg} kg  •  $sizeText'.localizeDigits(
      context,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 16, bottom: 12),
            child: Material(
              color: colorWhite,
              shape: const CircleBorder(),
              elevation: 2,
              child: InkWell(
                key: const ValueKey('vehicle-info-close'),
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
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        child: Column(
                          children: [
                            _ArtworkPanel(
                              imageUrl: imageUrl,
                              asset: imageUrl.trim().isEmpty
                                  ? vehicleSheetAsset(vehicleClass)
                                  : null,
                              title:
                                  (VehicleSpec.nameKeyFor(vehicleClass) ??
                                          spec.nameKey)
                                      .tr(),
                              widthLabel: '$w $_unit'.localizeDigits(context),
                              heightLabel: '$h $_unit'.localizeDigits(context),
                              boxRatio: spec.widthCm / spec.heightCm,
                            ),
                            const SizedBox(height: 22),
                            Text(
                              (VehicleSpec.nameKeyFor(vehicleClass) ??
                                      spec.nameKey)
                                  .tr(),
                              textAlign: TextAlign.center,
                              style: _style(30, FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              subtitle,
                              textAlign: TextAlign.center,
                              style: _style(20, FontWeight.w500),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              '${'vehicle_spec_fleet_includes'.tr()}: '
                              '${spec.fleetKey.tr()}',
                              key: const ValueKey('vehicle-info-fleet'),
                              textAlign: TextAlign.center,
                              style: _style(15, FontWeight.w400, _mutedColor),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              spec.goodForKey.tr(),
                              textAlign: TextAlign.center,
                              style: _style(15, FontWeight.w400, _mutedColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton(
                          key: const ValueKey('vehicle-info-done'),
                          style: FilledButton.styleFrom(
                            backgroundColor: _doneBlue,
                            foregroundColor: colorWhite,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            'vehicle_spec_done'.tr(),
                            style: _style(18, FontWeight.w700, colorWhite),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// White measuring panel: the vehicle artwork on the left, and beside it the
/// load box with its width above and its height at the side. The sizes belong
/// to the box, so no measuring lines cross the vehicle.
class _ArtworkPanel extends StatelessWidget {
  const _ArtworkPanel({
    required this.imageUrl,
    required this.asset,
    required this.title,
    required this.widthLabel,
    required this.heightLabel,
    required this.boxRatio,
  });

  final String imageUrl;
  final String? asset;
  final String title;
  final String widthLabel;
  final String heightLabel;

  /// Load box width ÷ height, so the drawn box keeps the real shape.
  final double boxRatio;

  @override
  Widget build(BuildContext context) => Container(
    height: 220,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: _panelColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE5E7EB)),
    ),
    child: CustomPaint(
      painter: _GridPainter(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              // The API `imageUrl` (vehicle-types/<type>/primary/...) is used
              // for every vehicle; bundled artwork only when the API sent
              // none. Multiply drops the artwork's white backdrop.
              child: asset != null
                  ? Image.asset(
                      asset!,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      color: _panelColor,
                      colorBlendMode: BlendMode.multiply,
                      semanticLabel: title,
                    )
                  : VehicleImage(
                      imageUrl: imageUrl,
                      semanticLabel: title,
                      color: _panelColor,
                      colorBlendMode: BlendMode.multiply,
                    ),
            ),
            const SizedBox(width: 16),
            _LoadBox(
              widthLabel: widthLabel,
              heightLabel: heightLabel,
              ratio: boxRatio,
            ),
          ],
        ),
      ),
    ),
  );
}

/// The load box with its width called out above it and its height beside it.
class _LoadBox extends StatelessWidget {
  const _LoadBox({
    required this.widthLabel,
    required this.heightLabel,
    required this.ratio,
  });

  final String widthLabel;
  final String heightLabel;
  final double ratio;

  static const _height = 80.0;

  @override
  Widget build(BuildContext context) {
    final width = (_height * ratio).clamp(64.0, 104.0);
    return Column(
      key: const ValueKey('vehicle-info-load-box'),
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: width,
          child: Column(
            children: [
              Text(widthLabel, style: _dimensionStyle),
              const SizedBox(height: 4),
              const SizedBox(
                width: double.infinity,
                height: 12,
                child: CustomPaint(painter: _BracketPainter(horizontal: true)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: width,
              height: _height,
              decoration: BoxDecoration(
                color: _boxColor,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: _height,
              child: _HeightBracket(label: heightLabel),
            ),
          ],
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const step = 28.0;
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

const _dimensionColor = Color(0xFF1F2A44);

TextStyle get _dimensionStyle => _style(17, FontWeight.w700);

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
