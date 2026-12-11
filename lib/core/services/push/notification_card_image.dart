import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../constants/common_font.dart';
import '../../utils/app_logger.dart';
import '../../utils/vehicle_asset.dart';
import 'status_notifier.dart';

/// A picture of the delivery card (MOVEZO logo, message, headline, progress bar
/// headed by the MOVEZO mark, vehicle) for a notification iOS shows while the
/// screen is off, when no Live Activity can be started. It mirrors
/// `DeliveryProgressCard` and the iOS Live Activity, and is drawn with
/// `dart:ui` so it also works in the background isolate.
class NotificationCardImage {
  const NotificationCardImage._({
    required this.path,
    required this.width,
    required this.height,
  });

  final String path;
  final double width;
  final double height;

  /// The square at the right (the vehicle) that iOS shows as the collapsed
  /// notification's thumbnail, as fractions of the picture.
  ({double x, double y, double width, double height}) get thumbnail =>
      (x: 1 - height / width, y: 0, width: height / width, height: 1);

  static const _width = 420.0;
  static const _scale = 3.0;
  static const _pad = 16.0;
  static const _blue = Color(0xFF1648FF);
  static const _navy = Color(0xFF050D2E);
  static const _muted = Color(0xFF6F6F6F);
  static const _track = Color(0xFFE2E4EA);
  static const _head = 20.0;

  /// Draws [notification] to a PNG file; null when that is not possible, in
  /// which case the notification is shown without a picture.
  static Future<NotificationCardImage?> render(
    PhoneNotification notification,
  ) async {
    try {
      final mark = await _asset('assets/images/movezo_mark.png');
      final word = await _asset('assets/images/movezo_wordmark.png');
      // The thumbnail is cut from this square, so an unknown vehicle gets the
      // MOVEZO mark rather than a wrong picture.
      final vehicle = vehicleAssetFor(notification.vehicleClass);
      final picked = vehicle == null ? mark : await _asset(vehicle);

      final body = _text(
        notification.body,
        const TextStyle(color: _muted, fontSize: 13),
        maxLines: 1,
      );
      final title = _text(
        notification.title,
        const TextStyle(
          color: _navy,
          fontSize: 21,
          height: 1.15,
          fontWeight: FontWeight.w800,
          fontFamily: Fonts.satoshiBold,
        ),
        maxLines: 2,
      );
      final label = notification.stepLabel == null
          ? null
          : _text(
              notification.stepLabel!,
              const TextStyle(
                color: _blue,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              width: _textWidth,
            );

      var y = _pad;
      final logoY = y;
      y += 20 + 8;
      final bodyY = y;
      y += body.height + 2;
      final titleY = y;
      y += title.height + 10;
      final barY = y;
      y += _head + 8;
      final labelY = y;
      if (label != null) y += label.height + 4 + 6;
      final height = (y + _pad - 6).clamp(130.0, 400.0);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(_scale);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, _width, height),
        Paint()..color = const Color(0xFFFFFFFF),
      );

      _image(canvas, mark, Offset(_pad, logoY), height: 20);
      _image(
        canvas,
        word,
        Offset(_pad + 20 * mark.width / mark.height + 6, logoY + 5.5),
        height: 9,
      );
      body.paint(canvas, Offset(_pad, bodyY));
      title.paint(canvas, Offset(_pad, titleY));

      // Progress bar, headed by the mark on a white disc.
      final fraction = notification.steps == 0
          ? 0.0
          : ((notification.step ?? 0) / notification.steps).clamp(0.0, 1.0);
      final barWidth = _textWidth;
      final filled = (barWidth * fraction).clamp(_head, barWidth);
      final mid = barY + _head / 2;
      final radius = const Radius.circular(3);
      canvas
        ..drawRRect(
          RRect.fromLTRBR(_pad, mid - 3, _pad + barWidth, mid + 3, radius),
          Paint()..color = _track,
        )
        ..drawRRect(
          RRect.fromLTRBR(_pad, mid - 3, _pad + filled, mid + 3, radius),
          Paint()..color = _blue,
        );
      final center = Offset(_pad + filled - _head / 2, mid);
      canvas
        ..drawCircle(
          center,
          _head / 2,
          Paint()..color = const Color(0xFFFFFFFF),
        )
        ..drawCircle(
          center,
          _head / 2 - 0.75,
          Paint()
            ..color = _blue
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      _image(
        canvas,
        mark,
        center - const Offset(_head / 2 - 4, _head / 2 - 4),
        width: _head - 8,
      );

      if (label != null) {
        final chip = RRect.fromLTRBR(
          _pad,
          labelY,
          _pad + label.width + 16,
          labelY + label.height + 6,
          const Radius.circular(99),
        );
        canvas.drawRRect(chip, Paint()..color = _blue.withValues(alpha: 0.1));
        label.paint(canvas, Offset(_pad + 8, labelY + 3));
      }

      // The vehicle, centred in the square at the right.
      const vehicleWidth = 92.0;
      final vehicleHeight = vehicleWidth * picked.height / picked.width;
      _image(
        canvas,
        picked,
        Offset(
          _width - height / 2 - vehicleWidth / 2,
          (height - vehicleHeight) / 2,
        ),
        width: vehicleWidth,
      );

      final picture = recorder.endRecording();
      final rendered = await picture.toImage(
        (_width * _scale).round(),
        (height * _scale).round(),
      );
      final bytes = await rendered.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return null;
      final file = File(
        '${Directory.systemTemp.path}/movezo_card_${notification.id}.png',
      );
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      return NotificationCardImage._(
        path: file.path,
        width: _width,
        height: height,
      );
    } catch (error) {
      AppLogger.pretty('Notification card not drawn', '$error');
      return null;
    }
  }

  /// Room for the text, left of the vehicle square.
  static double get _textWidth => _width - 150 - _pad;

  static TextPainter _text(
    String text,
    TextStyle style, {
    required int maxLines,
    double? width,
  }) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(maxWidth: width ?? _textWidth);

  static Future<ui.Image> _asset(String name) async {
    final data = await rootBundle.load(name);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    return (await codec.getNextFrame()).image;
  }

  static void _image(
    Canvas canvas,
    ui.Image image,
    Offset at, {
    double? width,
    double? height,
  }) {
    final ratio = image.width / image.height;
    final w = width ?? (height! * ratio);
    final h = height ?? (width! / ratio);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(at.dx, at.dy, w, h),
      Paint()..filterQuality = FilterQuality.high,
    );
  }
}
