import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../constants/common_font.dart';
import 'movezo_bottom_sheet.dart';

/// Info popups from the Figma audit sheet ("Popup Content" tab). Each value's
/// title/body live in the translation files as `info_<key>_title` and
/// `info_<key>_body`; the trailing comment is the sheet's popup ID.
enum MovezoInfo {
  weight('weight'), // P-04
  goodsType('goods_type'), // P-05
  fragile('fragile'), // P-06
  pickupFlexibility('pickup_flexibility'), // P-07
  officePickupFlexibility('office_pickup_flexibility'), // P-21
  heavyAssets('heavy_assets'), // P-23
  itService('it_service'), // P-24
  officeTimeSlot('office_time_slot'), // P-25
  officeMoveDate('office_move_date'), // P-26
  buildingAccess('building_access'), // P-27
  surveySlot('survey_slot'), // CA-86
  homePickupFlexibility('home_pickup_flexibility'), // P-21, Home wording
  homeTimeSlot('home_time_slot'), // P-25 without office-only lines
  homeMoveDate('home_move_date'), // P-26 without the survey line
  scheduleDate('schedule_date'), // Choose your service › Select Date
  scheduleSlot('schedule_slot'); // Choose your service › Preferred Time Slot

  const MovezoInfo(this.key);
  final String key;

  String get title => 'info_${key}_title'.tr();
  String get body => 'info_${key}_body'.tr();
}

/// The Figma "Info Circle" (i) icon. Tapping opens [info]'s bottom sheet.
/// The tap target is padded to [tapSize] without changing the icon's layout
/// footprint, so it can sit inline next to small captions.
class MovezoInfoButton extends StatelessWidget {
  const MovezoInfoButton({
    required MovezoInfo this.info,
    this.size = 10,
    this.tapSize = 32,
    super.key,
  }) : onTap = null,
       semanticLabel = null;

  /// Same icon for popups whose content is not a [MovezoInfo] entry, such as
  /// the per-vehicle specification sheet.
  const MovezoInfoButton.custom({
    required VoidCallback this.onTap,
    required String this.semanticLabel,
    this.size = 10,
    this.tapSize = 32,
    super.key,
  }) : info = null;

  static const iconAsset = 'assets/images/info_circle.svg';

  final MovezoInfo? info;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final double size;
  final double tapSize;

  @override
  Widget build(BuildContext context) => _WideTapTarget(
    tapSize: tapSize,
    child: Semantics(
      button: true,
      label: semanticLabel ?? info!.title,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap ?? () => showMovezoInfoSheet(context, info!),
        child: SizedBox(
          width: size,
          height: size,
          child: SvgPicture.asset(iconAsset, width: size, height: size),
        ),
      ),
    ),
  );
}

/// Keeps the child's layout size but also accepts taps within a [tapSize]
/// square around it (as far as the parent reaches). An `OverflowBox` cannot:
/// Flutter ignores taps outside a box's own size.
class _WideTapTarget extends SingleChildRenderObjectWidget {
  const _WideTapTarget({required this.tapSize, required super.child});

  final double tapSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWideTapTarget(tapSize);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderWideTapTarget renderObject,
  ) => renderObject.tapSize = tapSize;
}

class _RenderWideTapTarget extends RenderProxyBox {
  _RenderWideTapTarget(this.tapSize);

  double tapSize;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final centre = size.center(Offset.zero);
    final target = Rect.fromCenter(
      center: centre,
      width: tapSize,
      height: tapSize,
    );
    if (!target.contains(position)) return false;
    // A tap in the margin counts as one on the middle of the child.
    return child?.hitTest(
          result,
          position: size.contains(position) ? position : centre,
        ) ??
        false;
  }
}

/// Bottom sheet for an info popup: title, close button, the sheet's body
/// copy and a single "Got it" action that closes it.
Future<void> showMovezoInfoSheet(BuildContext context, MovezoInfo info) =>
    showMovezoModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _MovezoInfoSheet(info: info),
    );

const _infoText = Color(0xFF1F1F1F);
const _infoMuted = Color(0xFF4F4F53);

TextStyle _infoStyle(
  double size,
  FontWeight weight, [
  Color color = _infoText,
]) => TextStyle(
  fontFamily: Fonts.fontFamily,
  fontSize: Fonts.sizeFor(size, weight),
  fontWeight: weight,
  color: color,
  height: 1.35,
);

class _MovezoInfoSheet extends StatelessWidget {
  const _MovezoInfoSheet({required this.info});
  final MovezoInfo info;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 25, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    info.title,
                    style: _infoStyle(16, FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 12),
                InkWell(
                  onTap: () => Navigator.pop(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFEDEDED)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const AppImageIcon(CommonImages.clear, size: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(child: InfoBody(text: info.body)),
            ),
            const SizedBox(height: 20),
            MovezoSheetPrimaryButton(
              label: 'info_got_it'.tr(),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Renders the sheet's body copy: blank lines separate paragraphs, `• `
/// lines become bullets and consecutive `A → B` lines become one bordered
/// two-column table.
class InfoBody extends StatelessWidget {
  const InfoBody({required this.text, super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    final tableRows = <List<String>>[];
    void flushTable() {
      if (tableRows.isEmpty) return;
      children.add(_InfoTable(rows: List.of(tableRows)));
      tableRows.clear();
    }

    for (final line in text.split('\n')) {
      final value = line.trim();
      if (value.contains('→') && !value.startsWith('•')) {
        final parts = value.split('→');
        tableRows.add([parts.first.trim(), parts.sublist(1).join('→').trim()]);
        continue;
      }
      flushTable();
      if (value.isEmpty) {
        children.add(const SizedBox(height: 10));
      } else if (value.startsWith('•')) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: _infoStyle(12, FontWeight.w700)),
                Expanded(
                  child: Text(
                    value.substring(1).trim(),
                    style: _infoStyle(12, FontWeight.w400, _infoMuted),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              value,
              style: _infoStyle(12, FontWeight.w400, _infoMuted),
            ),
          ),
        );
      }
    }
    flushTable();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

/// `A → B` rows as one card: tinted rows split by hairlines, the left value
/// muted and the right value bold, both vertically centred.
class _InfoTable extends StatelessWidget {
  const _InfoTable({required this.rows});
  final List<List<String>> rows;

  static const _border = Color(0xFFE4E7F5);

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xFFF6F7FF),
      border: Border.all(color: _border),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) const Divider(height: 1, thickness: 1, color: _border),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    row[0],
                    style: _infoStyle(13, FontWeight.w500, _infoMuted),
                  ),
                ),
                const SizedBox(width: 12),
                Text(row[1], style: _infoStyle(13, FontWeight.w700)),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// Same gradient CTA as the Home/Office primary buttons.
class MovezoSheetPrimaryButton extends StatelessWidget {
  const MovezoSheetPrimaryButton({
    required this.label,
    required this.onPressed,
    this.busy = false,
    super.key,
  });
  final String label;

  /// Null greys the button out and ignores taps.
  final VoidCallback? onPressed;

  /// Shows a spinner in place of the label and ignores taps.
  final bool busy;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: busy ? null : onPressed,
      borderRadius: BorderRadius.circular(10),
      child: Ink(
        height: 45,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: onPressed == null && !busy
                ? const [Color(0xFFB8BCC8), Color(0xFFA3A7B5)]
                : const [Color(0xFF1648FF), Color(0xFF262AC1)],
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  label,
                  style: _infoStyle(16, FontWeight.w700, Colors.white),
                ),
        ),
      ),
    ),
  );
}
