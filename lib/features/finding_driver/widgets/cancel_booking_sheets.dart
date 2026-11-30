import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/widgets/legal_consent.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';

const _titleColor = Color(0xFF1F2937);
const _mutedColor = Color(0xFF4B5563);
const _errorColor = Color(0xFFD92D20);
const _blue = Color(0xFF1648FF);

TextStyle _style(double size, FontWeight weight, [Color color = _titleColor]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: Fonts.sizeFor(size, weight),
      fontWeight: weight,
      color: color,
      height: 1.35,
    );

/// A cancel reason: translation key + the slug sent as `reason`.
typedef CancelReasonOption = ({String labelKey, String reason});

/// Reasons while the app is still searching for a driver (supplied design).
const searchCancelReasons = <CancelReasonOption>[
  (
    labelKey: 'cancel_reason_driver_not_allocated',
    reason: 'driver_not_allocated',
  ),
  (labelKey: 'cancel_reason_changed_mind', reason: 'changed_my_mind'),
  (labelKey: 'cancel_reason_not_listed', reason: 'other'),
];

/// Reasons once a driver has been assigned.
const tripCancelReasons = <CancelReasonOption>[
  (labelKey: 'cancel_reason_driver_asked', reason: 'driver_asked_to_cancel'),
  (labelKey: 'cancel_reason_driver_late', reason: 'driver_taking_too_long'),
  (
    labelKey: 'cancel_reason_driver_unreachable',
    reason: 'driver_not_reachable',
  ),
  (
    labelKey: 'cancel_reason_vehicle_unsuitable',
    reason: 'vehicle_not_suitable',
  ),
  (labelKey: 'cancel_reason_changed_plans', reason: 'changed_plans'),
  (labelKey: 'cancel_reason_not_listed', reason: 'other'),
];

/// The reason the customer submitted.
typedef CancelReasonResult = ({String reason, String? note});

/// Step 1: "Please choose a reason for cancellation" — pick a reason, add an
/// optional comment, tap Submit. Returns null on Go Back / ✕ / dismiss.
Future<CancelReasonResult?> showCancelReasonSheet(
  BuildContext context, {
  required bool searching,
  bool free = false,
}) => showModalBottomSheet<CancelReasonResult>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  builder: (_) => CancelReasonSheet(
    reasons: searching ? searchCancelReasons : tripCancelReasons,
    free: free,
  ),
);

/// What the customer chose on the "Sorry to hear about that" popup.
enum CancelRetainChoice { cancelAnyway, keepBooking }

/// Step 2: "Sorry to hear about that, NAME" with **Cancel, anyway** and a
/// keep button whose label is [keepLabelKey] (Get Another Driver / Keep
/// Searching / Keep Booking). Returns null when dismissed (keep booking).
Future<CancelRetainChoice?> showCancelRetainSheet(
  BuildContext context, {
  required String? customerName,
  required String bodyKey,
  required String keepLabelKey,
}) => showModalBottomSheet<CancelRetainChoice>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  elevation: 0,
  builder: (_) => CancelRetainSheet(
    customerName: customerName,
    bodyKey: bodyKey,
    keepLabelKey: keepLabelKey,
  ),
);

class CancelReasonSheet extends StatefulWidget {
  const CancelReasonSheet({
    required this.reasons,
    this.free = false,
    super.key,
  });

  final List<CancelReasonOption> reasons;

  /// Cancelling now costs nothing, which the sheet says before confirming.
  final bool free;

  @override
  State<CancelReasonSheet> createState() => _CancelReasonSheetState();
}

/// Supplied design: floating round ✕ above the sheet, "Please choose a
/// reason for cancellation", plain radio rows, an always-visible optional
/// comment box, and a bottom bar with **Go Back** and **Submit**.
class _CancelReasonSheetState extends State<CancelReasonSheet> {
  final _commentController = TextEditingController();
  String? _reason;
  bool _showError = false;
  bool _showNoteError = false;

