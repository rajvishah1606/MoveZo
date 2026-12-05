import '../../../core/widgets/movezo_info_button.dart';
import '../../../core/constants/common_font.dart';
import '../../support/widgets/dispute_trip_card.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:movezo/core/widgets/movezo_text_field.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../core/utils/app_logger.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../dashboard/navigation/dashboard_navigation.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../widgets/office_flow_widgets.dart';
import '../provider/dispute_provider.dart';
import '../provider/office_shifting_provider.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../livetracking/screens/live_tracking_screen.dart';
import '../../order/provider/orders_provider.dart';
import '../../rating/provider/trip_rating_provider.dart';
import 'package:movezo/core/utils/vehicle_category.dart';

class OfficeApprovalGateScreen extends StatefulWidget {
  const OfficeApprovalGateScreen({super.key});
  @override
  State<OfficeApprovalGateScreen> createState() =>
      _OfficeApprovalGateScreenState();
}

class _OfficeApprovalGateScreenState extends State<OfficeApprovalGateScreen> {
  final approvals = <String, bool>{
    'Internal Approval / PO': false,
    'Pickup Building COI': false,
    'Drop Building COI': false,
    'Freight Lift Slots': false,
    'Security Clearance': false,
    'Data Waiver': false,
  };
  @override
  Widget build(BuildContext context) {
    final completed = approvals.values.where((v) => v).length;
    return _LifecycleScaffold(
      title: 'Approvals Gate',
      subtitle: 'Complete all approvals to proceed',
      button: 'Submit All Approvals',
      onContinue: completed == approvals.length
          ? () => AppNavigator.pushRoute(
              context,
              MaterialPageRoute(
                builder: (_) => const OfficeContractPaymentScreen(),
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const OfficeRouteSummary(),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Approval Checklist',
                  style: officeText(14, FontWeight.w700),
                ),
              ),
              _Badge(
                '$completed of 6 Completed',
                completed == 6 ? Colors.green : Colors.red,
              ),
            ],
          ),
          const SizedBox(height: 14),
          OfficeCard(
            child: Column(
              children: approvals.entries
                  .map(
                    (e) => Column(
                      children: [
                        InkWell(
                          onTap: () =>
                              setState(() => approvals[e.key] = !e.value),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.key,
                                        style: officeText(11, FontWeight.w700),
                                      ),
                                      Text(
                                        _approvalSubtitle(e.key),
                                        style: officeText(
                                          8,
                                          FontWeight.w400,
                                          const Color(0xFF75787E),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                _Badge(
                                  e.value
                                      ? 'Completed'
                                      : e.key == 'Data Waiver'
                                      ? 'E-sign'
                                      : 'Pending',
                                  e.value ? Colors.green : Colors.red,
                                ),
                                const Icon(Icons.chevron_right),
                              ],
                            ),
                          ),
                        ),
                        if (e.key != approvals.keys.last)
                          const Divider(height: 1),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  String _approvalSubtitle(String key) => {
    'Internal Approval / PO': 'Upload Finance/Admin approval required.',
    'Pickup Building COI': 'Upload pickup building insurance certificate.',
    'Drop Building COI': 'Upload destination building insurance certificate.',
    'Freight Lift Slots': 'Confirm lift bookings at both locations.',
    'Security Clearance': 'Confirm entry approval for both buildings.',
    'Data Waiver': 'E-sign the data liability waiver.',
  }[key]!;
}

class OfficeContractPaymentScreen extends StatefulWidget {
  const OfficeContractPaymentScreen({super.key});
  @override
  State<OfficeContractPaymentScreen> createState() =>
      _OfficeContractPaymentScreenState();
}

class _OfficeContractPaymentScreenState
    extends State<OfficeContractPaymentScreen> {
  int payment = 0;
  bool gst = true;
  bool retention = true;
  @override
  Widget build(BuildContext context) => _LifecycleScaffold(
    title: 'Contract & Payment',
    subtitle: 'E-sign the contract and pay into escrow with a retention hold.',
    button: 'Pay Now & Confirm Contract',
    onContinue: () => AppNavigator.pushRoute(
      context,
      MaterialPageRoute(builder: (_) => const OfficeFindingDriverScreen()),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const OfficeDriverRouteCard(status: 'BKG-458921'),
        const SizedBox(height: 20),
        Text('payment_options'.tr(), style: officeText(12, FontWeight.w700)),
        const SizedBox(height: 10),
        OfficeCard(
          child: Column(
            children: [
              _PaymentOption(
                title: '50% advance / 50% completion',
                subtitle: 'Balance on completion',
                selected: payment == 0,
                onTap: () => setState(() => payment = 0),
              ),
              _PaymentOption(
                title: 'Milestone (pack / move / reinstall)',
                subtitle: 'Pay by milestone',
                selected: payment == 1,
                onTap: () => setState(() => payment = 1),
              ),
              _PaymentOption(
                title: 'Credit account (Net 15/30)',
                subtitle: 'Pay after completion',
                selected: payment == 2,
                onTap: () => setState(() => payment = 2),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const _BoqReceipt(),
        const SizedBox(height: 18),
        _ToggleCard(
          title: 'Have GST No.?',
          value: gst,
          onChanged: (v) => setState(() => gst = v),
        ),
        const SizedBox(height: 10),
        _ToggleCard(
          title: 'Retention Hold',
          subtitle: '10% retained for 72 hours after completion.',
          value: retention,
          onChanged: (v) => setState(() => retention = v),
        ),
        const SizedBox(height: 16),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Review & Sign Contract',
            style: officeText(11, FontWeight.w700),
          ),
          subtitle: Text(
            'E-sign the Review & sign contract',
            style: officeText(8, FontWeight.w400),
          ),
          trailing: const Icon(Icons.chevron_right),
        ),
      ],
    ),
  );
}

class OfficeFindingDriverScreen extends StatefulWidget {
  const OfficeFindingDriverScreen({super.key});

  @override
  State<OfficeFindingDriverScreen> createState() =>
      _OfficeFindingDriverScreenState();
}

class _OfficeFindingDriverScreenState extends State<OfficeFindingDriverScreen> {
  FindingDriverProvider? _customerSocket;
  bool _openedTracking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bookingId = context.read<OfficeShiftingProvider>().bookingId;
      final customerSocket = context.read<FindingDriverProvider>();
      final office = context.read<OfficeShiftingProvider>();
      _customerSocket = customerSocket..addListener(_handleSocketState);
      if (bookingId != null) {
        customerSocket.prepareShiftingBooking(
          bookingId,
          'office',
          route: _officeTrackingRoute(office),
        );
      }
      unawaited(customerSocket.connect());
      unawaited(customerSocket.refreshShiftingBooking());
      _handleSocketState();
    });
  }

  void _handleSocketState() {
    final stage = _customerSocket?.bookingStage;
    if (_openedTracking ||
        (stage != CustomerBookingStage.assigned &&
            stage != CustomerBookingStage.inTransit &&
            stage != CustomerBookingStage.delivered)) {
      return;
    }
    _openedTracking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppNavigator.pushReplacementRoute(
        context,
        MaterialPageRoute(builder: (_) => const OfficeLiveTrackingScreen()),
      );
    });
  }

  @override
  void dispose() {
    _customerSocket?.removeListener(_handleSocketState);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: colorbackground,
    appBar: const OfficeFlowAppBar(
      title: 'Finding Driver',
      subtitle: 'Shipment in Progress',
      exitToHome: true,
    ),
    body: Padding(
      padding: const EdgeInsets.fromLTRB(
        MovezoLayout.pageHorizontalPadding,
        8,
        MovezoLayout.pageHorizontalPadding,
        18,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: GoogleMap(
                initialCameraPosition: const CameraPosition(
                  target: LatLng(23.0395, 72.5660),
                  zoom: 15,
                ),
                markers: {
                  Marker(
                    markerId: MarkerId('pickup'),
                    position: LatLng(23.0395, 72.5660),
                  ),
                },
                zoomControlsEnabled: false,
                myLocationButtonEnabled: false,
                onTap: (_) => AppNavigator.pushRoute(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const OfficeLiveTrackingScreen(),
                  ),
                ),
              ),
            ),
          ),
          const Positioned(
            top: 12,
            left: 12,
            child: _Metric(label: 'Distance', value: '2KM\nLeft'),
          ),
          const Positioned(
            top: 12,
            right: 12,
            child: _Metric(
              label: 'Est. arrival',
              value: '~02:15 PM\n1h 45m left',
            ),
          ),
        ],
      ),
    ),
  );
}

