import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/utlis/indian_mobile_formatter.dart';
import '../../../core/utlis/input_validators.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/app_image_icon.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/movezo_button.dart';
import '../../../core/widgets/movezo_details_input_field.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../../../routes/app_navigator.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../address/model/recent_address_model.dart';
import '../../pickup_location/screens/FullScreenMapPicker.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/booking_route.dart';

const routeInkColor = Color(0xFF1F1F1F);
const _captionColor = Color(0xFF4F4F53);
const _blue = Color(0xFF1648FF);
const _hairline = Color(0xFFEFEFEF);

/// Pickup green, stop orange, drop red (Figma iPhone 17 - 177).
Color routePlaceColor(RoutePlaceKind kind) => switch (kind) {
  RoutePlaceKind.pickup => const Color(0xFF28AD00),
  RoutePlaceKind.stop => const Color(0xFFEA7A06),
  RoutePlaceKind.drop => const Color(0xFFFF0000),
};

/// Searches for a place; null when the customer went back, or when the place
/// has no position (they are told to set it on the map).
Future<SelectedLocation?> searchRoutePlace(
  BuildContext context,
  RoutePlaceKind kind,
) async {
  final found = await AppNavigator.pushRoute<SelectedLocation>(
    context,
    MaterialPageRoute(
      builder: (_) => PlaceSearchScreen(
        title: switch (kind) {
          RoutePlaceKind.pickup => 'from_label',
          RoutePlaceKind.stop => 'search_stop',
          RoutePlaceKind.drop => 'to_label',
        }.tr(),
        purpose: kind == RoutePlaceKind.pickup
            ? RecentAddressType.pickup
            : RecentAddressType.drop,
      ),
    ),
  );
  if (found == null || !context.mounted) return null;
  if (const RoutePlace().movedTo(found).isSet) return found;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('route_place_no_position'.tr()),
        behavior: SnackBarBehavior.floating,
      ),
    );
  return null;
}

/// Edits one place of the route: the address, who is there and, where
/// [allowInstructions], directions for the crew. Null when closed unsaved.
Future<RoutePlace?> showRoutePlaceSheet(
  BuildContext context, {
  required RoutePlace place,
  required RoutePlaceKind kind,
  required String title,
  bool allowInstructions = true,
  bool contactRequired = false,
}) => showMovezoModalBottomSheet<RoutePlace>(
  context: context,
  isScrollControlled: true,
  backgroundColor: const Color(0xFFF1F4F9),
  builder: (_) => _RoutePlaceSheet(
    place: place,
    kind: kind,
    title: title,
    allowInstructions: allowInstructions,
    contactRequired: contactRequired,
  ),
);

/// Figma iPhone 17 - 180 and 181.
class _RoutePlaceSheet extends StatefulWidget {
  const _RoutePlaceSheet({
    required this.place,
    required this.kind,
    required this.title,
    required this.allowInstructions,
    required this.contactRequired,
  });

  final RoutePlace place;
  final RoutePlaceKind kind;
  final String title;
  final bool allowInstructions;
  final bool contactRequired;

  @override
  State<_RoutePlaceSheet> createState() => _RoutePlaceSheetState();
}

class _RoutePlaceSheetState extends State<_RoutePlaceSheet> {
  final _formKey = GlobalKey<FormState>();
  late RoutePlace _place = widget.place;
  late final _house = TextEditingController(text: widget.place.house);
  late final _address = TextEditingController(text: widget.place.address);
  late final _society = TextEditingController(text: widget.place.society);
  late final _name = TextEditingController(text: widget.place.name);
  late final _phone = TextEditingController(text: widget.place.phone);
  late final _instructions = TextEditingController(
    text: widget.place.instructions,
  );

  @override
  void initState() {
    super.initState();
    _name.addListener(_refresh);
    _phone.addListener(_refresh);
  }

