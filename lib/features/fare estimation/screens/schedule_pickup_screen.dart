import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/utlis/delivery_slot.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/movezo_info_button.dart';

/// Opens the "Choose your service" sheet (Figma Customer App › Booking
/// Scheduled!, frame iPhone 17 - 159) and returns the start of the chosen
/// 2-hour slot, or null when the customer closes it.
///
/// [pickupAddress] and [dropAddress] are kept for the callers; the sheet does
/// not show them.
Future<DateTime?> pickDeliverySlot(
  BuildContext context, {
  DateTime? initial,
  String? pickupAddress,
  String? dropAddress,
}) => showMovezoModalBottomSheet<DateTime>(
  context: context,
  isScrollControlled: true,
  builder: (_) => SchedulePickupSheet(initial: initial),
);

const _title = Color(0xFF1F1F1F);
const _muted = Color(0xFF75787E);
const _disabled = Color(0xFF9CA3AF);

TextStyle _style(double size, FontWeight weight, [Color color = _title]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.25,
    );

/// Select Date (today to a week ahead) and Preferred Time Slot (2-hour
/// slots; those starting within the next hour are greyed out), then Next.
class SchedulePickupSheet extends StatefulWidget {
  const SchedulePickupSheet({super.key, this.initial, this.now = DateTime.now});

  /// The slot already chosen for this booking.
  final DateTime? initial;

  /// Clock, overridable in tests.
  final DateTime Function() now;

  @override
  State<SchedulePickupSheet> createState() => _SchedulePickupSheetState();
}

class _SchedulePickupSheetState extends State<SchedulePickupSheet> {
  late DateTime _day;
  DateTime? _slot;