class OfficeLiveTrackingScreen extends StatelessWidget {
  const OfficeLiveTrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final office = context.watch<OfficeShiftingProvider>();
    final socket = context.watch<FindingDriverProvider>();
    final driver = socket.assignedDriver;
    final vehicle = socket.assignedVehicle;
    final stage = socket.bookingStage;
    return LiveTrackingScreen(
      onBack: () => DashboardNavigation.returnToHome(context),
      order: ShipmentOrder(
        tripId: socket.tripId,
        id: socket.tripId == null ? 'Trip' : 'TRIP-${socket.tripId}',
        driverName:
            driver?['fullName']?.toString() ??
            driver?['name']?.toString() ??
            'Driver pending',
        driverAvatar:
            driver?['profileImage']?.toString() ??
            driver?['imageUrl']?.toString() ??
            '',
        rating: 0,
        totalTrips: 0,
        vehicleInfoKey:
            vehicle?['registrationNumber']?.toString() ??
            vehicleCategoryLabel(vehicle?['vehicleClass']?.toString()) ??
            'Vehicle details unavailable',
        status: stage == CustomerBookingStage.delivered
            ? OrderStatus.delivered
            : OrderStatus.inTransit,
        rawStatus: socket.bookingStatus ?? '',
        pickupLocationKey: office.fromController.text.trim(),
        dropoffLocationKey: office.toController.text.trim(),
        timestamp: office.moveDate == null
            ? ''
            : officeShortDate(office.moveDate!),
        step: socket.step,
        progress: socket.step / 4,
        pickupLatitude: office.fromLatitude,
        pickupLongitude: office.fromLongitude,
        dropLatitude: office.toLatitude,
        dropLongitude: office.toLongitude,
      ),
    );
  }
}

