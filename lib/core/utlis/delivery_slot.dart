import 'package:intl/intl.dart';

/// The 2-hour pickup slots of Scheduled delivery (Flex 15 and Scheduled
/// Delivery spec v1.2, B1). The slot times and the 60-minute lead are admin
/// settings with no API yet, so the spec's defaults are used.
abstract final class DeliverySlots {
  /// 8–10, 10–12, 12–2, 2–4, 4–6 and 6–8.
  static const List<int> startHours = [8, 10, 12, 14, 16, 18];
  static const Duration length = Duration(hours: 2);

  /// Pickups can be booked from today to this many days ahead.
  static const int daysAhead = 7;

  /// A slot must start at least this long from now.
  static const Duration lead = Duration(minutes: 60);

  /// Today and the [daysAhead] days after it.
  static List<DateTime> days({DateTime? now}) {
    final today = now ?? DateTime.now();
    return [
      for (var i = 0; i <= daysAhead; i++)
        DateTime(today.year, today.month, today.day + i),
    ];
  }

  static bool isOpen(DateTime start, {DateTime? now}) =>
      !start.isBefore((now ?? DateTime.now()).add(lead));

  /// The slot starts on [day] that can still be booked.
  static List<DateTime> openOn(DateTime day, {DateTime? now}) => [
    for (final hour in startHours)
      if (isOpen(DateTime(day.year, day.month, day.day, hour), now: now))
        DateTime(day.year, day.month, day.day, hour),
  ];

  static bool isSlotStart(DateTime time) {
    final local = time.toLocal();
    return startHours.contains(local.hour) &&
        local.minute == 0 &&
        local.second == 0 &&
        local.millisecond == 0;
  }

  /// "8–10 AM", "10 AM–12 PM".
  static String range(DateTime start) {
    final from = start.toLocal();
    final to = from.add(length);
    String period(DateTime time) => time.hour < 12 ? 'AM' : 'PM';
    String hour(DateTime time) =>
        '${time.hour % 12 == 0 ? 12 : time.hour % 12}';
    final first = period(from) == period(to)
        ? hour(from)
        : '${hour(from)} ${period(from)}';
    return '$first–${hour(to)} ${period(to)}';
  }

  /// [time] with its day: the slot ("29 Nov, 10 AM–12 PM") when it is the
  /// start of one, otherwise the clock time ("29 Nov, 10:30 AM").
  static String describe(DateTime time) {
    final local = time.toLocal();
    final clock = isSlotStart(local)
        ? range(local)
        : DateFormat('h:mm a', 'en_US').format(local);
    return '${DateFormat('d MMM', 'en_US').format(local)}, $clock';
  }
}
