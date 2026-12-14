import 'package:movezo/core/widgets/route_point_marker.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/layout_constants.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../widgets/office_flow_widgets.dart';
import '../../../core/constants/common_images.dart';
import '../../address/model/address_listmodel.dart';
import '../../address/provider/address_provider.dart';
import '../../pickup_location/screens/FullScreenMapPicker.dart';

class OfficeSiteSelection {
  const OfficeSiteSelection({
    required this.address,
    required this.latitude,
    required this.longitude,
    this.pin = '',
    this.city = '',
    this.state = '',
    this.officeFlatNo = '',
    this.buildingTower = '',
    this.liftAvailable = false,
    this.floorNumber = 0,
    this.buildingAccessTime = 'business_hours',
  });
  final String address;
  final double latitude;
  final double longitude;
  final String pin;
  final String city;
  final String state;
  final String officeFlatNo;
  final String buildingTower;
  final bool liftAvailable;
  final int floorNumber;
  final String buildingAccessTime;
}

class OfficeSiteDetailsScreen extends StatefulWidget {
  const OfficeSiteDetailsScreen({
    required this.initialSelection,
    required this.isPickup,
    super.key,
  });
  final OfficeSiteSelection initialSelection;
  final bool isPickup;
  @override
  State<OfficeSiteDetailsScreen> createState() =>
      _OfficeSiteDetailsScreenState();
}

class _OfficeSiteDetailsScreenState extends State<OfficeSiteDetailsScreen> {
  final unit = TextEditingController();
  final building = TextEditingController();
  final _locationController = TextEditingController();
  late OfficeSiteSelection selection;
  bool liftAvailable = false;
  int floors = 0;
  static const maxFloors = 99;
  String access = 'Business Hours';
  String? _selectedSavedAddressId;
  bool _resolvingSavedAddress = false;