PricingRoute _officeTrackingRoute(OfficeShiftingProvider office) =>
    PricingRoute(
      pickup: PricingLocation(
        address: office.fromController.text.trim(),
        pin: office.fromPin,
        lat: office.fromLatitude,
        lng: office.fromLongitude,
      ),
      stops: const [],
      drop: PricingLocation(
        address: office.toController.text.trim(),
        pin: office.toPin,
        lat: office.toLatitude,
        lng: office.toLongitude,
      ),
      estimatedDistanceKm: 0,
    );

class OfficeEpodInvoiceScreen extends StatelessWidget {
  const OfficeEpodInvoiceScreen({super.key});
  @override
  Widget build(BuildContext context) => _LifecycleScaffold(
    title: 'ePOD & Invoice',
    subtitle: 'Proof of delivery & GST invoice',
    button: 'Rate Now',
    buttonLeadingIcon: const Icon(
      Icons.star_border,
      color: Colors.white,
      size: 20,
    ),
    onContinue: () => AppNavigator.pushRoute(
      context,
      MaterialPageRoute(builder: (_) => const OfficeRateTripScreen()),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle, color: officeBlue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'delivery_completed'.tr(),
                  style: officeText(12, FontWeight.w700),
                ),
              ),
              _Badge('badge_completed'.tr(), officeBlue),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('delivery_summary'.tr(), style: officeText(12, FontWeight.w700)),
        const SizedBox(height: 10),
        OfficeCard(
          child: Column(
            children: [
              Row(
                children: List.generate(
                  4,
                  (index) => Expanded(
                    child: Container(
                      height: 62,
                      margin: EdgeInsets.only(right: index == 3 ? 0 : 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8E2DD),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        index == 0 ? Icons.chair_alt : Icons.inventory_2,
                        color: const Color(0xFF80634F),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const _SummaryRow(
                Icons.verified_user_outlined,
                'Delivery OTP',
                '2468',
              ),
              const _SummaryRow(
                Icons.location_on_outlined,
                'Delivery Location (GPS)',
                'Nr. GIDC, Vatva, Ahmedabad',
              ),
              const _SummaryRow(
                Icons.inventory_2_outlined,
                'Assets-Scanned',
                '78 Assets',
              ),
              const _SummaryRow(
                Icons.schedule,
                'Delivery Time',
                '12 May 2025, 02:35 PM',
              ),
              const _SummaryRow(
                Icons.person_outline,
                'Receiver Details',
                'Kunal Mehta | +91 98765 43210',
              ),
              const _SummaryRow(
                Icons.draw_outlined,
                'Receiver Signature',
                'Signed',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OfficeCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.receipt_long, color: officeBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'gst_invoice'.tr(),
                      style: officeText(12, FontWeight.w700),
                    ),
                  ),
                  _Badge('eway_generated'.tr(), Colors.green),
                ],
              ),
              const Divider(height: 24),
              Text('project_id'.tr(), style: officeText(8, FontWeight.w400)),
              Text('PRJ-250512-0012', style: officeText(10, FontWeight.w700)),
              const Divider(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'total_amount'.tr(),
                      style: officeText(9, FontWeight.w400),
                    ),
                  ),
                  Text('₹19,837', style: officeText(20, FontWeight.w700)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.download, size: 18),
                label: FittedBox(child: Text('btn_download_invoice'.tr())),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => AppNavigator.pushRoute(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const OfficeDisputeScreen(),
                  ),
                ),
                icon: const Icon(Icons.warning_amber, color: Colors.red),
                label: FittedBox(child: Text('btn_raise_dispute'.tr())),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class OfficeRateTripScreen extends StatefulWidget {
  const OfficeRateTripScreen({this.tripId, this.provider, super.key});

  final int? tripId;
  final TripRatingProvider? provider;

  @override
  State<OfficeRateTripScreen> createState() => _OfficeRateTripScreenState();
}

class _OfficeRateTripScreenState extends State<OfficeRateTripScreen> {
  /// API tag → translation key and icon.
  static const _tagLooks = <String, (String, IconData)>{
    'on_time_delivery': ('On-time Delivery', Icons.schedule),
    'careful_handling': ('Careful Handling', Icons.inventory_2_outlined),
    'polite_staff': ('Polite Staff', Icons.person_outline),
    'clean_vehicle': ('Clean Vehicle', Icons.auto_awesome_outlined),
    'communication': ('Communication', Icons.chat_bubble_outline),
    'reasonable_price': ('Reasonable Price', Icons.calculate_outlined),
  };

  TripRatingProvider? _rating;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_rating != null) return;
    _rating = widget.provider ?? TripRatingProvider(tripId: _resolveTripId());
    WidgetsBinding.instance.addPostFrameCallback((_) => _rating?.load());
  }

  int? _resolveTripId() {
    if (widget.tripId != null) return widget.tripId;
    final arguments = ModalRoute.of(context)?.settings.arguments;
    if (arguments is int) return arguments;
    try {
      return context.read<FindingDriverProvider>().tripId;
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void dispose() {
    if (widget.provider == null) _rating?.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!await _rating!.submit() || !mounted) return;
    // Confirmed on screen before leaving, so it cannot be missed.
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('rating-thanks-dialog'),
        backgroundColor: Colors.white,
        title: Text('rating_thanks'.tr()),
        actions: [
          MovezoSheetPrimaryButton(
            key: const ValueKey('rating-thanks-ok'),
            label: 'ok'.tr(),
            onPressed: () => AppNavigator.pop(dialogContext),
          ),
        ],
      ),
    );
    if (mounted) AppNavigator.popToFirst(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _rating!,
    builder: (context, _) => _screen(context, _rating!),
  );

  Widget _screen(BuildContext context, TripRatingProvider rating) {
    final summary = rating.driverSummary;
    final rated = rating.alreadyRated && !rating.isSubmitting;
    return _LifecycleScaffold(
      title: 'rate_trip_title'.tr(),
      subtitle: rated
          ? 'rating_already_submitted'.tr()
          : 'rate_trip_subtitle'.tr(),
      button: rated ? 'rating_done'.tr() : 'btn_rate_now_submit'.tr(),
      isLoading: rating.isSubmitting,
      errorMessage: rating.errorMessage,
      onContinue: rated
          ? () => AppNavigator.popToFirst(context)
          : rating.canSubmit
          ? _submit
          : null,
      secondary: rated
          ? null
          : const SkipToHomeButton(key: ValueKey('rating-skip')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DisputeTripCard(
            tripId: rating.tripId,
            onDetails: rating.loadDriverSummary,
          ),
          if (summary != null) ...[
            const SizedBox(height: 8),
            Text(
              summary.count == null
                  ? 'driver_rating_average'.tr(
                      args: [summary.average.toStringAsFixed(1)],
                    )
                  : 'driver_rating_summary'.tr(
                      args: [
                        summary.average.toStringAsFixed(1),
                        '${summary.count}',
                      ],
                    ),
              key: const ValueKey('rating-driver-summary'),
              style: Fonts.regular(color: const Color(0xFF4F4F53)),
            ),
          ],
          const SizedBox(height: 18),
          // A submitted rating is shown but cannot be edited.
          IgnorePointer(ignoring: rated, child: _form(rating)),
        ],
      ),
    );
  }

