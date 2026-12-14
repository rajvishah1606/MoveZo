import 'package:easy_localization/easy_localization.dart';
import '../../../core/constants/common_font.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../model/address_listmodel.dart';

class SaveAddressSelector extends StatelessWidget {
  const SaveAddressSelector({
    super.key,
    required this.selectedType,
    required this.onChanged,
    required this.otherLabelController,
  });

  final AddressType? selectedType;
  final ValueChanged<AddressType?> onChanged;
  final TextEditingController otherLabelController;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE9E9EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'save_as'.tr(),
            style: const TextStyle(
              fontSize: Fonts.sizeBold,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: AddressType.values.map((type) {
              final selected = selectedType == type;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: type == AddressType.other ? 0 : 8,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onChanged(selected ? null : type),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 46,
                      decoration: BoxDecoration(
                        color: selected
                            ? colorPrimary.withValues(alpha: .09)
                            : const Color(0xFFF7F7F8),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? colorPrimary
                              : const Color(0xFFE5E5E8),
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            CommonImages.addressIcon(type.name),
                            width: 19,
                            height: 19,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _label(type).tr(),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            child: selectedType == AddressType.other
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: MovezoTextField(
                      controller: otherLabelController,
                      textCapitalization: TextCapitalization.words,
                      inputFormatters: [LengthLimitingTextInputFormatter(20)],
                      decoration: InputDecoration(
                        labelText: 'address_label'.tr(),
                        hintText: 'address_label_example'.tr(),
                        filled: true,
                        fillColor: const Color(0xFFF7F7F8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      validator: (value) {
                        if (selectedType == AddressType.other &&
                            (value == null || value.trim().isEmpty)) {
                          return 'address_label_required'.tr();
                        }
                        return null;
                      },
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 8),
          Text(
            'save_address_optional_hint'.tr(),
            style: const TextStyle(
              color: Color(0xFF77777E),
              fontSize: Fonts.sizeRegular,
            ),
          ),
        ],
      ),
    );
  }

  static String _label(AddressType type) => switch (type) {
    AddressType.home => 'type_home',
    AddressType.office => 'type_office',
    AddressType.other => 'type_other',
  };
}
