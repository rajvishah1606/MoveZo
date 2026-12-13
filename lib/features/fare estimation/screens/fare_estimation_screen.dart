import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:movezo/core/constants/common_font.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/movezo_details_input_field.dart';
import 'package:movezo/core/widgets/movezo_dashed_line.dart';
import 'package:movezo/core/widgets/movezo_dashed_border.dart';
import 'package:movezo/core/widgets/movezo_bottom_sheet.dart';
import 'package:movezo/core/widgets/movezo_info_button.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:flutter/material.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../office_shifting/widgets/office_flow_widgets.dart';
import '../../profile/provider/profile_provider.dart';
import '../../vehicle selection/screens/vehicle_selection_screen.dart';
import '../model/pricing_estimate_request.dart';
import '../../../core/utlis/delivery_slot.dart';
import 'schedule_pickup_screen.dart';
import '../widgets/goods_type_sheet.dart';
import '../provider/fare_estimation_provider.dart'; // Adjust path based on your project structure

class FareEstimationScreen extends StatefulWidget {
  final String? pickupAddress;
  final String? dropAddress;
  final LatLng? pickupLatLng;
  final LatLng? dropLatLng;
  final String pickupPin;
  final String dropPin;

  /// Ordered intermediate stops before the final drop (multi-stop route).
  final List<PricingPoint> stops;

  /// Pickup time for the schedule flow; null means an instant booking (now).
  final DateTime? scheduledAt;
  const FareEstimationScreen({
    super.key,
    this.pickupAddress,
    this.dropAddress,
    this.pickupLatLng,
    this.dropLatLng,
    this.pickupPin = '',
    this.dropPin = '',
    this.stops = const [],
    this.scheduledAt,
    this.initialReceiverName = '',
    this.initialReceiverPhone = '',
    this.initialNote = '',
  });

  /// Receiver filled in by Book Again and by Add Stops (its final drop).
  final String initialReceiverName;
  final String initialReceiverPhone;

  /// Crew note filled in by Add Stops (the final drop's floor and
  /// instructions); the customer can edit it.
  final String initialNote;

  @override
  State<FareEstimationScreen> createState() => _FareEstimationScreenState();
}