  Widget _form(TripRatingProvider rating) {
    final labels = {
      for (final tag in TripRatingProvider.tags) _tagLooks[tag]!.$1.tr(): tag,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle('choose_best_match'.tr()),
        OfficeCard(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 14),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final filled = i < rating.stars;
                  return IconButton(
                    key: ValueKey('rating-star-${i + 1}'),
                    onPressed: () => rating.setStars(i + 1),
                    icon: AnimatedScale(
                      scale: filled ? 1.08 : 1,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutBack,
                      child: Icon(
                        filled ? Icons.star_rounded : Icons.star_border_rounded,
                        color: filled ? officeBlue : const Color(0xFFB8B8B8),
                        size: 36,
                      ),
                    ),
                  );
                }),
              ),
              Text(
                rating.stars == 0
                    ? ''
                    : rating.stars >= 4
                    ? 'rating_caption_good'.tr()
                    : 'rating_caption_thanks'.tr(),
                style: officeText(12, FontWeight.w700, officeBlue),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SectionTitle('what_did_you_like'.tr()),
        OfficeCard(
          padding: const EdgeInsets.all(13),
          child: _OptionGrid(
            options: {
              for (final entry in labels.entries)
                entry.key: _tagLooks[entry.value]!.$2,
            },
            isSelected: (label) => rating.selectedTags.contains(labels[label]),
            onTap: (label) => rating.toggleTag(labels[label]!),
          ),
        ),
        const SizedBox(height: 18),
        _SectionTitle('leave_comment'.tr()),
        OfficeCard(
          padding: const EdgeInsets.all(13),
          child: _CounterTextArea(
            hint: 'hint_share_experience'.tr(),
            controller: rating.comment,
          ),
        ),
      ],
    );
  }
}

