import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/utils/image_url_resolver.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/app_image_icon.dart';
import '../../../routes/app_navigator.dart';
import '../../chat/screens/customer_trip_chat_screen.dart';
import '../../finding_driver/widgets/trip_cards.dart';
import '../../finding_driver/widgets/trip_details_sheet.dart';
import '../../order/model/order_details.dart';

/// Parts shared by the trip screens once a driver is assigned (Figma iPhone
/// 17 - 168, 169 and 173): the driver header, Call / Chat, the shipment
/// tiles and the white boxes over the map.

/// Opens the phone's dialer with the driver's number.
Future<void> callTripDriver(BuildContext context, String? phone) async {
  final messenger = ScaffoldMessenger.of(context);
  void say(String key) =>
      messenger.showSnackBar(SnackBar(content: Text(key.tr())));
  if (phone == null) return say('driver_phone_unavailable');
  final launched = await launchUrl(Uri(scheme: 'tel', path: phone));
  if (!launched) say('call_dialer_failed');
}

/// Opens the chat with the driver of [tripId]; does nothing without a trip.
void chatWithTripDriver(
  BuildContext context, {
  required int? tripId,
  required String driverName,
  required String orderLabel,
}) {
  if (tripId == null) return;
  AppNavigator.pushRoute(
    context,
    MaterialPageRoute(
      builder: (_) => CustomerTripChatScreen(
        tripId: tripId,
        driverName: driverName,
        orderLabel: orderLabel,
      ),
    ),
  );
}

/// Photo, "Driver", name with rating and trips, the vehicle line, and the
/// order ID over its status on the right.
class TripDriverHeader extends StatelessWidget {
  const TripDriverHeader({
    required this.name,
    required this.vehicle,
    required this.orderLabel,
    required this.status,
    this.avatar = '',
    this.rating = 0,
    this.trips = 0,
    super.key,
  });

  final String name;
  final String vehicle;
  final String orderLabel;
  final String status;
  final String avatar;

  /// Hidden while 0 (no ratings yet).
  final double rating;
  final int trips;

