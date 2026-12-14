import 'package:flutter/material.dart';

import '../constants/common_font.dart';
import '../utlis/localization_extension.dart';

/// One stop of a [RouteTimeline].
class RouteTimelinePoint {
  const RouteTimelinePoint({
    required this.marker,
    required this.title,
    required this.address,
    this.label,
    this.caption,
    this.captionKey,
    this.onEdit,
    this.editKey,
    this.editTooltip,
  });

  /// Usually a `RoutePointMarker`.
  final Widget marker;

  /// The contact ("Name · Mobile") or what the point is ("Pickup").
  final String title;
  final String address;

  /// Small line above the title, e.g. "Pickup" when the title is a contact.
  final String? label;

  /// Small line under the address, e.g. "Delivered · 2 Nov, 4:10 PM".
  final String? caption;
  final Key? captionKey;

  /// Shows an edit icon at the end of the box (e.g. change the pickup).
  final VoidCallback? onEdit;
  final Key? editKey;
  final String? editTooltip;
}

/// The Movezo pickup → stops → drop design: each point's marker on a dashed
/// line, beside a soft grey box with its title and address.
class RouteTimeline extends StatelessWidget {
  const RouteTimeline({
    required this.points,
    this.addressMaxLines,
    this.addressKey,
    super.key,
  });

  final List<RouteTimelinePoint> points;

  /// Null shows every address in full.
  final int? addressMaxLines;

  /// Given to every address text.
  final Key? addressKey;

  static const _titleColor = Color(0xFF1F2937);
  static const _mutedColor = Color(0xFF6B7280);

  static const _smallStyle = TextStyle(
    fontFamily: Fonts.fontFamily,
    fontSize: Fonts.sizeRegular,
    height: 1.35,
    color: _mutedColor,
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (index, point) in points.indexed)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    Expanded(
                      child: index == 0
                          ? const SizedBox()
                          : const _DashedLine(),
                    ),
                    point.marker,
                    Expanded(
                      child: index == points.length - 1
                          ? const SizedBox()
                          : const _DashedLine(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: index == points.length - 1 ? 0 : 12,
                  ),
                  child: _box(context, point),
                ),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _box(BuildContext context, RouteTimelinePoint point) => Container(
    padding: EdgeInsets.fromLTRB(14, 12, point.onEdit == null ? 14 : 6, 12),
    decoration: BoxDecoration(
      color: const Color(0xFFF4F5F7),
      borderRadius: BorderRadius.circular(12),
    ),
    child: point.onEdit == null
        ? _details(context, point)
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _details(context, point)),
              IconButton(
                key: point.editKey,
                tooltip: point.editTooltip,
                onPressed: point.onEdit,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: Color(0xFF2563EB),
                ),
              ),
            ],
          ),
  );

  Widget _details(BuildContext context, RouteTimelinePoint point) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (point.label != null) ...[
        Text(
          point.label!,
          style: _smallStyle.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
      ],
      Text(
        point.title.localizeDigits(context),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontFamily: Fonts.fontFamily,
          fontSize: Fonts.sizeBold,
          fontWeight: FontWeight.w600,
          color: _titleColor,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        point.address,
        key: addressKey,
        maxLines: addressMaxLines,
        overflow: addressMaxLines == null ? null : TextOverflow.ellipsis,
        style: const TextStyle(
          fontFamily: Fonts.fontFamily,
          fontSize: Fonts.sizeRegular,
          height: 1.35,
          color: _mutedColor,
        ),
      ),
      if (point.caption != null) ...[
        const SizedBox(height: 4),
        Text(point.caption!, key: point.captionKey, style: _smallStyle),
      ],
    ],
  );
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) => const CustomPaint(
    painter: _DashedLinePainter(),
    child: SizedBox.expand(),
  );
}

/// Vertical 3 px dashes with 3 px gaps (intrinsic-size safe).
class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD1D5DB)
      ..strokeWidth = 1;
    final x = size.width / 2;
    for (var y = 2.0; y + 3 <= size.height - 2; y += 6) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 3), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) => false;
}