  /// Shown above Next when the chosen slot closed while the sheet was open.
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = widget.now();
    final days = DeliverySlots.days(now: now);
    final initial = widget.initial?.toLocal();
    final keep =
        initial != null &&
        DeliverySlots.isSlotStart(initial) &&
        DeliverySlots.isOpen(initial, now: now) &&
        days.contains(DateUtils.dateOnly(initial));
    _slot = keep ? initial : null;
    // Otherwise the first day that still has a slot.
    _day = keep
        ? DateUtils.dateOnly(initial)
        : days.firstWhere(
            (day) => DeliverySlots.openOn(day, now: now).isNotEmpty,
            orElse: () => days.first,
          );
  }

  String get _locale {
    final language = Localizations.localeOf(context).languageCode;
    return language == 'en' ? 'en_US' : language;
  }

  void _selectDay(DateTime day) => setState(() {
    if (day != _day) _slot = null;
    _day = day;
    _error = null;
  });

  /// Calendar button: any day in the bookable range.
  Future<void> _pickDate() async {
    final days = DeliverySlots.days(now: widget.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: days.first,
      lastDate: days.last,
    );
    if (picked != null && mounted) _selectDay(DateUtils.dateOnly(picked));
  }

  /// Clock button: picks the slot that contains the chosen time.
  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_slot ?? DateTime(2000, 1, 1, 10)),
    );
    if (picked == null || !mounted) return;
    final hours = DeliverySlots.startHours;
    final start = hours.lastWhere(
      (hour) => hour <= picked.hour,
      orElse: () => hours.first,
    );
    final slot = DateTime(_day.year, _day.month, _day.day, start);
    setState(() {
      if (DeliverySlots.isOpen(slot, now: widget.now())) {
        _slot = slot;
        _error = null;
      } else {
        _error = 'v_schedule_lead'.tr();
      }
    });
  }

  void _next() {
    final slot = _slot;
    if (slot == null) return;
    if (!DeliverySlots.isOpen(slot, now: widget.now())) {
      setState(() {
        _slot = null;
        _error = 'v_schedule_lead'.tr();
      });
      return;
    }
    Navigator.pop(context, slot);
  }

  static const _visibleDays = 5;
  static const _visibleSlots = 4;

  /// "9:00 AM –\n11:00 AM" (two lines, as in Figma).
  static String _slotLabel(DateTime start) {
    final clock = DateFormat('h:mm a', 'en_US');
    return '${clock.format(start)} –\n'
        '${clock.format(start.add(DeliverySlots.length))}';
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    final days = DeliverySlots.days(now: now);
    final openSlots = DeliverySlots.openOn(_day, now: now);
    final allSlots = [
      for (final hour in DeliverySlots.startHours)
        DateTime(_day.year, _day.month, _day.day, hour),
    ];
    // Figma fits five days and four slots beside the calendar / clock
    // buttons; the rest are reached with those buttons. The chosen one is
    // always in view, and slots start from the first that can be booked.
    final dayIndex = days.indexOf(_day);
    final dayStart = (dayIndex < _visibleDays ? 0 : dayIndex - _visibleDays + 1)
        .clamp(0, days.length - _visibleDays);
    final visibleDays = days.sublist(dayStart, dayStart + _visibleDays);
    final slotIndex = _slot == null ? -1 : allSlots.indexOf(_slot!);
    var slotStart = openSlots.isEmpty
        ? allSlots.length - _visibleSlots
        : allSlots.indexOf(openSlots.first);
    if (slotIndex >= 0 && slotIndex < slotStart) slotStart = slotIndex;
    if (slotIndex >= slotStart + _visibleSlots) {
      slotStart = slotIndex - _visibleSlots + 1;
    }
    slotStart = slotStart.clamp(0, allSlots.length - _visibleSlots);
    final slots = allSlots.sublist(slotStart, slotStart + _visibleSlots);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const ValueKey('schedule-sheet'),
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'schedule_sheet_title'.tr(),
                        style: _style(20, FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'schedule_sheet_subtitle'.tr(),
                        style: _style(14, FontWeight.w400, _muted),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  key: const ValueKey('schedule-close'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFEFEFEF)),
                    ),
                    child: const Icon(Icons.close, size: 20, color: _title),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _Section(
              title: 'schedule_select_date'.tr(),
              info: MovezoInfo.scheduleDate,
              buttonKey: const ValueKey('schedule-calendar'),
              buttonIcon: CommonImages.calendar_icon,
              onButton: _pickDate,
              children: [
                for (final day in visibleDays)
                  _Chip(
                    key: ValueKey('schedule-day-${days.indexOf(day)}'),
                    selected: day == _day,
                    onTap: () => _selectDay(day),
                    title: day == days.first
                        ? 'order_today'.tr()
                        : DateFormat('E', _locale).format(day),
                    subtitle: DateFormat('d MMM', _locale).format(day),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _Section(
              title: 'schedule_preferred_slot'.tr(),
              info: MovezoInfo.scheduleSlot,
              buttonKey: const ValueKey('schedule-clock'),
              buttonIcon: CommonImages.clock_Circle,
              onButton: _pickTime,
              children: [
                for (final start in slots)
                  _Chip(
                    key: ValueKey('schedule-slot-${start.hour}'),
                    selected: start == _slot,
                    enabled: openSlots.contains(start),
                    onTap: () => setState(() {
                      _slot = start;
                      _error = null;
                    }),
                    title: _slotLabel(start),
                    subtitle: openSlots.contains(start)
                        ? null
                        : 'schedule_slot_too_soon'.tr(),
                    bold: false,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'schedule_driver_assigned_note'.tr(),
                textAlign: TextAlign.center,
                style: _style(Fonts.sizeRegular, FontWeight.w400),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                key: const ValueKey('schedule-error'),
                style: _style(
                  Fonts.sizeRegular,
                  FontWeight.w500,
                  Theme.of(context).colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('schedule-confirm'),
                borderRadius: BorderRadius.circular(12),
                onTap: _slot == null ? null : _next,
                child: Ink(
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: _slot == null
                          ? const [Color(0xFFB8BCC8), Color(0xFFA3A7B5)]
                          : const [Color(0xFF1648FF), Color(0xFF262AC1)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'schedule_next'.tr(),
                        style: _style(17, FontWeight.w700, Colors.white),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward,
                        color: Colors.white,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grey box: title with (i), a scrolling chip row and a dark square button.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.info,
    required this.buttonKey,
    required this.buttonIcon,
    required this.onButton,
    required this.children,
  });

  final String title;
  final MovezoInfo info;
  final Key buttonKey;
  final String buttonIcon;
  final VoidCallback onButton;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFAFAFB),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(title, style: _style(Fonts.sizeBold, FontWeight.w700)),
            const SizedBox(width: 4),
            MovezoInfoButton(info: info, size: 14),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const SizedBox(width: 6),
              Expanded(child: child),
            ],
            const SizedBox(width: 8),
            InkWell(
              key: buttonKey,
              onTap: onButton,
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _title,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Image.asset(
                  buttonIcon,
                  width: 24,
                  height: 24,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Day or slot box: white with a grey border, or light blue with a blue
/// border when chosen; greyed out when [enabled] is false.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.enabled = true,
    this.bold = true,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final bool enabled;
  final bool bold;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? _title : _disabled;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFFEFF1FD)
                : enabled
                ? const Color(0xFFFEFEFE)
                : const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: selected
                  ? const Color(0xFF1648FF)
                  : const Color(0xFFD7D7D7),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title.localizeDigits(context),
                  textAlign: TextAlign.center,
                  style: _style(
                    bold ? Fonts.sizeBold : 12,
                    bold ? FontWeight.w700 : FontWeight.w500,
                    color,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!.localizeDigits(context),
                    style: _style(Fonts.sizeRegular, FontWeight.w400, color),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
