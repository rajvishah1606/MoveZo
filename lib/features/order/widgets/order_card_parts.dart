import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/utils/image_url_resolver.dart';
import '../../../core/utils/vehicle_asset.dart';
import '../../../core/utlis/eta_format.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/app_image_icon.dart';
import '../../../core/widgets/movezo_dashed_line.dart';
import '../../../core/widgets/route_point_marker.dart';
import '../../../routes/app_navigator.dart';
import '../../chat/screens/customer_trip_chat_screen.dart';
import '../../livetracking/model/driver_phone.dart';
import '../../livetracking/model/trip_stop.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/trip_fare.dart';
import '../provider/orders_provider.dart';
import '../../../core/utlis/delivery_slot.dart';

/// Shared building blocks of the My Orders / Home order rows (design
/// "My Orders", 2026-11-21): the driver header, status pill, route, call and
/// chat buttons, progress track and four-step tracker.

const Color _titleColor = Color(0xFF1F1F1F);
const Color _mutedColor = Color(0xFF8A8A8A);
const Color _trackColor = Color(0xFFE2E8F0);

/// Card frame used when a row stands alone (Home Active Orders). Inside the
/// My Orders panel rows are unframed and separated by dividers.
class OrderCardFrame extends StatelessWidget {
  const OrderCardFrame({
    super.key,
    required this.framed,
    required this.onTap,
    required this.child,
  });

  final bool framed;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = framed
        ? Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFF1F1F1)),
            ),
            child: child,
          )
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: child,
          );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: content,
    );
  }
}

/// Dashed separator between the sections of one order.
class OrderSectionDivider extends StatelessWidget {
  const OrderSectionDivider({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    // Full row width; the dashed line has no intrinsic width.
    child: SizedBox(
      width: double.infinity,
      child: MovezoDashedLine(
        color: Color(0xFFE2E2E2),
        thickness: 1,
        dashLength: 4,
        gapLength: 3,
      ),
    ),
  );
}

/// Avatar (or calendar badge when no driver yet), "Driver" caption, name with
/// rating and trip count, vehicle line, and the order ID with its status pill.
///
/// [compact] (the My Orders list) leaves out the avatar, driver name and
/// order ID: just the vehicle and the status pill.
class OrderCardHeader extends StatelessWidget {
  const OrderCardHeader({super.key, required this.order, this.compact = false});

  final ShipmentOrder order;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _VehicleBadge(order: order),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              order.vehicleInfoKey.localizeDigits(context),
              key: const ValueKey('order-card-vehicle'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: Fonts.sizeBold,
                color: _titleColor,
                fontFamily: Fonts.helveticaBold,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          OrderStatusPill(order: order),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        order.hasDriver
            ? _VehicleBadge(order: order)
            : const _UnassignedBadge(),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'driver_label'.tr(),
                style: const TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: _mutedColor,
                  fontFamily: Fonts.helveticaRegular,
                ),
              ),
              const SizedBox(height: 2),
              _DriverNameLine(order: order),
              const SizedBox(height: 2),
              Text(
                order.vehicleInfoKey.localizeDigits(context),
                key: const ValueKey('order-card-vehicle'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: Fonts.sizeRegular,
                  color: _mutedColor,
                  fontFamily: Fonts.helveticaRegular,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (order.id.isNotEmpty) ...[
              Text(
                order.id.localizeDigits(context),
                key: const ValueKey('order-card-id'),
                style: const TextStyle(
                  fontSize: Fonts.sizeBold,
                  color: _titleColor,
                  fontFamily: Fonts.helveticaBold,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
            ],
            OrderStatusPill(order: order),
          ],
        ),
      ],
    );
  }
}

class _DriverNameLine extends StatelessWidget {
  const _DriverNameLine({required this.order});

  final ShipmentOrder order;

