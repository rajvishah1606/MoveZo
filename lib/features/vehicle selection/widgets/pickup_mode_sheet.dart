import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../../../core/widgets/vehicle_image.dart';
import '../../flex15/widgets/flex_sheets.dart';
import '../model/pickup_mode.dart';

const _titleColor = Color(0xFF1F1F1F);
const _mutedColor = Color(0xFF4F4F53);
const _cardColor = Color(0xFFF8F8F8);
const _selectedCardColor = Color(0xFFF5F7FE);

TextStyle _style(double size, FontWeight weight, [Color color = _titleColor]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: Fonts.sizeFor(size, weight),
      fontWeight: weight,
      color: color,
      height: 1.35,
    );

typedef PickupModeChoice = ({PickupMode mode, bool makeDefault});

/// P-02 "How soon do you need the driver?" sheet shown before Find Driver.
/// Returns null when dismissed.
Future<PickupModeChoice?> showPickupModeSheet(
  BuildContext context, {
  required String vehicleImageUrl,
  PickupMode? initialMode,
  bool initialMakeDefault = false,
}) => showMovezoModalBottomSheet<PickupModeChoice>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _PickupModeSheet(
    vehicleImageUrl: vehicleImageUrl,
    initialMode: initialMode,
    initialMakeDefault: initialMakeDefault,
  ),
);

class _PickupModeSheet extends StatefulWidget {
  const _PickupModeSheet({
    required this.vehicleImageUrl,
    required this.initialMode,
    required this.initialMakeDefault,
  });

  final String vehicleImageUrl;
  final PickupMode? initialMode;
  final bool initialMakeDefault;

  @override
  State<_PickupModeSheet> createState() => _PickupModeSheetState();
}

class _PickupModeSheetState extends State<_PickupModeSheet> {
  late PickupMode? _mode = widget.initialMode;
  late bool _makeDefault = widget.initialMakeDefault;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 25, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  'pickup_mode_title'.tr(),
                  style: _style(16, FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              InkWell(
                key: const ValueKey('pickup-mode-close'),
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFEDEDED)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const AppImageIcon(CommonImages.clear, size: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _ModeCard(
            image: VehicleImage(imageUrl: widget.vehicleImageUrl),
            title: 'pickup_mode_instant'.tr(),
            body: 'pickup_mode_instant_body'.tr(),
            selected: _mode == PickupMode.instant,
            onTap: () => setState(() => _mode = PickupMode.instant),
          ),
          const SizedBox(height: 10),
          _ModeCard(
            key: const ValueKey('pickup-mode-wait-save'),
            image: VehicleImage(imageUrl: widget.vehicleImageUrl),
            title: 'pickup_mode_wait_save'.tr(),
            body: 'pickup_mode_wait_save_body'.tr(),
            selected: _mode == PickupMode.waitAndSave,
            onTap: () => setState(() => _mode = PickupMode.waitAndSave),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const ValueKey('flex-how-it-works'),
              onPressed: () => showFlexHowItWorksSheet(context),
              child: Text('flex_how_link'.tr()),
            ),
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: () => setState(() => _makeDefault = !_makeDefault),
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                Checkbox(
                  value: _makeDefault,
                  activeColor: colorsecondary,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (value) =>
                      setState(() => _makeDefault = value ?? false),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'pickup_mode_set_default'.tr(),
                    style: _style(12, FontWeight.w400, _mutedColor),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          // Continue stays disabled until a card is picked.
          IgnorePointer(
            ignoring: _mode == null,
            child: AnimatedOpacity(
              opacity: _mode == null ? 0.4 : 1,
              duration: const Duration(milliseconds: 150),
              child: MovezoSheetPrimaryButton(
                label: 'continue'.tr(),
                onPressed: () => Navigator.pop<PickupModeChoice>(context, (
                  mode: _mode!,
                  makeDefault: _makeDefault,
                )),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.image,
    required this.title,
    required this.body,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final Widget image;
  final String title;
  final String body;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: selected ? _selectedCardColor : _cardColor,
        border: Border.all(
          color: selected ? colorsecondary : Colors.transparent,
          width: 1.5,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          SizedBox(width: 78, height: 50, child: image),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _style(14, FontWeight.w700)),
                const SizedBox(height: 4),
                Text(body, style: _style(12, FontWeight.w400, _mutedColor)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            selected ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 20,
            color: selected ? colorsecondary : const Color(0xFFBDBDBD),
          ),
        ],
      ),
    ),
  );
}