class OfficeDisputeScreen extends StatefulWidget {
  const OfficeDisputeScreen({this.tripId, this.provider, super.key});

  final int? tripId;
  final DisputeProvider? provider;

  @override
  State<OfficeDisputeScreen> createState() => _OfficeDisputeScreenState();
}

class _OfficeDisputeScreenState extends State<OfficeDisputeScreen> {
  String reason = 'Damage to Goods';
  final TextEditingController _descriptionController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  final List<XFile> _selectedImages = [];
  DisputeProvider? _provider;

  DisputeProvider get _disputeProvider =>
      _provider ??= widget.provider ?? DisputeProvider();

  @override
  void initState() {
    super.initState();
    _provider = widget.provider ?? DisputeProvider();
  }

  int? _tripId() {
    if (widget.tripId != null) return widget.tripId;
    try {
      return context.read<FindingDriverProvider>().tripId ??
          context.read<OrdersProvider>().activeOrder?.tripId;
    } catch (_) {
      return null;
    }
  }

  String get _reasonValue => reason
      .toLowerCase()
      .replaceAll(' / ', '_')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');

  Future<void> _pickImages() async {
    try {
      final remaining = 4 - _selectedImages.length;
      if (remaining <= 0) return;
      final images = await _imagePicker.pickMultiImage(
        imageQuality: 82,
        limit: remaining,
      );
      if (!mounted || images.isEmpty) return;
      final accepted = <XFile>[];
      var rejectedLargeImage = false;
      for (final image in images) {
        if (await image.length() > 1024 * 1024) {
          rejectedLargeImage = true;
          continue;
        }
        if (_selectedImages.any((item) => item.path == image.path)) continue;
        accepted.add(image);
      }
      if (!mounted) return;
      setState(() => _selectedImages.addAll(accepted.take(remaining)));
      if (rejectedLargeImage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('shipment_image_too_large'.tr())),
        );
      }
    } catch (error) {
      AppLogger.debug('Unable to select images: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('office_item_image_failed'.tr())));
    }
  }

  Future<void> _submit() async {
    final tripId = _tripId();
    final description = _descriptionController.text.trim();
    if (tripId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('epod_trip_unavailable'.tr())));
      return;
    }
    if (description.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('describe_issue_validation'.tr())));
      return;
    }
    if (description.length < 10) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('v_dispute_desc'.tr())));
      return;
    }
    // Damage and missing items need a photo as evidence.
    if (_selectedImages.isEmpty &&
        const {'Damage to Goods', 'Short Pickup / Delivery'}.contains(reason)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('v_dispute_photo'.tr())));
      return;
    }
    final success = await _disputeProvider.submit(
      tripId: tripId,
      reason: _reasonValue,
      description: description,
      files: _selectedImages,
    );
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('dispute_submitted'.tr())));
      AppNavigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: _disputeProvider,
    child: Consumer<DisputeProvider>(
      builder: (context, provider, _) => _LifecycleScaffold(
        title: 'Support / Dispute',
        subtitle: "We're here to help",
        button: 'Submit Dispute',
        buttonLeadingIcon: const Icon(
          Icons.arrow_forward,
          color: Colors.white,
          size: 20,
        ),
        isLoading: provider.isSubmitting,
        errorMessage: provider.errorMessage,
        onContinue: _submit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DisputeTripCard(tripId: _tripId()),
            const SizedBox(height: 18),
            _SectionTitle('dispute_reason'.tr(), required: true),
            OfficeCard(
              padding: const EdgeInsets.all(13),
              child: _OptionGrid(
                // Two wide columns keep every reason at the common font size.
                columns: 2,
                shrinkText: false,
                options: const {
                  'Delayed Delivery': Icons.schedule,
                  'Damage to Goods': Icons.inventory_2_outlined,
                  'Incorrect Charges': Icons.calculate_outlined,
                  'Short Pickup / Delivery': Icons.swap_vert,
                  'Communication': Icons.chat_bubble_outline,
                  'Other': Icons.more_horiz,
                },
                isSelected: (v) => reason == v,
                onTap: (v) => setState(() => reason = v),
              ),
            ),
            const SizedBox(height: 18),
            _SectionTitle('Dispute: Description', required: true),
            OfficeCard(
              padding: const EdgeInsets.all(13),
              child: _CounterTextArea(
                hint: 'Describe the issue...',
                controller: _descriptionController,
                minLines: 3,
              ),
            ),
            const SizedBox(height: 18),
            _SectionTitle('Upload Media of Shipment'),
            OfficeCard(
              padding: const EdgeInsets.all(11),
              child: Row(
                children: [
                  for (var index = 0; index < 4; index++) ...[
                    if (index > 0) const SizedBox(width: 10),
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 75 / 80,
                        child: index < _selectedImages.length
                            ? _mediaTile(index)
                            : index == _selectedImages.length
                            ? _uploadTile()
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _uploadTile() => InkWell(
    key: const ValueKey('dispute-add-image'),
    onTap: _pickImages,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E5E5)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const AppImageIcon(
            CommonImages.addImage,
            size: 18,
            color: Color(0xFF1F1F1F),
          ),
          const SizedBox(height: 8),
          Text('Upload Media', style: Fonts.regular()),
        ],
      ),
    ),
  );

  Widget _mediaTile(int index) {
    final image = _selectedImages[index];
    return Stack(
      key: ValueKey(image.path),
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: FutureBuilder<Uint8List>(
            future: image.readAsBytes(),
            builder: (_, snapshot) => snapshot.hasData
                ? Image.memory(snapshot.data!, fit: BoxFit.cover)
                : const ColoredBox(
                    color: Colors.white,
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: InkWell(
            onTap: () => setState(() => _selectedImages.removeAt(index)),
            child: const CircleAvatar(
              radius: 9,
              backgroundColor: Colors.black54,
              child: AppImageIcon(
                CommonImages.clear,
                size: 12,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    if (widget.provider == null) _provider?.dispose();
    super.dispose();
  }
}

class _LifecycleScaffold extends StatelessWidget {
  const _LifecycleScaffold({
    required this.title,
    required this.subtitle,
    required this.child,
    required this.button,
    required this.onContinue,
    this.buttonLeadingIcon,
    this.isLoading = false,
    this.errorMessage,
    this.secondary,
  });
  final Widget? secondary;
  final String title, subtitle, button;
  final Widget child;
  final VoidCallback? onContinue;
  final Widget? buttonLeadingIcon;
  final bool isLoading;
  final String? errorMessage;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: colorbackground,
    appBar: OfficeFlowAppBar(
      title: title,
      subtitle: subtitle,
      exitToHome: true,
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        MovezoLayout.pageHorizontalPadding,
        15,
        MovezoLayout.pageHorizontalPadding,
        25,
      ),
      child: Column(
        children: [
          child,
          if (errorMessage?.isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Text(
              errorMessage!,
              style: Fonts.regular(color: Colors.red, weight: FontWeight.w500),
            ),
          ],
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: OfficePrimaryButton(
        label: button,
        onPressed: onContinue ?? () {},
        enabled: onContinue != null,
        leadingIcon: buttonLeadingIcon,
        isLoading: isLoading,
        secondary: secondary,
      ),
    ),
  );
}

class OfficeRouteSummary extends StatelessWidget {
  const OfficeRouteSummary({super.key});
  @override
  Widget build(BuildContext context) => OfficeCard(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '•  Ahmedabad Warehouse',
                style: officeText(10, FontWeight.w700),
              ),
              Text(
                '•  Mumbai Delivery Hub',
                style: officeText(10, FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Text(
                'label_est_distance'.tr(),
                style: officeText(8, FontWeight.w400),
              ),
              Text('420 KM', style: officeText(11, FontWeight.w700)),
            ],
          ),
        ),
        const VerticalDivider(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('vehicle_pickup'.tr(), style: officeText(10, FontWeight.w700)),
            Text('up_to_1500_kg'.tr(), style: officeText(8, FontWeight.w400)),
            const Icon(Icons.local_shipping, size: 45),
          ],
        ),
      ],
    ),
  );
}

class OfficeDriverRouteCard extends StatelessWidget {
  const OfficeDriverRouteCard({
    required this.status,
    this.showActions = false,
    super.key,
  });
  final String status;
  final bool showActions;
  @override
  Widget build(BuildContext context) {
    final customerSocket = context.watch<FindingDriverProvider>();
    final driver = customerSocket.assignedDriver;
    final vehicle = customerSocket.assignedVehicle;
    final driverName =
        driver?['fullName']?.toString() ??
        driver?['name']?.toString() ??
        'Driver pending';
    final vehicleLabel = [
      vehicle?['registrationNumber']?.toString(),
      vehicleCategoryLabel(vehicle?['vehicleClass']?.toString()),
      if (vehicle?['id'] != null) 'Vehicle #${vehicle!['id']}',
    ].whereType<String>().where((value) => value.isNotEmpty).join(' • ');
    final socketStatus = customerSocket.shiftingBookingId == null
        ? status
        : customerSocket.statusLabel;
    final tripLabel = customerSocket.tripId == null
        ? null
        : 'TRIP-${customerSocket.tripId}';
    Widget point(Color color, String text) => Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: officeText(10, FontWeight.w700),
          ),
        ),
      ],
    );
    return OfficeCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF1FD),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const AppImageIcon(
                  CommonImages.user,
                  color: officeBlue,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'driver_label'.tr(),
                      style: officeText(
                        7,
                        FontWeight.w400,
                        const Color(0xFF4F4F53),
                      ),
                    ),
                    Text(
                      driverName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: officeText(12, FontWeight.w700),
                    ),
                    if (vehicleLabel.isNotEmpty)
                      Text(
                        vehicleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: officeText(
                          7,
                          FontWeight.w400,
                          const Color(0xFF4F4F53),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (tripLabel != null) ...[
                    Text(tripLabel, style: officeText(10, FontWeight.w700)),
                    const SizedBox(height: 4),
                  ],
                  _Badge(socketStatus, officeBlue),
                ],
              ),
            ],
          ),
          const Divider(height: 22, color: Color(0xFFEDEDED)),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    point(officeBlue, 'Ahmedabad Warehouse'),
                    const SizedBox(height: 4),
                    point(const Color(0xFFEF4444), 'Mumbai Delivery Hub'),
                  ],
                ),
              ),
              _ContactButton(icon: Icons.call, onTap: () {}),
              const SizedBox(width: 5),
              _ContactButton(icon: Icons.chat_bubble_outline, onTap: () {}),
            ],
          ),
          if (!showActions) ...[
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  (constraints.maxWidth / 20).floor(),
                  (_) => Container(
                    width: 10,
                    height: 1,
                    color: const Color(0xFFD8D8D8),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'total_amount'.tr(),
                    style: officeText(9, FontWeight.w700),
                  ),
                ),
                Text('₹1,420', style: officeText(20, FontWeight.w700)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 14 px bold section heading used above the rating/dispute cards, with an
/// optional red required marker.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.required = false});
  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text.rich(
      TextSpan(
        text: text.replaceAll(RegExp(r'\s*\*$'), ''),
        children: [
          if (required)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: Color(0xFFEF4444)),
            ),
        ],
      ),
      style: Fonts.bold(),
    ),
  );
}

