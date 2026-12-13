import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/input_validators.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/app_image_icon.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../routes/app_navigator.dart';
import '../../../services/screens/place_search_screen.dart';
import '../../address/model/recent_address_model.dart';
import '../../address/provider/recent_address_provider.dart';
import '../../pickup_location/screens/FullScreenMapPicker.dart';
import '../provider/finding_driver_provider.dart';
import '../widgets/change_vehicle_sheet.dart' show TripNotice;
import '../widgets/trip_cards.dart';
import '../../../core/widgets/route_point_marker.dart';

/// Change Drop Location (Figma iPhone 17 - 170). Picks the new drop and shows
/// what it costs before anything changes. Pops true once the change is made.
class ChangeDropScreen extends StatefulWidget {
  const ChangeDropScreen({this.currentFare, super.key});

  /// The trip's fare when the booking's own quote is not known (a trip opened
  /// from My Orders), already formatted.
  final String? currentFare;

  @override
  State<ChangeDropScreen> createState() => _ChangeDropScreenState();
}

class _ChangeDropScreenState extends State<ChangeDropScreen> {
  static const _iconTile = Color(0xFFEEF0FF);

  SelectedLocation? _newDrop;
  ({String name, String phone})? _receiver;
  double? _newFare;
  bool _isPricing = false;
  bool _isSaving = false;
  int _previewId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        context.read<RecentAddressProvider>().fetch(
          type: RecentAddressType.drop,
        ),
      );
    });
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );

  Future<void> _search() async {
    final picked = await AppNavigator.pushRoute<SelectedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => PlaceSearchScreen(
          title: 'menu_change_drop'.tr(),
          returnSelection: true,
          purpose: RecentAddressType.drop,
        ),
      ),
    );
    if (picked != null && mounted) _select(picked);
  }

  Future<void> _locateOnMap() async {
    final drop = context.read<FindingDriverProvider>().trackingRoute?.drop;
    final from = _newDrop == null
        ? (drop == null ? null : LatLng(drop.lat, drop.lng))
        : LatLng(_newDrop!.latitude, _newDrop!.longitude);
    final picked = await AppNavigator.pushRoute<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenMapPicker(
          initialLatLng: from ?? const LatLng(23.0225, 72.5714),
          title: 'change_drop_new'.tr(),
          confirmButtonLabel: 'change_drop_confirm'.tr(),
          pinColor: tripDropColor,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _select(
      SelectedLocation(
        address: picked.address,
        latitude: picked.latitude,
        longitude: picked.longitude,
        pincode: picked.pincode,
        city: picked.city,
        state: picked.state,
        country: picked.country,
      ),
    );
  }

  void _selectRecent(RecentAddressModel address) => _select(
    SelectedLocation(
      address: address.address,
      latitude: address.latitude!,
      longitude: address.longitude!,
      pincode: address.pincode,
      city: address.city,
      state: address.state,
      country: address.country,
    ),
  );

  void _select(SelectedLocation place) {
    final booking = context.read<FindingDriverProvider>();
    final route = booking.trackingRoute;
    final drop = route?.drop;
    if (drop != null &&
        InputValidators.isSamePlace(
          drop.lat,
          drop.lng,
          place.latitude,
          place.longitude,
        )) {
      return _say('v_drop_unchanged'.tr());
    }
    // The 1 km minimum is for orders; a shifting move may be next door.
    final pickup = route?.pickup;
    if (booking.shiftingBookingId == null &&
        pickup != null &&
        InputValidators.isDropTooClose(
          pickup.lat,
          pickup.lng,
          place.latitude,
          place.longitude,
        )) {
      return _say('v_drop_too_close'.tr());
    }
    setState(() => _newDrop = place);
    unawaited(_preview());
  }

  void _clear() {
    _previewId++;
    setState(() {
      _newDrop = null;
      _newFare = null;
      _isPricing = false;
    });
  }

  Future<void> _preview() async {
    final place = _newDrop;
    if (place == null) return;
    final id = ++_previewId;
    setState(() {
      _newFare = null;
      _isPricing = true;
    });
    final fare = await context.read<FindingDriverProvider>().previewDropFare(
      address: place.address,
      latitude: place.latitude,
      longitude: place.longitude,
      pin: place.pincode,
    );
    if (!mounted || id != _previewId) return;
    setState(() {
      _newFare = fare;
      _isPricing = false;
    });
  }

  Future<void> _editReceiver(FindingDriverProvider booking) async {
    final edited =
        await showMovezoModalBottomSheet<({String name, String phone})>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _ReceiverSheet(
            name: _receiver?.name ?? booking.bookingReceiverName ?? '',
            phone: _receiver?.phone ?? booking.bookingReceiverPhone ?? '',
          ),
        );
    if (edited != null && mounted) setState(() => _receiver = edited);
  }

  Future<void> _confirm() async {
    final place = _newDrop;
    if (place == null || _isSaving) return;
    final booking = context.read<FindingDriverProvider>();
    setState(() => _isSaving = true);
    // A trip already under way changes through its own endpoint, which
    // re-prices on the server and adds the change charge.
    final midTrip = booking.canChangeDestination;
    final ok = midTrip
        ? await booking.changeDestination(
            address: place.address,
            latitude: place.latitude,
            longitude: place.longitude,
          )
        : await booking.changeDropLocation(
            address: place.address,
            latitude: place.latitude,
            longitude: place.longitude,
            pin: place.pincode,
            city: place.city,
            receiverName: _receiver?.name,
            receiverPhone: _receiver?.phone,
          );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!ok) {
      final error = booking.bookingActionError;
      return _say(
        error == null
            ? 'booking_action_failed'.tr()
            : const {
                'booking_not_ready',
                'reprice_failed',
                'destination_change_unavailable',
                FindingDriverProvider.locationLockedErrorKey,
              }.contains(error)
            ? error.tr()
            : error,
      );
    }
    final fare = midTrip
        ? (booking.lastDestinationChange?['fareAmount'] as num?)
        : null;
    _say(
      fare == null
          ? 'drop_location_updated'.tr()
          : 'destination_updated'.tr(
              namedArgs: {
                'fare': fare.toStringAsFixed(
                  fare == fare.roundToDouble() ? 0 : 2,
                ),
              },
            ),
    );
    Navigator.pop(context, true);
  }

  String? _currentFare(FindingDriverProvider booking) {
    for (final quote in booking.estimate?.vehicles ?? const []) {
      if (quote.vehicleClass == booking.bookingVehicleClass) {
        return tripMoney(quote.total);
      }
    }
    return widget.currentFare;
  }

  @override
  Widget build(BuildContext context) {
    final booking = context.watch<FindingDriverProvider>();
    final currentFare = _currentFare(booking);
    final newFare = _newFare == null ? null : tripMoney(_newFare!);
    const gap = SizedBox(height: 12);
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: const CommonAppBar(title: 'change_drop_heading'),
      bottomNavigationBar: TripBottomBar(
        child: TripGradientButton(
          key: const ValueKey('change-drop-confirm'),
          label: [
            'change_drop_confirm'.tr(),
            ?newFare,
          ].join(' • ').localizeDigits(context),
          isBusy: _isSaving,
          onPressed: _newDrop == null || _isPricing ? null : _confirm,
        ),
      ),
      body: ListView(
        key: const ValueKey('change-drop-screen'),
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          6,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        children: [
          _routeCard(booking),
          if (booking.shiftingBookingId == null) ...[
            gap,
            _receiverCard(booking),
          ],
          ..._recentAddresses(gap),
          if (currentFare != null) ...[gap, _fareCard(currentFare, newFare)],
        ],
      ),
    );
  }

  Widget _routeCard(FindingDriverProvider booking) {
    final route = booking.trackingRoute;
    return TripCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (route != null) ...[
            TripPlace(
              address: route.pickup.address,
              color: RoutePointMarker.pickupColor,
              first: true,
              badge: const Icon(
                Icons.lock_outline,
                size: 13,
                color: Color(0xFF1648FF),
              ),
              connected: true,
            ),
            TripPlace(
              address: route.drop.address,
              color: tripDropColor,
              badge: _Tag(
                label: 'change_current'.tr(),
                color: colorsecondary,
                background: const Color(0xFFE9ECFF),
              ),
            ),
            const SizedBox(height: 12),
          ],
          InkWell(
            key: const ValueKey('change-drop-search'),
            onTap: _isSaving ? null : _search,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.fromLTRB(12, 5, 8, 5),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFEDEDED)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'change_drop_new'.tr(),
                          style: tripText(
                            9.5,
                            weight: FontWeight.w400,
                            color: tripMutedColor,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          _newDrop?.address ?? 'change_drop_hint'.tr(),
                          key: const ValueKey('change-drop-new-address'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tripText(
                            12.5,
                            weight: FontWeight.w700,
                            color: _newDrop == null
                                ? const Color(0xFF9E9E9E)
                                : tripTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_newDrop == null)
                    const Icon(Icons.search, size: 18, color: tripMutedColor)
                  else
                    TripSquareButton(
                      key: const ValueKey('change-drop-clear'),
                      size: 32,
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).deleteButtonTooltip,
                      onTap: _isSaving ? null : _clear,
                      child: const Icon(
                        Icons.close,
                        size: 15,
                        color: tripTextColor,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          InkWell(
            key: const ValueKey('change-drop-map'),
            onTap: _isSaving ? null : _locateOnMap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppImageIcon(
                    CommonImages.map_Point,
                    size: 15,
                    tint: false,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'change_drop_map'.tr(),
                      style: tripText(
                        11,
                        weight: FontWeight.w700,
                        color: const Color(0xFF262AC1),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _receiverCard(FindingDriverProvider booking) {
    final name = _receiver?.name ?? booking.bookingReceiverName;
    final phone = _receiver?.phone ?? booking.bookingReceiverPhone;
    return TripCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'change_drop_receiver'.tr(),
            style: tripText(13, weight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const _IconTile(asset: CommonImages.user),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name ?? 'order_details_unavailable'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tripText(12.5, weight: FontWeight.w700),
                    ),
                    if (phone != null)
                      Text(
                        phone.localizeDigits(context),
                        style: tripText(10.5, color: const Color(0xFF75787E)),
                      ),
                  ],
                ),
              ),
              // The server takes a new receiver only with a booking that is
              // still searching; a running trip keeps its own.
              if (booking.isSearching)
                TripSquareButton(
                  key: const ValueKey('change-drop-edit-receiver'),
                  tooltip: 'change_drop_receiver'.tr(),
                  onTap: _isSaving ? null : () => _editReceiver(booking),
                  child: const Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: tripMutedColor,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _recentAddresses(Widget gap) {
    final addresses = [
      for (final address in context.watch<RecentAddressProvider>().addresses)
        if (address.latitude != null &&
            address.longitude != null &&
            address.address.trim().isNotEmpty)
          address,
    ].take(3).toList();
    if (addresses.isEmpty) return const [];
    return [
      gap,
      TripCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'recent_addresses'.tr(),
              style: tripText(13, weight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            for (final (index, address) in addresses.indexed) ...[
              if (index > 0) const Divider(height: 1, color: Color(0xFFF1F1F1)),
              InkWell(
                key: ValueKey('change-drop-recent-$index'),
                onTap: _isSaving ? null : () => _selectRecent(address),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    children: [
                      const _IconTile(asset: CommonImages.map_Point),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              splitPlace(address.address).$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tripText(12.5, weight: FontWeight.w700),
                            ),
                            Text(
                              splitPlace(address.address).$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tripText(
                                10.5,
                                color: const Color(0xFF75787E),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _Tag(
                        label: 'change_drop_select'.tr(),
                        color: tripMutedColor,
                        background: const Color(0xFFEEEEEE),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _fareCard(String currentFare, String? newFare) => TripCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.calculate_outlined,
              size: 18,
              color: tripTextColor,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'change_drop_fare_title'.tr(),
                style: tripText(13, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        TripNotice(
          icon: Icons.warning_amber_rounded,
          text: 'change_drop_notice'.tr(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _fareColumn(
                'change_drop_fare_current'.tr(),
                currentFare,
                tripTextColor,
                CrossAxisAlignment.start,
              ),
            ),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 20,
              color: Color(0xFF75787E),
            ),
            Expanded(
              child: _isPricing
                  ? const Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : _fareColumn(
                      'change_drop_fare_new'.tr(),
                      newFare ?? '—',
                      const Color(0xFF1648FF),
                      CrossAxisAlignment.end,
                    ),
            ),
          ],
        ),
        // The server prices the change of a running trip when it is made.
        if (_newDrop != null && !_isPricing && newFare == null) ...[
          const SizedBox(height: 8),
          Text(
            'change_drop_fare_later'.tr(),
            style: tripText(10.5, color: tripMutedColor),
          ),
        ],
      ],
    ),
  );

  Widget _fareColumn(
    String label,
    String value,
    Color color,
    CrossAxisAlignment alignment,
  ) => Column(
    crossAxisAlignment: alignment,
    children: [
      Text(label, style: tripText(10, color: const Color(0xFF75787E))),
      Text(
        value.localizeDigits(context),
        style: tripText(14.5, weight: FontWeight.w700, color: color),
      ),
    ],
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) => Container(
    width: 31,
    height: 31,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: _ChangeDropScreenState._iconTile,
      borderRadius: BorderRadius.circular(5),
    ),
    child: AppImageIcon(asset, size: 18, color: const Color(0xFF262AC1)),
  );
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(3),
    ),
    child: Text(
      label,
      style: tripText(9.5, weight: FontWeight.w700, color: color),
    ),
  );
}

/// Name and mobile of the person at the new drop.
class _ReceiverSheet extends StatefulWidget {
  const _ReceiverSheet({required this.name, required this.phone});

  final String name;
  final String phone;

  @override
  State<_ReceiverSheet> createState() => _ReceiverSheetState();
}

class _ReceiverSheetState extends State<_ReceiverSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  late final _phone = TextEditingController(
    text: () {
      final digits = widget.phone.replaceAll(RegExp(r'\D'), '');
      return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
    }(),
  );

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    counterText: '',
    isDense: true,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        MovezoLayout.pageHorizontalPadding,
        22,
        MovezoLayout.pageHorizontalPadding,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'change_drop_receiver'.tr(),
                style: tripText(16, weight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('change-receiver-name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: _decoration('change_receiver_name'.tr()),
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? 'change_receiver_name_error'.tr()
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('change-receiver-phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: _decoration('change_receiver_phone'.tr()),
                validator: (value) => InputValidators.isValidIndianMobile(value)
                    ? null
                    : 'change_receiver_phone_error'.tr(),
              ),
              const SizedBox(height: 18),
              TripGradientButton(
                key: const ValueKey('change-receiver-save'),
                label: 'change_receiver_save'.tr(),
                onPressed: () {
                  if (!_form.currentState!.validate()) return;
                  Navigator.pop(context, (
                    name: _name.text.trim(),
                    phone: _phone.text.trim(),
                  ));
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
