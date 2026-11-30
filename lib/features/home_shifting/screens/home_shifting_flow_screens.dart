import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:movezo/features/address/model/recent_address_model.dart';
import 'package:movezo/features/address/model/address_listmodel.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/legal_consent.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/layout_constants.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/services/google_routes_service.dart';
import '../../../core/widgets/movezo_dashed_line.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../../../core/widgets/vehicle_image.dart';
import '../../../core/widgets/selected_chip_scroll_view.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/inline_field_validation.dart';
import '../../../core/utlis/input_validators.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../finding_driver/screens/finding_driver_screen.dart';
import '../../livetracking/screens/epod_invoice_screen.dart';
import '../../livetracking/screens/live_tracking_screen.dart';
import '../../pickup_location/screens/FullScreenMapPicker.dart';
import '../model/home_shifting_models.dart';
import '../../profile/provider/profile_provider.dart';
import '../provider/home_shifting_provider.dart';
import '../widgets/home_flow_widgets.dart';
import 'package:movezo/core/utlis/eta_format.dart';

void _prepareHomeTracking(
  FindingDriverProvider socket,
  HomeShiftingProvider state,
  String bookingId,
) {
  final pickup = state.pickupLocation;
  final drop = state.dropLocation;
  socket.prepareShiftingBooking(
    bookingId,
    'home',
    route: pickup == null || drop == null
        ? null
        : PricingRoute(
            pickup: PricingLocation(
              address: pickup.displayAddress,
              pin: '',
              lat: pickup.latitude,
              lng: pickup.longitude,
            ),
            stops: const [],
            drop: PricingLocation(
              address: drop.displayAddress,
              pin: '',
              lat: drop.latitude,
              lng: drop.longitude,
            ),
            estimatedDistanceKm: 0,
          ),
  );
}

const _homeSteps = [
  'home_step_locations',
  'home_step_date',
  'home_step_inventory',
  'home_step_services',
];

class HomeShiftingDetailsScreen extends StatefulWidget {
  const HomeShiftingDetailsScreen({super.key});

  @override
  State<HomeShiftingDetailsScreen> createState() =>
      _HomeShiftingDetailsScreenState();
}

class _HomeShiftingDetailsScreenState extends State<HomeShiftingDetailsScreen> {
  bool _validationSubmitted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<HomeShiftingProvider>();
      state.startNewBooking();
      state.loadCurrentLocation();
      _prefillReceiver(state);
    });
  }

  /// Receiver defaults to the logged-in customer; they can edit it.
  Future<void> _prefillReceiver(HomeShiftingProvider state) async {
    final ProfileProvider profile;
    try {
      profile = context.read<ProfileProvider>();
    } on ProviderNotFoundException {
      return;
    }
    await profile.fetchProfile();
    if (!mounted) return;
    profile.fillReceiverDetails(
      state.receiverController,
      state.phoneController,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HomeShiftingProvider>();
    return HomeFlowScaffold(
      title: 'Home Shifting',
      subtitle: 'Safe, insured home moving',
      step: 0,
      progressLabels: _homeSteps,
      buttonLabel: 'Continue',
      isLoading: state.isLoading,
      errorMessage: state.errorMessage,
      onContinue: () async {
        setState(() => _validationSubmitted = true);
        state.clearError();
        // Keep receiver validation local to the fields. Location errors still
        // flow through the shared scaffold message because they have no field
        // control to attach to.
        if (InputValidators.required(
                  state.receiverController.text,
                  'Please enter the receiver name',
                ) !=
                null ||
            InputValidators.mobileNumber(state.phoneController.text) != null ||
            state.pickupLocation == null ||
            state.dropLocation == null) {
          return;
        }
        if (!await state.submitDetails() || !context.mounted) return;
        if (!await state.loadReferenceData() || !context.mounted) return;
        AppNavigator.pushRoute(
          context,
          MaterialPageRoute(builder: (_) => const HomeShiftingDateScreen()),
        );
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LocationDetailsCard(
            label: 'From',
            controller: state.pickupController,
            homeType: state.homeType,
            homeSize: state.homeSize,
            floors: state.floors,
            longCarry: state.pickupLongCarry,
            liftAvailable: state.pickupLiftAvailable,
            onLocationTap: () => _search(context, state, true),
            onMapTap: () => _pickMap(context, state, true),
            onType: (value) => state.update(() => state.homeType = value),
            onSize: (value) => state.update(() => state.homeSize = value),
            onLongCarry: (value) =>
                state.update(() => state.pickupLongCarry = value),
            onLift: (value) =>
                state.update(() => state.pickupLiftAvailable = value),
            onFloors: (value) => state.update(() => state.floors = value),
            validationEnabled: _validationSubmitted,
            locationSelected: state.pickupLocation != null,
            locationError: state.currentLocationError,
            isLocating: state.isLocatingCurrentLocation,
          ),
          const SizedBox(height: 21),
          Text(
            'Drop-Off Details',
            style: homeShiftingText(12, FontWeight.w700),
          ),
          const SizedBox(height: 13),
          _LocationDetailsCard(
            label: 'To',
            controller: state.dropController,
            homeType: state.dropHomeType,
            floors: state.dropFloors,
            longCarry: state.dropLongCarry,
            liftAvailable: state.dropLiftAvailable,
            onLocationTap: () => _search(context, state, false),
            onMapTap: () => _pickMap(context, state, false),
            onType: (value) => state.update(() => state.dropHomeType = value),
            onLongCarry: (value) =>
                state.update(() => state.dropLongCarry = value),
            onLift: (value) =>
                state.update(() => state.dropLiftAvailable = value),
            onFloors: (value) => state.update(() => state.dropFloors = value),
            validationEnabled: _validationSubmitted,
            locationSelected: state.dropLocation != null,
          ),
          const SizedBox(height: 21),
          Text(
            'Add Receiver Details',
            style: homeShiftingText(12, FontWeight.w700),
          ),
          const SizedBox(height: 13),
          HomeCard(
            key: const ValueKey('home_receiver_details_card'),
            padding: const EdgeInsets.fromLTRB(12.5, 11, 12.5, 11),
            borderRadius: 10,
            child: Column(
              children: [
                InlineFieldValidation(
                  enabled: _validationSubmitted,
                  listenable: state.receiverController,
                  validator: () => InputValidators.required(
                    state.receiverController.text,
                    'Please enter the receiver name',
                  ),
                  child: _HomeDetailsField(
                    label: 'Full Name',
                    icon: CommonImages.user,
                    controller: state.receiverController,
                    minHeight: 39,
                  ),
                ),
                const SizedBox(height: 10),
                InlineFieldValidation(
                  enabled: _validationSubmitted,
                  listenable: state.phoneController,
                  validator: () =>
                      InputValidators.mobileNumber(state.phoneController.text),
                  child: _HomeDetailsField(
                    label: 'Phone',
                    icon: CommonImages.phone,
                    controller: state.phoneController,
                    minHeight: 39,
                    isPhone: true,
                  ),
                ),
                const SizedBox(height: 10),
                _HomeDetailsField(
                  label: 'Instructions for the crew',
                  icon: CommonImages.chat_Square,
                  controller: state.instructionsController,
                  minHeight: 55,
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _search(
    BuildContext context,
    HomeShiftingProvider state,
    bool pickup,
  ) async {
    final result = await AppNavigator.pushRoute<SelectedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => PlaceSearchScreen(
          title: pickup ? 'From' : 'To',
          returnSelection: true,
          purpose: pickup ? RecentAddressType.pickup : RecentAddressType.drop,
        ),
      ),
    );
    if (result == null) return;
    if (!context.mounted) return;
    await _openLocationDetails(
      context,
      state,
      pickup,
      result.address,
      result.latitude,
      result.longitude,
    );
  }

  Future<void> _pickMap(
    BuildContext context,
    HomeShiftingProvider state,
    bool pickup,
  ) async {
    final result = await AppNavigator.pushRoute<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMapPicker(
          initialLatLng: const LatLng(23.0395, 72.5660),
          title: pickup ? 'Pick-Up Location' : 'Drop Location',
          confirmButtonLabel: 'Confirm Location',
          pinColor: homeShiftingBlue,
        ),
      ),
    );
    if (result == null) return;
    if (!context.mounted) return;
    await _openLocationDetails(
      context,
      state,
      pickup,
      result.address,
      result.latitude,
      result.longitude,
    );
  }

  Future<void> _openLocationDetails(
    BuildContext context,
    HomeShiftingProvider state,
    bool pickup,
    String address,
    double latitude,
    double longitude,
  ) async {
    final completed = await AppNavigator.pushRoute<HomeShiftingLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => HomeLocationDetailsScreen(
          isPickup: pickup,
          address: address,
          latitude: latitude,
          longitude: longitude,
        ),
      ),
    );
    if (completed == null) return;
    state.setLocation(pickup, completed);
  }
}

class HomeLocationDetailsScreen extends StatefulWidget {
  const HomeLocationDetailsScreen({
    required this.isPickup,
    required this.address,
    required this.latitude,
    required this.longitude,
    super.key,
  });
  final bool isPickup;
  final String address;
  final double latitude, longitude;

  @override
  State<HomeLocationDetailsScreen> createState() =>
      _HomeLocationDetailsScreenState();
}

class _HomeLocationDetailsScreenState extends State<HomeLocationDetailsScreen> {
  final unit = TextEditingController();
  final society = TextEditingController();
  late final TextEditingController locationController;
  late String selectedAddress;
  late double selectedLatitude;
  late double selectedLongitude;
  String? selectedSavedAddressId;

  @override
  void initState() {
    super.initState();
    selectedAddress = widget.address;
    selectedLatitude = widget.latitude;
    selectedLongitude = widget.longitude;
    locationController = TextEditingController(text: widget.address);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AddressProvider?>()?.fetchAddresses();
    });
  }

  @override
  void dispose() {
    unit.dispose();
    society.dispose();
    locationController.dispose();
    super.dispose();
  }

  void _selectSavedAddress(AddressModel address) {
    final displayAddress = _savedAddressText(address);
    setState(() {
      selectedSavedAddressId = address.id;
      selectedAddress = displayAddress;
      selectedLatitude = address.latitude ?? selectedLatitude;
      selectedLongitude = address.longitude ?? selectedLongitude;
      locationController.text = displayAddress;
      unit.text = address.houseApartmentShop.isNotEmpty
          ? address.houseApartmentShop
          : address.line1;
      society.text = address.society.isNotEmpty
          ? address.society
          : address.line2;
    });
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

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF9F9F9),
    appBar: HomeFlowAppBar(
      title: widget.isPickup ? 'Pick-Up Location' : 'Drop Location',
      subtitle: widget.isPickup
          ? 'Select your pick up location'
          : 'Select your drop location',
    ),
    body: Builder(
      builder: (context) {
        final addressProvider = context.watch<AddressProvider?>();
        final savedAddresses =
            addressProvider?.savedAddresses
                .where(
                  (address) =>
                      address.type == AddressType.home ||
                      address.type == AddressType.office,
                )
                .toList() ??
            const <AddressModel>[];
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            6,
            MovezoLayout.pageHorizontalPadding,
            20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeCard(
                padding: EdgeInsets.zero,
                color: Colors.white,
                child: HomeInputField(
                  label: widget.isPickup ? 'From' : 'To',
                  controller: locationController,
                  readOnly: true,
                  minHeight: 53,
                  borderRadius: 10,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                  labelFontSize: 8,
                  textFontSize: 11.5,
                  labelGap: 6,
                  leadingSize: const Size(29, 29),
                  leadingGap: 8.5,
                  leading: Image.asset(CommonImages.map_icon),
                ),
              ),
              const SizedBox(height: 15),
              _HomeLocationTextCard(
                label: 'House No. / Apartment No. / Shop No.(optional)',
                controller: unit,
              ),
              const SizedBox(height: 15),
              _HomeLocationTextCard(label: 'Society', controller: society),
              const SizedBox(height: 15),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 281,
                  child: GoogleMap(
                    key: ValueKey(
                      'home-location-map-$selectedLatitude-$selectedLongitude',
                    ),
                    initialCameraPosition: CameraPosition(
                      target: LatLng(selectedLatitude, selectedLongitude),
                      zoom: 15,
                    ),
                    markers: {
                      Marker(
                        markerId: const MarkerId('home-location'),
                        position: LatLng(selectedLatitude, selectedLongitude),
                      ),
                    },
                    zoomControlsEnabled: false,
                    myLocationButtonEnabled: false,
                  ),
                ),
              ),
              const SizedBox(height: 15),
              Text(
                'Saved Address',
                style: homeShiftingText(12, FontWeight.w700),
              ),
              const SizedBox(height: 10),
              if (addressProvider?.isLoading == true)
                const Center(child: CircularProgressIndicator(strokeWidth: 2))
              else
                ...savedAddresses.map(
                  (address) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _HomeSavedAddressCard(
                      address: address,
                      addressText: _savedAddressText(address),
                      selected: selectedSavedAddressId == address.id,
                      onTap: () => _selectSavedAddress(address),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: HomePrimaryButton(
        label: 'Submit',
        onPressed: () => AppNavigator.pop(
          context,
          HomeShiftingLocation(
            address: selectedAddress,
            houseNumber: unit.text.trim(),
            society: society.text.trim(),
            latitude: selectedLatitude,
            longitude: selectedLongitude,
            savedAddressId: selectedSavedAddressId,
          ),
        ),
      ),
    ),
  );
}

