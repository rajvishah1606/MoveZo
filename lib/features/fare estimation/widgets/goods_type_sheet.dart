import 'package:movezo/core/widgets/movezo_close_button.dart';
import 'package:movezo/core/widgets/movezo_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/prohibited_items_sheet.dart';
import '../model/goods_type_model.dart';

const _blue = Color(0xFF1648FF);
const _red = Color(0xFFFF383C);
const _title = Color(0xFF1F1F1F);
const _muted = Color(0xFF727272);
const _otherMaxLength = 500;

/// Display label for a goods type: "Other (please specify)" for the catch-all,
/// otherwise the API name in sentence case.
String goodsTypeLabel(GoodsTypeModel type) {
  if (type.isOther) return 'goods_other_specify'.tr();
  final name = type.name;
  return name.isEmpty
      ? ''
      : '${name[0].toUpperCase()}${name.substring(1).toLowerCase()}';
}

/// Result of [showGoodsTypeSheet]: the chosen type and, for "Other", its text.
typedef GoodsTypeChoice = ({GoodsTypeModel type, String otherText});

/// Figma "Select Goods Type" sheet (Customer App › Select Goods Type, frame
/// iPhone 17 - 165). Returns null when closed or cancelled.
Future<GoodsTypeChoice?> showGoodsTypeSheet(
  BuildContext context, {
  required List<GoodsTypeModel> types,
  GoodsTypeModel? selected,
  String otherText = '',
}) => showMovezoModalBottomSheet<GoodsTypeChoice>(
  context: context,
  isScrollControlled: true,
  builder: (_) =>
      GoodsTypeSheet(types: types, selected: selected, otherText: otherText),
);

class GoodsTypeSheet extends StatefulWidget {
  const GoodsTypeSheet({
    required this.types,
    this.selected,
    this.otherText = '',
    super.key,
  });

  final List<GoodsTypeModel> types;
  final GoodsTypeModel? selected;
  final String otherText;

  @override
  State<GoodsTypeSheet> createState() => _GoodsTypeSheetState();
}

class _GoodsTypeSheetState extends State<GoodsTypeSheet> {
  late GoodsTypeModel? _selected = widget.selected;
  late final _otherController = TextEditingController(text: widget.otherText)
    ..addListener(() => setState(() {}));

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  bool get _canConfirm {
    final selected = _selected;
    if (selected == null) return false;
    return !selected.isOther || _otherController.text.trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Lift the sheet above the keyboard while the Other field is focused.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          key: const ValueKey('goods-type-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'select_goods_type'.tr(),
                      style: const TextStyle(
                        fontFamily: Fonts.fontFamily,
                        fontSize: Fonts.sizeTitle,
                        fontWeight: FontWeight.w700,
                        color: _title,
                      ),
                    ),
                  ),
                  MovezoCloseButton(
                    key: const ValueKey('goods-type-close'),
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final type in widget.types) _option(type),
              const SizedBox(height: 6),
              const GoodsRestrictedRow(),
              if (_selected?.isOther ?? false) ...[
                const SizedBox(height: 16),
                _otherField(),
              ],
              const SizedBox(height: 18),
              _button(
                key: const ValueKey('goods-type-confirm'),
                label: 'goods_confirm'.tr(),
                filled: true,
                onTap: _canConfirm
                    ? () => Navigator.pop<GoodsTypeChoice>(context, (
                        type: _selected!,
                        otherText: _otherController.text.trim(),
                      ))
                    : null,
              ),
              const SizedBox(height: 12),
              _button(
                key: const ValueKey('goods-type-cancel'),
                label: 'goods_cancel'.tr(),
                filled: false,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(GoodsTypeModel type) {
    final isSelected = _selected == type;
    return InkWell(
      key: ValueKey('goods-type-option-${type.value}'),
      onTap: () => setState(() => _selected = type),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 24,
              color: isSelected ? _blue : const Color(0xFFA9A9A9),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                goodsTypeLabel(type),
                style: const TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: Fonts.sizeRegular,
                  color: _title,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _otherField() => TextField(
    key: const ValueKey('goods-type-other-field'),
    controller: _otherController,
    autofocus: widget.otherText.isEmpty,
    maxLength: _otherMaxLength,
    textCapitalization: TextCapitalization.sentences,
    style: const TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: Fonts.sizeRegular,
      color: _title,
    ),
    decoration: InputDecoration(
      hintText: 'goods_other_hint'.tr(),
      hintStyle: const TextStyle(
        fontFamily: Fonts.fontFamily,
        fontSize: Fonts.sizeRegular,
        fontStyle: FontStyle.italic,
        color: _muted,
      ),
      // Counter sits inside the field on the right, as in Figma.
      counterText: '',
      suffixText: '${_otherController.text.length}/$_otherMaxLength',
      suffixStyle: const TextStyle(
        fontFamily: Fonts.fontFamily,
        fontSize: Fonts.sizeRegular,
        color: _muted,
      ),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE1E1E1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _blue),
      ),
    ),
  );

  Widget _button({
    required Key key,
    required String label,
    required bool filled,
    required VoidCallback? onTap,
  }) =>
      MovezoButton(key: key, label: label, onPressed: onTap, outlined: !filled);
}

/// Red "Do not share restricted Items" warning with "See all >", which opens
/// the Restricted Items sheet. Used on the goods card and in the sheet.
class GoodsRestrictedRow extends StatelessWidget {
  const GoodsRestrictedRow({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 18,
        height: 18,
        decoration: const BoxDecoration(color: _red, shape: BoxShape.circle),
        child: const Icon(Icons.priority_high, size: 12, color: Colors.white),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          'goods_restricted_warning'.tr(),
          style: const TextStyle(
            fontFamily: Fonts.fontFamily,
            fontSize: Fonts.sizeBold,
            fontWeight: FontWeight.w700,
            color: _red,
          ),
        ),
      ),
      InkWell(
        key: const ValueKey('goods-restricted-see-all'),
        onTap: () => showProhibitedItemsSheet(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Text(
                'goods_see_all'.tr(),
                style: const TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: Fonts.sizeBold,
                  fontWeight: FontWeight.w700,
                  color: _blue,
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: _blue),
            ],
          ),
        ),
      ),
    ],
  );
}
