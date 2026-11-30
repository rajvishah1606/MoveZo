import 'package:easy_localization/easy_localization.dart';

/// Shared wording for estimated arrival times, so every ETA reads as an
/// estimate ("~15 min", "ETA 3:40–3:50 PM") rather than an exact promise.
class EtaFormat {
  const EtaFormat._();

  /// Width of the arrival window shown to the customer.
  static const Duration windowLength = Duration(minutes: 10);

  /// "~15 min" (never below 1 min).
  static String approxMinutes(int minutes) =>
      'eta_approx_min'.tr(args: ['${minutes < 1 ? 1 : minutes}']);

  /// "3:40–3:50 PM": [arrival] rounded down to 5 minutes, plus
  /// [windowLength]. Repeats AM/PM only when the window crosses it. With
  /// [now], a window never starts in the past.
  static String arrivalWindow(DateTime arrival, {DateTime? now}) {
    var start = DateTime(
      arrival.year,
      arrival.month,
      arrival.day,
      arrival.hour,
      arrival.minute - arrival.minute % 5,
    );
    if (now != null) {
      final earliest = DateTime(
        now.year,
        now.month,
        now.day,
        now.hour,
        now.minute,
      );
      if (start.isBefore(earliest)) start = earliest;
    }
    final end = start.add(windowLength);
    final samePeriod = (start.hour < 12) == (end.hour < 12);
    final from = DateFormat(samePeriod ? 'h:mm' : 'h:mm a').format(start);
    return '$from–${DateFormat('h:mm a').format(end)}';
  }

  /// "ETA 3:40–3:50 PM".
  static String windowLabel(DateTime arrival, {DateTime? now}) =>
      'eta_window'.tr(args: [arrivalWindow(arrival, now: now)]);

  /// Marks a server-supplied ETA text (e.g. "02:15 PM") as approximate.
  static String approxText(String? text) {
    final value = text?.trim() ?? '';
    if (value.isEmpty || value == '--' || value.startsWith('~')) return value;
    return '~$value';
  }
}