  @override
  void initState() {
    super.initState();
    selection = widget.initialSelection;
    _locationController.text = selection.address;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Nullable lookup keeps the screen usable in isolated widget tests.
      context.read<AddressProvider?>()?.fetchAddresses();
    });
  }

  @override
  void dispose() {
    unit.dispose();
    building.dispose();
    _locationController.dispose();
    super.dispose();
  }

  /// Both are optional; an entered value must be well formed.
  static String? _unitError(String? value) =>
      InputValidators.unitNumber(value, 'v_office_unit'.tr());

  static String? _buildingError(String? value) => InputValidators.length(
    value,
    'v_building'.tr(),
    min: 2,
    max: 60,
    optional: true,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF9F9F9),
    appBar: OfficeFlowAppBar(
      title: widget.isPickup ? 'Pick-Up Location' : 'Drop Location',
      subtitle: widget.isPickup
          ? 'Select your pick up location'
          : 'Select your drop location',
      exitToHome: true,
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        MovezoLayout.pageHorizontalPadding,
        6,
        MovezoLayout.pageHorizontalPadding,
        20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OfficeInputField(
            label: widget.isPickup ? 'From' : 'To',
            controller: _locationController,
            leading: Image.asset(CommonImages.map_icon),
            readOnly: true,
            fillColor: Colors.white,
            borderColor: Colors.white,
            trailing: InkWell(
              onTap: _refineMap,
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(CommonImages.GPS_icon, width: 22, height: 22),
            ),
          ),
          const SizedBox(height: 15),
          OfficeInputField(
            label: 'Office/Unit no. (optional)',
            controller: unit,
            validator: _unitError,
            inputFormatters: [LengthLimitingTextInputFormatter(20)],
            fillColor: Colors.white,
            borderColor: const Color(0xFFF0F0F0),
          ),
          const SizedBox(height: 15),
          OfficeInputField(
            label: 'Building/Tower (optional)',
            controller: building,
            validator: _buildingError,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            fillColor: Colors.white,
            borderColor: const Color(0xFFF0F0F0),
          ),
          const SizedBox(height: 15),
          OfficeCard(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                SizedBox(
                  height: 21,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Lift Available',
                          style: officeText(9, FontWeight.w700),
                        ),
                      ),
                      OfficeSwitch(
                        value: liftAvailable,
                        onChanged: (v) => setState(() => liftAvailable = v),
                      ),
                    ],
                  ),
                ),
                // Floors are asked only while a lift is available.
                if (liftAvailable) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFB),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEFF1FD),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.stairs,
                            color: officeDarkBlue,
                            size: 15,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'How Many Floors',
                                style: officeText(11, FontWeight.w700),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                'Per floor charges is applicable',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: officeText(
                                  8,
                                  FontWeight.w400,
                                  const Color(0xFF4F4F53),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _FloorButton(
                          icon: Icons.remove,
                          onTap: floors > 0
                              ? () => setState(() => floors--)
                              : null,
                        ),
                        const SizedBox(width: 5),
                        Container(
                          width: 30,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF1FD),
                            border: Border.all(color: officeDarkBlue),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '$floors',
                            style: officeText(16, FontWeight.w400),
                          ),
                        ),
                        const SizedBox(width: 5),
                        _FloorButton(
                          icon: Icons.add,
                          onTap: floors < maxFloors
                              ? () => setState(() => floors++)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!widget.isPickup) ...[
            const SizedBox(height: 15),
            OfficePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Building Access Time',
                        style: officeText(10, FontWeight.w400),
                      ),
                      const SizedBox(width: 4),
                      const MovezoInfoButton(info: MovezoInfo.buildingAccess),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final (index, v) in const [
                        'Anytime',
                        'Business Hours',
                        'After Hours',
                        'Weekend Only',
                      ].indexed) ...[
                        if (index > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _AccessChip(
                            label: v,
                            selected: access == v,
                            onTap: () => setState(() => access = v),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 15),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 281,
              child: GoogleMap(
                // Re-centres when a saved address or map refinement moves it.
                key: ValueKey(
                  'office-site-map-${selection.latitude}-${selection.longitude}',
                ),
                initialCameraPosition: CameraPosition(
                  target: LatLng(selection.latitude, selection.longitude),
                  zoom: 15,
                ),
                markers: {
                  Marker(
                    markerId: const MarkerId('office-site'),
                    position: LatLng(selection.latitude, selection.longitude),
                  ),
                },
                zoomControlsEnabled: false,
                myLocationButtonEnabled: false,
              ),
            ),
          ),
          const SizedBox(height: 15),
          Text(
            'saved_address_heading'.tr(),
            style: officeText(12, FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ..._savedAddresses(),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: OfficePrimaryButton(
        label: 'Submit',
        isLoading: _resolvingSavedAddress,
        onPressed: () {
          if (_resolvingSavedAddress) return;
          final error = _unitError(unit.text) ?? _buildingError(building.text);
          if (error != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(error)));
            return;
          }
          Navigator.pop(
            context,
            OfficeSiteSelection(
              address: selection.address,
              latitude: selection.latitude,
              longitude: selection.longitude,
              pin: selection.pin,
              city: selection.city,
              state: selection.state,
              officeFlatNo: unit.text.trim(),
              buildingTower: building.text.trim(),
              liftAvailable: liftAvailable,
              floorNumber: floors,
              buildingAccessTime: access.toLowerCase().replaceAll(' ', '_'),
            ),
          );
        },
      ),
    ),
  );

  List<Widget> _savedAddresses() {
    final provider = context.watch<AddressProvider?>();
    if (provider == null) return const [];
    if (provider.isLoading && provider.savedAddresses.isEmpty) {
      return const [Center(child: CircularProgressIndicator(strokeWidth: 2))];
    }
    if (provider.savedAddresses.isEmpty) {
      return [
        Text(
          'no_saved_addresses'.tr(),
          style: officeText(10, FontWeight.w400, const Color(0xFF5E5E5E)),
        ),
      ];
    }
    return [
      for (final address in provider.savedAddresses)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _OfficeSavedAddressCard(
            address: address,
            addressText: _savedAddressText(address),
            selected: _selectedSavedAddressId == address.id,
            onTap: () => _selectSavedAddress(address),
          ),
        ),
    ];
  }

  String _savedAddressText(AddressModel address) =>
      address.fullAddress.trim().isNotEmpty
      ? address.fullAddress.trim()
      : [
          address.line1,
          address.line2,
          address.city,
          address.state,
          address.postalCode,
        ].where((part) => part.trim().isNotEmpty).join(', ');

  /// Uses a saved address as this site: fills the location, unit and building
  /// fields and moves the map, so Submit can continue straight away.
  Future<void> _selectSavedAddress(AddressModel address) async {
    final text = _savedAddressText(address);
    var latitude = address.latitude;
    var longitude = address.longitude;
    setState(() {
      _selectedSavedAddressId = address.id;
      _locationController.text = text;
      unit.text = address.houseApartmentShop.isNotEmpty
          ? address.houseApartmentShop
          : address.line1;
      building.text = address.society.isNotEmpty
          ? address.society
          : address.line2;
    });
    if (latitude == null || longitude == null) {
      // Older saved addresses may lack coordinates; resolve them best-effort
      // rather than booking against the previously selected point.
      setState(() => _resolvingSavedAddress = true);
      try {
        final matches = await locationFromAddress(text);
        if (matches.isNotEmpty) {
          latitude = matches.first.latitude;
          longitude = matches.first.longitude;
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _resolvingSavedAddress = false;
      if (_selectedSavedAddressId != address.id) return;
      selection = OfficeSiteSelection(
        address: text,
        latitude: latitude ?? selection.latitude,
        longitude: longitude ?? selection.longitude,
        pin: address.postalCode,
        city: address.city,
        state: address.state,
      );
    });
  }

  Future<void> _refineMap() async {
    final result = await AppNavigator.pushRoute<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMapPicker(
          initialLatLng: LatLng(selection.latitude, selection.longitude),
          title: widget.isPickup ? 'Pick-Up Location' : 'Drop Location',
          confirmButtonLabel: 'Confirm Location',
          pinColor: widget.isPickup ? officeBlue : RoutePointMarker.dropColor,
        ),
      ),
    );
    if (result != null) {
      _locationController.text = result.address;
      setState(() {
        _selectedSavedAddressId = null;
        selection = OfficeSiteSelection(
          address: result.address,
          latitude: result.latitude,
          longitude: result.longitude,
          pin: result.pincode,
          city: result.city,
          state: result.state,
        );
      });
    }
  }
}