/// Icon chip grid from the rating (three columns) and dispute (two) frames.
class _OptionGrid extends StatelessWidget {
  const _OptionGrid({
    required this.options,
    required this.isSelected,
    required this.onTap,
    this.columns = 3,
    this.shrinkText = true,
  });
  final int columns;

  /// Scales a long label down to one line. When false it keeps the [Fonts]
  /// size and wraps instead.
  final bool shrinkText;
  final Map<String, IconData> options;
  final bool Function(String) isSelected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final entries = options.entries.toList();
    final rows = <Widget>[];
    for (var start = 0; start < entries.length; start += columns) {
      if (start > 0) rows.add(const SizedBox(height: 15));
      rows.add(
        // Chips in one row share the height of the tallest.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = start; i < start + columns; i++) ...[
                if (i > start) const SizedBox(width: 6),
                Expanded(
                  child: i < entries.length
                      ? _option(entries[i].key, entries[i].value)
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _option(String label, IconData icon) {
    final selected = isSelected(label);
    final color = selected ? officeBlue : const Color(0xFF1F1F1F);
    final text = Text(
      label,
      maxLines: shrinkText ? 1 : 2,
      textAlign: TextAlign.center,
      style: selected ? Fonts.bold(color: color) : Fonts.regular(color: color),
    );
    return InkWell(
      onTap: () => onTap(label),
      borderRadius: BorderRadius.circular(3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEFF1FD) : Colors.white,
          border: Border.all(
            color: selected ? officeBlue : const Color(0xFFD8D8D8),
            width: 0.8,
          ),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: shrinkText
                  ? FittedBox(fit: BoxFit.scaleDown, child: text)
                  : text,
            ),
          ],
        ),
      ),
    );
  }
}