  /// "My reason is not listed" must be explained in 5 to 200 characters.
  static const _noteMin = 5;
  static const _noteMax = 200;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _reason;
    if (reason == null) {
      setState(() => _showError = true);
      return;
    }
    final comment = _commentController.text.trim();
    if (reason == 'other' && comment.length < _noteMin) {
      setState(() => _showNoteError = true);
      return;
    }
    Navigator.pop<CancelReasonResult>(context, (
      reason: reason,
      note: comment.isEmpty ? null : comment,
    ));
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.92,
    ),
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        key: const ValueKey('cancel-reason-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 20, bottom: 14),
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 2,
              child: InkWell(
                key: const ValueKey('cancel-reason-close'),
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context),
                child: const SizedBox.square(
                  dimension: 52,
                  child: AppImageIcon(
                    CommonImages.clear,
                    size: 26,
                    color: _titleColor,
                  ),
                ),
              ),
            ),
          ),
          Flexible(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Color(0xFFF7F8FA),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Center(child: _DriverCancelBadge()),
                          const SizedBox(height: 12),
                          Center(
                            child: Text(
                              'cancel_booking_title'.tr(),
                              key: const ValueKey('cancel-booking-title'),
                              textAlign: TextAlign.center,
                              style: _style(19, FontWeight.w700),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Center(
                            child: Text(
                              'cancel_reason_choose_title'.tr(),
                              textAlign: TextAlign.center,
                              style: _style(15, FontWeight.w400, _mutedColor),
                            ),
                          ),
                          if (widget.free) ...[
                            const SizedBox(height: 6),
                            Center(
                              child: Text(
                                'cancel_free_notice'.tr(),
                                key: const ValueKey('cancel-free-notice'),
                                textAlign: TextAlign.center,
                                style: _style(13, FontWeight.w700, _blue),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          for (final option in widget.reasons)
                            _ReasonRow(
                              key: ValueKey('cancel-reason-${option.reason}'),
                              label: option.labelKey.tr(),
                              selected: _reason == option.reason,
                              onTap: () => setState(() {
                                _reason = option.reason;
                                _showError = false;
                              }),
                            ),
                          if (_showError)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'cancel_reason_required'.tr(),
                                key: const ValueKey('cancel-reason-error'),
                                style: _style(12, FontWeight.w500, _errorColor),
                              ),
                            ),
                          // Figma CA-125: the comment box opens only for
                          // "Other (please specify)".
                          if (_reason == 'other') ...[
                            const SizedBox(height: 14),
                            TextField(
                              key: const ValueKey('cancel-reason-note'),
                              controller: _commentController,
                              // Figma CA-125: a counter under the box.
                              maxLength: _noteMax,
                              onChanged: (_) {
                                if (_showNoteError) {
                                  setState(() => _showNoteError = false);
                                }
                              },
                              minLines: 3,
                              maxLines: 5,
                              textCapitalization: TextCapitalization.sentences,
                              style: _style(15, FontWeight.w500),
                              decoration: InputDecoration(
                                hintText: 'cancel_reason_comment_hint'.tr(),
                                hintMaxLines: 2,
                                hintStyle: _style(
                                  15,
                                  FontWeight.w400,
                                  const Color(0xFF8A94A6),
                                ),
                                filled: true,
                                fillColor: const Color(0xFFF1F3F7),
                                contentPadding: const EdgeInsets.all(16),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: colorsecondary,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Center(
                            child: TextButton.icon(
                              key: const ValueKey('cancel-read-policy'),
                              onPressed: () => openLegalDocument(
                                context,
                                LegalDocument.cancellation,
                              ),
                              icon: Icon(
                                Icons.info_outline_rounded,
                                size: 16,
                                color: _mutedColor,
                              ),
                              label: Text(
                                'cancel_read_policy'.tr(),
                                style: _style(12, FontWeight.w500, _mutedColor)
                                    .copyWith(
                                      decoration: TextDecoration.underline,
                                    ),
                              ),
                            ),
                          ),
                          if (_showNoteError)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'v_cancel_other'.tr(),
                                key: const ValueKey('cancel-note-error'),
                                style: _style(12, FontWeight.w500, _errorColor),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  // Bottom action bar: rounded top, soft upward shadow.
                  _ActionBar(
                    children: [
                      Expanded(
                        child: _OutlinedButton(
                          key: const ValueKey('cancel-reason-go-back'),
                          label: 'keep_booking'.tr(),
                          onTap: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _FilledButton(
                          key: const ValueKey('cancel-reason-submit'),
                          label: 'cancel_now'.tr(),
                          onTap: _submit,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// White bottom bar with rounded top corners and an upward shadow.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.06),
          blurRadius: 16,
          offset: const Offset(0, -6),
        ),
      ],
    ),
    child: SafeArea(top: false, child: Row(children: children)),
  );
}

class CancelRetainSheet extends StatelessWidget {
  const CancelRetainSheet({
    required this.customerName,
    required this.bodyKey,
    required this.keepLabelKey,
    super.key,
  });

  final String? customerName;
  final String bodyKey;
  final String keepLabelKey;

  @override
  Widget build(BuildContext context) {
    final name = customerName?.trim() ?? '';
    return _SheetSurface(
      child: Column(
        key: const ValueKey('cancel-retain-sheet'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
            child: Column(
              children: [
                const _DriverCancelBadge(),
                const SizedBox(height: 16),
                Text(
                  name.isEmpty
                      ? 'cancel_retain_title'.tr()
                      : 'cancel_retain_title_name'.tr(args: [name]),
                  key: const ValueKey('cancel-retain-title'),
                  textAlign: TextAlign.center,
                  style: _style(19, FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  bodyKey.tr(),
                  textAlign: TextAlign.center,
                  style: _style(15, FontWeight.w400, _mutedColor),
                ),
                const SizedBox(height: 10),
                // Read-only link (T&C touchpoint: when the user cancels).
                LegalNotice(
                  lead: 'legal_cancel_notice'.tr(),
                  documents: const [LegalDocument.cancellation],
                  tail: '.',
                  fontSize: 12,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          // Bottom action panel: rounded top, soft upward shadow.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: _OutlinedButton(
                      key: const ValueKey('cancel-retain-cancel-anyway'),
                      label: 'cancel_anyway'.tr(),
                      onTap: () => Navigator.pop(
                        context,
                        CancelRetainChoice.cancelAnyway,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _FilledButton(
                      key: const ValueKey('cancel-retain-keep'),
                      label: keepLabelKey.tr(),
                      onTap: () => Navigator.pop(
                        context,
                        CancelRetainChoice.keepBooking,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Light grey rounded-top sheet body.
class _SheetSurface extends StatelessWidget {
  const _SheetSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
    ),
    child: Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFFF7F8FA),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(top: false, child: child),
    ),
  );
}

/// The red alert badge (`cancel_alert.png`) used on the cancel popups.
class _DriverCancelBadge extends StatelessWidget {
  const _DriverCancelBadge();

  @override
  Widget build(BuildContext context) => Image.asset(
    CommonImages.cancelAlert,
    key: const ValueKey('cancel-alert-icon'),
    width: 84,
    height: 84,
  );
}

/// Plain radio row: circle on the left, label after it (supplied design).
class _ReasonRow extends StatelessWidget {
  const _ReasonRow({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? _blue : const Color(0xFF374151),
                width: selected ? 7 : 2,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(label, style: _style(17, FontWeight.w500))),
        ],
      ),
    ),
  );
}

class _FilledButton extends StatelessWidget {
  const _FilledButton({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 50,
    child: FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: _blue,
        disabledBackgroundColor: const Color(0xFFE5E7EB),
        foregroundColor: Colors.white,
        disabledForegroundColor: const Color(0xFF9CA3AF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: _style(16, FontWeight.w700, Colors.white),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
  );
}

class _OutlinedButton extends StatelessWidget {
  const _OutlinedButton({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 50,
    child: OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: _blue,
        side: const BorderSide(color: _blue, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: _style(16, FontWeight.w700, _blue),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
  );
}

/// "The Shipment is Successfully Cancelled" (`cancel_shipment.png`) with a
/// single **Okay, Understood** button. Resolves when it is closed.
Future<void> showCancelSuccessDialog(BuildContext context) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (dialogContext) => Dialog(
    backgroundColor: Colors.white,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: Padding(
      key: const ValueKey('cancel-success-dialog'),
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(CommonImages.cancelShipment, width: 96, height: 96),
          const SizedBox(height: 14),
          Text(
            'cancel_success_title'.tr(),
            textAlign: TextAlign.center,
            style: _style(19, FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'cancel_success_body'.tr(),
            textAlign: TextAlign.center,
            style: _style(15, FontWeight.w400, _mutedColor),
          ),
          const SizedBox(height: 22),
          _FilledButton(
            key: const ValueKey('cancel-success-ok'),
            label: 'cancel_success_ok'.tr(),
            onTap: () => Navigator.pop(dialogContext),
          ),
        ],
      ),
    ),
  ),
);