/// White bordered caption/value card from the Figma location-details frames.
class _HomeLocationTextCard extends StatelessWidget {
  const _HomeLocationTextCard({
    required this.label,
    required this.controller,
    this.maxLines = 1,
    this.borderColor = const Color(0xFFF0F0F0),
  });

  final String label;
  final TextEditingController controller;
  final int maxLines;
  final Color borderColor;

  @override
  Widget build(BuildContext context) => HomeCard(
    padding: EdgeInsets.zero,
    color: Colors.white,
    border: Border.all(color: borderColor),
    child: HomeInputField(
      label: label,
      controller: controller,
      maxLines: maxLines,
      minHeight: 47,
      borderRadius: 10,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.fromLTRB(10.5, 9, 10.5, 9),
      labelFontSize: 8,
      textFontSize: 11.5,
      labelGap: 5,
    ),
  );
}

class _HomeSavedAddressCard extends StatelessWidget {
  const _HomeSavedAddressCard({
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
        padding: const EdgeInsets.fromLTRB(12.5, 10.5, 12.5, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? homeShiftingBlue : Colors.transparent,
          ),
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
                    color: homeShiftingSelectedBackground,
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    CommonImages.addressIcon(address.type.name),
                    color: homeShiftingDarkBlue,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: homeShiftingText(13, FontWeight.w700)),
                      if (contact.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          contact,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: homeShiftingText(
                            10,
                            FontWeight.w400,
                            const Color(0xFF5E5E5E),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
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
                    style: homeShiftingText(
                      8,
                      FontWeight.w400,
                      const Color(0xFF4F4F53),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    addressText,
                    style: homeShiftingText(11.5, FontWeight.w400),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeShiftingDateScreen extends StatelessWidget {
  const HomeShiftingDateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HomeShiftingProvider>();
    return HomeFlowScaffold(
      title: 'Date & flexibility',
      subtitle: 'It helps us to understand the shipment',
      step: 1,
      progressLabels: _homeSteps,
      buttonLabel: 'Continue',
      isLoading: state.isLoading,
      errorMessage: state.errorMessage,
      onContinue: () async {
        if (!await state.submitDate() || !context.mounted) return;
        AppNavigator.pushRoute(
          context,
          MaterialPageRoute(
            builder: (_) => const HomeShiftingInventoryScreen(),
          ),
        );
      },
      body: HomeCard(
        borderRadius: 10,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ChoiceSection(
              title: 'Preferred Time Slot(Any time that day)',
              info: MovezoInfo.homeTimeSlot,
              values: [
                ...state.timeSlots.map((slot) => slot.label),
                if (state.customTimeLabel.isNotEmpty) state.customTimeLabel,
              ],
              selected: state.customTimeLabel.isNotEmpty
                  ? state.customTimeLabel
                  : state.timeSlots.any(
                      (slot) => slot.code == state.preferredTime,
                    )
                  ? state.timeSlots
                        .firstWhere((slot) => slot.code == state.preferredTime)
                        .label
                  : '',
              onSelected: (value) {
                if (value == state.customTimeLabel) return;
                final slot = state.timeSlots.firstWhere(
                  (item) => item.label == value,
                );
                state.update(() {
                  state.preferredTime = slot.code;
                  state.customTimeLabel = '';
                });
              },
              trailingIcon: CommonImages.clock_Circle,
              onTrailingTap: () => _pickTime(context, state),
            ),
            const SizedBox(height: 10),
            _ChoiceSection(
              title: 'Preferred Date',
              info: MovezoInfo.homeMoveDate,
              values: [
                ..._dateChoices(),
                if (state.customDateSelected &&
                    !_dateChoices().contains(_dateChoice(state.preferredDate)))
                  _dateChoice(state.preferredDate),
              ],
              selected: _dateChoice(state.preferredDate),
              onSelected: (value) {
                if (state.customDateSelected &&
                    value == _dateChoice(state.preferredDate)) {
                  return;
                }
                final index = _dateChoices().indexOf(value);
                state.update(() {
                  state.preferredDate = DateTime.now().add(
                    Duration(days: index < 0 ? 1 : index + 1),
                  );
                  state.customDateSelected = false;
                });
              },
              trailingIcon: CommonImages.calendar_icon,
              onTrailingTap: () => _pickDate(context, state),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTime(
    BuildContext context,
    HomeShiftingProvider state,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 11, minute: 0),
    );
    if (picked == null || !context.mounted) return;
    state.update(() {
      state.preferredTime =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      state.customTimeLabel = MaterialLocalizations.of(
        context,
      ).formatTimeOfDay(picked);
    });
  }

  Future<void> _pickDate(
    BuildContext context,
    HomeShiftingProvider state,
  ) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    state.update(() {
      state.preferredDate = picked;
      state.customDateSelected = true;
    });
  }

  List<String> _dateChoices() => List.generate(
    5,
    (index) => _dateChoice(DateTime.now().add(Duration(days: index + 1))),
  );

  String _dateChoice(DateTime date) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${weekdays[date.weekday - 1]}\n${date.day} ${months[date.month - 1]}';
  }
}

class HomeShiftingInventoryScreen extends StatelessWidget {
  const HomeShiftingInventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HomeShiftingProvider>();
    return HomeFlowScaffold(
      title: 'Inventory',
      subtitle: 'It helps us to understand the shipment',
      step: 2,
      progressLabels: _homeSteps,
      buttonLabel: 'Continue',
      isLoading: state.isLoading,
      errorMessage: state.errorMessage,
      onContinue: () async {
        if (!await state.submitInventory() || !context.mounted) return;
        AppNavigator.pushRoute(
          context,
          MaterialPageRoute(builder: (_) => const HomeShiftingServicesScreen()),
        );
      },
      body: HomeCard(
        borderRadius: 10,
        child: _HomeDetailsSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Inventory Item',
                      style: homeShiftingText(9, FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _showAddItem(context),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Add Other',
                      style: homeShiftingText(
                        9,
                        FontWeight.w700,
                        homeShiftingBlue,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (state.inventoryOptions.isEmpty)
                const HomeInlineMessage(
                  message: 'Inventory options are unavailable. Please retry.',
                  isError: true,
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                    childAspectRatio: 71 / 79,
                  ),
                  itemCount: state.inventoryOptions.length,
                  itemBuilder: (context, index) {
                    final option = state.inventoryOptions[index];
                    return HomeQuantityTile(
                      name: option.name,
                      imagePath: switch (option.name) {
                        'Bed' => CommonImages.Bed,
                        'Cupboard' => CommonImages.Cupboard,
                        'Table' => CommonImages.table,
                        'Fridge' => CommonImages.Fridge,
                        _ => null,
                      },
                      count: state.inventory[option.code] ?? 0,
                      onDecrease: () => state.changeInventory(option.code, -1),
                      onIncrease: () => state.changeInventory(option.code, 1),
                    );
                  },
                ),
              if (state.customInventory.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'other_item'.tr(),
                  style: homeShiftingText(9, FontWeight.w700),
                ),
                const SizedBox(height: 9),
                for (
                  var index = 0;
                  index < state.customInventory.length;
                  index++
                )
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: index == state.customInventory.length - 1 ? 0 : 8,
                    ),
                    child: _HomeCustomItemCard(
                      item: state.customInventory[index],
                      onRemove: () => state.removeCustomInventoryItem(
                        state.customInventory[index],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddItem(BuildContext context) async {
    final item = await showMovezoModalBottomSheet<HomeCustomInventoryItem>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _HomeAddOtherItemSheet(),
    );
    if (item == null || !context.mounted) return;
    context.read<HomeShiftingProvider>().addCustomInventoryItem(
      title: item.title,
      description: item.description,
      image: item.image,
    );
  }
}

class _HomeCustomItemCard extends StatelessWidget {
  const _HomeCustomItemCard({required this.item, required this.onRemove});

  final HomeCustomInventoryItem item;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => HomeOtherItemCard(
    title: item.title,
    description: item.description,
    image: _HomeXFileImage(image: item.image, width: 60, height: 55),
    onRemove: onRemove,
  );
}

class _HomeAddOtherItemSheet extends StatefulWidget {
  const _HomeAddOtherItemSheet();

  @override
  State<_HomeAddOtherItemSheet> createState() => _HomeAddOtherItemSheetState();
}

class _HomeAddOtherItemSheetState extends State<_HomeAddOtherItemSheet> {
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final picker = ImagePicker();
  XFile? image;
  String? imageError;
  bool submitted = false;

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;
      final extension = picked.name.split('.').last.toLowerCase();
      if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)) {
        setState(() => imageError = 'Please choose a JPEG, PNG or WebP image.');
        return;
      }
      if (await picked.length() > 5 * 1024 * 1024) {
        setState(() => imageError = 'The image must be 5 MB or smaller.');
        return;
      }
      setState(() {
        image = picked;
        imageError = null;
      });
    } on MissingPluginException {
      setState(() => imageError = 'Restart the app to enable image selection.');
    } on PlatformException catch (error) {
      setState(() => imageError = error.message ?? 'Unable to select image.');
    }
  }

  void _submit() {
    setState(() {
      submitted = true;
      imageError = image == null ? 'Please choose an item image.' : null;
    });
    if (titleController.text.trim().isEmpty ||
        descriptionController.text.trim().isEmpty ||
        image == null) {
      return;
    }
    AppNavigator.pop(
      context,
      HomeCustomInventoryItem(
        title: titleController.text.trim(),
        description: descriptionController.text.trim(),
        image: image!,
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
                      'add_other_item'.tr(),
                      style: homeShiftingText(14, FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'home_other_item_subtitle'.tr(),
                      style: homeShiftingText(
                        10,
                        FontWeight.w400,
                        const Color(0xFF75787E),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => AppNavigator.pop(context),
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
            enabled: submitted,
            listenable: titleController,
            validator: () => titleController.text.trim().isEmpty
                ? 'item_title_required'.tr()
                : null,
            child: _HomeLocationTextCard(
              label: 'item_title'.tr(),
              controller: titleController,
              borderColor: const Color(0xFFE8E8E8),
            ),
          ),
          const SizedBox(height: 10),
          InlineFieldValidation(
            enabled: submitted,
            listenable: descriptionController,
            validator: () => descriptionController.text.trim().isEmpty
                ? 'item_description_required'.tr()
                : null,
            child: _HomeLocationTextCard(
              label: 'description'.tr(),
              controller: descriptionController,
              maxLines: 5,
              borderColor: const Color(0xFFE8E8E8),
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: _pickImage,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              constraints: const BoxConstraints(minHeight: 47),
              padding: const EdgeInsets.fromLTRB(10.5, 9, 10.5, 9),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(
                  color: imageError == null
                      ? const Color(0xFFE8E8E8)
                      : Theme.of(context).colorScheme.error,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  if (image != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: _HomeXFileImage(
                        image: image!,
                        width: 30,
                        height: 30,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'home_upload_image'.tr(),
                          style: homeShiftingText(
                            8,
                            FontWeight.w400,
                            const Color(0xFF4F4F53),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          image?.name ?? 'choose_item_image'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: homeShiftingText(
                            11.5,
                            FontWeight.w400,
                            image == null
                                ? const Color(0xFF9A9A9A)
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
          if (imageError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                imageError!,
                style: homeShiftingText(
                  8,
                  FontWeight.w400,
                  Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 20),
          HomeSheetButton(label: 'add'.tr(), onPressed: _submit),
        ],
      ),
    ),
  );
}

class _HomeXFileImage extends StatefulWidget {
  const _HomeXFileImage({
    required this.image,
    required this.width,
    required this.height,
  });

  final XFile image;
  final double width;
  final double height;

  @override
  State<_HomeXFileImage> createState() => _HomeXFileImageState();
}

class _HomeXFileImageState extends State<_HomeXFileImage> {
  late Future<Uint8List> bytes = widget.image.readAsBytes();

  @override
  void didUpdateWidget(covariant _HomeXFileImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image.path != widget.image.path) {
      bytes = widget.image.readAsBytes();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: bytes,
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

class HomeShiftingServicesScreen extends StatelessWidget {
  const HomeShiftingServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HomeShiftingProvider>();
    return HomeFlowScaffold(
      title: 'Services',
      subtitle: 'It helps us to understand the shipment',
      step: 3,
      progressLabels: _homeSteps,
      buttonLabel: 'Continue',
      isLoading: state.isLoading,
      errorMessage: state.errorMessage,
      onContinue: () async {
        if (!await state.submitServicesAndLoadOptions() || !context.mounted) {
          return;
        }
        AppNavigator.pushRoute(
          context,
          MaterialPageRoute(
            builder: (_) => ChangeNotifierProvider.value(
              value: state,
              child: const HomeShiftingOptionsScreen(),
            ),
          ),
        );
      },
      body: Column(
        children: [
          _ServiceSwitch(
            icon: CommonImages.echo,
            title: 'Eco Delivery',
            badge: 'Green Choice',
            subtitle: 'Choose EV vehicle when available',
            value: state.ecoDelivery,
            onChanged: (v) => state.update(() => state.ecoDelivery = v),
          ),
          _ServiceSwitch(
            icon: CommonImages.smart_return,
            title: 'Smart Return Saver',
            badge: 'Save More',
            subtitle: 'Flexible pickup time gives discount',
            value: state.smartReturn,
            onChanged: (v) => state.update(() => state.smartReturn = v),
            child: state.smartReturn
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Pickup Flexibility',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: homeShiftingText(8, FontWeight.w400),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const MovezoInfoButton(
                            info: MovezoInfo.homePickupFlexibility,
                          ),
                          const Spacer(),
                          Flexible(
                            child: Text(
                              'Save up to 12%',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: homeShiftingText(
                                8,
                                FontWeight.w400,
                                const Color(0xFF050A30),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [1, 12, 24, 48]
                            .map(
                              (hour) => Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: hour == 48 ? 0 : 6,
                                  ),
                                  child: _ServiceChoice(
                                    label:
                                        '±$hour ${hour == 1 ? 'Hour' : 'Hours'}',
                                    selected: state.flexibility == hour,
                                    onTap: () => state.update(
                                      () => state.flexibility = hour,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  )
                : null,
          ),
          _ServiceCounter(
            icon: CommonImages.loader_person,
            title: 'Do You Need Loader',
            subtitle: 'They help you to load your shipment in vehicle',
            count: state.loaderCount,
            onDecrease: () => state.update(
              () => state.loaderCount = (state.loaderCount - 1).clamp(0, 10),
            ),
            onIncrease: () => state.update(
              () => state.loaderCount = (state.loaderCount + 1).clamp(0, 8),
            ),
          ),
          _ServiceSwitch(
            icon: CommonImages.packing_icon,
            title: 'Packing',
            subtitle: 'We can pack securely your shipment',
            value: true,
            onChanged: (_) {},
            child: Row(
              children: [
                Expanded(
                  child: _ServiceChoice(
                    label: 'Partial',
                    selected: !state.packing,
                    onTap: () => state.update(() => state.packing = false),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _ServiceChoice(
                    label: 'Full',
                    selected: state.packing,
                    onTap: () => state.update(() => state.packing = true),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _ServiceAction(
            icon: CommonImages.protect_shipment,
            title: 'Protect Shipment',
            badge: '1% of Declared Value',
            subtitle: 'Add cargo insurance for peace of mind',
            action: state.insurance ? '₹499 only' : 'Add Insurance',
            selected: state.insurance,
            onTap: () => state.update(() => state.insurance = !state.insurance),
          ),
          const SizedBox(height: 22),
          InkWell(
            onTap: () =>
                state.update(() => state.termsAccepted = !state.termsAccepted),
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: Checkbox(
                    value: state.termsAccepted,
                    onChanged: (value) => state.update(
                      () => state.termsAccepted = value ?? false,
                    ),
                    activeColor: homeShiftingDarkBlue,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: LegalNotice(
                    lead: 'legal_home_agree'.tr(),
                    documents: const [LegalDocument.homeShiftingTerms],
                    fontSize: 10 + homeShiftingTextSizeIncrease,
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

class HomeShiftingOptionsScreen extends StatelessWidget {
  const HomeShiftingOptionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HomeShiftingProvider>();
    final options = state.shiftingOptions;
    return HomeFlowScaffold(
      title: 'Vehicle Selection',
      subtitle: 'Select your vehicle according to your requirement',
      step: 3,
      showProgress: false,
      buttonLabel: 'Continue',
      isLoading: state.isLoading,
      errorMessage: state.errorMessage,
      onContinue: () async {
        if (!await state.selectVehicleAndLoadQuote() || !context.mounted) {
          return;
        }
        await _showHomeQuoteSheet(context, state);
      },
      body: options == null
          ? const HomeInlineMessage(
              message: 'Vehicle options are unavailable. Please retry.',
              isError: true,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (state.pickupLocation != null && state.dropLocation != null)
                  _HomeRouteMap(
                    pickup: state.pickupLocation!,
                    drop: state.dropLocation!,
                  ),
                const SizedBox(height: 23),
                _HomeRouteSummary(state: state),
                const SizedBox(height: 24),
                Text(
                  'Select Vehicles',
                  style: homeShiftingText(13, FontWeight.w700),
                ),
                const SizedBox(height: 14),
                ...options.vehicleOptions.map(
                  (option) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _HomeVehicleOptionCard(
                      option: option,
                      selected:
                          state.selectedVehicleClass == option.vehicleClass,
                      onTap: option.eligible
                          ? () => state.update(
                              () => state.selectedVehicleClass =
                                  option.vehicleClass,
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _ServiceCounter(
                  icon: CommonImages.loader_person,
                  title: 'Labour Required',
                  subtitle: 'Recommended from your selected inventory',
                  count: state.selectedLabourCount,
                  onDecrease: () => state.update(
                    () => state.selectedLabourCount =
                        (state.selectedLabourCount - 1).clamp(0, 8),
                  ),
                  onIncrease: () => state.update(
                    () => state.selectedLabourCount =
                        (state.selectedLabourCount + 1).clamp(0, 8),
                  ),
                ),
                HomeCard(
                  padding: const EdgeInsets.all(15),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Estimated Total',
                          style: homeShiftingText(10, FontWeight.w700),
                        ),
                      ),
                      Text(
                        '₹${options.estimatedTotal.toStringAsFixed(0)}',
                        style: homeShiftingText(15, FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _showHomeQuoteSheet(
    BuildContext context,
    HomeShiftingProvider state,
  ) async {
    final quote = state.quoteOptions;
    if (quote == null) return;
    await showMovezoModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 25, 20, 25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quote & Bidding',
                          style: homeShiftingText(14, FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Choose how you want to book your move.',
                          style: homeShiftingText(
                            10,
                            FontWeight.w400,
                            const Color(0xFF75787E),
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(sheetContext),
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
              if (quote.instantAvailable)
                _QuoteOption(
                  image: CommonImages.homeQuoteInstant,
                  badge: 'Recommended',
                  title:
                      'Instant Movezo Price · ₹${quote.instantAmount.toStringAsFixed(0)}',
                  subtitle:
                      'Book at our calculated price. No waiting. No hassle.',
                  tags: quote.instantTags,
                  selected: quote.instantRecommended,
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final customerSocket = context
                        .read<FindingDriverProvider>();
                    final bookingId = state.bookingId;
                    if (bookingId == null) return;
                    _prepareHomeTracking(customerSocket, state, bookingId);
                    if (!await customerSocket.connect() || !context.mounted) {
                      state.update(
                        () => state.errorMessage =
                            customerSocket.socketError ??
                            'Unable to connect to driver network.',
                      );
                      return;
                    }
                    if (!await state.acceptInstantAndFindDriver() ||
                        !context.mounted) {
                      return;
                    }
                    AppNavigator.pushRoute(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const FindingDriverScreen(),
                      ),
                    );
                  },
                ),
              if (quote.instantAvailable && quote.biddingAvailable)
                const SizedBox(height: 10),
              if (quote.biddingAvailable)
                _QuoteOption(
                  image: CommonImages.homeQuoteBids,
                  badge: 'Save more',
                  title: 'Get Bids from Movers',
                  subtitle: 'Verified movers will send you their best prices.',
                  tags: quote.biddingTags,
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    if (!await state.loadBids() || !context.mounted) return;
                    AppNavigator.pushRoute(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChangeNotifierProvider.value(
                          value: state,
                          child: const HomeShiftingBidsScreen(),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeShiftingBidsScreen extends StatelessWidget {
  const HomeShiftingBidsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HomeShiftingProvider>();
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: const HomeFlowAppBar(
        title: 'Mover Bids',
        subtitle: 'Compare verified moving partners',
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            12,
            MovezoLayout.pageHorizontalPadding,
            24,
          ),
          children: [
            if (state.errorMessage?.isNotEmpty == true) ...[
              HomeInlineMessage(message: state.errorMessage!, isError: true),
              const SizedBox(height: 10),
            ],
            if (state.bids.isEmpty)
              const HomeInlineMessage(
                message: 'No active mover bids are available yet.',
              )
            else
              ...state.bids.map(
                (bid) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: HomeCard(
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Color(0xFFF0F2FF),
                          child: Icon(
                            Icons.local_shipping_outlined,
                            color: homeShiftingBlue,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bid.moverName,
                                style: homeShiftingText(11, FontWeight.w700),
                              ),
                              Text(
                                '${bid.labourCount} labour · ${'est_arrival_short'.tr()} ${EtaFormat.approxMinutes(bid.etaMinutes)}',
                                style: homeShiftingText(9, FontWeight.w400),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '₹${bid.amount.toStringAsFixed(0)}',
                              style: homeShiftingText(13, FontWeight.w700),
                            ),
                            TextButton(
                              onPressed: state.isLoading
                                  ? null
                                  : () async {
                                      final customerSocket = context
                                          .read<FindingDriverProvider>();
                                      final bookingId = state.bookingId;
                                      if (bookingId == null) return;
                                      _prepareHomeTracking(
                                        customerSocket,
                                        state,
                                        bookingId,
                                      );
                                      if (!await customerSocket.connect() ||
                                          !context.mounted) {
                                        state.update(
                                          () => state.errorMessage =
                                              customerSocket.socketError ??
                                              'Unable to connect to driver network.',
                                        );
                                        return;
                                      }
                                      if (!await state.acceptBidAndFindDriver(
                                            bid.id,
                                          ) ||
                                          !context.mounted) {
                                        return;
                                      }
                                      AppNavigator.pushRoute(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const FindingDriverScreen(),
                                        ),
                                      );
                                    },
                              child: Text('accept'.tr()),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HomeRouteMap extends StatefulWidget {
  const _HomeRouteMap({required this.pickup, required this.drop});

  final HomeShiftingLocation pickup;
  final HomeShiftingLocation drop;

  @override
  State<_HomeRouteMap> createState() => _HomeRouteMapState();
}

class _HomeRouteMapState extends State<_HomeRouteMap> {
  GoogleMapController? _controller;
  List<LatLng> _routePoints = const [];

  LatLng get _pickup => LatLng(widget.pickup.latitude, widget.pickup.longitude);
  LatLng get _drop => LatLng(widget.drop.latitude, widget.drop.longitude);

  @override
  void initState() {
    super.initState();
    _loadRoadRoute();
  }

  Future<void> _loadRoadRoute() async {
    try {
      final points = await GoogleRoutesService().routeBetween(
        origin: _pickup,
        destination: _drop,
      );
      if (!mounted || points.length < 2) return;
      setState(() => _routePoints = points);
    } catch (_) {
      // Markers stay visible; a straight segment is never shown as a road.
    }
  }

  Future<void> _fitRoute(GoogleMapController controller) async {
    if (_pickup == _drop) {
      await controller.animateCamera(CameraUpdate.newLatLngZoom(_pickup, 15));
      return;
    }
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            _pickup.latitude < _drop.latitude
                ? _pickup.latitude
                : _drop.latitude,
            _pickup.longitude < _drop.longitude
                ? _pickup.longitude
                : _drop.longitude,
          ),
          northeast: LatLng(
            _pickup.latitude > _drop.latitude
                ? _pickup.latitude
                : _drop.latitude,
            _pickup.longitude > _drop.longitude
                ? _pickup.longitude
                : _drop.longitude,
          ),
        ),
        56,
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      height: 300,
      child: GoogleMap(
        initialCameraPosition: CameraPosition(
          target: LatLng(
            (_pickup.latitude + _drop.latitude) / 2,
            (_pickup.longitude + _drop.longitude) / 2,
          ),
          zoom: 12,
        ),
        onMapCreated: (controller) {
          _controller = controller;
          _fitRoute(controller);
        },
        zoomControlsEnabled: false,
        myLocationButtonEnabled: false,
        mapToolbarEnabled: false,
        markers: {
          Marker(
            markerId: const MarkerId('home-pickup'),
            position: _pickup,
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueBlue,
            ),
          ),
          Marker(
            markerId: const MarkerId('home-drop'),
            position: _drop,
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueRed,
            ),
          ),
        },
        polylines: _routePoints.length < 2
            ? const <Polyline>{}
            : {
                Polyline(
                  polylineId: const PolylineId('home-route'),
                  points: _routePoints,
                  color: homeShiftingBlue,
                  width: 5,
                  startCap: Cap.roundCap,
                  endCap: Cap.roundCap,
                  jointType: JointType.round,
                ),
              },
      ),
    ),
  );
}

class _HomeRouteSummary extends StatelessWidget {
  const _HomeRouteSummary({required this.state});

  final HomeShiftingProvider state;

  @override
  Widget build(BuildContext context) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final date = state.preferredDate;
    final time = state.customTimeLabel.isNotEmpty
        ? state.customTimeLabel
        : state.timeSlots
                  .where((slot) => slot.code == state.preferredTime)
                  .map((slot) => slot.label)
                  .firstOrNull ??
              '';
    final grey = homeShiftingText(9, FontWeight.w400, const Color(0xFF6F6F6F));
    Widget point(Color color, String text) => Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: homeShiftingText(11, FontWeight.w700),
          ),
        ),
      ],
    );
    return HomeCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                point(
                  homeShiftingBlue,
                  state.pickupLocation?.displayAddress ?? '',
                ),
                const SizedBox(
                  height: 14,
                  child: Padding(
                    padding: EdgeInsets.only(left: 2.5),
                    child: MovezoDashedLine(
                      axis: Axis.vertical,
                      color: Color(0xFFD1D5DB),
                      thickness: 1,
                      dashLength: 3,
                      gapLength: 2,
                    ),
                  ),
                ),
                point(
                  const Color(0xFFEF4444),
                  state.dropLocation?.displayAddress ?? '',
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Moving Date', style: grey),
              const SizedBox(height: 3),
              Text(
                '${date.day} ${months[date.month - 1]}',
                style: homeShiftingText(11, FontWeight.w700),
              ),
              if (time.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(time.replaceAll('\n', ' '), style: grey),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _HomeVehicleOptionCard extends StatelessWidget {
  const _HomeVehicleOptionCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final HomeVehicleOption option;
  final bool selected;
  final VoidCallback? onTap;

  String get _status => option.eligible
      ? (option.recommended ? 'Recommended for your inventory' : 'Available')
      : 'Not suitable for this inventory';

  @override
  Widget build(BuildContext context) {
    final fare = option.estimatedFare == null
        ? null
        : '₹${option.estimatedFare!.toStringAsFixed(0)}';
    final statusStyle = homeShiftingText(
      8,
      FontWeight.w400,
      option.eligible ? const Color(0xFF4F4F53) : const Color(0xFFB42318),
    );
    final image = Opacity(
      opacity: option.eligible ? 1 : 0.45,
      child: VehicleImage(
        imageUrl: option.imageUrl,
        semanticLabel: option.name,
      ),
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeInOutCubic,
        padding: EdgeInsets.all(selected ? 14 : 6),
        decoration: BoxDecoration(
          color: selected ? null : Colors.white,
          gradient: selected
              ? const LinearGradient(
                  colors: [homeShiftingSelectedBackground, Colors.white],
                )
              : null,
          border: Border.all(
            color: selected ? homeShiftingDarkBlue : const Color(0xFFF0F0F0),
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(selected ? 12 : 8),
        ),
        child: selected
            ? Stack(
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 3,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  option.name,
                                  style: homeShiftingText(13, FontWeight.w700),
                                ),
                                if (option.recommended)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDFF5E1),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text(
                                      'Recommended',
                                      style: homeShiftingText(
                                        7,
                                        FontWeight.w400,
                                        const Color(0xFF1A9A3A),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(_status, style: statusStyle),
                          ],
                        ),
                      ),
                      SizedBox(width: 105, height: 60, child: image),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 60,
                        child: Column(
                          children: [
                            const SizedBox(height: 18),
                            Text(
                              'EST.',
                              style: homeShiftingText(
                                8,
                                FontWeight.w400,
                                const Color(0xFF4F4F53),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              fare ?? '—',
                              style: homeShiftingText(15, FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 17,
                      height: 17,
                      decoration: const BoxDecoration(
                        color: homeShiftingBlue,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 11,
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  SizedBox(width: 85, height: 50, child: image),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.name,
                          style: homeShiftingText(10, FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(_status, style: statusStyle),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: Column(
                      children: [
                        Text(
                          'EST.',
                          style: homeShiftingText(
                            8,
                            FontWeight.w400,
                            const Color(0xFF4F4F53),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          fare ?? '—',
                          style: homeShiftingText(13, FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class HomeShiftingPaymentScreen extends StatefulWidget {
  const HomeShiftingPaymentScreen({this.remaining = false, super.key});
  final bool remaining;

  @override
  State<HomeShiftingPaymentScreen> createState() =>
      _HomeShiftingPaymentScreenState();
}

class _HomeShiftingPaymentScreenState extends State<HomeShiftingPaymentScreen> {
  int payment = 1;

  static const _bookingNotes = [
    'Fare includes 25 mins free loading/unloading time.',
    'Additional loading/unloading time may incur extra charges.',
    'Fare may change if the route or location changes.',
    'Parking charges, if applicable, are payable by the customer.',
    'Toll and permit charges are included where applicable.',
    'Overloading is not permitted.',
    'Do not send any restricted or prohibited items.',
  ];

  @override
  Widget build(BuildContext context) {
    final remaining = widget.remaining;
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: const HomeFlowAppBar(
        title: 'Contract & Payment',
        subtitle:
            'E-sign the contract and pay into escrow with a retention hold.',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          0,
          MovezoLayout.pageHorizontalPadding,
          16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Payment Options',
              style: homeShiftingText(12, FontWeight.w700),
            ),
            const SizedBox(height: 15),
            HomeCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 10,
              child: Column(
                children: remaining
                    ? [
                        const _HomePaymentOption(
                          icon: Icons.payments_outlined,
                          title: 'Pay Remaining 80% Amount',
                          subtitle: 'Balance due before unloading',
                          selected: true,
                        ),
                      ]
                    : [
                        _HomePaymentOption(
                          icon: Icons.payments_outlined,
                          title: 'Pay Full Amount',
                          subtitle: 'Full payment upfront, held in escrow.',
                          selected: payment == 0,
                          onTap: () => setState(() => payment = 0),
                        ),
                        const SizedBox(height: 10),
                        _HomePaymentOption(
                          icon: Icons.flag,
                          title: 'Pay 20% now',
                          subtitle:
                              'Released after delivery + 48-hour protection window.',
                          selected: payment == 1,
                          onTap: () => setState(() => payment = 1),
                        ),
                      ],
              ),
            ),
            const SizedBox(height: 23),
            _HomeFareBreakdown(remaining: remaining),
            const SizedBox(height: 22),
            HomeCard(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
              borderRadius: 10,
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Read Before Booking',
                    style: homeShiftingText(
                      12,
                      FontWeight.w700,
                      homeShiftingDarkBlue,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final note in _bookingNotes)
                    Padding(
                      padding: const EdgeInsets.only(left: 5, bottom: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '•  ',
                            style: homeShiftingText(9.5, FontWeight.w400),
                          ),
                          Expanded(
                            child: Text(
                              note,
                              style: homeShiftingText(9.5, FontWeight.w400),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            8,
            MovezoLayout.pageHorizontalPadding,
            20,
          ),
          child: HomeCard(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
            borderRadius: 10,
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Payable Amount',
                        style: homeShiftingText(
                          10,
                          FontWeight.w400,
                          const Color(0xFF333333),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        remaining ? '₹1,220' : '₹260',
                        style: homeShiftingText(18, FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                Image.asset(CommonImages.razorpay, width: 58, height: 20),
                const SizedBox(width: 20),
                Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => AppNavigator.pushRoute(
                      context,
                      MaterialPageRoute(
                        builder: (_) => remaining
                            ? const EpodInvoiceScreen()
                            : const FindingDriverScreen(
                                nextScreen: LiveTrackingScreen(
                                  deliveryTarget: HomeShiftingPaymentScreen(
                                    remaining: true,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    child: Ink(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [homeShiftingBlue, homeShiftingDarkBlue],
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'pay_now'.tr(),
                            style: homeShiftingText(
                              12,
                              FontWeight.w700,
                              Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Icon(
                            Icons.arrow_forward,
                            size: 16,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomePaymentOption extends StatelessWidget {
  const _HomePaymentOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.fromLTRB(11, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: selected ? homeShiftingDarkBlue : const Color(0xFFE5E5E5),
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Container(
            width: 13.5,
            height: 13.5,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? homeShiftingDarkBlue
                    : const Color(0xFFD5D5D5),
                width: 1.2,
              ),
            ),
            child: selected
                ? Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: homeShiftingDarkBlue,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 6.5),
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: homeShiftingSelectedBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17, color: homeShiftingDarkBlue),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: homeShiftingText(12, FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: homeShiftingText(
                    8,
                    FontWeight.w400,
                    const Color(0xFF4F4F53),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, size: 20),
        ],
      ),
    ),
  );
}

class _HomeFareBreakdown extends StatelessWidget {
  const _HomeFareBreakdown({required this.remaining});
  final bool remaining;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Packing', '₹1,250'),
      ('Loaders', '₹1,250'),
      ('Lift Charges', '₹1,250'),
      ('Insurance', '₹1,250'),
      ('Other Selected Services', '₹1,250'),
      ('Fuel Charge', '₹180'),
      ('Toll Charge', '₹120'),
      ('Platform', '₹45'),
      ('GST (18%)', '₹85'),
      ('Smart Return Saver', '-₹260'),
      if (remaining) ('Paid 20% Advance', '-₹260'),
    ];
    final rowStyle = homeShiftingText(10, FontWeight.w400, Colors.white);
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 18, 15, 18),
      decoration: BoxDecoration(
        color: const Color(0xFF131312),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long, color: Colors.white, size: 17),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Fare Breakdown',
                  style: homeShiftingText(12, FontWeight.w700, Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.5),
              child: Row(
                children: [
                  Expanded(child: Text(row.$1, style: rowStyle)),
                  Text(row.$2, style: rowStyle),
                ],
              ),
            ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final count = (constraints.maxWidth / 20).floor();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  count,
                  (_) => Container(width: 10, height: 1, color: Colors.white38),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text('Total Fare', style: rowStyle)),
              Text(
                '₹1,420',
                style: homeShiftingText(18, FontWeight.w700, Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LocationDetailsCard extends StatelessWidget {
  const _LocationDetailsCard({
    required this.label,
    required this.controller,
    required this.homeType,
    required this.floors,
    required this.longCarry,
    required this.liftAvailable,
    required this.onLocationTap,
    required this.onMapTap,
    required this.onType,
    required this.onFloors,
    required this.onLongCarry,
    required this.onLift,
    required this.validationEnabled,
    required this.locationSelected,
    this.locationError,
    this.isLocating = false,
    this.homeSize,
    this.onSize,
  });

  final String label, homeType;
  final String? homeSize;
  final TextEditingController controller;
  final int floors;
  final bool longCarry, liftAvailable;
  final VoidCallback onLocationTap, onMapTap;
  final ValueChanged<String> onType;
  final ValueChanged<String>? onSize;
  final ValueChanged<int> onFloors;
  final ValueChanged<bool> onLongCarry, onLift;
  final bool validationEnabled, locationSelected;
  final String? locationError;
  final bool isLocating;

  @override
  Widget build(BuildContext context) => HomeCard(
    key: ValueKey('home_${label.toLowerCase()}_details_card'),
    padding: const EdgeInsets.all(15),
    borderRadius: 10,
    child: Column(
      children: [
        InlineFieldValidation(
          enabled: validationEnabled || locationError != null,
          listenable: controller,
          validator: () {
            if (locationError != null && !locationSelected) {
              return locationError;
            }
            return locationSelected
                ? null
                : 'Please select the ${label == 'From' ? 'pick-up' : 'drop'} location';
          },
          child: _HomeDetailsField(
            key: ValueKey('home_${label.toLowerCase()}_location_field'),
            label: label,
            icon: CommonImages.map_icon,
            controller: controller,
            readOnly: true,
            onTap: onLocationTap,
            minHeight: 51,
            borderRadius: 6,
            trailing: isLocating
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : InkWell(
                    onTap: onMapTap,
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      CommonImages.GPS_icon,
                      width: 22,
                      height: 22,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        const _HomeDashedDivider(),
        if (homeSize != null && onSize != null) ...[
          const SizedBox(height: 10),
          _HomeDetailsSection(
            key: const ValueKey('home_move_size_panel'),
            child: _Segmented(
              label: 'Move Type & Size',
              values: const [
                '1_rk',
                '1_bhk',
                '2_bhk',
                '3_bhk',
                '4_plus_bhk',
                'few_items',
              ],
              selected: homeSize!,
              onSelected: onSize!,
            ),
          ),
        ],
        const SizedBox(height: 10),
        _HomeDetailsSection(
          child: _Segmented(
            label: 'Home Floor Type',
            values: const ['Independent House', 'Apartment'],
            selected: homeType,
            onSelected: onType,
          ),
        ),
        const SizedBox(height: 10),
        _HomeDetailsSection(
          child: _Segmented(
            label: 'Long Carry>75',
            values: const ['Yes', 'No'],
            selected: longCarry ? 'Yes' : 'No',
            onSelected: (value) => onLongCarry(value == 'Yes'),
          ),
        ),
        const SizedBox(height: 10),
        _HomeDetailsSection(
          child: Column(
            children: [
              SizedBox(
                height: 21,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Lift Available',
                        style: homeShiftingText(9, FontWeight.w700),
                      ),
                    ),
                    SizedBox(
                      width: 34,
                      height: 21,
                      child: FittedBox(
                        fit: BoxFit.fill,
                        child: SizedBox(
                          width: 52,
                          height: 32,
                          child: Switch(
                            value: liftAvailable,
                            onChanged: onLift,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            activeTrackColor: homeShiftingBlue,
                            activeThumbColor: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Floors are asked only when a lift is available (product
              // decision 2026-10-20; supersedes the Figma lift-off state).
              if (liftAvailable) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: homeShiftingSelectedBackground,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const CustomPaint(
                          size: Size(13, 12),
                          painter: _HomeStairsPainter(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'How Many Floors',
                              style: homeShiftingText(11, FontWeight.w700),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Per floor charges is applicable',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: homeShiftingText(
                                8,
                                FontWeight.w400,
                                const Color(0xFF4F4F53),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _FloorControlButton(
                        icon: Icons.remove,
                        onTap: floors > 0 ? () => onFloors(floors - 1) : null,
                      ),
                      const SizedBox(width: 5),
                      Container(
                        width: 30,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: homeShiftingSelectedBackground,
                          border: Border.all(color: homeShiftingDarkBlue),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          '$floors',
                          style: homeShiftingText(16, FontWeight.w400),
                        ),
                      ),
                      const SizedBox(width: 5),
                      _FloorControlButton(
                        icon: Icons.add,
                        onTap: () => onFloors(floors + 1),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// Figma caption/value field used by the Home details and receiver cards:
/// 8 px caption, 13 px value, 20 px icon and a `#F9F8F9` fill.
class _HomeDetailsField extends StatelessWidget {
  const _HomeDetailsField({
    required this.label,
    required this.icon,
    required this.controller,
    this.minHeight,
    this.maxLines = 1,
    this.isPhone = false,
    this.readOnly = false,
    this.onTap,
    this.trailing,
    this.borderRadius = 8,
    super.key,
  });

  final String label;
  final String icon;
  final TextEditingController controller;
  final double? minHeight;
  final int maxLines;
  final bool isPhone;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? trailing;
  final double borderRadius;

  @override
  Widget build(BuildContext context) => HomeInputField(
    label: label,
    controller: controller,
    leading: Image.asset(icon, width: 20, height: 20),
    leadingGap: 8.5,
    labelGap: 2,
    trailing: trailing,
    readOnly: readOnly,
    onTap: onTap,
    maxLines: maxLines,
    minHeight: minHeight,
    borderRadius: borderRadius,
    contentPadding: const EdgeInsets.fromLTRB(8, 6, 9, 6),
    labelFontSize: 8,
    textFontSize: 11.5,
    keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
    inputFormatters: isPhone
        ? [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ]
        : null,
  );
}

class _HomeDetailsSection extends StatelessWidget {
  const _HomeDetailsSection({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
    decoration: BoxDecoration(
      color: homeShiftingSectionBackground,
      borderRadius: BorderRadius.circular(6),
    ),
    child: child,
  );
}

class _HomeDashedDivider extends StatelessWidget {
  const _HomeDashedDivider();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const dashWidth = 10.0;
      const gap = 10.0;
      final count = (constraints.maxWidth / (dashWidth + gap)).floor();
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(
          count,
          (_) => Container(
            width: dashWidth,
            height: 1.5,
            color: const Color(0xFFCECECE),
          ),
        ),
      );
    },
  );
}

/// Three-step staircase glyph from the Figma floor-count row.
class _HomeStairsPainter extends CustomPainter {
  const _HomeStairsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 2 / 3)
      ..lineTo(w / 3, h * 2 / 3)
      ..lineTo(w / 3, h / 3)
      ..lineTo(w * 2 / 3, h / 3)
      ..lineTo(w * 2 / 3, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [homeShiftingBlue, homeShiftingDarkBlue],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FloorControlButton extends StatelessWidget {
  const _FloorControlButton({required this.icon, required this.onTap});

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
        border: Border.all(color: const Color(0xFFEFEFEF)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Icon(icon, size: 16),
    ),
  );
}

String _homeChoiceLabel(String value) => switch (value) {
  '1_rk' => '1 RK',
  '1_bhk' => '1 BHK',
  '2_bhk' => '2 BHK',
  '3_bhk' => '3 BHK',
  '4_plus_bhk' => '4+ BHK',
  'few_items' => 'Few Items',
  _ => value,
};

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.label,
    required this.values,
    required this.selected,
    required this.onSelected,
  });

  final String label, selected;
  final List<String> values;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(label, style: homeShiftingText(9, FontWeight.w700)),
          const SizedBox(width: 4),
          // No popup copy in the audit sheet yet; same icon, not tappable.
          SvgPicture.asset(MovezoInfoButton.iconAsset, width: 10, height: 10),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          for (var index = 0; index < values.length; index++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: index == values.length - 1 ? 0 : 6,
                ),
                child: _option(index),
              ),
            ),
        ],
      ),
    ],
  );

  Widget _option(int index) => SizedBox(
    height: 24,
    child: Material(
      color: selected == values[index]
          ? homeShiftingSelectedBackground
          : Colors.white,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected == values[index]
              ? homeShiftingDarkBlue
              : homeShiftingOptionBorder,
          width: 0.8,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      child: InkWell(
        onTap: () => onSelected(values[index]),
        borderRadius: BorderRadius.circular(3),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _homeChoiceLabel(values[index]),
                maxLines: 1,
                style: homeShiftingText(8, FontWeight.w400),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ChoiceSection extends StatelessWidget {
  const _ChoiceSection({
    required this.title,
    required this.values,
    required this.selected,
    required this.onSelected,
    required this.trailingIcon,
    required this.onTrailingTap,
    required this.info,
  });
  final String title, selected;
  final List<String> values;
  final ValueChanged<String> onSelected;
  final String trailingIcon;
  final VoidCallback onTrailingTap;
  final MovezoInfo info;

  @override
  Widget build(BuildContext context) => _HomeDetailsSection(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(title, style: homeShiftingText(9, FontWeight.w700)),
            ),
            const SizedBox(width: 4),
            MovezoInfoButton(info: info),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            // Fixed 60×40 chips scroll sideways; the picker button stays put
            // (matches the Office date/time panels).
            Expanded(
              child: SelectedChipScrollView(
                selectedIndex: selected.isEmpty
                    ? -1
                    : values.indexWhere((value) => value.contains(selected)),
                itemCount: values.length,
                itemExtent: 60,
                child: Row(
                  children: [
                    for (var index = 0; index < values.length; index++) ...[
                      if (index > 0) const SizedBox(width: 6),
                      SizedBox(
                        width: 60,
                        height: 40,
                        child: _MiniChoice(
                          label: values[index],
                          selected: values[index].contains(selected),
                          onTap: () => onSelected(values[index]),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              onTap: onTrailingTap,
              borderRadius: BorderRadius.circular(4),
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Image.asset(
                  trailingIcon,
                  height: 20,
                  width: 20,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _MiniChoice extends StatelessWidget {
  const _MiniChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lines = label.split('\n');
    // Date choices are "Weekday\nDay Month": Figma bolds the weekday line.
    final isDate = lines.length == 2;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? homeShiftingSelectedBackground : Colors.white,
          border: Border.all(
            color: selected ? homeShiftingDarkBlue : homeShiftingOptionBorder,
            width: 0.8,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: isDate
            ? FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      lines.first,
                      maxLines: 1,
                      style: homeShiftingText(9, FontWeight.w700),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      lines.last,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: homeShiftingText(8, FontWeight.w400),
                    ),
                  ],
                ),
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  // Figma breaks time ranges after the dash.
                  label.replaceFirstMapped(
                    RegExp(r'\s+([–—-])\s+'),
                    (match) => ' ${match[1]}\n',
                  ),
                  textAlign: TextAlign.center,
                  style: homeShiftingText(8, FontWeight.w400),
                ),
              ),
      ),
    );
  }
}

/// Shared Figma service-row header: 28 px icon disc, title, optional badge
/// and an 8 px subtitle.
class _ServiceHeader extends StatelessWidget {
  const _ServiceHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.badge,
    this.filledBadge = false,
  });

  final String icon, title, subtitle;
  final String? badge;
  final bool filledBadge;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 28,
        height: 28,
        padding: const EdgeInsets.all(7),
        decoration: const BoxDecoration(
          color: homeShiftingSelectedBackground,
          shape: BoxShape.circle,
        ),
        child: Image.asset(icon, color: homeShiftingDarkBlue),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 3,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(title, style: homeShiftingText(10, FontWeight.w700)),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: filledBadge
                          ? homeShiftingDarkBlue
                          : const Color(0xFFE2E4FF),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      badge!,
                      style: homeShiftingText(
                        6.5,
                        filledBadge ? FontWeight.w700 : FontWeight.w400,
                        filledBadge ? Colors.white : homeShiftingDarkBlue,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: homeShiftingText(
                8,
                FontWeight.w400,
                const Color(0xFF4F4F53),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 6),
      trailing,
    ],
  );
}

class _ServiceSwitch extends StatelessWidget {
  const _ServiceSwitch({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.badge,
    this.child,
  });
  final String icon;
  final String title, subtitle;
  final String? badge;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: HomeCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          _ServiceHeader(
            icon: icon,
            title: title,
            badge: badge,
            subtitle: subtitle,
            trailing: SizedBox(
              width: 34,
              height: 21,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: 52,
                  height: 32,
                  child: Switch(
                    value: value,
                    onChanged: onChanged,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    activeTrackColor: homeShiftingBlue,
                    activeThumbColor: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          if (child != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: homeShiftingSectionBackground,
                borderRadius: BorderRadius.circular(6),
              ),
              child: child,
            ),
          ],
        ],
      ),
    ),
  );
}

class _ServiceChoice extends StatelessWidget {
  const _ServiceChoice({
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
        color: selected ? homeShiftingSelectedBackground : Colors.white,
        border: Border.all(
          color: selected ? homeShiftingDarkBlue : homeShiftingOptionBorder,
          width: 0.8,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: homeShiftingText(8, FontWeight.w400)),
      ),
    ),
  );
}

class _ServiceCounter extends StatelessWidget {
  const _ServiceCounter({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.onDecrease,
    required this.onIncrease,
  });
  final String icon;
  final String title, subtitle;
  final int count;
  final VoidCallback onDecrease, onIncrease;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: HomeCard(
      padding: const EdgeInsets.all(10),
      child: _ServiceHeader(
        icon: icon,
        title: title,
        subtitle: subtitle,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FloorControlButton(icon: Icons.remove, onTap: onDecrease),
            const SizedBox(width: 5),
            Container(
              width: 30,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: homeShiftingSelectedBackground,
                border: Border.all(color: homeShiftingDarkBlue),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '$count',
                style: homeShiftingText(16, FontWeight.w400),
              ),
            ),
            const SizedBox(width: 5),
            _FloorControlButton(icon: Icons.add, onTap: onIncrease),
          ],
        ),
      ),
    ),
  );
}

class _ServiceAction extends StatelessWidget {
  const _ServiceAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.selected,
    required this.onTap,
    this.badge,
  });
  final String icon;
  final String title, subtitle, action;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HomeCard(
    padding: const EdgeInsets.all(10),
    child: _ServiceHeader(
      icon: icon,
      title: title,
      badge: badge,
      filledBadge: true,
      subtitle: subtitle,
      trailing: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(3),
        child: Container(
          height: 19,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color: selected ? homeShiftingDarkBlue : homeShiftingOptionBorder,
              width: 0.8,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            action,
            style: homeShiftingText(
              8,
              FontWeight.w400,
              selected ? homeShiftingDarkBlue : const Color(0xFF1F1F1F),
            ),
          ),
        ),
      ),
    ),
  );
}

class _QuoteOption extends StatelessWidget {
  const _QuoteOption({
    required this.image,
    required this.title,
    required this.subtitle,
    required this.tags,
    required this.onTap,
    this.badge,
    this.selected = false,
  });
  final String image;
  final String title, subtitle;
  final String? badge;
  final List<String> tags;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Stack(
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 75),
          padding: const EdgeInsets.fromLTRB(13, 13, 13, 13),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF5F7FE) : const Color(0xFFF8F8F8),
            border: Border.all(
              color: selected ? homeShiftingDarkBlue : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 70,
                height: 40,
                child: Image.asset(image, fit: BoxFit.contain),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          title,
                          style: homeShiftingText(10, FontWeight.w700),
                        ),
                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E4FF),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              badge!,
                              style: homeShiftingText(
                                6.5,
                                FontWeight.w400,
                                homeShiftingDarkBlue,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: homeShiftingText(
                        8,
                        FontWeight.w400,
                        const Color(0xFF4F4F53),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: tags
                          .map(
                            (tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE2E4FF),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                tag,
                                style: homeShiftingText(
                                  8,
                                  FontWeight.w400,
                                  homeShiftingDarkBlue,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (selected)
          Positioned(
            top: 7,
            right: 7,
            child: Container(
              width: 17,
              height: 17,
              decoration: const BoxDecoration(
                color: homeShiftingBlue,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, color: Colors.white, size: 11),
            ),
          ),
      ],
    ),
  );
}