class _FareEstimationScreenState extends State<FareEstimationScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _validationSubmitted = false;
  late final FareEstimationProvider _provider;

  /// Null = pickup now (instant); otherwise the scheduled pickup time. Every
  /// entry path (To field, Add Stops, Home calendar) can switch it here.
  DateTime? _scheduledAt;

  /// One key per Select Weight chip (keyed by option id), so a tapped chip
  /// can be scrolled into view.
  final Map<String, GlobalKey> _weightChipKeys = {};

  void _scrollChipIntoView(GlobalKey? key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chipContext = key?.currentContext;
      if (!mounted || chipContext == null) return;
      Scrollable.ensureVisible(
        chipContext,
        alignment: 0.5,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _scheduledAt = widget.scheduledAt;
    _provider = FareEstimationProvider();
    _provider.nameController.text = widget.initialReceiverName;
    _provider.notesController.text = widget.initialNote.characters
        .take(200)
        .toString();
    // The field holds the 10-digit mobile number without the country code.
    final digits = widget.initialReceiverPhone.replaceAll(RegExp(r'\D'), '');
    _provider.phoneController.text = digits.length > 10
        ? digits.substring(digits.length - 10)
        : digits;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _provider.fetchGoodsTypes();
      // Receiver fields start empty (hints only); the profile is loaded so
      // the "Use My Mobile Number" checkbox can show the customer's number.
      _maybeProfile()?.fetchProfile();
    });
    _provider.phoneController.addListener(_syncUseMyNumber);
  }

  /// Whether the receiver phone is the customer's own mobile.
  bool _useMyNumber = false;

  /// Unticks the checkbox once the user edits the phone to another number.
  void _syncUseMyNumber() {
    if (!_useMyNumber) return;
    final mine = _maybeProfile()?.localMobileNumber;
    if (_provider.phoneController.text.trim() != mine) {
      setState(() => _useMyNumber = false);
    }
  }

  void _toggleUseMyNumber(bool use, String myNumber) {
    setState(() => _useMyNumber = use);
    final phone = _provider.phoneController;
    final name = _provider.nameController;
    final myName = _maybeProfile()?.fullName.trim() ?? '';
    if (use) {
      phone.text = myNumber;
      if (myName.isNotEmpty) name.text = myName;
    } else {
      if (phone.text.trim() == myNumber) phone.clear();
      if (myName.isNotEmpty && name.text.trim() == myName) name.clear();
    }
  }

  ProfileProvider? _maybeProfile() {
    try {
      return context.read<ProfileProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  double? get _distanceKm {
    final pickup = widget.pickupLatLng;
    final drop = widget.dropLatLng;
    if (pickup == null || drop == null) return null;
    // Sum each leg so multi-stop routes are priced through every stop.
    final points = [
      pickup,
      ...widget.stops.map((stop) => LatLng(stop.lat, stop.lng)),
      drop,
    ];
    var meters = 0.0;
    for (var i = 1; i < points.length; i++) {
      meters += Geolocator.distanceBetween(
        points[i - 1].latitude,
        points[i - 1].longitude,
        points[i].latitude,
        points[i].longitude,
      );
    }
    return double.parse((meters / 1000).toStringAsFixed(2));
  }

  Duration? get _estimatedTravelTime {
    final distance = _distanceKm;
    if (distance == null) return null;
    // Fare estimation currently has straight-line coordinates but no traffic
    // duration from the backend, so use a conservative city-road average.
    final minutes = ((distance / 30) * 60).ceil().clamp(1, 24 * 60);
    return Duration(minutes: minutes);
  }

  String _travelTimeLabel(BuildContext context) {
    final duration = _estimatedTravelTime;
    if (duration == null) return '--';
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final durationLabel = hours == 0
        ? '${duration.inMinutes} min'
        : minutes == 0
        ? '$hours hr'
        : '$hours hr $minutes min';
    final start = _scheduledAt ?? DateTime.now();
    final arrival = start.add(duration);
    final arrivalLabel = TimeOfDay.fromDateTime(arrival).format(context);
    final scheduled = _scheduledAt;
    if (scheduled == null) return '$durationLabel • $arrivalLabel';
    final now = DateTime.now();
    final isToday =
        scheduled.year == now.year &&
        scheduled.month == now.month &&
        scheduled.day == now.day;
    final dayLabel = isToday ? 'Today' : DateFormat('d MMM').format(scheduled);
    return '$dayLabel ${DeliverySlots.range(scheduled)} • $durationLabel';
  }

  /// Crew note; an "Other" goods description leads it ("Goods: …") because
  /// the pricing API has no field of its own for it.
  String _noteWithGoods(FareEstimationProvider provider) => [
    if (provider.otherGoodsText.isNotEmpty)
      'goods_note_prefix'.tr(args: [provider.otherGoodsText]),
    provider.notesController.text.trim(),
  ].where((line) => line.isNotEmpty).join('\n');

  Future<void> _chooseVehicle(FareEstimationProvider provider) async {
    FocusScope.of(context).unfocus();
    setState(() => _validationSubmitted = true);
    if (!_formKey.currentState!.validate()) return;
    if (provider.selectedGoodsType == null) {
      return;
    }
    if (!provider.hasValidWeight) {
      return;
    }
    final pickup = widget.pickupLatLng;
    final drop = widget.dropLatLng;
    final distance = _distanceKm;
    if (pickup == null || drop == null || distance == null) {
      return;
    }

    final scheduledAt = _scheduledAt ?? DateTime.now();
    final scheduleError = _scheduledAt == null
        ? null
        : InputValidators.scheduleErrorKey(scheduledAt);
    if (scheduleError != null) {
      _showError(scheduleError.tr());
      return;
    }
    const vehicleClass = 'pickup_8ft';
    final request = PricingEstimateRequest(
      vehicleClass: vehicleClass,
      distanceKm: distance,
      pickup: PricingPoint(
        address: widget.pickupAddress ?? '',
        pin: widget.pickupPin,
        lat: pickup.latitude,
        lng: pickup.longitude,
      ),
      drop: PricingPoint(
        address: widget.dropAddress ?? '',
        pin: widget.dropPin,
        lat: drop.latitude,
        lng: drop.longitude,
      ),
      stops: widget.stops,
      // Schedule sends its own type with the chosen date and time; Now is
      // instant.
      type: _scheduledAt == null
          ? PricingEstimateRequest.instantType
          : PricingEstimateRequest.scheduleType,
      scheduledAt: scheduledAt,
      weightKg: provider.weightKg,
      goodsType: provider.selectedGoodsTypeValue,
      fragileItems: provider.isFragile,
      // shipmentMediaUrls: provider.shipmentMediaUrls,
      ecoDelivery: provider.isEcoDelivery,
      smartReturnSaver: provider.isSmartReturnSaver,
      pickupFlexibilityHours: provider.flexibilityHours,
      capacityShare: provider.isCapacityShare,
      loaderCount: provider.loaderCount,
      protectShipment: false,
      termsAccepted: true,
      toll: 0,
      flexibleReturn: provider.isSmartReturnSaver,
      receiverName: provider.nameController.text.trim(),
      receiverPhone: provider.phoneController.text.trim(),
      note: _noteWithGoods(provider),
    );
    final success = await provider.estimate(
      request,
      files: provider.selectedMedia,
    );
    if (!mounted) return;
    if (!success) {
      final error = provider.estimateError;
      _showError(
        error == FareEstimationProvider.shipmentImagesMissingErrorKey
            ? error!.tr()
            : error ?? 'Unable to estimate pricing',
      );
      return;
    }
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => VehicleSelectionScreen(
          estimate: provider.estimateResponse!,
          request: request,
          requestFiles: provider.selectedMedia,
          isScheduled: _scheduledAt != null,
          receiverName: provider.nameController.text.trim(),
          receiverPhone: provider.phoneController.text.trim(),
        ),
      ),
    );
  }

  Future<void> _pickScheduleTime() async {
    final slot = await pickDeliverySlot(
      context,
      initial: _scheduledAt,
      pickupAddress: widget.pickupAddress,
      dropAddress: widget.dropAddress,
    );
    if (slot == null || !mounted) return;
    setState(() => _scheduledAt = slot);
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red.shade700,
        ),
      );
  }

  Future<void> _pickShipmentImages(FareEstimationProvider provider) async {
    if (!provider.canAddShipmentImages) return;
    final source = await showMovezoModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => const ShipmentMediaSourceSheet(),
    );
    if (source == null || !mounted) return;
    final error = await provider.pickShipmentImages(source: source);
    if (!mounted || error == null) return;
    _showError(
      error == FareEstimationProvider.shipmentImageTooLargeErrorKey ||
              error == FareEstimationProvider.shipmentImageTypeErrorKey
          ? error.tr()
          : error,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<FareEstimationProvider>(
        builder: (context, provider, child) {
          return Scaffold(
            backgroundColor: colorbackground,
            appBar: OfficeFlowAppBar(
              title: "add_more_title".tr(),
              subtitle: "add_more_subtitle".tr(),
            ),
            // appBar: AppBar(
            //   backgroundColor: Colors.transparent,
            //   elevation: 0,
            //   centerTitle: true,
            //   titleSpacing: 0,
            //   leadingWidth: 73, // 25 left padding + 48 icon
            //
            //   leading: Padding(
            //     padding: const EdgeInsets.only(left: 25),
            //     child: Container(
            //       decoration: BoxDecoration(
            //         color: Colors.white,
            //         borderRadius: BorderRadius.circular(6),
            //       ),
            //       height: 22,
            //       width: 22,
            //       child: IconButton(
            //         icon: const Icon(
            //           Icons.chevron_left,
            //           color: Colors.black,
            //           size: 28,
            //         ),
            //         onPressed: () => AppNavigator.pop(context),
            //       ),
            //     ),
            //   ),
            //
            //   title: Column(
            //     mainAxisSize: MainAxisSize.min,
            //     children: [
            //       Text(
            //         "add_more_title".tr(),
            //         style: const TextStyle(
            //           color: Colors.black,
            //           fontWeight: FontWeight.bold,
            //           fontSize: 16,
            //         ),
            //       ),
            //       Text(
            //         "add_more_subtitle".tr(),
            //         style: TextStyle(color: colorLabel, fontSize: 11),
            //       ),
            //     ],
            //   ),
            // ),
            body: SafeArea(
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: MovezoLayout.pageHorizontalPadding,
                          vertical: 16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Route & Specifications Block
                            _buildRouteSpecsCard(context, provider),
                            const SizedBox(height: 16),

                            // 2. Receiver Details Section
                            _buildReceiverDetailsSection(context, provider),
                            const SizedBox(height: 16),

                            // 2b. Schedule order: pickup now or a chosen slot
                            _buildScheduleOrderSection(context),
                            const SizedBox(height: 16),

                            // 3. Upload Media Section
                            _buildUploadMediaSection(context, provider),
                            const SizedBox(height: 16),

                            // 4. Value Added Options Section
                            _buildValueAddedOptions(context, provider),
                            const SizedBox(height: 16),

                            // The Figma savings banner (Without Savings / With
                            // Smart Saver / You Save) was removed on 12 Dec 2026
                            // after coordinating with Om: this screen has no
                            // fare yet, so it could only show app-side numbers.
                          ],
                        ),
                      ),
                    ),

                    // Fixed Bottom Button
                    Container(
                      decoration: movezoBottomSurfaceDecoration,
                      padding: const EdgeInsets.symmetric(
                        horizontal: MovezoLayout.pageHorizontalPadding,
                        vertical: 20,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: primaryGradient,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  elevation: 0,
                                ),
                                key: const ValueKey('fare-choose-vehicle'),
                                onPressed: provider.isEstimating
                                    ? null
                                    : () => _chooseVehicle(provider),
                                child: provider.isEstimating
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            "btn_choose_vehicle".tr(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          const Icon(
                                            Icons.arrow_forward,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _provider.phoneController.removeListener(_syncUseMyNumber);
    _provider.dispose();
    super.dispose();
  }

  // -----------------------------------------------------------------
  /// Figma "Schedule order" (1:61234): dark calendar tile + grey slot pill
  /// ("Today • 11:00 AM - 01:00 PM"). Both open Schedule pickup; with no slot
  /// the pill reads "Now • Tap to schedule", and the pill's (x) returns to now.
  Widget _buildScheduleOrderSection(BuildContext context) {
    final scheduled = _scheduledAt;
    return Column(
      key: const ValueKey('fare-pickup-time'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'schedule_order'.tr(),
          style: const TextStyle(
            fontSize: Fonts.sizeBold,
            fontWeight: FontWeight.bold,
            fontFamily: Fonts.satoshiBold,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            InkWell(
              key: const ValueKey('fare-pickup-schedule'),
              onTap: _pickScheduleTime,
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Image.asset(
                  CommonImages.calendar_icon,
                  width: 24,
                  height: 24,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: InkWell(
                key: const ValueKey('fare-pickup-slot'),
                onTap: _pickScheduleTime,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDDDDD),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            (scheduled == null
                                    ? 'schedule_now_tap'.tr()
                                    : _scheduleSlotLabel(scheduled))
                                .localizeDigits(context),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF333333),
                            ),
                          ),
                        ),
                      ),
                      if (scheduled != null) ...[
                        const SizedBox(width: 8),
                        InkWell(
                          key: const ValueKey('fare-pickup-now'),
                          onTap: () => setState(() => _scheduledAt = null),
                          child: const Icon(
                            Icons.close,
                            size: 18,
                            color: Color(0xFF333333),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// "Today • 11:00 AM - 01:00 PM" (Figma); other days use "13 Dec".
  String _scheduleSlotLabel(DateTime start) {
    final from = start.toLocal();
    final to = from.add(DeliverySlots.length);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dayDiff = DateTime(
      from.year,
      from.month,
      from.day,
    ).difference(today).inDays;
    final day = switch (dayDiff) {
      0 => 'today'.tr(),
      1 => 'tomorrow'.tr(),
      _ => DateFormat('d MMM', 'en_US').format(from),
    };
    final clock = DateFormat('hh:mm a', 'en_US');
    return '$day • ${clock.format(from)} - ${clock.format(to)}';
  }

  // -----------------------------------------------------------------
  Widget _buildRouteSpecsCard(
    BuildContext context,
    FareEstimationProvider provider,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Route Locations
          if (_validationSubmitted &&
              (widget.pickupLatLng == null || widget.dropLatLng == null))
            Text(
              'Please select pickup and drop locations',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 4,
                          backgroundColor: Color(0xFF1648FF),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.pickupAddress!.localizeDigits(context),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 22,
                      width: 8,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 3),
                        child: MovezoDashedLine(
                          axis: Axis.vertical,
                          color: Color(0xFFD1D5DB),
                          thickness: 2,
                          dashLength: 4,
                          gapLength: 4,
                        ),
                      ),
                    ),
                    // Intermediate stops, in order, between pickup and drop.
                    for (final stop in widget.stops) ...[
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 4,
                            backgroundColor: Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              stop.address.localizeDigits(context),
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: Fonts.sizeBold,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: 22,
                        width: 8,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 3),
                          child: MovezoDashedLine(
                            axis: Axis.vertical,
                            color: Color(0xFFD1D5DB),
                            thickness: 2,
                            dashLength: 4,
                            gapLength: 4,
                          ),
                        ),
                      ),
                    ],
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 4,
                          backgroundColor: Colors.red,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.dropAddress!.localizeDigits(context),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "label_est_distance".tr(),
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: colorLabel,
                    ),
                  ),
                  Text(
                    (_distanceKm == null
                            ? '-- KM'
                            : '${_distanceKm!.toStringAsFixed(2)} KM')
                        .localizeDigits(context),
                    style: const TextStyle(
                      fontSize: Fonts.sizeBold,
                      fontWeight: FontWeight.bold,
                      fontFamily: Fonts.fontFamily,
                    ),
                  ),
                  Text(
                    _travelTimeLabel(context).localizeDigits(context),
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: colorLabel,
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: 16),
          // const Divider(height: 24),

          // Select Weight Header
          Container(
            width: MediaQuery.of(context).size.width,
            padding: EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 12),
            decoration: BoxDecoration(
              color: Color(0xFFFAFAFB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      "select_weight".tr(),
                      style: const TextStyle(
                        fontSize: Fonts.sizeBold,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const MovezoInfoButton(info: MovezoInfo.weight, size: 16),
                  ],
                ),
                const SizedBox(height: 10),
                _buildWeightField(provider),
                if (_validationSubmitted && !provider.hasValidWeight)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'weight_error'.tr(),
                      style: TextStyle(
                        fontSize: Fonts.sizeRegular,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),

                // Quick bands: tapping one writes its kg into the field.
                SingleChildScrollView(
                  key: const ValueKey('fare-weight-chips'),
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      for (final weight in provider.weightOptions)
                        KeyedSubtree(
                          key: _weightChipKeys.putIfAbsent(
                            weight.id,
                            GlobalKey.new,
                          ),
                          child: _buildSelectChip(
                            key: ValueKey('fare-weight-${weight.id}'),
                            label: weight.label.tr().localizeDigits(context),
                            isSelected: provider.selectedWeightOption == weight,
                            onTap: () {
                              provider.setWeight(weight);
                              _scrollChipIntoView(_weightChipKeys[weight.id]);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16),

          // Select Goods Type card (Figma Customer App › Select Goods Type):
          // tap opens the Select Goods Type sheet.
          _buildGoodsTypeCard(provider),
          SizedBox(height: 16),

          // Fragile Items Toggle
          if (_validationSubmitted && provider.selectedGoodsType == null)
            Text(
              'Please select a goods type',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          Container(
            width: MediaQuery.of(context).size.width,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Color(0xFFFAFAFB),
              borderRadius: BorderRadius.circular(12),
            ),

            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text.rich(
                          TextSpan(
                            text: 'fragile_items'.tr(),
                            children: [
                              TextSpan(
                                text: ' ${'fragile_extra_charge'.tr()}',
                                style: const TextStyle(
                                  color: Color(0xFF1648FF),
                                ),
                              ),
                            ],
                          ),
                          style: const TextStyle(
                            fontSize: Fonts.sizeBold,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const MovezoInfoButton(
                          info: MovezoInfo.fragile,
                          size: 16,
                        ),
                      ],
                    ),

                    _FareOptionSwitch(
                      value: provider.isFragile,
                      onChanged: provider.toggleFragile,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openGoodsTypeSheet(FareEstimationProvider provider) async {
    if (provider.goodsTypes.isEmpty) {
      provider.fetchGoodsTypes();
      return;
    }
    final choice = await showGoodsTypeSheet(
      context,
      types: provider.goodsTypes,
      selected: provider.selectedGoodsType,
      otherText: provider.otherGoodsText,
    );
    if (choice != null) {
      provider.setGoodsType(choice.type, otherText: choice.otherText);
    }
  }

  Widget _buildGoodsTypeCard(FareEstimationProvider provider) {
    final selected = provider.selectedGoodsType;
    final weight = provider.weightController.text.trim();
    final details = [
      if (weight.isNotEmpty) '$weight kg'.localizeDigits(context),
      if (provider.otherGoodsText.isNotEmpty) provider.otherGoodsText,
    ].join('  •  ');
    return Container(
      key: const ValueKey('fare-goods-type-card'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'select_goods_type'.tr(),
                style: const TextStyle(
                  fontSize: Fonts.sizeBold,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 5),
              const MovezoInfoButton(info: MovezoInfo.goodsType, size: 16),
            ],
          ),
          const SizedBox(height: 10),
          if (provider.isLoadingGoodsTypes)
            const LinearProgressIndicator(minHeight: 2)
          else if (provider.goodsTypes.isEmpty)
            Row(
              children: [
                Expanded(
                  child: Text(
                    provider.goodsTypesError ?? 'goods_types_empty'.tr(),
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: provider.goodsTypesError == null
                          ? Colors.grey.shade600
                          : Colors.red.shade700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: provider.fetchGoodsTypes,
                  child: Text('retry'.tr()),
                ),
              ],
            )
          else
            InkWell(
              key: const ValueKey('fare-goods-type-change'),
              onTap: () => _openGoodsTypeSheet(provider),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selected == null
                              ? 'goods_choose_hint'.tr()
                              : (selected.isOther
                                    ? 'others'.tr()
                                    : goodsTypeLabel(selected)),
                          style: TextStyle(
                            fontSize: 15,
                            color: selected == null
                                ? Colors.grey.shade500
                                : const Color(0xFF1F1F1F),
                          ),
                        ),
                        if (selected != null && details.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            details,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: Fonts.sizeBold,
                              color: Color(0xFF4F4F53),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    selected == null ? 'goods_select'.tr() : 'change'.tr(),
                    style: const TextStyle(
                      fontSize: Fonts.sizeBold,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1648FF),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: Color(0xFF1648FF),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          const Divider(height: 1, thickness: 1, color: Color(0xFFE5E5E5)),
          const SizedBox(height: 8),
          const GoodsRestrictedRow(),
        ],
      ),
    );
  }

  /// Enter Weight field (default 5 kg); digits and one decimal point only.
  Widget _buildWeightField(FareEstimationProvider provider) {
    return SizedBox(
      height: 40,
      child: TextField(
        key: const ValueKey('fare-weight-field'),
        controller: provider.weightController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d{0,5}(\.\d{0,2})?')),
        ],
        style: const TextStyle(
          fontSize: Fonts.sizeBold,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
        decoration: InputDecoration(
          hintText: 'enter_weight'.tr(),
          hintStyle: TextStyle(
            fontSize: Fonts.sizeRegular,
            color: Colors.grey.shade500,
          ),
          suffixText: 'kg',
          suffixStyle: const TextStyle(
            fontSize: Fonts.sizeBold,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2563EB),
          ),
          filled: true,
          fillColor: colorWhite,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: Color(0xFF2563EB)),
          ),
        ),
      ),
    );
  }

  /// Selectable chip shared by Select Weight and Select Goods Type.
  Widget _buildSelectChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    Key? key,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF1FD) : colorWhite,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: isSelected ? const Color(0xFF2563EB) : Colors.grey.shade200,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: isSelected ? Fonts.sizeBold : Fonts.sizeRegular,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? const Color(0xFF2563EB) : Colors.black87,
          ),
        ),
      ),
    );
  }

  // -----------------------------------------------------------------
  Widget _buildReceiverDetailsSection(
    BuildContext context,
    FareEstimationProvider provider,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "add_receiver_details".tr(),
          style: const TextStyle(
            fontSize: Fonts.sizeBold,
            fontWeight: FontWeight.bold,
            fontFamily: Fonts.satoshiBold,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Column(
            children: [
              _buildInputField(
                key: const ValueKey('fare-receiver-name'),
                icon: CommonImages.user,
                label: 'receiver_name_hint'.tr(),
                controller: provider.nameController,
                textCapitalization: TextCapitalization.words,
                maxLength: 50,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'receiver_name_error'.tr()
                    : InputValidators.personName(
                        value,
                        'v_receiver_name'.tr(),
                        max: 50,
                      ),
              ),
              const SizedBox(height: 12),
              _buildInputField(
                key: const ValueKey('fare-receiver-phone'),
                icon: CommonImages.phone,
                label: 'receiver_phone_hint'.tr(),
                controller: provider.phoneController,
                isPhone: true,
                validator: (value) => InputValidators.isValidIndianMobile(value)
                    ? null
                    : 'receiver_phone_error'.tr(),
              ),
              const SizedBox(height: 12),
              _buildInputField(
                key: const ValueKey('fare-receiver-notes'),
                icon: CommonImages.chat_Square,
                label: 'receiver_instructions_hint'.tr(),
                controller: provider.notesController,
                maxLines: 2,
                maxLength: 200,
              ),
            ],
          ),
        ),
        _buildUseMyNumberRow(context),
      ],
    );
  }

  /// "Use my contact number and personal details in the receiver
  /// information." — fills the receiver name and phone
  /// with the logged-in customer's details. Hidden until the profile has loaded.
  Widget _buildUseMyNumberRow(BuildContext context) {
    ProfileProvider? profile;
    try {
      profile = context.watch<ProfileProvider>();
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    final myNumber = profile.localMobileNumber;
    if (!profile.hasLoaded || myNumber.length != 10) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: InkWell(
        key: const ValueKey('fare-use-my-number'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => _toggleUseMyNumber(!_useMyNumber, myNumber),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: Checkbox(
                value: _useMyNumber,
                onChanged: (value) =>
                    _toggleUseMyNumber(value ?? false, myNumber),
                activeColor: const Color(0xFF1648FF),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'use_my_details_receiver'.tr(),
                style: const TextStyle(
                  fontSize: 13,
                  fontFamily: Fonts.satoshiMedium,
                  color: Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required String icon,
    required String label,
    required TextEditingController controller,
    Key? key,
    String? hint,
    bool isPhone = false,
    int maxLines = 1,
    int? maxLength,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? Function(String?)? validator,
  }) {
    return MovezoDetailsInputField(
      key: key,
      icon: icon,
      label: label,
      hint: hint,
      controller: controller,
      isPhone: isPhone,
      maxLines: maxLines,
      maxLength: maxLength,
      textCapitalization: textCapitalization,
      validator: validator,
    );
  }

  // -----------------------------------------------------------------
  Widget _buildUploadMediaSection(
    BuildContext context,
    FareEstimationProvider provider,
  ) {
    const maxImages = FareEstimationProvider.maxShipmentImages;
    final media = provider.selectedMedia;
    final progress = provider.mediaUploadProgress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                "upload_media_title".tr(),
                style: const TextStyle(
                  fontSize: Fonts.sizeBold,
                  fontWeight: FontWeight.bold,
                  fontFamily: Fonts.satoshiBold,
                ),
              ),
            ),
            Text(
              key: const ValueKey('fare-upload-media-count'),
              '${media.length}/$maxImages'.localizeDigits(context),
              style: TextStyle(
                fontSize: Fonts.sizeBold,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          key: const ValueKey('fare-upload-media-note'),
          'upload_media_limit_note'.tr().localizeDigits(context),
          style: TextStyle(
            fontSize: Fonts.sizeRegular,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          key: const ValueKey('fare-upload-media-surface'),
          width: MediaQuery.of(context).size.width,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            color: colorWhite,

            borderRadius: BorderRadius.circular(12),
          ),
          // 110 - 30 vertical padding leaves an exact 80px thumbnail area.
          height: 110,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: media.length + (media.length < maxImages ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, index) {
              if (index < media.length) {
                final image = media[index];
                return ShipmentMediaThumbnail(
                  key: ValueKey(image.path),
                  image: image,
                  uploadProgress: progress,
                  onRemove: progress == null
                      ? () => provider.removeShipmentImage(image)
                      : null,
                );
              }
              return InkWell(
                key: const ValueKey('fare-upload-media-add'),
                borderRadius: BorderRadius.circular(12),
                onTap: provider.canAddShipmentImages
                    ? () => _pickShipmentImages(provider)
                    : null,
                child: MovezoDashedBorder(
                  color: colorDashedBorder,
                  borderRadius: 12,
                  strokeWidth: 1.5,
                  dashLength: 8,
                  gapLength: 6,
                  child: Container(
                    width: 76,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppImageIcon(
                          CommonImages.addImage,
                          color: Colors.grey.shade900,
                          size: 20,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          "upload_media_btn".tr(),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: Fonts.sizeBold,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (progress != null) ...[
          const SizedBox(height: 8),
          Row(
            key: const ValueKey('fare-upload-media-progress'),
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    color: colorPrimary,
                    backgroundColor: const Color(0xFFE5E7EB),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'upload_media_uploading'
                    .tr(args: ['${(progress * 100).round()}'])
                    .localizeDigits(context),
                style: TextStyle(
                  fontSize: Fonts.sizeBold,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // -----------------------------------------------------------------
  Widget _buildValueAddedOptions(
    BuildContext context,
    FareEstimationProvider provider,
  ) {
    return Column(
      children: [
        // Eco Delivery Option
        Container(
          width: MediaQuery.of(context).size.width,
          padding: EdgeInsets.only(left: 16, right: 16, top: 15, bottom: 15),
          decoration: BoxDecoration(
            color: colorWhite,

            borderRadius: BorderRadius.circular(12),
          ),
          child: _buildToggleOptionRow(
            icon: CommonImages.echo,
            // iconColor: Colors.deepPurple,
            title: "eco_delivery".tr(),
            badgeText: "green_choice".tr(),
            subtitle: "eco_delivery_sub".tr(),
            value: provider.isEcoDelivery,
            onChanged: provider.toggleEcoDelivery,
          ),
        ),
        // Smart Return Saver and Capacity Share: 750 kg and above only.
        if (provider.isShareableLoad) ...[
          const SizedBox(height: 16),
          _buildSmartReturnCard(provider),
          const SizedBox(height: 16),

          // Capacity Share Option (Figma 2073:4137: padding 10, radius 10)
          Container(
            key: const ValueKey('fare-capacity-share'),
            width: MediaQuery.of(context).size.width,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colorWhite,
              borderRadius: BorderRadius.circular(10),
            ),
            child: _buildToggleOptionRow(
              icon: CommonImages.capacity_share,
              //iconColor: Colors.blue,
              title: "capacity_share".tr(),
              badgeText: "lower_cost".tr(),
              subtitle: "capacity_share_sub".tr(),
              value: provider.isCapacityShare,
              onChanged: provider.toggleCapacityShare,
            ),
          ),
        ],
        // Need Loader Stepper: only for the Up to 500 kg band.
        if (provider.isLoaderAvailable) ...[
          const SizedBox(height: 16),
          Container(
            key: const ValueKey('fare-need-loader'),
            width: MediaQuery.of(context).size.width,
            padding: EdgeInsets.only(left: 16, right: 16, top: 15, bottom: 15),
            decoration: BoxDecoration(
              color: colorWhite,

              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEFF6FF),
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    CommonImages.loader_person,
                    //color: Color(0xFF2563EB),
                    height: 22,
                    width: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "need_loader".tr(),
                        style: const TextStyle(
                          fontSize: Fonts.sizeBold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        "need_loader_sub".tr(),
                        style: TextStyle(
                          fontSize: Fonts.sizeRegular,
                          color: colorLabel,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    _buildStepperBtn(Icons.remove, provider.decrementLoader),
                    SizedBox(width: 5),
                    Container(
                      height: 28,
                      width: 28,
                      decoration: BoxDecoration(
                        color: Color(0xFFEFF1FD),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF1648FF)),
                      ),
                      child: Center(
                        child: Text(
                          "${provider.loaderCount}".localizeDigits(context),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 5),
                    _buildStepperBtn(Icons.add, provider.incrementLoader),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Figma Smart Return Saver card (1:61234): toggle row, and while on the
  /// grey Pickup Flexibility box with "Save up to 12%" and the ±hour chips.
  Widget _buildSmartReturnCard(FareEstimationProvider provider) {
    return Container(
      key: const ValueKey('fare-smart-return'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorWhite,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          _buildToggleOptionRow(
            icon: CommonImages.smart_return,
            title: 'smart_return_saver'.tr(),
            badgeText: 'save_more'.tr(),
            subtitle: 'smart_return_sub'.tr(),
            value: provider.isSmartReturnSaver,
            onChanged: provider.toggleSmartReturnSaver,
          ),
          if (provider.isSmartReturnSaver) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAFB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'pickup_flexibility'.tr(),
                        style: const TextStyle(
                          fontSize: Fonts.sizeRegular,
                          color: Color(0xFF1F1F1F),
                        ),
                      ),
                      const SizedBox(width: 3),
                      const MovezoInfoButton(
                        info: MovezoInfo.pickupFlexibility,
                        size: 12,
                      ),
                      const Spacer(),
                      Text(
                        'save_up_to_percent'
                            .tr(args: ['12'])
                            .localizeDigits(context),
                        style: const TextStyle(
                          fontSize: Fonts.sizeRegular,
                          color: Color(0xFF050A30),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final flex in provider.flexibilityOptions)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _buildSelectChip(
                            key: ValueKey('fare-flex-$flex'),
                            label: flex.localizeDigits(context),
                            isSelected: provider.selectedFlexibility == flex,
                            onTap: () => provider.setFlexibility(flex),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Figma value-added toggle row (e.g. Capacity Share 2073:4137): 28px icon
  /// circle, 10px gap, title + badge that shrink before touching the 34×21
  /// switch, and a single-line subtitle.
  Widget _buildToggleOptionRow({
    required String icon,
    required String title,
    required String badgeText,
    required String subtitle,
    required bool value,
    required Function(bool) onChanged,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
            color: Color(0xFFEFF1FD),
            shape: BoxShape.circle,
          ),
          child: Image.asset(icon, height: 16, width: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: Fonts.sizeBold,
                        fontWeight: FontWeight.bold,
                        fontFamily: Fonts.helveticaBold,
                        color: Color(0xFF1F1F1F),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFC5C8FF).withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      badgeText,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: Fonts.sizeRegular,
                        height: 1,
                        color: Color(0xFF262AC2),
                        fontWeight: FontWeight.normal,
                        fontFamily: Fonts.helveticaRegular,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: Color(0xFF4F4F53),
                  fontFamily: Fonts.helveticaRegular,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _FareOptionSwitch(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _buildStepperBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 28,
        width: 28,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: colorWhite,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFEFEFEF)),
        ),
        child: Icon(icon, size: 16, color: Colors.black),
      ),
    );
  }
}

/// Figma M3 switch at 34×21: blue (#1648FF) track when on, grey (#B6B7BB)
/// when off, white thumb, no outline. Same approach as Office's compact switch.
class _FareOptionSwitch extends StatelessWidget {
  const _FareOptionSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 34,
    height: 21,
    child: FittedBox(
      fit: BoxFit.fill,
      child: Switch(
        value: value,
        onChanged: onChanged,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        activeTrackColor: const Color(0xFF1648FF),
        activeThumbColor: Colors.white,
        inactiveTrackColor: const Color(0xFFB6B7BB),
        inactiveThumbColor: Colors.white,
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
    ),
  );
}

/// Keeps the selected file's byte read stable while unrelated fare options
/// notify listeners and rebuild the surrounding screen.
@visibleForTesting
class ShipmentMediaThumbnail extends StatefulWidget {
  const ShipmentMediaThumbnail({
    required this.image,
    required this.onRemove,
    this.uploadProgress,
    this.bytesLoader,
    super.key,
  });

  final XFile image;

  /// Removes the photo; `null` hides the (x) control (e.g. while uploading).
  final VoidCallback? onRemove;

  /// 0–1 while the photo is uploading; `null` when idle.
  final double? uploadProgress;
  final Future<Uint8List> Function()? bytesLoader;

  @override
  State<ShipmentMediaThumbnail> createState() => _ShipmentMediaThumbnailState();
}

class _ShipmentMediaThumbnailState extends State<ShipmentMediaThumbnail> {
  late Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = _loadBytes();
  }

  @override
  void didUpdateWidget(covariant ShipmentMediaThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image.path != widget.image.path ||
        oldWidget.bytesLoader != widget.bytesLoader) {
      _bytes = _loadBytes();
    }
  }

  Future<Uint8List> _loadBytes() =>
      widget.bytesLoader?.call() ?? widget.image.readAsBytes();

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: 75,
        height: 80,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: FutureBuilder<Uint8List>(
                future: _bytes,
                builder: (_, snapshot) {
                  if (snapshot.hasData) {
                    return Image.memory(
                      snapshot.data!,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.low,
                    );
                  }
                  if (snapshot.hasError) {
                    return const ColoredBox(
                      color: Color(0xFFF1F5F9),
                      child: Icon(Icons.broken_image_outlined),
                    );
                  }
                  return const ColoredBox(
                    color: Color(0xFFF1F5F9),
                    child: Center(child: CircularProgressIndicator()),
                  );
                },
              ),
            ),
            if (widget.uploadProgress != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ColoredBox(
                  color: Colors.black45,
                  child: Center(
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        value: widget.uploadProgress,
                        strokeWidth: 3,
                        color: Colors.white,
                        backgroundColor: Colors.white24,
                      ),
                    ),
                  ),
                ),
              ),
            if (widget.onRemove != null)
              Positioned(
                top: 3,
                right: 3,
                child: Semantics(
                  button: true,
                  label: 'upload_media_remove'.tr(),
                  child: InkWell(
                    key: ValueKey(
                      'fare-upload-media-remove-${widget.image.path}',
                    ),
                    onTap: widget.onRemove,
                    customBorder: const CircleBorder(),
                    child: const CircleAvatar(
                      radius: 11,
                      backgroundColor: Colors.black54,
                      child: AppImageIcon(
                        CommonImages.clear,
                        color: Colors.white,
                        size: 14,
                      ),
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

/// Camera / gallery chooser for shipment photos. Pops the chosen
/// [ImageSource], or `null` when dismissed.
class ShipmentMediaSourceSheet extends StatelessWidget {
  const ShipmentMediaSourceSheet({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 25, 20, 15),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'upload_media_sheet_title'.tr(),
            style: const TextStyle(
              fontFamily: Fonts.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F1F1F),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'upload_media_limit_note'.tr().localizeDigits(context),
            style: TextStyle(
              fontSize: Fonts.sizeRegular,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 15),
          _SourceOption(
            key: const ValueKey('fare-media-source-camera'),
            icon: Icons.photo_camera_outlined,
            label: 'upload_media_take_photo'.tr(),
            onTap: () => AppNavigator.pop(context, ImageSource.camera),
          ),
          const SizedBox(height: 10),
          _SourceOption(
            key: const ValueKey('fare-media-source-gallery'),
            icon: Icons.photo_library_outlined,
            label: 'upload_media_choose_gallery'.tr(),
            onTap: () => AppNavigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
}

class _SourceOption extends StatelessWidget {
  const _SourceOption({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFFAFAFB),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFFE2E4FF),
              child: Icon(icon, size: 20, color: colorPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: Fonts.fontFamily,
                  fontSize: Fonts.sizeBold,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1F1F1F),
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF9CA3AF)),
          ],
        ),
      ),
    ),
  );
}
