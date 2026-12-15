import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utlis/delivery_slot.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../routes/app_navigator.dart';
import '../../finding_driver/widgets/trip_cards.dart';
import '../../finding_driver/widgets/trip_details_sheet.dart';
import '../../home/model/booking_route.dart';
import '../../home/screens/add_stops_screen.dart';
import '../../home/screens/route_place_screen.dart';
import '../../home/widgets/route_place_sheet.dart';
import '../../order/widgets/order_card_parts.dart';
import '../provider/vehicle_selection_provider.dart';

/// The trip on Vehicle Selection (Figma iPhone 17 - 51): pickup, stops and
/// drop, each with a pencil, the distance, and Add Stops / Swap / View
/// Details. Every change is priced again by the server.
class RouteEditCard extends StatelessWidget {
  const RouteEditCard({this.onChanged, super.key});

  final void Function(VehicleSelectionProvider)? onChanged;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleSelectionProvider>();
    final estimate = provider.estimate;
    if (estimate == null) return const SizedBox.shrink();
    final request = provider.request;
    final route = estimate.route;
    final canEdit = request != null && !provider.isRepricing;
    final places = request == null
        ? [
            route.pickup.address,
            for (final stop in route.stops) stop.address,
            route.drop.address,
          ]
        : [
            request.pickup.address,
            for (final stop in request.stops)
              RoutePlace.joinParts([stop.floor, stop.address]),
            request.drop.address,
          ];
    final schedule = route.scheduledAt;

