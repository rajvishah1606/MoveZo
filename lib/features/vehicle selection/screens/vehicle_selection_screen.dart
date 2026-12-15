import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../routes/app_navigator.dart';
import 'package:image_picker/image_picker.dart';

import '../../fare estimation/model/pricing_estimate_request.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../flex15/flex_booking_flow.dart';
import '../../finding_driver/screens/finding_driver_screen.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../office_shifting/widgets/office_flow_widgets.dart';
import '../../home/provider/home_provider.dart';
import '../provider/vehicle_selection_provider.dart';
import '../../order/rebook/booking_memory.dart';
import '../../order/rebook/open_search_check.dart';
import '../../referral/services/referral_service.dart';
import '../model/pickup_mode.dart';
import '../widgets/pickup_mode_sheet.dart';
import '../widgets/route_edit_card.dart';
import '../widgets/vehicle_option_card.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import '../widgets/scheduled_job_added_dialog.dart';
import '../../order/order_navigation.dart';
import '../../order/provider/orders_provider.dart';
import '../../order/screens/order_details_screen.dart';
import '../../../core/utlis/delivery_slot.dart';
import '../../finding_driver/widgets/fare_summary_sheet.dart';

class VehicleSelectionScreen extends StatelessWidget {
  const VehicleSelectionScreen({
    this.estimate,
    this.nextScreen,
    this.isScheduled = false,
    this.receiverName,
    this.receiverPhone,
    this.request,
    this.requestFiles = const [],
    this.senderName,
    this.senderPhone,
    this.onRouteChanged,
    this.initialVehicleClass,
    super.key,
  });

  /// The pricing request behind [estimate]. Wait & Save re-quotes it with
  /// `isFlex: true`; without it (e.g. shifting) every booking is Instant.
  final PricingEstimateRequest? request;
  final List<XFile> requestFiles;

  /// The person at the pickup; by default the one entered on Home.
  final String? senderName;
  final String? senderPhone;

  /// Told about each route change made here, so the page behind stays right.
  final void Function(VehicleSelectionProvider)? onRouteChanged;

  /// The vehicle selected on opening (Book Again); null selects none.
  final String? initialVehicleClass;

  /// Receiver from Add More Details, kept for Order details while searching.
  final String? receiverName;
  final String? receiverPhone;

  final PricingEstimateResponse? estimate;
  final Widget? nextScreen;