  /// The "Use my details" box follows what is typed.
  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final controller in [
      _house,
      _address,
      _society,
      _name,
      _phone,
      _instructions,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _moveTo(SelectedLocation found) {
    _place = _place
        .copyWith(name: _name.text.trim(), phone: _phone.text.trim())
        .movedTo(found);
    _house.text = _place.house;
    _address.text = _place.address;
    _society.text = _place.society;
    _name.text = _place.name;
    _phone.text = _place.phone;
    setState(() {});
    // Clears "select this place" once there is one.
    if (_submitted) _formKey.currentState?.validate();
  }

  Future<void> _search() async {
    final found = await searchRoutePlace(context, widget.kind);
    if (found != null && mounted) _moveTo(found);
  }

  Future<void> _locateOnMap() async {
    FocusScope.of(context).unfocus();
    final picked = await AppNavigator.pushRoute<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMapPicker(
          initialLatLng: _place.isSet
              ? LatLng(_place.lat!, _place.lng!)
              : const LatLng(23.0225, 72.5714),
          title: widget.title,
          pinColor: routePlaceColor(widget.kind),
          confirmButtonLabel: 'route_confirm_location'.tr(),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _moveTo(
      SelectedLocation(
        address: picked.address,
        latitude: picked.latitude,
        longitude: picked.longitude,
        pincode: picked.pincode,
        city: picked.city,
        state: picked.state,
        country: picked.country,
        house: _house.text.trim(),
        society: _society.text.trim(),
      ),
    );
  }

  bool _submitted = false;

  void _save() {
    _submitted = true;
    if (!_formKey.currentState!.validate()) return;
    final saved = _place.copyWith(
      house: _house.text.trim(),
      society: _society.text.trim(),
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      instructions: _instructions.text.trim(),
    );
    RoutePlace.remember(saved);
    Navigator.pop(context, saved);
  }

  /// A contact is optional, but a name and a number go together.
  String? _validateName(String? value) => InputValidators.personName(
    value,
    'v_contact_name'.tr(),
    max: 60,
    optional: !widget.contactRequired && _phone.text.isEmpty,
  );

  String? _validatePhone(String? value) {
    final empty = (value ?? '').isEmpty;
    if (empty && !widget.contactRequired && _name.text.trim().isEmpty) {
      return null;
    }
    return InputValidators.isValidIndianMobile(value)
        ? null
        : 'route_contact_phone_invalid'.tr();
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider?>();
    final myName = profile?.fullName ?? '';
    final myPhone = profile?.localMobileNumber ?? '';
    final knowsMe = myName.isNotEmpty && myPhone.length == 10;
    final isMe =
        knowsMe && _name.text.trim() == myName && _phone.text == myPhone;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              (media.size.height -
                      media.viewInsets.bottom -
                      media.viewPadding.top -
                      24)
                  .clamp(0, double.infinity),
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(26, 25, 26, 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _header(context),
                      const SizedBox(height: 15),
                      // Chosen, never typed, so the address and its position
                      // on the map always belong together.
                      _SheetField(
                        key: const ValueKey('route-place-address'),
                        icon: CommonImages.map_icon,
                        label: 'route_stop_location'.tr(),
                        controller: _address,
                        onTap: _search,
                        validator: (_) =>
                            _place.isSet ? null : 'select_stop_validation'.tr(),
                      ),
                      const SizedBox(height: 6),
                      _SheetField(
                        key: const ValueKey('route-place-house'),
                        label: 'route_house_label'.tr(),
                        controller: _house,
                        validator: (value) => InputValidators.length(
                          value,
                          'v_house'.tr(),
                          max: 60,
                          optional: true,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _SheetField(
                        key: const ValueKey('route-place-society'),
                        label: 'route_society_label'.tr(),
                        controller: _society,
                        validator: (value) => InputValidators.length(
                          value,
                          'v_society'.tr(),
                          max: 60,
                          optional: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      InkWell(
                        key: const ValueKey('route-place-locate'),
                        onTap: _locateOnMap,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AppImageIcon(
                              CommonImages.map_Point,
                              size: 15,
                              color: Color(0xFF262AC1),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'route_locate_on_map'.tr(),
                              style: routeText(
                                Fonts.sizeCaption,
                                weight: FontWeight.w700,
                                color: const Color(0xFF262AC1),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        (widget.kind == RoutePlaceKind.pickup
                                ? 'route_sender_details'
                                : 'receiver_details')
                            .tr(),
                        style: routeText(
                          Fonts.sizeRegular,
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _SheetField(
                        key: const ValueKey('route-place-name'),
                        icon: CommonImages.user,
                        label: 'full_name'.tr(),
                        controller: _name,
                        highlighted: isMe,
                        capitalization: TextCapitalization.words,
                        validator: _validateName,
                      ),
                      const SizedBox(height: 6),
                      _SheetField(
                        key: const ValueKey('route-place-phone'),
                        icon: CommonImages.phone,
                        label: 'route_phone_label'.tr(),
                        controller: _phone,
                        highlighted: isMe,
                        isPhone: true,
                        validator: _validatePhone,
                      ),
                      if (widget.allowInstructions) ...[
                        const SizedBox(height: 6),
                        _SheetField(
                          key: const ValueKey('route-place-instructions'),
                          icon: CommonImages.chat_Square,
                          label: 'route_crew_instructions'.tr(),
                          controller: _instructions,
                          maxLines: 3,
                          validator: (value) => InputValidators.length(
                            value,
                            'route_instructions_too_long'.tr(),
                            max: 150,
                            optional: true,
                          ),
                        ),
                      ],
                      if (knowsMe) ...[
                        const SizedBox(height: 15),
                        _useMyDetails(context, myName, myPhone, isMe),
                      ],
                    ],
                  ),
                ),
              ),
              RouteSaveBar(
                buttonKey: const ValueKey('route-place-save'),
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Row(
    children: [
      Expanded(
        child: ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: primaryGradient.createShader,
          child: Text(
            widget.title.localizeDigits(context),
            style: routeText(Fonts.sizeHeading, weight: FontWeight.w700),
          ),
        ),
      ),
      RouteIconButton(
        key: const ValueKey('route-place-close'),
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        borderColor: const Color(0xFF7C7C7C),
        icon: Icons.close_rounded,
        iconSize: 14,
        onTap: () => Navigator.pop(context),
      ),
    ],
  );

  Widget _useMyDetails(
    BuildContext context,
    String name,
    String phone,
    bool selected,
  ) => Semantics(
    checked: selected,
    child: InkWell(
      key: const ValueKey('route-place-use-my-details'),
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        _name.text = selected ? '' : name;
        _phone.text = selected ? '' : phone;
        if (_submitted) _formKey.currentState?.validate();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 51),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _blue.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? _blue : Colors.transparent),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.check_box : Icons.check_box_outline_blank,
              size: 18,
              color: selected ? _blue : _captionColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'route_use_my_details'.tr(),
                    style: routeText(Fonts.sizeCaption, color: _captionColor),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '$name • $phone'.localizeDigits(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: routeText(Fonts.sizeRegular),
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

/// Text of the Add Stop screens, in the app's font.
TextStyle routeText(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color color = routeInkColor,
}) => TextStyle(
  fontFamily: Fonts.fontFamily,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: 1.15,
);

/// The 32 px outlined square around a pencil or a ✕.
class RouteIconButton extends StatelessWidget {
  const RouteIconButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.iconSize = 20,
    this.borderColor = _hairline,
    super.key,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final double iconSize;
  final Color borderColor;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          border: Border.all(color: borderColor),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: iconSize, color: routeInkColor),
      ),
    ),
  );
}

/// The white bar with Save Details at the foot of the screen and the sheet.
class RouteSaveBar extends StatelessWidget {
  const RouteSaveBar({required this.onPressed, this.buttonKey, super.key});

  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) => Container(
    decoration: movezoBottomSurfaceDecoration,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 20),
        child: MovezoButton(
          key: buttonKey,
          label: 'route_save_details'.tr(),
          onPressed: onPressed,
        ),
      ),
    ),
  );
}

/// A white box with a small caption over its value. Without an [icon] it is an
/// address line; with one, a line of the contact.
class _SheetField extends StatefulWidget {
  const _SheetField({
    required this.label,
    required this.controller,
    required this.validator,
    this.icon,
    this.highlighted = false,
    this.isPhone = false,
    this.maxLines = 1,
    this.onTap,
    this.capitalization = TextCapitalization.sentences,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String> validator;
  final String? icon;

  /// Tinted blue while the customer's own details are used.
  final bool highlighted;
  final bool isPhone;
  final int maxLines;

  /// Makes the box a button instead of a text field.
  final VoidCallback? onTap;
  final TextCapitalization capitalization;

  @override
  State<_SheetField> createState() => _SheetFieldState();
}

class _SheetFieldState extends State<_SheetField> {
  /// A tap anywhere on the box types in it.
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormField<String>(
    validator: (_) => widget.validator(widget.controller.text),
    builder: (field) {
      final error = field.errorText;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap ?? _focus.requestFocus,
            child: Container(
              constraints: BoxConstraints(
                minHeight: widget.icon == null ? 50 : 51,
              ),
              padding: EdgeInsets.symmetric(
                horizontal: widget.icon == null ? 10 : 8,
                vertical: 8,
              ),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: widget.highlighted
                    ? Color.alphaBlend(
                        _blue.withValues(alpha: 0.05),
                        const Color(0xFFF1F4F9),
                      )
                    : Colors.white,
                borderRadius: BorderRadius.circular(
                  widget.icon == null ? 7 : 10,
                ),
                border: Border.all(
                  color: error != null
                      ? movezoFieldErrorColor
                      : widget.highlighted
                      ? const Color(0x1A000000)
                      : widget.icon == null
                      ? _hairline
                      : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  if (widget.icon case final icon?) ...[
                    AppImageIcon(icon, size: 20, color: routeInkColor),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: routeText(
                            Fonts.sizeCaption,
                            color: _captionColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        MovezoTextField(
                          controller: widget.controller,
                          readOnly: widget.onTap != null,
                          onTap: widget.onTap,
                          focusNode: _focus,
                          minLines: 1,
                          maxLines: widget.maxLines,
                          keyboardType: widget.isPhone
                              ? TextInputType.phone
                              : TextInputType.text,
                          textCapitalization: widget.capitalization,
                          inputFormatters: widget.isPhone
                              ? IndianMobileTextFormatter.field
                              : null,
                          style: routeText(Fonts.sizeRegular),
                          onChanged: (_) {
                            if (field.hasError) field.validate();
                          },
                          decoration: const InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Text(
                error,
                style: routeText(
                  Fonts.sizeRegular,
                  color: movezoFieldErrorColor,
                ),
              ),
            ),
        ],
      );
    },
  );
}