  @override
  Widget build(BuildContext context) {
    if (!order.hasDriver) {
      return Text(
        'order_driver_not_assigned'.tr(),
        key: const ValueKey('order-card-driver-name'),
        style: const TextStyle(
          fontSize: Fonts.sizeBold,
          color: _titleColor,
          fontFamily: Fonts.helveticaBold,
          fontWeight: FontWeight.w700,
        ),
      );
    }
    return Row(
      children: [
        Flexible(
          child: Text(
            order.driverName,
            key: const ValueKey('order-card-driver-name'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: Fonts.sizeBold,
              color: _titleColor,
              fontFamily: Fonts.helveticaBold,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        // Hidden until the driver has a rating (no "★ 0.0").
        if (order.rating > 0) ...[
          const SizedBox(width: 4),
          const Icon(
            Icons.star_rounded,
            key: ValueKey('order-card-driver-rating'),
            color: Color(0xFFFFB800),
            size: 15,
          ),
          const SizedBox(width: 2),
          Text(
            order.rating.toStringAsFixed(1).localizeDigits(context),
            style: const TextStyle(
              fontSize: Fonts.sizeBold,
              color: _titleColor,
              fontFamily: Fonts.helveticaBold,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        if (order.totalTrips > 0) ...[
          const SizedBox(width: 4),
          Text(
            'order_trips_count'
                .tr(args: ['${order.totalTrips}'])
                .localizeDigits(context),
            key: const ValueKey('order-card-driver-trips'),
            style: const TextStyle(
              fontSize: Fonts.sizeRegular,
              color: _mutedColor,
              fontFamily: Fonts.helveticaRegular,
            ),
          ),
        ],
      ],
    );
  }
}

/// The picture of the booked vehicle in the avatar's place: a bike for a
/// two-wheeler, a truck for a four-wheeler. The driver's photo is the
/// fallback for a vehicle class with no bundled picture.
class _VehicleBadge extends StatelessWidget {
  const _VehicleBadge({required this.order});

  final ShipmentOrder order;

  @override
  Widget build(BuildContext context) {
    final asset = vehicleAssetFor(order.vehicleClass);
    if (asset == null) return _DriverAvatar(imageUrl: order.driverAvatar);
    return Container(
      key: const ValueKey('order-card-vehicle-image'),
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(6),
      decoration: const BoxDecoration(
        color: Color(0xFFF1F5F9),
        shape: BoxShape.circle,
      ),
      child: Image.asset(asset, fit: BoxFit.contain),
    );
  }
}

class _DriverAvatar extends StatelessWidget {
  const _DriverAvatar({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final resolved = ImageUrlResolver.resolve(imageUrl);
    return CircleAvatar(
      radius: 20,
      backgroundColor: const Color(0xFFF1F5F9),
      backgroundImage: resolved.isEmpty ? null : NetworkImage(resolved),
      child: resolved.isEmpty
          ? const AppImageIcon(CommonImages.user, color: Color(0xFF64748B))
          : null,
    );
  }
}

/// Light-blue calendar circle shown in place of the avatar before a driver is
/// assigned.
class _UnassignedBadge extends StatelessWidget {
  const _UnassignedBadge();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('order-card-unassigned'),
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: Color(0xFFEDF1FF),
      shape: BoxShape.circle,
    ),
    child: const AppImageIcon(
      CommonImages.calendar_icon,
      color: vehicleChipTextColor,
      size: 20,
    ),
  );
}

/// Status pill under the order ID.
class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill({super.key, required this.order});

  final ShipmentOrder order;

  static const _green = (Color(0xFFDDF5E3), Color(0xFF1E9E3A));
  static const _blue = (Color(0xFFE6EBFF), vehicleChipTextColor);
  static const _red = (Color(0xFFFEE2E2), Color(0xFFDC2626));
  static const _peach = (Color(0xFFFCE9D2), Color(0xFFC9731B));

  /// Translation key and (background, text) colours for [order].
  static (String, (Color, Color)) styleFor(ShipmentOrder order) =>
      switch (order.status) {
        // A scheduled job still ahead of its pickup slot.
        OrderStatus.inTransit when order.isUpcoming => (
          order.hasDriver
              ? 'order_status_accepted_scheduled'
              : 'order_status_scheduled',
          _peach,
        ),
        OrderStatus.cancelled => ('cancelled', _red),
        OrderStatus.delivered => ('delivered', _blue),
        OrderStatus.inTransit when !order.hasDriver => (
          order.scheduledAt != null
              ? 'order_status_scheduled'
              : 'order_status_finding_driver',
          _blue,
        ),
        OrderStatus.inTransit when _atPickup(order) => (
          'order_status_driver_arrived',
          _green,
        ),
        OrderStatus.inTransit when order.step <= 2 => (
          'order_status_driver_assigned',
          _green,
        ),
        OrderStatus.inTransit => ('in_transit', _green),
      };

  /// The driver is at the pickup. The trip's own status can be more precise
  /// than its `uiStatus`, which stays `assigned` there.
  static bool _atPickup(ShipmentOrder order) {
    const statuses = {'arrived', 'at_pickup', 'loading'};
    final detailed = '${order.raw['status'] ?? order.raw['tripStatus']}';
    return statuses.contains(order.rawStatus) ||
        statuses.contains(detailed.toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final (key, (background, foreground)) = styleFor(order);
    return Container(
      key: const ValueKey('order-card-status'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        key.tr(),
        style: TextStyle(
          color: foreground,
          fontSize: Fonts.sizeRegular,
          fontFamily: Fonts.helveticaRegular,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Pickup / stops / drop with the order time underneath.
class OrderRouteBlock extends StatelessWidget {
  const OrderRouteBlock({
    super.key,
    required this.order,
    this.showContacts = false,
    this.showTime = true,
  });

  final ShipmentOrder order;

  /// Off when the card lays out [OrderTimeText] itself.
  final bool showTime;

  /// Completed orders: sender / receiver name and mobile above each address.
  final bool showContacts;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _routeRow(
          context,
          const RoutePointMarker.pickup(size: 20),
          order.pickupLocationKey,
          connectBelow: true,
          contact: showContacts ? _contact('pickup', _profile(context)) : null,
        ),
        for (final (index, stop) in order.stopLocations.indexed)
          _routeRow(
            context,
            RoutePointMarker.stop(index + 1, size: 20),
            stop,
            connectAbove: true,
            connectBelow: true,
            contact: showContacts ? _stopContact(index) : null,
          ),
        _routeRow(
          context,
          const RoutePointMarker.drop(size: 16),
          order.dropoffLocationKey,
          connectAbove: true,
          contact: showContacts ? _contact('drop', null) : null,
        ),
        if (showTime && orderTimeLabel(order).isNotEmpty) ...[
          const SizedBox(height: 6),
          OrderTimeText(order: order),
        ],
      ],
    );
  }

  static const double _pointGap = 10;

  /// "Name · Mobile" of the pickup (sender) or drop (receiver) contact.
  ///
  /// A pickup without a sender falls back to the signed-in customer's own
  /// [profile] name and mobile.
  String? _contact(String side, ProfileProvider? profile) {
    final raw = order.raw;
    Map<String, dynamic> map(dynamic v) =>
        v is Map ? v.map((k, e) => MapEntry(k.toString(), e)) : const {};
    String? text(List<dynamic> values) {
      for (final v in values) {
        final t = v?.toString().trim() ?? '';
        if (t.isNotEmpty && t != 'null') return t;
      }
      return null;
    }

    final route = map(raw['route'] ?? raw['routeDetails']);
    final location = map(
      side == 'pickup'
          ? (route['pickup'] ?? raw['pickup'] ?? raw['pickupLocation'])
          : (route['drop'] ??
                route['dropoff'] ??
                raw['drop'] ??
                raw['dropoff'] ??
                raw['dropLocation']),
    );
    final nested = map(location['contact'] ?? location['receiver']);
    final api = TripContact.fromTrip(raw, side);
    final name = text([
      api.name,
      location['contactName'],
      location['receiverName'],
      nested['fullName'],
      nested['name'],
    ]);
    final phone = text([
      api.phone,
      location['contactPhone'],
      location['receiverPhone'],
      nested['phone'],
      nested['phoneNumber'],
    ]);
    if (name == null && phone == null && profile != null) {
      return _join(text([profile.fullName]), text([profile.phone]));
    }
    return _join(name, phone);
  }

  /// The stop's contact ("Name · Mobile") when the trip lists one, else
  /// "Stop 1 · Pickup" / "Stop 2 · Drop" from the stop's action.
  String? _stopContact(int index) {
    final raw = order.raw;
    final route = raw['route'] is Map ? raw['route'] as Map : const {};
    final list = route['stops'] ?? raw['stops'];
    final stop = list is List && index < list.length
        ? flatStop(list[index])
        : const <String, dynamic>{};
    String? text(List<dynamic> values) {
      for (final v in values) {
        final t = v?.toString().trim() ?? '';
        if (t.isNotEmpty && t != 'null') return t;
      }
      return null;
    }

    final nested = stop['contact'] is Map ? stop['contact'] as Map : const {};
    final contact = _join(
      text([stop['contactName'], stop['receiverName'], nested['name']]),
      text([
        stop['contactPhone'],
        stop['contactNumber'],
        stop['receiverPhone'],
        nested['phone'],
      ]),
    );
    final action = '${stop['action']}';
    return contact ??
        [
          '${'stop'.tr()} ${index + 1}',
          if (action == 'pickup' || action == 'drop')
            'stop_action_$action'.tr(),
        ].join(' · ');
  }

  static String? _join(String? name, String? phone) {
    if (name == null) return phone;
    return phone == null ? name : '$name · $phone';
  }

  static ProfileProvider? _profile(BuildContext context) {
    try {
      final profile = context.watch<ProfileProvider>();
      return profile.hasLoaded ? profile : null;
    } on ProviderNotFoundException {
      return null;
    }
  }

  Widget _connector() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 1),
    child: MovezoDashedLine(
      key: ValueKey('order-card-route-connector'),
      axis: Axis.vertical,
      color: Color(0xFF9CA3AF),
      thickness: 1.2,
      dashLength: 3,
      gapLength: 2,
    ),
  );

  Widget _routeRow(
    BuildContext context,
    Widget marker,
    String location, {
    bool connectAbove = false,
    bool connectBelow = false,
    String? contact,
  }) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 16,
          // The dashed line runs from the middle of this row to the middle of
          // the next, behind the dot, so pickup, every stop and drop are
          // joined by one unbroken vertical line.
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                children: [
                  Expanded(
                    child: connectAbove ? _connector() : const SizedBox(),
                  ),
                  Expanded(
                    child: connectBelow ? _connector() : const SizedBox(),
                  ),
                ],
              ),
              marker,
            ],
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: _pointGap / 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (contact != null)
                  Text(
                    contact.localizeDigits(context),
                    key: const ValueKey('order-card-route-contact'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: colorregulartext,
                      fontWeight: FontWeight.w700,
                      fontFamily: Fonts.helveticaRegular,
                      height: 1.25,
                    ),
                  ),
                Text(
                  location,
                  key: const ValueKey('order-card-route-address'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: Fonts.sizeRegular,
                    fontWeight: FontWeight.w700,
                    fontFamily: Fonts.helveticaBold,
                    color: colorregulartext,
                    height: 1.25,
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

/// When the order was placed or ended, e.g. "Today • 05:20 PM".
class OrderTimeText extends StatelessWidget {
  const OrderTimeText({super.key, required this.order});

  final ShipmentOrder order;

  @override
  Widget build(BuildContext context) => Text(
    orderTimeLabel(order).localizeDigits(context),
    key: const ValueKey('order-card-time'),
    style: const TextStyle(
      fontSize: Fonts.sizeRegular,
      color: _mutedColor,
      fontFamily: Fonts.helveticaRegular,
    ),
  );
}

String orderTimeLabel(ShipmentOrder order, {DateTime? now}) {
  final time = order.time;
  if (time == null) return order.timestamp;
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final day = DateUtils.dateOnly(time);
  // A scheduled pickup that has not started reads as its slot.
  final scheduled = order.scheduledAt;
  final clock =
      scheduled != null &&
          time.isAtSameMomentAs(scheduled) &&
          DeliverySlots.isSlotStart(time)
      ? DeliverySlots.range(time)
      : DateFormat('hh:mm a', 'en').format(time);
  final String date;
  if (day == today) {
    date = 'order_today'.tr();
  } else if (day == today.subtract(const Duration(days: 1))) {
    date = 'order_yesterday'.tr();
  } else {
    date = DateFormat('d MMM yyyy', 'en').format(time);
  }
  return '$date • $clock';
}

/// Large order amount on the right of the route (e.g. "₹1,420").
class OrderPriceText extends StatelessWidget {
  const OrderPriceText({super.key, required this.price});

  final String price;

  @override
  Widget build(BuildContext context) => Text(
    price.localizeDigits(context),
    key: const ValueKey('order-card-price'),
    style: const TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      fontFamily: Fonts.helveticaBold,
      color: _titleColor,
    ),
  );
}

/// Blue gradient Call and dark Chat buttons for an assigned driver.
class OrderDriverActions extends StatelessWidget {
  const OrderDriverActions({super.key, required this.order});

  final ShipmentOrder order;

  Future<void> _call(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final phone = driverPhoneFrom(null, order.raw);
    if (phone == null) {
      messenger.showSnackBar(
        SnackBar(content: Text('driver_phone_unavailable'.tr())),
      );
      return;
    }
    final launched = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!launched) {
      messenger.showSnackBar(
        SnackBar(content: Text('call_dialer_failed'.tr())),
      );
    }
  }

  void _chat(BuildContext context) {
    final tripId = order.tripId;
    if (tripId == null) return;
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerTripChatScreen(
          tripId: tripId,
          driverName: order.driverName,
          orderLabel: order.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _ActionButton(
        key: const ValueKey('order-card-call'),
        tooltip: 'order_call_driver'.tr(),
        gradient: primaryGradient,
        image: CommonImages.phone,
        onTap: () => _call(context),
      ),
      const SizedBox(width: 8),
      _ActionButton(
        key: const ValueKey('order-card-chat'),
        tooltip: 'order_chat_driver'.tr(),
        color: const Color(0xFF1E1E1E),
        image: CommonImages.chat_Dots,
        onTap: () => _chat(context),
      ),
    ],
  );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.tooltip,
    required this.image,
    required this.onTap,
    this.gradient,
    this.color,
  });

  final String tooltip;
  final String image;
  final VoidCallback onTap;
  final Gradient? gradient;
  final Color? color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.transparent,
      child: Ink(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          gradient: gradient,
          color: color,
          borderRadius: BorderRadius.circular(10),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Center(
            child: Image.asset(
              image,
              width: 20,
              height: 20,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

/// ETA (left) and, when known, distance left (right).
class OrderEtaRow extends StatelessWidget {
  const OrderEtaRow({super.key, required this.order});

  final ShipmentOrder order;

  @override
  Widget build(BuildContext context) {
    final eta = order.eta;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _metric(
            context,
            label: 'order_eta_short'.tr(),
            value: eta == null || eta.isEmpty
                ? '--'
                : EtaFormat.arrivalText(eta),
            caption: order.timeLeft,
            alignEnd: false,
          ),
        ),
        if (order.distanceLeft != null)
          _metric(
            context,
            label: 'distance_label'.tr(),
            value: '${order.distanceLeft}KM',
            caption: 'left_label'.tr(),
            alignEnd: true,
          ),
      ],
    );
  }

  Widget _metric(
    BuildContext context, {
    required String label,
    required String value,
    required String? caption,
    required bool alignEnd,
  }) => Column(
    crossAxisAlignment: alignEnd
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: Fonts.sizeRegular,
          color: _mutedColor,
          fontFamily: Fonts.helveticaRegular,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        value.localizeDigits(context),
        style: const TextStyle(
          fontSize: Fonts.sizeBold,
          color: Color(0xFF1648FF),
          fontFamily: Fonts.helveticaBold,
          fontWeight: FontWeight.w700,
        ),
      ),
      if (caption != null && caption.isNotEmpty)
        Text(
          caption.localizeDigits(context),
          style: const TextStyle(
            fontSize: Fonts.sizeRegular,
            color: _mutedColor,
            fontFamily: Fonts.helveticaRegular,
          ),
        ),
    ],
  );
}

/// Rounded progress track with a knob at the current position.
class OrderProgressTrack extends StatelessWidget {
  const OrderProgressTrack({super.key, required this.progress});