  /// True when the customer chose Schedule on Fare Estimation.
  final bool isScheduled;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) {
      final provider = VehicleSelectionProvider(
        estimate: estimate,
        isScheduled: isScheduled,
        request: request,
        files: requestFiles,
        senderName:
            senderName ?? context.read<HomeProvider>().pickupContactName,
        senderPhone:
            senderPhone ?? context.read<HomeProvider>().pickupContactPhone,
      );
      final vehicle = initialVehicleClass;
      if (vehicle != null) provider.selectVehicle(vehicle);
      return provider;
    },
    child: Consumer<VehicleSelectionProvider>(
      builder: (context, provider, _) => Scaffold(
        backgroundColor: colorbackground,
        appBar: OfficeFlowAppBar(
          title: 'vehicle_selection_title'.tr(),
          subtitle: 'vehicle_selection_subtitle'.tr(),
        ),
        body: provider.estimate == null
            ? const _EmptyEstimate()
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  MovezoLayout.pageHorizontalPadding,
                  8,
                  MovezoLayout.pageHorizontalPadding,
                  24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RouteEditCard(onChanged: onRouteChanged),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'available_vehicles'.tr(),
                            style: TextStyle(
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.w700,
                              fontFamily: Fonts.satoshiBold,
                            ),
                          ),
                        ),
                        // Keeps the list still when the pill appears.
                        const SizedBox(height: 40),
                        if (provider.showPickupModePill)
                          _PickupModePill(
                            mode: provider.defaultPickupMode!,
                            onChange: () =>
                                _choosePickupMode(context, provider),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (provider.hidesVehiclesForStops) ...[
                      Text(
                        'vehicle_stops_limit_note'.tr(
                          args: ['${provider.estimate!.route.stops.length}'],
                        ),
                        key: const ValueKey('vehicle-stops-limit-note'),
                        style: officeText(12, FontWeight.w400),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (provider.isRepricing)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    // The old fares cannot be booked while new ones load.
                    IgnorePointer(
                      ignoring: provider.isRepricing,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: provider.isRepricing ? 0.45 : 1,
                        child: Column(
                          children: [
                            for (final vehicle in provider.vehicles)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: VehicleOptionCard(
                                  key: ValueKey('vehicle-card-${vehicle.id}'),
                                  vehicle: vehicle,
                                  isSelected:
                                      provider.selectedVehicleId == vehicle.id,
                                  isLowest: provider.isLowestFare(vehicle),
                                  onTap: vehicle.quote.hasNoDriversNearby
                                      ? null
                                      : () =>
                                            provider.selectVehicle(vehicle.id),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        bottomNavigationBar: provider.estimate == null
            ? null
            : SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (provider.isScheduled && request?.scheduledAt != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          'scheduled_fare_fixed'.tr(),
                          key: const ValueKey('vehicle-scheduled-fare-label'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: Fonts.sizeRegular,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                      ),
                    OfficePrimaryButton(
                      key: const ValueKey('vehicle-find-driver'),
                      label:
                          provider.isScheduled && request?.scheduledAt != null
                          ? (provider.isFindingDriver ||
                                    provider.isStartingBooking
                                ? 'scheduled_booking'.tr()
                                : 'scheduled_book_for'.tr(
                                    args: [
                                      DeliverySlots.range(request!.scheduledAt),
                                    ],
                                  ))
                          : provider.isFindingDriver ||
                                provider.isStartingBooking
                          ? 'Finding Driver...'
                          : 'Find Driver',
                      isLoading: provider.isStartingBooking,
                      enabled:
                          provider.selectedVehicle != null &&
                          !provider.isRepricing,
                      onPressed:
                          provider.isFindingDriver || provider.isStartingBooking
                          ? () {}
                          : () async {
                              if (estimate == null && nextScreen != null) {
                                AppNavigator.pushRoute(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => nextScreen!,
                                  ),
                                );
                                return;
                              }
                              // The route may have been changed here.
                              final request = provider.request;
                              // The slot may have closed while choosing.
                              final slot = request?.scheduledAt;
                              if (provider.isScheduled &&
                                  slot != null &&
                                  !DeliverySlots.isOpen(slot)) {
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text('v_schedule_lead'.tr()),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                return;
                              }
                              // An earlier booking may still be searching.
                              provider.setStartingBooking(true);
                              final goOn = await confirmSecondBooking(context);
                              provider.setStartingBooking(false);
                              if (!goOn || !context.mounted) return;
                              // P-02: ask Instant / Wait & Save first unless
                              // the customer saved a default.
                              if (await provider.needsPickupModeChoice()) {
                                if (!context.mounted) return;
                                if (!await _choosePickupMode(
                                  context,
                                  provider,
                                )) {
                                  return;
                                }
                              }
                              if (!context.mounted) return;
                              // Wait & Save is quoted again, so it carries the
                              // promo code the customer applied.
                              final flexRequest = request?.withPromoCode(
                                provider.promoCode ?? '',
                              );
                              if (provider.pickupMode ==
                                      PickupMode.waitAndSave &&
                                  provider.flexAvailable &&
                                  flexRequest != null) {
                                provider.setStartingBooking(true);
                                await runFlexBooking(
                                  context,
                                  request: flexRequest,
                                  vehicleClass: provider.selectedVehicle!.id,
                                  vehicleName: provider.selectedVehicle?.name,
                                  files: requestFiles,
                                  senderName: provider.senderName,
                                  senderPhone: provider.senderPhone,
                                  receiverName:
                                      request?.receiverName ?? receiverName,
                                  receiverPhone:
                                      request?.receiverPhone ?? receiverPhone,
                                );
                                provider.setStartingBooking(false);
                                return;
                              }
                              final customerSocket = context
                                  .read<FindingDriverProvider>();
                              customerSocket.prepareBooking(
                                provider.estimate!,
                                vehicleClass: provider.selectedVehicle?.id,
                                vehicleName: provider.selectedVehicle?.name,
                                receiverName:
                                    request?.receiverName ?? receiverName,
                                receiverPhone:
                                    request?.receiverPhone ?? receiverPhone,
                                senderName: provider.senderName,
                                senderPhone: provider.senderPhone,
                                request: request,
                              );
                              provider.setStartingBooking(true);
                              final socketReady = await customerSocket
                                  .connect();
                              if (!context.mounted) return;
                              if (!socketReady) {
                                provider.setStartingBooking(false);
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        customerSocket.socketError ??
                                            'connection_failed'.tr(),
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                return;
                              }
                              final success = await provider.chooseVehicle();
                              provider.setStartingBooking(false);
                              if (success) {
                                customerSocket.setLoadId(provider.loadId);
                                if (context.mounted) {
                                  context
                                      .read<HomeProvider>()
                                      .clearAcceptedDraft();
                                }
                                // Kept so Book Again can repeat it.
                                final booked = request;
                                if (booked != null) {
                                  unawaited(
                                    BookingMemory.remember(
                                      request: booked,
                                      vehicleClass:
                                          provider.selectedVehicle!.id,
                                      loadId: provider.loadId,
                                      receiverName:
                                          request?.receiverName ?? receiverName,
                                      receiverPhone:
                                          request?.receiverPhone ??
                                          receiverPhone,
                                      senderName:
                                          customerSocket.bookingSenderName,
                                      senderPhone:
                                          customerSocket.bookingSenderPhone,
                                      estimate: provider.estimate,
                                    ),
                                  );
                                }
                              }
                              if (!context.mounted) return;
                              if (!success) {
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        provider.findDriverError ??
                                            'Unable to find driver',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                return;
                              }
                              // A scheduled job is not searched for now: say it
                              // is added and show it under My Orders → Upcoming.
                              if (provider.isScheduled && request != null) {
                                customerSocket.cancelSearch();
                                final quote = provider.selectedVehicle?.quote;
                                await _showScheduledJobAdded(
                                  context,
                                  request.scheduledAt,
                                  fare: quote == null
                                      ? null
                                      : FareSummary.fromQuote(quote).payable,
                                  orderReference: provider.orderReference,
                                  loadId: provider.loadId,
                                  pickupAddress: request.pickup.address,
                                  dropAddress: request.drop.address,
                                  distanceKm: request.distanceKm,
                                );
                                return;
                              }
                              AppNavigator.pushRoute(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      nextScreen ?? const FindingDriverScreen(),
                                ),
                              );
                            },
                    ),
                  ],
                ),
              ),
      ),
    ),
  );
}

