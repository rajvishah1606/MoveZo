import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/input_validators.dart';
import '../../../core/widgets/app_image_icon.dart';
import '../../../core/widgets/movezo_button.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../../../routes/app_navigator.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../address/model/address_listmodel.dart';
import '../../address/widgets/saved_address_list.dart';
import '../../pickup_location/screens/FullScreenMapPicker.dart';
import '../model/booking_route.dart';
import '../widgets/route_place_sheet.dart';

/// Edits the pickup or the drop of a booking on the Pick-Up / Drop Location
/// screen. A place not chosen yet starts with the search. Null when the
/// customer went back. Stops use the bottom sheet instead
/// ([showRoutePlaceSheet]).
Future<RoutePlace?> editRoutePlace(
  BuildContext context, {
  required RoutePlace place,
  required RoutePlaceKind kind,
}) async {
  var start = place;
  if (!start.isSet) {
    final found = await searchRoutePlace(context, kind);
    if (found == null || !context.mounted) return null;
    start = start.movedTo(found);
  }
  return AppNavigator.pushRoute<RoutePlace>(
    context,
    MaterialPageRoute(
      builder: (_) => RoutePlaceScreen(place: start, kind: kind),
    ),
  );
}

/// Figma iPhone 17 - 91 (Pick-Up Location) and 49 (Drop Location): the place,
/// house number, society, the map and the saved addresses, then Submit.
class RoutePlaceScreen extends StatefulWidget {
  const RoutePlaceScreen({required this.place, required this.kind, super.key})
    : assert(kind != RoutePlaceKind.stop);

  final RoutePlace place;
  final RoutePlaceKind kind;

  @override
  State<RoutePlaceScreen> createState() => _RoutePlaceScreenState();
}

class _RoutePlaceScreenState extends State<RoutePlaceScreen> {
  final _formKey = GlobalKey<FormState>();
  late RoutePlace _place = widget.place;
  late final _house = TextEditingController(text: widget.place.house);
  late final _society = TextEditingController(text: widget.place.society);
  GoogleMapController? _map;
  String? _savedId;

  bool get _isPickup => widget.kind == RoutePlaceKind.pickup;

  @override
  void dispose() {
    _house.dispose();
    _society.dispose();
    _map?.dispose();
    super.dispose();
  }

  void _moveTo(SelectedLocation found, {String? savedId}) {
    setState(() {
      _savedId = savedId;
      _place = _place.movedTo(found);
      _house.text = _place.house;
      _society.text = _place.society;
    });
    if (_place.isSet) {
      unawaited(
        _map?.moveCamera(
          CameraUpdate.newLatLngZoom(LatLng(_place.lat!, _place.lng!), 16),
        ),
      );
    }
  }

  Future<void> _search() async {
    final found = await searchRoutePlace(context, widget.kind);
    if (found != null && mounted) _moveTo(found);
  }

