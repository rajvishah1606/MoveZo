import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/delivery_slot.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../routes/app_navigator.dart';
import '../../office_shifting/widgets/office_flow_widgets.dart';

/// Opens Schedule pickup and returns the start of the chosen 2-hour slot, or
/// null when the customer goes back.
Future<DateTime?> pickDeliverySlot(
  BuildContext context, {
  DateTime? initial,
  String? pickupAddress,
  String? dropAddress,
}) => AppNavigator.pushRoute<DateTime>(
  context,
  MaterialPageRoute(
    builder: (_) => SchedulePickupScreen(
      initial: initial,
      pickupAddress: pickupAddress,
      dropAddress: dropAddress,
    ),
  ),
);

const _titleColor = Color(0xFF1F1F1F);
const _mutedColor = Color(0xFF75787E);
const _borderColor = Color(0xFFE5E7EB);

TextStyle _style(double size, FontWeight weight, [Color color = _titleColor]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.3,
    );

/// Schedule pickup (spec Mock C-5): a day from today to a week ahead and a
/// 2-hour slot. Slots starting within the next hour are not shown.
class SchedulePickupScreen extends StatefulWidget {
  const SchedulePickupScreen({
    super.key,
    this.initial,
    this.pickupAddress,
    this.dropAddress,
    this.now = DateTime.now,
  });

  /// The slot already chosen for this booking.
  final DateTime? initial;
  final String? pickupAddress;
  final String? dropAddress;

  /// Clock, overridable in tests.
  final DateTime Function() now;

  @override
  State<SchedulePickupScreen> createState() => _SchedulePickupScreenState();
}

class _SchedulePickupScreenState extends State<SchedulePickupScreen> {
  late DateTime _day;
  DateTime? _slot;

  /// Said above the button when the chosen slot closed while on this screen.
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
          );
  }

  void _confirm() {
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

  /// "Sat" in the app's language, whose date names load with its localizations
  /// (`en_US` is built in).
  String _weekday(DateTime day) {
    final language = Localizations.localeOf(context).languageCode;
    return DateFormat('E', language == 'en' ? 'en_US' : language).format(day);
  }

  /// "Sat 29, 10 AM–12 PM".
  String _confirmLabel(DateTime slot) =>
      '${_weekday(slot)} ${slot.day}, ${DeliverySlots.range(slot)}';

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    // Every slot of the day; the ones starting within the lead time are
    // greyed out ("Too soon") instead of vanishing.
    final openSlots = DeliverySlots.openOn(_day, now: now);
    final slots = [
      for (final hour in DeliverySlots.startHours)
        DateTime(_day.year, _day.month, _day.day, hour),
    ];
    final slot = _slot;
    // "Area → Area": the first part of each address.
    final route = [widget.pickupAddress, widget.dropAddress]
        .map((address) => address?.split(',').first.trim() ?? '')
        .where((area) => area.isNotEmpty)
        .join(' → ');
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        titleWidget: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'schedule_slot_title'.tr(),
              style: _style(17, FontWeight.w700),
            ),
            if (route.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  route,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _style(12, FontWeight.w400, _mutedColor),
                ),
              ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: MovezoLayout.pageHorizontalPadding,
          vertical: 12,
        ),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (index, day) in DeliverySlots.days(
                  now: now,
                ).indexed) ...[
                  if (index > 0) const SizedBox(width: 8),
                  _Choice(
                    key: ValueKey('schedule-day-$index'),
                    width: 58,
                    height: 56,
                    selected: day == _day,
                    onTap: () => setState(() {
                      if (day != _day) _slot = null;
                      _day = day;
                      _error = null;
                    }),
                    label:
                        '${index == 0 ? 'order_today'.tr() : _weekday(day)}'
                        '\n${day.day}',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'schedule_slot_caption'.tr(),
            style: _style(13, FontWeight.w400, _mutedColor),
          ),
          const SizedBox(height: 10),
          if (openSlots.isEmpty)
            Text(
              'schedule_slot_none'.tr(),
              key: const ValueKey('schedule-no-slots'),
              style: _style(14, FontWeight.w700),
            )
          else
            const SizedBox.shrink(),
          if (openSlots.isNotEmpty)
            LayoutBuilder(
              builder: (context, box) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final start in slots)
                    _Choice(
                      key: ValueKey('schedule-slot-${start.hour}'),
                      // Three to a row.
                      width: (box.maxWidth - 16) / 3,
                      height: 44,
                      selected: start == slot,
                      enabled: openSlots.contains(start),
                      onTap: () => setState(() {
                        _slot = start;
                        _error = null;
                      }),
                      label: DeliverySlots.range(start),
                      hint: openSlots.contains(start)
                          ? null
                          : 'schedule_slot_too_soon'.tr(),
                    ),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: OfficePrimaryButton(
          key: const ValueKey('schedule-confirm'),
          label: slot == null
              ? 'schedule_slot_pick'.tr()
              : 'schedule_slot_confirm'.tr(
                  args: [_confirmLabel(slot).localizeDigits(context)],
                ),
          enabled: slot != null,
          errorMessage: _error,
          onPressed: _confirm,
        ),
      ),
    );
  }
}

/// A day or slot box; blue when chosen.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.width,
    required this.height,
    this.enabled = true,
    this.hint,
    super.key,
  });

  /// False greys the box out and ignores taps.
  final bool enabled;

  /// Small line under the label ("Too soon").
  final String? hint;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected
          ? colorsecondary
          : enabled
          ? Colors.white
          : const Color(0xFFF3F4F6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: selected ? colorsecondary : _borderColor),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: width,
          height: height,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label.localizeDigits(context),
                      textAlign: TextAlign.center,
                      style: _style(
                        13,
                        FontWeight.w700,
                        selected
                            ? Colors.white
                            : enabled
                            ? _titleColor
                            : const Color(0xFF9CA3AF),
                      ),
                    ),
                    if (hint != null)
                      Text(
                        hint!,
                        style: _style(
                          10,
                          FontWeight.w400,
                          const Color(0xFF9CA3AF),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