/// Bordered multi-line input with the Figma 0/500 character counter.
class _CounterTextArea extends StatefulWidget {
  const _CounterTextArea({
    required this.hint,
    this.controller,
    this.minLines = 5,
  });
  final String hint;
  final TextEditingController? controller;
  final int minLines;

  @override
  State<_CounterTextArea> createState() => _CounterTextAreaState();
}

class _CounterTextAreaState extends State<_CounterTextArea> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFFE5E5E5)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        MovezoTextField(
          controller: _controller,
          minLines: widget.minLines,
          maxLines: widget.minLines + 2,
          maxLength: 500,
          onChanged: (_) => setState(() {}),
          style: Fonts.regular(),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: Fonts.regular(
              color: const Color(0xFF8A8A8A),
            ).copyWith(fontStyle: FontStyle.italic),
            counterText: '',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.zero,
          ),
        ),
        Text(
          '${_controller.text.length}/500',
          style: Fonts.regular(color: const Color(0xFF4F4F53)),
        ),
      ],
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFEFF1FD),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(text, style: officeText(8, FontWeight.w700, color)),
  );
}

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? officeBlue : const Color(0xFFD8D8D8),
              ),
            ),
            child: selected
                ? const Center(
                    child: CircleAvatar(radius: 3, backgroundColor: officeBlue),
                  )
                : null,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: officeText(10, FontWeight.w700)),
                Text(subtitle, style: officeText(8, FontWeight.w400)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    ),
  );
}

