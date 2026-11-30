import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/inline_field_validation.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:movezo/core/widgets/movezo_bottom_sheet.dart';
import 'package:movezo/core/widgets/movezo_info_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../provider/office_shifting_provider.dart';
import '../widgets/office_flow_widgets.dart';
import 'office_shifting_sites_screen.dart';

class OfficeShiftingScopeScreen extends StatelessWidget {
  const OfficeShiftingScopeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OfficeShiftingProvider>();
    return OfficeFlowScaffold(
      title: 'office_scope'.tr(),
      subtitle: 'It helps us to understand the shipment',
      step: 1,
      buttonLabel: 'continue'.tr(),
      // Counters start at 0; Continue waits for at least one item.
      continueEnabled: provider.hasInventory,
      onContinue: () => AppNavigator.pushRoute(
        context,
        MaterialPageRoute(builder: (_) => const OfficeShiftingSitesScreen()),
      ),
      body: OfficeCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OfficePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'office_inventory_item'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: officeText(9, FontWeight.w700),
                        ),
                      ),
                      InkWell(
                        onTap: () => _showAddItem(context),
                        child: Text(
                          'office_add_other'.tr(),
                          style: officeText(9, FontWeight.w700, officeBlue),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: provider.inventory.entries
                          .map(
                            (entry) => Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: entry.key == 'Heavy Assets' ? 0 : 6,
                                ),
                                child: _InventoryTile(
                                  name: entry.key,
                                  count: entry.value,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  if (provider.customInventory.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'office_other_item'.tr(),
                      style: officeText(9, FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    for (
                      var index = 0;
                      index < provider.customInventory.length;
                      index++
                    ) ...[
                      _OtherItem(
                        item: provider.customInventory[index],
                        onRemove: () => provider.removeCustomInventoryItem(
                          provider.customInventory[index],
                        ),
                      ),
                      if (index != provider.customInventory.length - 1)
                        const SizedBox(height: 5),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            OfficePanel(
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            'office_it_service'.tr(),
                            style: officeText(9, FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const MovezoInfoButton(info: MovezoInfo.itService),
                      ],
                    ),
                  ),
                  OfficeSwitch(
                    value: provider.itServiceRequired,
                    onChanged: provider.setItServiceRequired,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddItem(BuildContext context) async {
    final item = await showMovezoModalBottomSheet<OfficeCustomInventoryItem>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AddOtherItemSheet(),
    );
    if (item == null || !context.mounted) return;
    context.read<OfficeShiftingProvider>().addCustomInventoryItem(
      title: item.title,
      description: item.description,
      image: item.image,
      quantity: item.quantity,
      size: item.size,
      weight: item.weight,
      needsDismantling: item.needsDismantling,
      fragile: item.fragile,
    );
  }
}

class _InventoryTile extends StatelessWidget {
  const _InventoryTile({required this.name, required this.count});
  final String name;
  final int count;

  /// Artwork per inventory key from [OfficeShiftingProvider.inventory].
  static String _imageFor(String name) => switch (name) {
    'Seats' => CommonImages.Seats,
    'Server' => CommonImages.Server,
    'Heavy Assets' => CommonImages.Heavy_Assets,
    _ => CommonImages.Workstations,
  };

  @override
  Widget build(BuildContext context) {
    final provider = context.read<OfficeShiftingProvider>();
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFFEFEFE),
        border: Border.all(color: const Color(0xFFD8D8D8), width: 0.7),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 52,
            height: 33,
            child: Image.asset(_imageFor(name), fit: BoxFit.cover),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name,
                    maxLines: 1,
                    style: officeText(8, FontWeight.w400),
                  ),
                ),
              ),
              // Sheet P-23 explains what counts as a heavy asset.
              if (name == 'Heavy Assets') ...[
                const SizedBox(width: 3),
                const MovezoInfoButton(info: MovezoInfo.heavyAssets, size: 9),
              ],
            ],
          ),
          const SizedBox(height: 3),
          // Scales down for multi-digit counts on narrow screens.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _CountButton(
                  key: ValueKey('office-inventory-minus-$name'),
                  assetPath: 'assets/images/office_shifting/minus.svg',
                  onTap: () => provider.changeInventory(name, -1),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.8),
                  child: Text('$count', style: officeText(10, FontWeight.w400)),
                ),
                _CountButton(
                  key: ValueKey('office-inventory-add-$name'),
                  assetPath: 'assets/images/office_shifting/add.svg',
                  onTap: () => provider.changeInventory(name, 1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountButton extends StatelessWidget {
  const _CountButton({required this.assetPath, required this.onTap, super.key});
  final String assetPath;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(4.8),
    child: Container(
      padding: const EdgeInsets.all(4.8),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F0F0),
        borderRadius: BorderRadius.circular(4.8),
      ),
      child: SvgPicture.asset(assetPath, width: 9, height: 9),
    ),
  );
}

class _OtherItem extends StatelessWidget {
  const _OtherItem({required this.item, required this.onRemove});
  final OfficeCustomInventoryItem item;
  final VoidCallback onRemove;

