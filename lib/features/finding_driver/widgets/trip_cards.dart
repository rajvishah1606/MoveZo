import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart' as intl;

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utils/vehicle_asset.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/services/vehicle_image_cache.dart';
import '../../../core/widgets/route_point_marker.dart';
import '../../../core/widgets/route_rail.dart';
import '../../../core/widgets/vehicle_image.dart';

/// Building blocks of the trip screens (Figma "Booking" › iPhone 17 - 171,
/// 173, 174 and 175): Finding Driver, its details sheet, the trip once a
/// driver is assigned, and My Orders share these so they always match.

const tripTextColor = Color(0xFF1F1F1F);
const tripMutedColor = Color(0xFF4F4F53);
const tripPickupColor = Color(0xFF1B8A1B);
const tripDropColor = RoutePointMarker.dropColor;
const tripStopColor = RoutePointMarker.stopColor;
const _borderColor = Color(0xFFEDEDED);

TextStyle tripText(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = tripTextColor,
  double height = 1.3,
}) => TextStyle(
  fontFamily: Fonts.fontFamily,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

/// "₹1,420", with paise only when there are any.
String tripMoney(double amount) => intl.NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: amount == amount.roundToDouble() ? 0 : 2,
).format(amount);

/// "Name • 9898711255" from whichever parts are known, else null. A +91 is
/// left out, so every number looks the same.
String? tripContact(String? name, String? phone) {
  final local = phone?.trim().replaceFirst(RegExp(r'^\+91[\s-]*'), '');
  final parts = [
    for (final part in [name, local])
      if (part != null && part.trim().isNotEmpty) part.trim(),
  ];
  return parts.isEmpty ? null : parts.join(' • ');
}

/// "OTP" and each digit in its own blue box (Figma iPhone 17 - 176): Order
/// Details and the Home active order. A null [code] shows dashes.
class TripOtpBoxes extends StatelessWidget {
  const TripOtpBoxes({
    required this.label,
    required this.code,
    this.boxSize = 22,
    super.key,
  });

  final String label;
  final String? code;
  final double boxSize;