class _FloorButton extends StatelessWidget {
  const _FloorButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(5),
    child: Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFEFEFEF)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Icon(icon, size: 16),
    ),
  );
}

class _AccessChip extends StatelessWidget {
  const _AccessChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(3),
    child: Container(
      height: 24,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFEFF1FD) : Colors.white,
        border: Border.all(
          color: selected ? officeDarkBlue : const Color(0xFFD8D8D8),
          width: 0.8,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: officeText(8, FontWeight.w400)),
      ),
    ),
  );
}

class _OfficeSavedAddressCard extends StatelessWidget {
  const _OfficeSavedAddressCard({
    required this.address,
    required this.addressText,
    required this.selected,
    required this.onTap,
  });

  final AddressModel address;
  final String addressText;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = address.label.trim();
    // The API echoes the type ("home") as the label; only show custom names.
    final title = label.isNotEmpty && label.toLowerCase() != address.type.name
        ? label
        : switch (address.type) {
            AddressType.home => 'Home',
            AddressType.office => 'Office',
            AddressType.other => 'Other',
          };
    final contact = [
      address.name.trim(),
      address.phone.trim(),
    ].where((part) => part.isNotEmpty).join('  \u2022  ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12.5, 10.5, 12.5, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? officeBlue : Colors.transparent),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEFF1FD),
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    CommonImages.addressIcon(address.type.name),
                    color: officeDarkBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: officeText(13, FontWeight.w700)),
                      if (contact.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          contact,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: officeText(
                            10,
                            FontWeight.w400,
                            const Color(0xFF5E5E5E),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle, color: officeBlue, size: 18),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F6F6),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Address',
                    style: officeText(
                      8,
                      FontWeight.w400,
                      const Color(0xFF4F4F53),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(addressText, style: officeText(11.5, FontWeight.w400)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