  /// Size, dismantling, fragile and (above 1) quantity, in P-22 order.
  static List<String> _details(OfficeCustomInventoryItem item) => [
    if (item.size != null) item.size!.labelKey.tr(),
    if (item.needsDismantling) 'office_item_needs_dismantling'.tr(),
    if (item.fragile) 'office_item_fragile'.tr(),
    if (item.quantity > 1) 'office_item_qty'.tr(args: ['${item.quantity}']),
  ];

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFF6F6F6), width: 1.5),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: _XFileImage(image: item.image, width: 70, height: 70),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                // Keeps long titles clear of the overlaid remove button.
                padding: const EdgeInsets.only(right: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // P-22: "Conference table · Large · Needs dismantling".
                    Text.rich(
                      key: const ValueKey('office-other-item-summary'),
                      TextSpan(
                        text: item.title,
                        style: officeText(10, FontWeight.w700),
                        children: [
                          for (final detail in _details(item))
                            TextSpan(
                              text: ' · $detail',
                              style: officeText(
                                10,
                                FontWeight.w400,
                                const Color(0xFF4F4F53),
                              ),
                            ),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        item.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: officeText(
                          8,
                          FontWeight.w400,
                          const Color(0xFF4F4F53),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        // Figma: 2.5 px from the card top, 5 px from its right edge
        // (offsets are relative to the 5 px padding + 1.5 px border).
        Positioned(
          top: -4,
          right: -1.5,
          child: GestureDetector(
            onTap: onRemove,
            behavior: HitTestBehavior.opaque,
            child: SvgPicture.asset(
              'assets/images/office_shifting/close_circle.svg',
              width: 18,
              height: 21,
            ),
          ),
        ),
      ],
    ),
  );
}

class _AddOtherItemSheet extends StatefulWidget {
  const _AddOtherItemSheet();

  @override
  State<_AddOtherItemSheet> createState() => _AddOtherItemSheetState();
}

class _AddOtherItemSheetState extends State<_AddOtherItemSheet> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _picker = ImagePicker();
  XFile? _image;
  String? _imageError;
  bool _submitted = false;
  OfficeItemSize? _size;
  OfficeItemWeight? _weight;
  int _quantity = 1;
  bool _needsDismantling = false;
  bool _fragile = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1600,
      );
      if (image == null || !mounted) return;
      final extension = image.name.split('.').last.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)) {
        setState(() => _imageError = 'office_item_image_invalid'.tr());
        return;
      }
      if (await image.length() > 10 * 1024 * 1024) {
        setState(() => _imageError = 'office_item_image_too_large'.tr());
        return;
      }
      setState(() {
        _image = image;
        _imageError = null;
      });
    } on MissingPluginException {
      setState(() => _imageError = 'office_item_image_restart'.tr());
    } on PlatformException catch (error) {
      setState(
        () => _imageError = error.message ?? 'office_item_image_failed'.tr(),
      );
    }
  }

  String? get _titleError {
    final title = _titleController.text.trim();
    if (title.isEmpty) return 'office_item_title_required'.tr();
    return InputValidators.length(title, 'v_item_name'.tr(), min: 2, max: 50);
  }

  void _submit() {
    setState(() {
      _submitted = true;
      _imageError = _image == null ? 'office_item_image_required'.tr() : null;
    });
    // Name, size and photo are required; weight, flags and note are not.
    if (_titleError != null || _size == null || _image == null) {
      return;
    }
    Navigator.pop(
      context,
      OfficeCustomInventoryItem(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        image: _image!,
        quantity: _quantity,
        size: _size,
        weight: _weight,
        needsDismantling: _needsDismantling,
        fragile: _fragile,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      25,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
                      'office_add_other_item'.tr(),
                      style: officeText(14, FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'office_shifting_subtitle'.tr(),
                      style: officeText(
                        10,
                        FontWeight.w400,
                        const Color(0xFF75787E),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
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
          const SizedBox(height: 30),
          InlineFieldValidation(
            enabled: _submitted,
            listenable: _titleController,
            validator: () => _titleError,
            child: OfficeInputField(
              key: const ValueKey('office-item-name'),
              label: 'office_item_title'.tr(),
              hint: 'office_item_title_hint'.tr(),
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              fillColor: Colors.white,
              borderColor: const Color(0xFFE8E8E8),
            ),
          ),
          const SizedBox(height: 14),
          _SheetLabel('office_item_size'.tr()),
          _ChoiceRow(
            options: [
              for (final size in OfficeItemSize.values)
                (
                  key: 'office-item-size-${size.name}',
                  label: size.labelKey.tr(),
                  hint: '${size.labelKey}_hint'.tr(),
                  selected: _size == size,
                  onTap: () => setState(() => _size = size),
                ),
            ],
          ),
          if (_submitted && _size == null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                'office_item_size_required'.tr(),
                style: officeText(8, FontWeight.w400, officeErrorColor),
              ),
            ),
          const SizedBox(height: 14),
          _SheetLabel('office_item_weight'.tr()),
          _ChoiceRow(
            options: [
              for (final weight in OfficeItemWeight.values)
                (
                  key: 'office-item-weight-${weight.name}',
                  label: weight.labelKey.tr(),
                  hint: null,
                  selected: _weight == weight,
                  // Tap again to clear: weight is optional.
                  onTap: () => setState(
                    () => _weight = _weight == weight ? null : weight,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _SheetLabel('office_item_quantity'.tr())),
              _CountButton(
                key: const ValueKey('office-item-qty-minus'),
                assetPath: 'assets/images/office_shifting/minus.svg',
                onTap: () =>
                    setState(() => _quantity = (_quantity - 1).clamp(1, 99)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  '$_quantity',
                  key: const ValueKey('office-item-qty'),
                  style: officeText(11, FontWeight.w600),
                ),
              ),
              _CountButton(
                key: const ValueKey('office-item-qty-plus'),
                assetPath: 'assets/images/office_shifting/add.svg',
                onTap: () =>
                    setState(() => _quantity = (_quantity + 1).clamp(1, 99)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _ToggleRow(
            key: const ValueKey('office-item-dismantling'),
            label: 'office_item_needs_dismantling'.tr(),
            value: _needsDismantling,
            onChanged: (value) => setState(() => _needsDismantling = value),
          ),
          _ToggleRow(
            key: const ValueKey('office-item-fragile'),
            label: 'office_item_fragile'.tr(),
            value: _fragile,
            onChanged: (value) => setState(() => _fragile = value),
          ),
          const SizedBox(height: 8),
          OfficeInputField(
            key: const ValueKey('office-item-note'),
            label: 'office_item_note'.tr(),
            hint: 'office_item_note_hint'.tr(),
            controller: _descriptionController,
            inputFormatters: [LengthLimitingTextInputFormatter(200)],
            maxLines: 3,
            fillColor: Colors.white,
            borderColor: const Color(0xFFE8E8E8),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: _pickImage,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              constraints: const BoxConstraints(minHeight: 47),
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: _imageError == null
                      ? const Color(0xFFE8E8E8)
                      : Theme.of(context).colorScheme.error,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  if (_image != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: _XFileImage(image: _image!, width: 30, height: 30),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'office_upload_image'.tr(),
                          style: officeText(
                            8,
                            FontWeight.w400,
                            const Color(0xFF4F4F53),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _image?.name ?? 'office_choose_item_image'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: officeText(
                            11.5,
                            FontWeight.w400,
                            _image == null
                                ? const Color(0xFF8A8A8E)
                                : const Color(0xFF1F1F1F),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.ios_share,
                    size: 20,
                    color: Color(0xFF6F6F6F),
                  ),
                ],
              ),
            ),
          ),
          if (_imageError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                _imageError!,
                style: officeText(
                  8,
                  FontWeight.w400,
                  Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 20),
          OfficeSheetButton(label: 'office_add_item'.tr(), onPressed: _submit),
        ],
      ),
    ),
  );
}

class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: officeText(9, FontWeight.w700)),
  );
}

typedef _Choice = ({
  String key,
  String label,
  String? hint,
  bool selected,
  VoidCallback onTap,
});

/// P-22 chips (size / weight), equal widths, selected in Office blue.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.options});
  final List<_Choice> options;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (index, option) in options.indexed) ...[
        if (index > 0) const SizedBox(width: 6),
        Expanded(
          child: Semantics(
            selected: option.selected,
            button: true,
            child: InkWell(
              key: ValueKey(option.key),
              onTap: option.onTap,
              borderRadius: BorderRadius.circular(8),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                decoration: BoxDecoration(
                  color: option.selected
                      ? const Color(0xFFEFF2FF)
                      : Colors.white,
                  border: Border.all(
                    color: option.selected
                        ? officeBlue
                        : const Color(0xFFE8E8E8),
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: officeText(
                        9,
                        FontWeight.w600,
                        option.selected ? officeBlue : const Color(0xFF1F1F1F),
                      ),
                    ),
                    if (option.hint != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        option.hint!,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: officeText(
                          7,
                          FontWeight.w400,
                          const Color(0xFF75787E),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label, style: officeText(10, FontWeight.w400))),
        OfficeSwitch(value: value, onChanged: onChanged),
      ],
    ),
  );
}

class _XFileImage extends StatefulWidget {
  const _XFileImage({
    required this.image,
    required this.width,
    required this.height,
  });

  final XFile image;
  final double width;
  final double height;

  @override
  State<_XFileImage> createState() => _XFileImageState();
}

class _XFileImageState extends State<_XFileImage> {
  late Future<Uint8List> _bytes = widget.image.readAsBytes();

  @override
  void didUpdateWidget(covariant _XFileImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image.path != widget.image.path) {
      _bytes = widget.image.readAsBytes();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _bytes,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return SizedBox(
          width: widget.width,
          height: widget.height,
          child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      }
      return Image.memory(
        snapshot.data!,
        width: widget.width,
        height: widget.height,
        fit: BoxFit.cover,
      );
    },
  );
}