    return TripCard(
      key: const ValueKey('vehicle-route-card'),
      padding: const EdgeInsets.fromLTRB(13, 13, 14, 4),
      child: Column(
        children: [
          TripRoute(
            addressMaxLines: 1,
            points: [
              for (final (index, address) in places.indexed)
                if (index == 0)
                  TripPoint(
                    kind: TripPointKind.pickup,
                    address: address,
                    editKey: const ValueKey('vehicle-edit-pickup'),
                    editTooltip: 'menu_change_pickup'.tr(),
                    onEdit: canEdit ? () => _edit(context, 0) : null,
                  )
                else if (index == places.length - 1)
                  TripPoint(
                    kind: TripPointKind.drop,
                    address: address,
                    editKey: const ValueKey('vehicle-edit-drop'),
                    editTooltip: 'menu_change_drop'.tr(),
                    onEdit: canEdit
                        ? () => _edit(context, places.length - 1)
                        : null,
                  )
                else
                  TripPoint(
                    kind: TripPointKind.stop,
                    label: '${'stop'.tr()} $index',
                    address: address,
                    editKey: ValueKey('vehicle-edit-stop-$index'),
                    editTooltip: '${'stop'.tr()} $index',
                    onEdit: canEdit ? () => _edit(context, index) : null,
                    onRemove: canEdit
                        ? () => _removeStop(context, index - 1)
                        : null,
                  ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 10, bottom: 8),
            child: Divider(height: 1, color: Color(0xFFEDEDED)),
          ),
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: '${'label_est_distance'.tr()}  ',
                    style: tripText(10.5, color: tripMutedColor),
                    children: [
                      TextSpan(
                        text: '${_km(route.estimatedDistanceKm)} KM'
                            .localizeDigits(context),
                        style: tripText(12, weight: FontWeight.w700),
                      ),
                    ],
                  ),
                  key: const ValueKey('vehicle-route-distance'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (schedule != null) ...[
                const SizedBox(width: 8),
                Text(
                  _when(schedule).localizeDigits(context),
                  style: tripText(10.5, color: tripMutedColor),
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          // Shrinks together on narrow phones and in longer languages.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (request != null) ...[
                  TripLinkButton(
                    key: const ValueKey('vehicle-add-stop'),
                    icon: Icons.add_circle_outline,
                    label: 'trip_add_stops'.tr(),
                    onTap: () {
                      if (canEdit) _addStop(context);
                    },
                  ),
                  const _LinkDivider(),
                  TripLinkButton(
                    key: const ValueKey('vehicle-swap-route'),
                    icon: Icons.swap_vert_rounded,
                    label: 'trip_swap'.tr(),
                    onTap: () {
                      if (canEdit) _swap(context);
                    },
                  ),
                  const _LinkDivider(),
                ],
                TripLinkButton(
                  key: const ValueKey('vehicle-view-details'),
                  icon: Icons.format_list_bulleted_rounded,
                  label: 'view_details'.tr(),
                  onTap: () => _showDetails(context, places),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _km(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);

  static String _when(DateTime time) {
    final local = time.toLocal();
    final date = DateUtils.isSameDay(local, DateTime.now())
        ? 'order_today'.tr()
        : DateFormat('dd MMM', 'en').format(local);
    final clock = DeliverySlots.isSlotStart(local)
        ? DeliverySlots.range(local)
        : DateFormat('hh:mm a', 'en').format(local);
    return '$date • $clock';
  }

  void _showDetails(BuildContext context, List<String> places) {
    final provider = context.read<VehicleSelectionProvider>();
    final request = provider.request;
    final self = _self(context);
    showTripDetailsSheet(
      context,
      vehicleClass: provider.selectedVehicleId,
      points: [
        for (final (index, address) in places.indexed)
          if (index == 0)
            TripPoint(
              kind: TripPointKind.pickup,
              contact:
                  tripContact(provider.senderName, provider.senderPhone) ??
                  tripContact(self?.$1, self?.$2),
              address: address,
            )
          else if (index == places.length - 1)
            TripPoint(
              kind: TripPointKind.drop,
              contact: tripContact(
                request?.receiverName,
                request?.receiverPhone,
              ),
              address: address,
            )
          else
            TripPoint(
              kind: TripPointKind.stop,
              label: '${'stop'.tr()} $index',
              contact: tripContact(
                request?.stops[index - 1].receiverName,
                request?.stops[index - 1].receiverPhone,
              ),
              address: address,
            ),
      ],
    );
  }

  /// The signed-in customer, the sender unless another one was entered.
  static (String, String)? _self(BuildContext context) {
    final profile = orderProfileOf(context);
    return profile == null || profile.localMobileNumber.isEmpty
        ? null
        : (profile.fullName, profile.localMobileNumber);
  }

  /// The priced route with everybody on it.
  static BookingRoute _routeOf(BuildContext context) {
    final provider = context.read<VehicleSelectionProvider>();
    final request = provider.request!;
    final self = _self(context);
    final hasSender = provider.senderPhone.isNotEmpty;
    return BookingRoute(
      pickup: RoutePlace.fromPoint(
        request.pickup,
        name: hasSender ? provider.senderName : self?.$1,
        phone: hasSender ? provider.senderPhone : self?.$2,
      ),
      stops: [for (final stop in request.stops) RoutePlace.fromPoint(stop)],
      drop: RoutePlace.fromPoint(
        request.drop,
        name: request.receiverName,
        phone: request.receiverPhone,
      ),
    );
  }

  /// The pencil of one place: the Pick-Up / Drop Location screen, or the
  /// stop sheet, as on Add Stop.
  Future<void> _edit(BuildContext context, int index) async {
    final route = _routeOf(context);
    final kind = index == 0
        ? RoutePlaceKind.pickup
        : index == route.places.length - 1
        ? RoutePlaceKind.drop
        : RoutePlaceKind.stop;
    final place = kind == RoutePlaceKind.stop
        ? await showRoutePlaceSheet(
            context,
            place: route.places[index],
            kind: kind,
            title: 'route_stop_n'.tr(args: ['$index']),
          )
        : await editRoutePlace(context, place: route.places[index], kind: kind);
    if (place == null || !context.mounted) return;
    await _apply(context, route.replace(index, place));
  }

  Future<void> _removeStop(BuildContext context, int index) {
    final route = _routeOf(context);
    return _apply(
      context,
      BookingRoute(
        pickup: route.pickup,
        stops: [...route.stops]..removeAt(index),
        drop: route.drop,
      ),
    );
  }

  Future<void> _addStop(BuildContext context) async {
    final goods = context.read<VehicleSelectionProvider>().request!.goodsType;
    final route = await AppNavigator.pushRoute<BookingRoute>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AddStopsScreen(initial: _routeOf(context), goodsType: goods),
      ),
    );
    if (route != null && context.mounted) await _apply(context, route);
  }

  Future<void> _swap(BuildContext context) async {
    final provider = context.read<VehicleSelectionProvider>();
    final done = await provider.swapRoute(self: _self(context));
    if (context.mounted) _finish(context, provider, done);
  }

  /// Checks the changed route as Home does, then has it priced.
  Future<void> _apply(BuildContext context, BookingRoute route) async {
    final error = route.errorKey;
    if (error != null) return _say(context, error.tr());
    final provider = context.read<VehicleSelectionProvider>();
    (String, String)? contact(RoutePlace place) =>
        place.phone.isEmpty ? null : (place.name, place.phone);
    final done = await provider.changeRoute(
      pickup: route.pickup.toPoint(),
      drop: route.drop.toPoint(),
      stops: [for (final stop in route.stops) stop.toStopPoint()],
      sender: contact(route.pickup),
      receiver: contact(route.drop),
    );
    if (context.mounted) _finish(context, provider, done);
  }

  void _finish(
    BuildContext context,
    VehicleSelectionProvider provider,
    bool done,
  ) {
    if (done) onChanged?.call(provider);
    _say(
      context,
      done
          ? 'trip_fare_updated'.tr()
          : provider.routeError ?? 'reprice_failed'.tr(),
    );
  }

  static void _say(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
        );
}

class _LinkDivider extends StatelessWidget {
  const _LinkDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1.5,
    height: 16,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: const Color(0xFFD0D0D0),
  );
}