  Future<void> _locateOnMap() async {
    final picked = await AppNavigator.pushRoute<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMapPicker(
          initialLatLng: _place.isSet
              ? LatLng(_place.lat!, _place.lng!)
              : const LatLng(23.0225, 72.5714),
          title: _title.tr(),
          pinColor: routePlaceColor(widget.kind),
          confirmButtonLabel: 'route_confirm_location'.tr(),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    // Same position, only its address read again: the typed house stays.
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

  Future<void> _useSaved(AddressModel saved) async {
    var lat = saved.latitude;
    var lng = saved.longitude;
    final text = SavedAddressList.addressText(saved);
    // Some older saved addresses have no position: look it up.
    if (lat == null || lng == null || (lat == 0 && lng == 0)) {
      try {
        final matches = await locationFromAddress(text);
        if (matches.isNotEmpty) {
          lat = matches.first.latitude;
          lng = matches.first.longitude;
        }
      } catch (_) {}
    }
    if (!mounted) return;
    if (lat == null || lng == null) {
      return _say('route_place_no_position'.tr());
    }
    _moveTo(
      SelectedLocation(
        address: text,
        latitude: lat,
        longitude: lng,
        pincode: saved.postalCode,
        city: saved.city,
        state: saved.state,
        country: saved.country,
        name: saved.name,
        phone: saved.phone,
        house: saved.houseApartmentShop,
        society: saved.societyName,
      ),
      savedId: saved.id,
    );
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (!_place.isSet) {
      return _say(
        (_isPickup ? 'select_pickup_location' : 'select_drop_location').tr(),
      );
    }
    final place = _place.copyWith(
      house: _house.text.trim(),
      society: _society.text.trim(),
    );
    RoutePlace.remember(place);
    Navigator.pop(context, place);
  }

  String get _title =>
      _isPickup ? 'pickup_location_heading' : 'drop_location_title';

  @override
  Widget build(BuildContext context) {
    final point = _place.isSet ? LatLng(_place.lat!, _place.lng!) : null;
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: _title,
        subtitle: _isPickup
            ? 'select_your_pick_up_location'
            : 'drop_location_subtitle',
      ),
      bottomNavigationBar: Container(
        decoration: movezoBottomSurfaceDecoration,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              MovezoLayout.pageHorizontalPadding,
              20,
              MovezoLayout.pageHorizontalPadding,
              20,
            ),
            child: MovezoButton(
              key: const ValueKey('route-place-submit'),
              label: 'submit'.tr(),
              trailingIcon: Icons.arrow_forward,
              onPressed: _submit,
            ),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            6,
            MovezoLayout.pageHorizontalPadding,
            24,
          ),
          children: [
            _Box(
              key: const ValueKey('route-place-search'),
              onTap: _search,
              child: Row(
                children: [
                  const AppImageIcon(CommonImages.map_icon, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (_isPickup ? 'from_label' : 'to_label').tr(),
                          style: _caption,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _place.address.isEmpty
                              ? (_isPickup
                                        ? 'select_pickup_location'
                                        : 'select_drop_location')
                                    .tr()
                              : _place.address,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _value.copyWith(
                            color: _place.address.isEmpty
                                ? colorPlaceHolder
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _TextBox(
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
            const SizedBox(height: 12),
            _TextBox(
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
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AspectRatio(
                aspectRatio: 403 / 322,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    IgnorePointer(
                      child: GoogleMap(
                        initialCameraPosition: CameraPosition(
                          target: point ?? const LatLng(23.0225, 72.5714),
                          zoom: 16,
                        ),
                        zoomControlsEnabled: false,
                        compassEnabled: false,
                        mapToolbarEnabled: false,
                        myLocationButtonEnabled: false,
                        onMapCreated: (controller) => _map = controller,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 36),
                      child: AppImageIcon(
                        CommonImages.map_icon,
                        size: 40,
                        color: routePlaceColor(widget.kind),
                      ),
                    ),
                    Positioned.fill(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: const ValueKey('route-place-map'),
                          onTap: _locateOnMap,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            SavedAddressList(selectedId: _savedId, onSelect: _useSaved),
          ],
        ),
      ),
    );
  }
}

const _caption = TextStyle(
  fontFamily: Fonts.fontFamily,
  fontSize: Fonts.sizeCaption,
  color: Color(0xFF4F4F53),
  height: 1.15,
);

const _value = TextStyle(
  fontFamily: Fonts.fontFamily,
  fontSize: Fonts.sizeBold,
  color: Color(0xFF1F1F1F),
  height: 1.2,
);

/// A white box with a hairline border, as every field of the design.
class _Box extends StatelessWidget {
  const _Box({required this.child, this.onTap, super.key});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: const BorderSide(color: Color(0xFFEFEFEF)),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        alignment: Alignment.centerLeft,
        child: child,
      ),
    ),
  );
}

/// A caption over a typed value, in a [_Box]; a tap anywhere on the box
/// types in it.
class _TextBox extends StatefulWidget {
  const _TextBox({
    required this.label,
    required this.controller,
    required this.validator,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String> validator;

  @override
  State<_TextBox> createState() => _TextBoxState();
}

class _TextBoxState extends State<_TextBox> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Box(
    onTap: _focus.requestFocus,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _caption,
        ),
        const SizedBox(height: 3),
        MovezoTextField(
          controller: widget.controller,
          focusNode: _focus,
          validator: widget.validator,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          textCapitalization: TextCapitalization.words,
          style: _value,
          decoration: const InputDecoration(
            isCollapsed: true,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            errorMaxLines: 2,
          ),
        ),
      ],
    ),
  );
}
