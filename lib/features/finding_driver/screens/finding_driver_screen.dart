import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/delivery_slot.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_options_menu.dart';
import '../../../routes/app_navigator.dart';
import '../../dashboard/navigation/dashboard_navigation.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../livetracking/screens/live_tracking_screen.dart';
import '../../order/provider/orders_provider.dart';
import '../../profile/provider/profile_provider.dart';
import '../provider/finding_driver_provider.dart';
import '../widgets/booking_menu_actions.dart';
import '../widgets/change_vehicle_sheet.dart';
import '../widgets/fare_summary_sheet.dart';
import '../widgets/search_map.dart';
import '../widgets/shipment_help_sheet.dart';
import '../widgets/trip_cards.dart';
import '../widgets/trip_details_sheet.dart';

/// Finding Driver (Figma iPhone 17 - 171): the search on a map of the pickup
/// area, the route, the fare, support and Cancel Trip. Becomes Live Tracking
/// as soon as a driver accepts.
class FindingDriverScreen extends StatefulWidget {
  const FindingDriverScreen({this.nextScreen, super.key});

  final Widget? nextScreen;

  @override
  State<FindingDriverScreen> createState() => _FindingDriverScreenState();
}

class _FindingDriverScreenState extends State<FindingDriverScreen>
    with WidgetsBindingObserver {
  /// How often the booking is re-read, for an acceptance the socket missed.
  static const _checkInterval = Duration(seconds: 10);

  FindingDriverProvider? _socketProvider;
  bool _navigated = false;
  Timer? _checkTimer;
  bool _isChecking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<FindingDriverProvider>();
      _socketProvider = provider;
      provider.markSearchStarted();
      provider.addListener(_handleSocketState);
      unawaited(provider.connect());
      _handleSocketState();
      _checkTimer = Timer.periodic(
        _checkInterval,
        (_) => unawaited(_checkBooking()),
      );
      unawaited(_checkBooking());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _checkTimer?.cancel();
    _socketProvider?.removeListener(_handleSocketState);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // A driver may have accepted while the app was away.
    unawaited(_socketProvider?.connect());
    unawaited(_checkBooking());
  }

  /// Re-reads the booking. Once the server says it is no longer searching,
  /// the trip a driver accepted is opened even if its socket event was lost.
  Future<void> _checkBooking() async {
    final provider = _socketProvider;
    final loadId = provider?.loadId;
    if (provider == null ||
        loadId == null ||
        _isChecking ||
        _navigated ||
        !provider.isSearching ||
        provider.isCancelling ||
        provider.shiftingBookingId != null) {
      return;
    }
    _isChecking = true;
    try {
      final load = await provider.fetchLoadDetails();
      final status = '${load?['status'] ?? ''}'.trim().toLowerCase();
      if (!mounted ||
          _navigated ||
          load == null ||
          provider.loadId != loadId ||
          !provider.isSearching ||
          status.isEmpty ||
          const ['search', 'cancel', 'expire', 'draft'].any(status.contains)) {
        return;
      }
      final orders = context.read<OrdersProvider>();
      await orders.loadOrders(refresh: true);
      if (!mounted || provider.loadId != loadId) return;
      final trip = orders.tripForLoad(loadId);
      if (trip != null && trip.hasDriver) _openTracking(order: trip);
    } finally {
      _isChecking = false;
    }
  }

  bool _toldCancelled = false;

  /// True from tapping Search again until the new search is placed, so the
  /// countdown card (and a fresh 3-minute timer) show at once instead of the
  /// card vanishing while the old load is cancelled and a new one booked.
  bool _searchingAgain = false;
  DateTime? _searchAgainStartedAt;

  bool _toldExpired = false;

  /// No driver accepted in time: the server's message, then Home with the
  /// booking list refreshed.
  Future<void> _showSearchExpired(String message) async {
    if (!mounted) return;
    unawaited(context.read<OrdersProvider>().loadOrders(refresh: true));
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('finding-driver-search-expired'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(MaterialLocalizations.of(dialogContext).okButtonLabel),
          ),
        ],
      ),
    );
    if (mounted) DashboardNavigation.returnToHome(context);
  }

  void _handleSocketState() {
    final socket = _socketProvider;
    final stage = socket?.bookingStage;
    final expired = socket?.searchExpiredMessage;
    if (expired != null) {
      if (_toldExpired || _navigated) return;
      _toldExpired = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_showSearchExpired(expired)),
      );
      return;
    }
    // Cancelled by Movezo or a driver while searching.
    if (stage == CustomerBookingStage.cancelled &&
        !_toldCancelled &&
        !_navigated &&
        !socket!.isCancelling &&
        !socket.cancelledByCustomer) {
      _toldCancelled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(showBookingCancelledByOther(context));
      });
      return;
    }
    if (stage != CustomerBookingStage.assigned &&
        stage != CustomerBookingStage.inTransit &&
        stage != CustomerBookingStage.delivered) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTracking());
  }

  void _openTracking({ShipmentOrder? order}) {
    if (!mounted || _navigated) return;
    _navigated = true;
    final target = widget.nextScreen ?? LiveTrackingScreen(order: order);
    AppNavigator.pushReplacementRoute(
      context,
      MaterialPageRoute(builder: (_) => target),
    );
  }

  /// The selected vehicle's quote from the retained estimate.
  VehicleQuote? _quote(FindingDriverProvider provider) {
    final quotes = provider.estimate?.vehicles ?? const <VehicleQuote>[];
    for (final quote in quotes) {
      if (quote.vehicleClass == provider.bookingVehicleClass) return quote;
    }
    return quotes.length == 1 ? quotes.first : null;
  }

  /// Pickup → stops → drop with the contacts kept for this booking. When
  /// [editable], pickup and drop have a pencil while nobody has accepted.
  List<TripPoint> _points(
    FindingDriverProvider provider,
    PricingRoute route, {
    bool editable = false,
  }) {
    final stops = provider.bookingStops;
    final canEdit = editable && provider.isSearching;
    final profile = context.read<ProfileProvider?>();
    return [
      TripPoint(
        kind: TripPointKind.pickup,
        contact:
            tripContact(
              provider.bookingSenderName,
              provider.bookingSenderPhone,
            ) ??
            tripContact(profile?.fullName, profile?.phone),
        address: route.pickup.address,
        onEdit: canEdit && provider.canChangePickup
            ? () => unawaited(changePickupFromMenu(context))
            : null,
        editKey: const ValueKey('finding-driver-edit-pickup'),
        editTooltip: 'menu_change_pickup'.tr(),
      ),
      for (final (index, stop) in route.stops.indexed)
        TripPoint(
          kind: TripPointKind.stop,
          label: '${'stop'.tr()} ${index + 1}',
          contact: index < stops.length
              ? tripContact(
                  stops[index].receiverName,
                  stops[index].receiverPhone,
                )
              : null,
          address: stop.address,
        ),
      TripPoint(
        kind: TripPointKind.drop,
        contact: tripContact(
          provider.bookingReceiverName,
          provider.bookingReceiverPhone,
        ),
        address: route.drop.address,
        onEdit: canEdit && provider.canChangeDrop
            ? () => unawaited(changeDropFromMenu(context))
            : null,
        editKey: const ValueKey('finding-driver-edit-drop'),
        editTooltip: 'menu_change_drop'.tr(),
      ),
    ];
  }

  /// Only Change Vehicle: the places have their pencils, and cancel and
  /// support are on the screen itself.
  List<MovezoMenuItem> _menuItems(FindingDriverProvider provider) => [
    if (provider.canChangeVehicle)
      MovezoMenuItem(
        key: const ValueKey('finding-driver-menu-change-vehicle'),
        label: 'menu_change_vehicle'.tr(),
        onTap: () => unawaited(_changeVehicle(provider)),
      ),
  ];

  Future<void> _changeVehicle(FindingDriverProvider provider) async {
    final changed = await showChangeVehicleSheet(context);
    if (!mounted) return;
    if (changed) _say('change_vehicle_done'.tr());
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );

  /// True once the current 3-minute window has passed with no driver.
  bool _windowEnded(FindingDriverProvider provider) {
    final startedAt = provider.searchStartedAt;
    return startedAt != null &&
        DateTime.now().difference(startedAt) >=
            FindingDriverProvider.driverAcceptWindow;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<FindingDriverProvider>(
      builder: (context, provider, child) {
        final route = provider.trackingRoute;
        final quote = _quote(provider);
        final searching = provider.isSearching || _searchingAgain;
        final windowEnded =
            searching && !_searchingAgain && _windowEnded(provider);
        // Searched again: the trip can no longer be cancelled from here.
        final canCancel = !provider.searchedAgain;
        return PopScope(
          key: const ValueKey('finding-driver-back-handler'),
          // The search goes on at Home; My Orders › Track Order returns here.
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) DashboardNavigation.returnToHome(context);
          },
          child: Scaffold(
            backgroundColor: colorbackground,
            appBar: CommonAppBar(
              title: provider.isSearchingForAnotherDriver
                  ? 'finding_another_title'
                  : 'finding_driver_title',
              subtitle: 'finding_driver_locating',
              subtitleMaxLines: 2,
              onBack: () => DashboardNavigation.returnToHome(context),
              actionWidget: provider.canChangeVehicle
                  ? MovezoMoreButton(
                      key: const ValueKey('finding-driver-menu'),
                      items: () => _menuItems(provider),
                    )
                  : null,
            ),
            bottomNavigationBar: canCancel
                ? TripBottomBar(
                    child: TripGradientButton(
                      key: const ValueKey('finding-driver-cancel'),
                      label: 'cancel_trip'.tr(),
                      onPressed: () =>
                          cancelBookingFromMenu(context, searching: true),
                    ),
                  )
                : null,
            body: ListView(
              padding: const EdgeInsets.fromLTRB(
                MovezoLayout.pageHorizontalPadding,
                6,
                MovezoLayout.pageHorizontalPadding,
                24,
              ),
              children: [
                SearchMap(
                  pickup: route == null
                      ? null
                      : LatLng(route.pickup.lat, route.pickup.lng),
                  vehicleClass: provider.bookingVehicleClass,
                  showRadar: searching,
                  overlay: searching
                      ? SearchingDriverCard(
                          startedAt: _searchingAgain
                              ? _searchAgainStartedAt
                              : provider.searchStartedAt,
                          window: FindingDriverProvider.driverAcceptWindow,
                          label: provider.isSearchingForAnotherDriver
                              ? 'searching_another_driver'.tr()
                              : null,
                          onWindowEnd: () {
                            if (!mounted || _searchingAgain) return;
                            if (provider.searchRoundsExhausted) {
                              unawaited(_autoCancelNoDriver(provider));
                            }
                            setState(() {});
                          },
                        )
                      : null,
                ),
                if (provider.isSearchingForAnotherDriver) ...[
                  const SizedBox(height: 12),
                  const _PartnerCancelledNotice(),
                ],
                if (windowEnded && provider.canSearchAgain) ...[
                  const SizedBox(height: 12),
                  _SearchAgainCard(onSearchAgain: () => _searchAgain(provider)),
                ],
                if (route?.scheduledAt case final slot?
                    when DeliverySlots.isSlotStart(slot)) ...[
                  const SizedBox(height: 12),
                  _PickupSlotCard(slot: slot),
                ],
                if (route != null) ...[
                  const SizedBox(height: 12),
                  TripCard(
                    key: const ValueKey('finding-driver-route'),
                    padding: const EdgeInsets.fromLTRB(13, 16, 13, 8),
                    child: Column(
                      children: [
                        TripRoute(
                          points: _points(provider, route, editable: true),
                          addressKey: const ValueKey(
                            'finding-driver-route-address',
                          ),
                        ),
                        const SizedBox(height: 6),
                        TripLinkButton(
                          key: const ValueKey('finding-driver-view-details'),
                          icon: Icons.format_list_bulleted_rounded,
                          label: 'view_details'.tr(),
                          onTap: () => showTripDetailsSheet(
                            context,
                            vehicleClass: provider.bookingVehicleClass,
                            points: _points(provider, route),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (quote != null) ...[
                  const SizedBox(height: 12),
                  TripPaymentCard(
                    key: const ValueKey('finding-driver-payment'),
                    fare: tripMoney(quote.total),
                    fareKey: const ValueKey('finding-driver-fare'),
                    breakupKey: const ValueKey('finding-driver-view-breakup'),
                    onViewBreakup: () => showFareSummarySheet(context, quote),
                  ),
                ],
                const SizedBox(height: 12),
                TripSupportCard(
                  linkKey: const ValueKey('finding-driver-contact-support'),
                  onTap: () => showShipmentHelpSheet(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _autoCancelling = false;

  /// After the last allowed search window ends with no driver, cancels the
  /// trip and tells the customer that no driver accepted.
  Future<void> _autoCancelNoDriver(FindingDriverProvider provider) async {
    if (_autoCancelling || _toldCancelled || _navigated) return;
    _autoCancelling = true;
    final ok = await provider.cancelBooking(
      reason: 'Driver not accepting',
      retrying: true,
    );
    if (!mounted) return;
    if (!ok) {
      _autoCancelling = false;
      return;
    }
    _toldCancelled = true;
    unawaited(showBookingCancelledByOther(context, noDriver: true));
  }

  /// Search again: the server searches once more for the same booking (no
  /// cancel) and the 3-minute countdown restarts.
  Future<void> _searchAgain(FindingDriverProvider provider) async {
    if (_searchingAgain) return;
    setState(() {
      _searchingAgain = true;
      _searchAgainStartedAt = DateTime.now();
    });
    final ok = await provider.searchAgain();
    if (!mounted) return;
    setState(() => _searchingAgain = false);
    if (ok) return;
    final error = provider.bookingActionError;
    _say(
      error == null
          ? 'booking_action_failed'.tr()
          : const {
              'booking_not_ready',
              'search_again_closed',
              'reprice_failed',
              'cancel_not_allowed_after_arrival',
              'cancel_not_allowed_after_search_again',
              FindingDriverProvider.locationLockedErrorKey,
            }.contains(error)
          ? error.tr()
          : error,
    );
  }
}

/// "Your driver cancelled": the booking is still active and is offered to
/// other drivers.
class _PartnerCancelledNotice extends StatelessWidget {
  const _PartnerCancelledNotice();

  @override
  Widget build(BuildContext context) => TripCard(
    key: const ValueKey('finding-driver-partner-cancelled'),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 18, color: Color(0xFFD97706)),
        const SizedBox(width: 8),
        Expanded(
          child: Text('partner_cancelled_notice'.tr(), style: tripText(12.5)),
        ),
      ],
    ),
  );
}

/// Nobody accepted within the window: keep waiting, or search again.
class _SearchAgainCard extends StatelessWidget {
  const _SearchAgainCard({required this.onSearchAgain});

  final VoidCallback onSearchAgain;

  @override
  Widget build(BuildContext context) => TripCard(
    key: const ValueKey('finding-driver-window-ended'),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'search_no_driver_hint'.tr(),
            style: tripText(12, color: tripMutedColor),
          ),
        ),
        const SizedBox(width: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 130),
          child: TripOutlinedButton(
            key: const ValueKey('finding-driver-search-again'),
            height: 38,
            label: 'search_again'.tr(),
            onPressed: onSearchAgain,
          ),
        ),
      ],
    ),
  );
}

/// The 2-hour pickup slot of a scheduled booking.
class _PickupSlotCard extends StatelessWidget {
  const _PickupSlotCard({required this.slot});

  final DateTime slot;

  @override
  Widget build(BuildContext context) => TripCard(
    key: const ValueKey('finding-driver-pickup-slot'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'schedule_slot_card'.tr(),
          style: tripText(11, color: tripMutedColor),
        ),
        const SizedBox(height: 2),
        Text(
          DeliverySlots.describe(slot).localizeDigits(context),
          style: tripText(14, weight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'schedule_slot_card_hint'.tr(),
          style: tripText(11, color: tripMutedColor),
        ),
      ],
    ),
  );
}