/// Shows the Booking Scheduled sheet, then returns to the dashboard:
/// View Booking opens the booking's details over My Orders → Upcoming,
/// My Bookings shows that tab, and close goes Home.
Future<void> _showScheduledJobAdded(
  BuildContext context,
  DateTime scheduledAt, {
  double? fare,
  String? orderReference,
  String? loadId,
  String? pickupAddress,
  String? dropAddress,
  double? distanceKm,
}) async {
  final action = await showScheduledJobAddedDialog(
    context,
    scheduledAt,
    fare: fare,
    orderReference: orderReference,
    pickupAddress: pickupAddress,
    dropAddress: dropAddress,
    distanceKm: distanceKm,
  );
  if (!context.mounted) return;
  final dashboard = context.read<DashboardProvider>();
  if (action == ScheduledBookedAction.close) {
    dashboard.updateIndex(0);
  } else {
    dashboard.showUpcomingOrders();
  }
  final navigator = Navigator.of(context);
  final orders = context.read<OrdersProvider>();
  AppNavigator.popToFirst(context);
  if (action == ScheduledBookedAction.viewBooking && loadId != null) {
    // Opened as from My Orders, so Change slot / Cancel are there.
    await orders.loadOrders(refresh: true);
    final order = orders.upcomingOrders
        .where((item) => item.loadId == loadId)
        .firstOrNull;
    if (!navigator.mounted) return;
    if (order != null) return openShipmentOrder(navigator.context, order);
    AppNavigator.pushRoute(
      navigator.context,
      MaterialPageRoute(
        builder: (_) => OrderDetailsScreen(
          orderLabel: orderReference ?? loadId,
          statusLabel: 'upcoming_status_scheduled'.tr(),
          loadId: loadId,
        ),
      ),
    );
  }
}

/// Opens the P-02 Instant / Wait & Save sheet; false when dismissed.
Future<bool> _choosePickupMode(
  BuildContext context,
  VehicleSelectionProvider provider,
) async {
  final vehicle = provider.selectedVehicle;
  // Flex 15 needs 3 successful referrals. The server still decides at
  // booking; this only locks the card when the count is known and short.
  FlexReferralLock? lock;
  try {
    final summary = await ReferralService().loadMine();
    if (summary.successfulKnown && summary.successfulReferrals < 3) {
      lock = (done: summary.successfulReferrals, needed: 3);
    }
  } catch (_) {
    // Unknown: leave the card open and let the server decide.
  }
  if (!context.mounted) return false;
  final choice = await showPickupModeSheet(
    context,
    vehicleImageUrl: vehicle?.imageUrl ?? '',
    initialMode: lock != null && provider.pickupMode == PickupMode.waitAndSave
        ? PickupMode.instant
        : provider.pickupMode,
    initialMakeDefault: provider.defaultPickupMode != null,
    referralLock: lock,
  );
  if (choice == null) return false;
  await provider.setPickupMode(choice.mode, makeDefault: choice.makeDefault);
  return true;
}

/// Saved default (P-02): "Instant" / "Wait & Save" with a Change action.
class _PickupModePill extends StatelessWidget {
  const _PickupModePill({required this.mode, required this.onChange});

  final PickupMode mode;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: vehicleChipColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          mode.labelKey.tr(),
          style: officeText(11, FontWeight.w700, vehicleChipTextColor),
        ),
      ),
      TextButton(
        onPressed: onChange,
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          foregroundColor: colorsecondary,
        ),
        child: Text(
          'pickup_mode_change'.tr(),
          style: officeText(12, FontWeight.w700, colorsecondary),
        ),
      ),
    ],
  );
}

class _EmptyEstimate extends StatelessWidget {
  const _EmptyEstimate();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: MovezoLayout.pageHorizontalPadding,
        vertical: 24,
      ),
      child: Text(
        'vehicle_pricing_unavailable'.tr(),
        textAlign: TextAlign.center,
      ),
    ),
  );
}