class _BoqReceipt extends StatelessWidget {
  const _BoqReceipt();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFF111111),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      children: [
        Row(
          children: [
            const Icon(Icons.receipt, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              'BOQ Receipt',
              style: officeText(12, FontWeight.w700, Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...[
          'Crates & Packing Material   ₹2,400',
          'Dismantle & Reassembly   ₹3,200',
          'IT Disconnect & Reconnect   ₹2,800',
          'Crew (6 Members × 2 Days)   ₹12,000',
          'Vehicles (2 × 17ft Trucks)   ₹9,800',
          'GST (18%)   ₹1,500',
        ].map(
          (e) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                e,
                style: officeText(9, FontWeight.w400, Colors.white),
              ),
            ),
          ),
        ),
        const Divider(color: Colors.white38),
        Row(
          children: [
            Expanded(
              child: Text(
                'Total Fare',
                style: officeText(9, FontWeight.w400, Colors.white),
              ),
            ),
            Text(
              '₹39,674',
              style: officeText(18, FontWeight.w700, Colors.white),
            ),
          ],
        ),
      ],
    ),
  );
}

class _ToggleCard extends StatelessWidget {
  const _ToggleCard({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => OfficeCard(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: officeText(10, FontWeight.w700)),
              if (subtitle != null)
                Text(subtitle!, style: officeText(8, FontWeight.w400)),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: officeBlue,
        ),
      ],
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8)],
    ),
    child: Column(
      children: [
        Text(label, style: officeText(8, FontWeight.w400)),
        Text(value, style: officeText(14, FontWeight.w700, officeBlue)),
      ],
    ),
  );
}

class _ContactButton extends StatelessWidget {
  const _ContactButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: icon == Icons.call ? officeBlue : const Color(0xFF111111),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: Colors.white, size: 18),
    ),
  );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.icon, this.title, this.value);
  final IconData icon;
  final String title, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Icon(icon, color: officeBlue),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: officeText(10, FontWeight.w700)),
              Text(value, style: officeText(8, FontWeight.w400)),
            ],
          ),
        ),
      ],
    ),
  );
}