  @override
  Widget build(BuildContext context) {
    final photo = ImageUrlResolver.resolve(avatar);
    const placeholder = ColoredBox(
      color: Color(0xFFF1F5F9),
      child: Center(
        child: AppImageIcon(CommonImages.user, color: Color(0xFF64748B)),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox.square(
            dimension: 38,
            child: photo.isEmpty
                ? placeholder
                : Image.network(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'driver_label'.tr(),
                maxLines: 1,
                style: tripText(10, color: tripMutedColor, height: 1.2),
              ),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tripText(13, weight: FontWeight.w700),
                    ),
                  ),
                  if (rating > 0) ...[
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.star_rounded,
                      size: 14,
                      color: Color(0xFFFFB800),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      rating.toStringAsFixed(1).localizeDigits(context),
                      style: tripText(11, weight: FontWeight.w700),
                    ),
                  ],
                  if (trips > 0) ...[
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        'order_trips_count'
                            .tr(args: ['$trips'])
                            .localizeDigits(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tripText(9.5, color: tripMutedColor),
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                vehicle.localizeDigits(context),
                key: const ValueKey('live-tracking-vehicle'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tripText(10, color: tripMutedColor, height: 1.2),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Capped, so a long order ID never squeezes the driver out.
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.3,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (orderLabel.isNotEmpty) ...[
                // Shrinks rather than cutting the number off.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    orderLabel.localizeDigits(context),
                    maxLines: 1,
                    style: tripText(11, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Container(
                key: const ValueKey('live-tracking-status-chip'),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF2FF),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tripText(
                    10,
                    weight: FontWeight.w700,
                    color: colorsecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The blue Call and black Chat squares.
class TripContactButtons extends StatelessWidget {
  const TripContactButtons({
    required this.onCall,
    required this.onChat,
    super.key,
  });

  final VoidCallback onCall;
  final VoidCallback onChat;

  Widget _button({
    required String key,
    required String label,
    required String icon,
    required VoidCallback onTap,
    Gradient? gradient,
  }) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: Colors.transparent,
      child: Ink(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          gradient: gradient,
          color: gradient == null ? const Color(0xFF1F1F1F) : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: InkWell(
          key: ValueKey(key),
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Center(child: Image.asset(icon, width: 20, height: 20)),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _button(
        key: 'live-tracking-call-driver',
        label: 'trip_call_driver'.tr(),
        icon: CommonImages.phone_Rounded,
        onTap: onCall,
        gradient: primaryGradient,
      ),
      const SizedBox(width: 6),
      _button(
        key: 'live-tracking-chat-driver',
        label: 'trip_chat_driver'.tr(),
        icon: CommonImages.chat_Dots,
        onTap: onChat,
      ),
    ],
  );
}

/// Vehicle, Goods, Weight and Loader. One row of four when they fit
/// ([compact], Live Tracking), else two rows of two (Order Details, small
/// phones, large text and long values).
class TripSpecTiles extends StatelessWidget {
  const TripSpecTiles({required this.details, this.compact = false, super.key});

  final OrderDetails details;
  final bool compact;

  static String _weight(double kg) =>
      '${kg == kg.roundToDouble() ? kg.toInt() : kg} KG';

  static String _title(String? value) {
    final words = (value ?? '')
        .replaceAll('_', ' ')
        .split(' ')
        .where((word) => word.isNotEmpty);
    return [
      for (final word in words) '${word[0].toUpperCase()}${word.substring(1)}',
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = tripVehicleName(details.vehicleLabel);
    final loaders = details.loaderCount;
    String orMissing(String value) => value.isEmpty ? '--' : value;
    final tiles = [
      (
        CommonImages.shipmentVehicle,
        'order_details_vehicle'.tr(),
        orMissing(vehicle.isEmpty ? _title(details.vehicleLabel) : vehicle),
      ),
      (
        CommonImages.shipmentGoods,
        'order_details_goods'.tr(),
        orMissing(_title(details.goodsType)),
      ),
      (
        CommonImages.shipmentWeight,
        'order_details_weight'.tr(),
        details.weightKg == null ? '--' : _weight(details.weightKg!),
      ),
      (
        CommonImages.shipmentLoader,
        'order_details_loader'.tr(),
        loaders == null
            ? '--'
            : loaders == 0
            ? 'trip_loader_none'.tr()
            : (compact ? 'trip_loader_required' : 'trip_loader_required_full')
                  .tr(args: ['$loaders']),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
        final oneRow =
            compact &&
            constraints.maxWidth / scale >= 290 &&
            tiles.every((tile) => tile.$3.length <= 10);
        final columns = oneRow ? 4 : 2;
        final gap = oneRow ? 5.0 : 6.0;
        final width =
            (constraints.maxWidth - gap * (columns - 1)) / columns - 0.01;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (icon, label, value) in tiles)
              SizedBox(
                width: width,
                child: _tile(
                  icon,
                  label.localizeDigits(context),
                  value.localizeDigits(context),
                  small: oneRow,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _tile(
    String icon,
    String label,
    String value, {
    required bool small,
  }) => Container(
    padding: EdgeInsets.symmetric(horizontal: small ? 5 : 9, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFF8F9FB),
      border: Border.all(color: const Color(0xFFEFEFF1)),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Row(
      children: [
        // The truck is wider than it is tall, so it is drawn a little lower.
        SvgPicture.asset(
          icon,
          height:
              (small ? 16.0 : 21.0) *
              (icon == CommonImages.shipmentVehicle ? 0.85 : 1),
        ),
        SizedBox(width: small ? 4 : 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tripText(
                  small ? 8.5 : 10,
                  color: tripMutedColor,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tripText(
                  small ? 9.5 : 12.5,
                  weight: small ? FontWeight.w700 : FontWeight.w500,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// White box over the map: a caption, a bold blue value and a note under it
/// ("ETA / 02:15 PM / 1h 45m left").
class TripMapBadge extends StatelessWidget {
  const TripMapBadge({
    required this.title,
    required this.value,
    this.note = '',
    this.alignEnd = false,
    super.key,
  });

  final String title;
  final String value;
  final String note;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width * 0.4,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(9),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1F000000),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tripText(9.5, color: tripMutedColor, height: 1.2),
        ),
        const SizedBox(height: 2),
        Text(
          value.localizeDigits(context),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tripText(
            14,
            weight: FontWeight.w700,
            color: const Color(0xFF1648FF),
            height: 1.2,
          ),
        ),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            note.localizeDigits(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tripText(9.5, color: tripMutedColor, height: 1.2),
          ),
        ],
      ],
    ),
  );
}