  final double progress;

  static const double _knob = 10;

  @override
  Widget build(BuildContext context) {
    final value = progress.clamp(0.0, 1.0);
    return SizedBox(
      key: const ValueKey('order-card-progress'),
      height: _knob,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final knobLeft = (width - _knob) * value;
          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 3,
                decoration: BoxDecoration(
                  color: _trackColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Container(
                width: knobLeft + _knob / 2,
                height: 3,
                decoration: BoxDecoration(
                  color: colorsecondary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Positioned(
                left: knobLeft,
                child: Container(
                  width: _knob,
                  height: _knob,
                  decoration: BoxDecoration(
                    color: colorsecondary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Booked → Assigned → In Transit → Delivered.
class OrderMilestones extends StatelessWidget {
  const OrderMilestones({super.key, required this.step, this.nodeSize = 18});

  final int step;

  /// Diameter of each step's circle.
  final double nodeSize;

  @override
  Widget build(BuildContext context) {
    const labels = [
      'status_booked',
      'status_assigned',
      'status_transit',
      'status_delivered',
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (index, label) in labels.indexed)
          Flexible(child: _node(label.tr(), done: step >= index + 1)),
      ],
    );
  }

  /// One tracker step. Shrinks (ellipsis) rather than overflowing on narrow
  /// widths.
  Widget _node(String text, {required bool done}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: nodeSize,
        height: nodeSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? colorsecondary : Colors.white,
          border: Border.all(
            color: done ? colorsecondary : const Color(0xFFBDBDBD),
            width: 1.2,
          ),
        ),
        child: done
            ? Padding(
                padding: EdgeInsets.all(nodeSize * 0.22),
                child: SvgPicture.asset('assets/images/milestone_check.svg'),
              )
            : null,
      ),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: Fonts.sizeRegular,
            fontFamily: Fonts.helveticaRegular,
            color: done ? const Color(0xFF1E293B) : _mutedColor,
          ),
        ),
      ),
    ],
  );
}
