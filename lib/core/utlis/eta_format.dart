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

  /// Arrival clock time as "02:15 PM" from a server value: an ISO date-time
  /// (shown in the phone's local time), a 24-hour "14:15" / "14:15:00", or
  /// text already in 12-hour form. Returns null when [value] is not a clock
  /// time (for example "12 min"), so the caller can show it unchanged.
  static String? clock(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || text == '--') return null;
    final hhmm = RegExp(
      r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*([AaPp][Mm])?$',
    ).firstMatch(text);
    if (hhmm != null) {
      var hour = int.parse(hhmm.group(1)!);
      final minute = int.parse(hhmm.group(2)!);
      final period = hhmm.group(3)?.toUpperCase();
      if (minute > 59 || hour > 23 || (period != null && hour > 12)) {
        return null;
      }
      if (period == 'PM' && hour < 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;
      return clockOf(DateTime(2000, 1, 1, hour, minute));
    }
    if (text.contains('T') || RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(text)) {
      final parsed = DateTime.tryParse(text);
      if (parsed != null) return clockOf(parsed.toLocal());
    }
    return null;
  }

  /// "02:15 PM" for [time].
  static String clockOf(DateTime time) => DateFormat('hh:mm a').format(time);

  /// [value] as an arrival clock time when it is one, else as the server's
  /// own text marked approximate (e.g. "~12 min").
  static String arrivalText(String? value) => clock(value) ?? approxText(value);
}