  @override
  Widget build(BuildContext context) {
    final digits = (code ?? '-----').split('');
    return Semantics(
      label: '$label ${code ?? ''}',
      excludeSemantics: true,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: boxSize * 0.12,
        runSpacing: 4,
        children: [
          Padding(
            padding: EdgeInsets.only(right: boxSize * 0.24),
            child: Text(
              label,
              style: tripText(boxSize * 0.62, weight: FontWeight.w700),
            ),
          ),
          for (final digit in digits)
            Container(
              width: boxSize,
              height: boxSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: primaryGradient,
                borderRadius: BorderRadius.circular(boxSize * 0.25),
              ),
              child: Text(
                digit.localizeDigits(context),
                textScaler: TextScaler.noScaling,
                style: tripText(
                  boxSize * 0.55,
                  weight: FontWeight.w700,
                  color: Colors.white,
                  height: 1,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// White 10 px-radius section card.
class TripCard extends StatelessWidget {
  const TripCard({
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(color: Colors.white, borderRadius: borderRadius),
    child: child,
  );
}

enum TripPointKind { pickup, stop, drop }

/// One place of a [TripRoute].
class TripPoint {
  const TripPoint({
    required this.kind,
    required this.address,
    this.label,
    this.contact,
    this.onEdit,
    this.editKey,
    this.editTooltip,
    this.onRemove,
  });

  final TripPointKind kind;

  /// Defaults to "Pickup" / "Drop"; stops pass "Stop 1".
  final String? label;

  /// "Name • Mobile", when known.
  final String? contact;
  final String address;

  /// Shows the outlined pencil button.
  final VoidCallback? onEdit;
  final Key? editKey;
  final String? editTooltip;

  /// Shows a ✕ button before the pencil (a stop that can be taken out).
  final VoidCallback? onRemove;
}

/// Pickup → stops → drop: green "Pickup" and red "Drop" captions over the
/// contact and address, joined by a dashed line from the pickup's blue dot to
/// the drop's red dot.
class TripRoute extends StatelessWidget {
  const TripRoute({
    required this.points,
    this.addressKey,
    this.addressMaxLines = 2,
    super.key,
  });

  final List<TripPoint> points;
  final Key? addressKey;
  final int addressMaxLines;

  static const _lineGap = 2.0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (index, point) in points.indexed)
        RouteRailRow(
          color: switch (point.kind) {
            TripPointKind.pickup => RoutePointMarker.pickupColor,
            TripPointKind.stop => tripStopColor,
            TripPointKind.drop => tripDropColor,
          },
          lineHeight: 12 * 1.3,
          first: index == 0,
          last: index == points.length - 1,
          spacing: 11,
          child: _details(context, point),
        ),
    ],
  );

  Widget _details(BuildContext context, TripPoint point) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (point.label ??
                      (point.kind == TripPointKind.pickup
                              ? 'recent_pickup'
                              : 'recent_drop')
                          .tr())
                  .localizeDigits(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tripText(
                12,
                color: switch (point.kind) {
                  TripPointKind.pickup => tripPickupColor,
                  TripPointKind.stop => tripStopColor,
                  TripPointKind.drop => tripDropColor,
                },
              ),
            ),
            if (point.contact != null) ...[
              const SizedBox(height: _lineGap),
              Text(
                point.contact!.localizeDigits(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tripText(12),
              ),
            ],
            const SizedBox(height: _lineGap),
            Text(
              point.address.trim().isEmpty
                  ? 'order_details_unavailable'.tr()
                  : point.address,
              key: addressKey,
              maxLines: addressMaxLines,
              overflow: TextOverflow.ellipsis,
              style: tripText(
                10.5,
                weight: FontWeight.w400,
                color: tripMutedColor,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
      if (point.onRemove != null) ...[
        const SizedBox(width: 10),
        TripSquareButton(
          tooltip: 'trip_remove_stop'.tr(),
          onTap: point.onRemove,
          child: const Icon(Icons.close, size: 16, color: tripMutedColor),
        ),
      ],
      if (point.onEdit != null) ...[
        const SizedBox(width: 10),
        TripSquareButton(
          key: point.editKey,
          tooltip: point.editTooltip,
          onTap: point.onEdit,
          child: const Icon(
            Icons.edit_outlined,
            size: 16,
            color: tripMutedColor,
          ),
        ),
      ],
    ],
  );
}

/// "Ahmedabad Warehouse" and the rest of the address. A first part too short
/// to name the place ("A-302") takes the next one with it.
(String, String) splitPlace(String address) {
  final text = address.trim();
  var comma = text.indexOf(',');
  if (comma > 0 && comma < 8) {
    final next = text.indexOf(',', comma + 1);
    if (next > 0) comma = next;
  }
  if (comma <= 0 || comma == text.length - 1) return (text, '');
  return (text.substring(0, comma).trim(), text.substring(comma + 1).trim());
}

/// A place in bold over the rest of its address, beside a coloured dot that
/// is joined to the next place when [connected] (Figma iPhone 17 - 169, 170).
class TripPlace extends StatelessWidget {
  const TripPlace({
    required this.address,
    required this.color,
    this.contact,
    this.badge,
    this.first = false,
    this.connected = false,
    super.key,
  });

  final String address;
  final Color color;

  /// "Name • Mobile" under the address, when given.
  final String? contact;
  final Widget? badge;

  /// The pickup: nothing joins it from above.
  final bool first;

  /// Joined to the next place.
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final (title, rest) = splitPlace(address);
    const muted = Color(0xFF75787E);
    return RouteRailRow(
      color: color,
      lineHeight: 12.5 * 1.3,
      first: first,
      last: !connected,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title.isEmpty ? 'order_details_unavailable'.tr() : title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tripText(12.5, weight: FontWeight.w700),
                    ),
                  ),
                  if (badge != null) ...[const SizedBox(width: 6), badge!],
                ],
              ),
              for (final line in [rest, ?contact])
                if (line.isNotEmpty)
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tripText(10.5, color: muted),
                  ),
            ],
          ),
    );
  }
}

/// Small outlined square button (edit, call, close) on the trip cards. The
/// tappable area is larger than the drawn square.
class TripSquareButton extends StatelessWidget {
  const TripSquareButton({
    required this.child,
    required this.onTap,
    this.size = 30,
    this.borderColor = _borderColor,
    this.tooltip,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double size;
  final Color borderColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: borderColor),
              borderRadius: BorderRadius.circular(7),
            ),
            child: child,
          ),
        ),
      ),
    );
    return tooltip == null
        ? button
        : Tooltip(message: tooltip!, excludeFromSemantics: true, child: button);
  }
}

/// Blue icon + text action under a route ("View Details", "Add Stops").
class TripLinkButton extends StatelessWidget {
  const TripLinkButton({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colorsecondary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tripText(
                12.5,
                weight: FontWeight.w700,
                color: colorsecondary,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One-line card: a dark line icon, a label, and something on the right.
class TripInfoRow extends StatelessWidget {
  const TripInfoRow({
    required this.icon,
    required this.label,
    required this.trailing,
    super.key,
  });

  final Widget icon;
  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => TripCard(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 38),
      child: Row(
        children: [
          SizedBox.square(dimension: 18, child: Center(child: icon)),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tripText(12.5, color: tripMutedColor),
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    ),
  );
}

class _TextLink extends StatelessWidget {
  const _TextLink({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(4),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Text(
        label,
        maxLines: 1,
        style: tripText(12.5, weight: FontWeight.w700, color: colorsecondary),
      ),
    ),
  );
}

/// ₹ "Cash / UPI" with the fare and View Breakup.
class TripPaymentCard extends StatelessWidget {
  const TripPaymentCard({
    required this.fare,
    this.onViewBreakup,
    this.fareKey,
    this.breakupKey,
    super.key,
  });

  /// Already formatted, e.g. "₹45".
  final String fare;
  final VoidCallback? onViewBreakup;
  final Key? fareKey;
  final Key? breakupKey;

  @override
  Widget build(BuildContext context) => TripInfoRow(
    icon: Container(
      width: 17,
      height: 17,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: tripTextColor, width: 1.4),
      ),
      child: const Icon(Icons.currency_rupee, size: 10, color: tripTextColor),
    ),
    label: 'trip_cash_upi'.tr(),
    trailing: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          fare.localizeDigits(context),
          key: fareKey,
          style: tripText(17, weight: FontWeight.w700, height: 1.15),
        ),
        if (onViewBreakup != null)
          _TextLink(
            key: breakupKey,
            label: 'view_breakup'.tr(),
            onTap: onViewBreakup,
          ),
      ],
    ),
  );
}

/// "Facing issues?  Contact Support".
class TripSupportCard extends StatelessWidget {
  const TripSupportCard({required this.onTap, this.linkKey, super.key});

  final VoidCallback onTap;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) => TripInfoRow(
    icon: SvgPicture.asset(
      CommonImages.support,
      width: 18,
      height: 18,
      colorFilter: const ColorFilter.mode(tripTextColor, BlendMode.srcIn),
    ),
    label: 'facing_issues'.tr(),
    trailing: _TextLink(
      key: linkKey,
      label: 'contact_support'.tr(),
      onTap: onTap,
    ),
  );
}

/// "Consignment Note  Download".
class TripNoteCard extends StatelessWidget {
  const TripNoteCard({required this.onTap, this.isBusy = false, super.key});

  final VoidCallback onTap;
  final bool isBusy;

  @override
  Widget build(BuildContext context) => TripInfoRow(
    icon: const Icon(Icons.article_outlined, size: 18, color: tripTextColor),
    label: 'consignment_note'.tr(),
    trailing: isBusy
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : _TextLink(
            key: const ValueKey('trip-consignment-download'),
            label: 'consignment_download'.tr(),
            onTap: onTap,
          ),
  );
}

/// Full-width blue gradient button (44 px, 8 px radius).
class TripGradientButton extends StatelessWidget {
  const TripGradientButton({
    required this.label,
    required this.onPressed,
    this.isBusy = false,
    this.height = 44,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isBusy;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null || isBusy;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: enabled ? primaryGradient : null,
            color: enabled ? null : const Color(0xFFC7CBD6),
            borderRadius: BorderRadius.circular(8),
          ),
          child: InkWell(
            onTap: isBusy ? null : onPressed,
            borderRadius: BorderRadius.circular(8),
            child: _ButtonLabel(
              height: height,
              child: isBusy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tripText(
                        15,
                        weight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Centres a button's content at [height], growing only for large text. An
/// aligned Container would instead fill a bottom bar's whole height.
class _ButtonLabel extends StatelessWidget {
  const _ButtonLabel({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: height),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      // Long labels shrink a little, so buttons side by side stay level.
      child: Center(
        heightFactor: 1,
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    ),
  );
}

/// White outlined button beside or instead of a gradient one.
class TripOutlinedButton extends StatelessWidget {
  const TripOutlinedButton({
    required this.label,
    required this.onPressed,
    this.color,
    this.borderColor = const Color(0xFFE2E2E2),
    this.height = 44,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Text colour; the app blue by default.
  final Color? color;
  final Color borderColor;
  final double height;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(8),
    child: InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: borderColor),
          borderRadius: BorderRadius.circular(8),
        ),
        child: _ButtonLabel(
          height: height,
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tripText(
              15,
              weight: FontWeight.w700,
              color: color ?? colorsecondary,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The fixed white bar that holds a screen's main button.
class TripBottomBar extends StatelessWidget {
  const TripBottomBar({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: movezoBottomSurfaceDecoration,
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          20,
          MovezoLayout.pageHorizontalPadding,
          0,
        ),
        child: child,
      ),
    ),
  );
}

/// The vehicle artwork for a trip: the API image when known (trips send only
/// their class, so it is remembered from the last estimate), else the bundled
/// one.
class TripVehicleImage extends StatelessWidget {
  const TripVehicleImage({
    required this.vehicleClass,
    this.imageUrl = '',
    super.key,
  });

  final String? vehicleClass;
  final String imageUrl;

  @override
  Widget build(BuildContext context) => imageUrl.isNotEmpty
      ? _image(imageUrl)
      : FutureBuilder<void>(
          future: VehicleImageCache.ensureLoaded(),
          builder: (context, _) =>
              _image(VehicleImageCache.urlFor(vehicleClass)),
        );

  Widget _image(String url) {
    final asset = vehicleAssetFor(vehicleClass);
    final bundled = asset == null
        ? const VehicleImage(imageUrl: '')
        : Image.asset(
            asset,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          );
    if (url.isEmpty) return bundled;
    return Image.network(
      url,
      key: ValueKey(url),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => bundled,
    );
  }
}
