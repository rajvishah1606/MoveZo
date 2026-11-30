import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/services/published_content.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../office_shifting/provider/dispute_provider.dart';
import '../../support/model/support_catalog.dart';
import '../provider/finding_driver_provider.dart';

const _titleColor = Color(0xFF1F1F1F);
const _mutedColor = Color(0xFF4F4F53);
const _errorColor = Color(0xFFD92D20);

TextStyle _style(double size, FontWeight weight, [Color color = _titleColor]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: Fonts.sizeFor(size, weight),
      fontWeight: weight,
      color: color,
      height: 1.35,
    );

/// Quick issue → `POST /disputes` reason slug.
const _issues = <(String key, String reason)>[
  ('help_issue_driver_not_moving', SupportReason.delayedDelivery),
  ('help_issue_wrong_vehicle', SupportReason.other),
  ('help_issue_fare', SupportReason.incorrectCharges),
  ('help_issue_other', SupportReason.other),
];

/// Submits the chosen reason; returns the ticket reference on success, or
/// throws a user-facing message. Overridable in tests.
typedef HelpReasonSubmitter =
    Future<String?> Function({
      required int tripId,
      required String reason,
      required String description,
    });

/// Loads the support phone number (null when none is published).
typedef SupportPhoneLoader = Future<String?> Function();

/// P-14 "Need help with this shipment?": pick a quick issue, then
/// **Submit reason** (`POST /disputes` for the trip) or **Call support**
/// (dials the number in the published Help & Support content).
///
/// [tripId] defaults to the customer socket's current trip. Reasons can only
/// be submitted once a trip exists (after a driver is assigned), because the
/// dispute API is per trip.
Future<void> showShipmentHelpSheet(
  BuildContext context, {
  int? tripId,
  HelpReasonSubmitter? submitReason,
  SupportPhoneLoader? loadSupportPhone,
}) {
  int? resolvedTripId = tripId;
  if (resolvedTripId == null) {
    try {
      resolvedTripId = context.read<FindingDriverProvider>().tripId;
    } on ProviderNotFoundException {
      resolvedTripId = null;
    }
  }
  final messenger = ScaffoldMessenger.maybeOf(context);
  return showMovezoModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ShipmentHelpSheet(
      tripId: resolvedTripId,
      submitReason: submitReason ?? _submitDispute,
      loadSupportPhone: loadSupportPhone ?? loadPublishedSupportPhone,
      onSubmitted: (reference) => messenger?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            reference == null
                ? 'help_reason_submitted'.tr()
                : 'help_reason_submitted_ref'.tr(args: [reference]),
          ),
        ),
      ),
    ),
  );
}

Future<String?> _submitDispute({
  required int tripId,
  required String reason,
  required String description,
}) async {
  final provider = DisputeProvider();
  try {
    final ok = await provider.submit(
      tripId: tripId,
      reason: reason,
      description: description,
    );
    if (!ok) throw provider.errorMessage ?? 'help_reason_failed'.tr();
    return provider.lastReference;
  } finally {
    provider.dispose();
  }
}

/// First phone number in the published Help & Support content, e.g.
/// "Email support@movezo.in or call 1800-000-000." → `1800-000-000`.
Future<String?> loadPublishedSupportPhone() async {
  try {
    final items = await PublishedContentApi().helpAndSupport();
    for (final item in items) {
      final phone = supportPhoneFrom(item.content);
      if (phone != null) return phone;
    }
  } catch (_) {
    // No number → Call support explains it is unavailable.
  }
  return null;
}

/// Extracts a dialable phone number (8+ digits, optional +, spaces/dashes).
String? supportPhoneFrom(String text) {
  for (final match in RegExp(r'\+?\d[\d\s-]{6,}\d').allMatches(text)) {
    final raw = match.group(0)!.trim();
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 8 && digits.length <= 15) return raw;
  }
  return null;
}

class ShipmentHelpSheet extends StatefulWidget {
  const ShipmentHelpSheet({
    required this.tripId,
    required this.submitReason,
    required this.loadSupportPhone,
    this.onSubmitted,
    super.key,
  });

  final int? tripId;
  final HelpReasonSubmitter submitReason;
  final SupportPhoneLoader loadSupportPhone;

  /// Called with the ticket reference after the sheet closes on success.
  final ValueChanged<String?>? onSubmitted;

  @override
  State<ShipmentHelpSheet> createState() => _ShipmentHelpSheetState();
}

class _ShipmentHelpSheetState extends State<ShipmentHelpSheet> {
  final _detailsController = TextEditingController();
  String? _issue;
  bool _submitting = false;
  bool _calling = false;
  String? _error;
  late final Future<String?> _phone = widget.loadSupportPhone();

  bool get _needsDetails => _issue == 'help_issue_other';

  @override
  void initState() {
    super.initState();
    _detailsController.addListener(() {
      if (_error != null) setState(() => _error = null);
    });
  }

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final issue = _issue;
    if (issue == null || _submitting) return;
    final tripId = widget.tripId;
    if (tripId == null) {
      setState(() => _error = 'help_reason_needs_trip'.tr());
      return;
    }
    final details = _detailsController.text.trim();
    if (_needsDetails && details.isEmpty) {
      setState(() => _error = 'help_details_required'.tr());
      return;
    }
    final reason = _issues.firstWhere((entry) => entry.$1 == issue).$2;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final reference = await widget.submitReason(
        tripId: tripId,
        reason: reason,
        description: [issue.tr(), if (details.isNotEmpty) details].join('\n'),
      );
      if (!mounted) return;
      Navigator.pop(context);
      widget.onSubmitted?.call(reference);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = error is String ? error : 'help_reason_failed'.tr();
      });
    }
  }

  Future<void> _call() async {
    if (_calling) return;
    setState(() {
      _calling = true;
      _error = null;
    });
    final phone = await _phone;
    if (!mounted) return;
    if (phone == null) {
      setState(() {
        _calling = false;
        _error = 'help_support_phone_unavailable'.tr();
      });
      return;
    }
    final dialable = phone.replaceAll(RegExp(r'[^\d+]'), '');
    var launched = false;
    try {
      launched = await launchUrl(Uri(scheme: 'tel', path: dialable));
    } catch (_) {
      launched = false;
    }
    if (!mounted) return;
    setState(() {
      _calling = false;
      if (!launched) _error = 'call_dialer_failed'.tr();
    });
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        25,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'help_sheet_title'.tr(),
                    style: _style(16, FontWeight.w700),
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
            Text(
              'help_quick_issues'.tr(),
              style: _style(12, FontWeight.w700, _mutedColor),
            ),
            const SizedBox(height: 8),
            for (final (key, _) in _issues)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _IssueRow(
                  key: ValueKey('help-issue-$key'),
                  label: key.tr(),
                  selected: _issue == key,
                  onTap: _submitting
                      ? null
                      : () => setState(() {
                          _issue = key;
                          _error = null;
                        }),
                ),
              ),
            if (_needsDetails) ...[
              const SizedBox(height: 4),
              TextField(
                key: const ValueKey('help-details'),
                controller: _detailsController,
                enabled: !_submitting,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: _style(14, FontWeight.w500),
                decoration: InputDecoration(
                  hintText: 'help_details_hint'.tr(),
                  hintStyle: _style(14, FontWeight.w400, _mutedColor),
                  filled: true,
                  fillColor: const Color(0xFFF8F8F8),
                  contentPadding: const EdgeInsets.all(14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: colorsecondary, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_error != null) ...[
              const SizedBox(height: 4),
              Text(
                _error!,
                key: const ValueKey('help-error'),
                style: _style(12, FontWeight.w500, _errorColor),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SheetButton.filled(
                    key: const ValueKey('help-submit-reason'),
                    icon: Icons.send_rounded,
                    label: 'help_submit_reason'.tr(),
                    loading: _submitting,
                    onTap: _issue == null || _submitting ? null : _submit,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SheetButton.outlined(
                    key: const ValueKey('help-call-support'),
                    icon: Icons.call_outlined,
                    label: 'help_call_support'.tr(),
                    loading: _calling,
                    onTap: _calling ? null : _call,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _IssueRow extends StatelessWidget {
  const _IssueRow({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFF5F7FE) : const Color(0xFFF8F8F8),
        border: Border.all(
          color: selected ? colorsecondary : Colors.transparent,
          width: 1.5,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: _style(14, FontWeight.w500))),
          Icon(
            selected ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 20,
            color: selected ? colorsecondary : const Color(0xFFBDBDBD),
          ),
        ],
      ),
    ),
  );
}

/// 45 px sheet action: blue gradient (filled) or blue outline, grey when
/// disabled, spinner while busy.
class _SheetButton extends StatelessWidget {
  const _SheetButton.filled({
    required this.icon,
    required this.label,
    required this.onTap,
    this.loading = false,
    super.key,
  }) : filled = true;

  const _SheetButton.outlined({
    required this.icon,
    required this.label,
    required this.onTap,
    this.loading = false,
    super.key,
  }) : filled = false;

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final foreground = filled
        ? (enabled || loading ? Colors.white : const Color(0xFF9E9E9E))
        : (enabled ? colorsecondary : const Color(0xFF9E9E9E));
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Ink(
          height: 45,
          decoration: BoxDecoration(
            gradient: filled && (enabled || loading)
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF1648FF), Color(0xFF262AC1)],
                  )
                : null,
            color: filled && !(enabled || loading)
                ? const Color(0xFFEDEDED)
                : (filled ? null : Colors.white),
            border: filled
                ? null
                : Border.all(
                    color: enabled ? colorsecondary : const Color(0xFFDADADA),
                    width: 1.4,
                  ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: foreground,
                  ),
                )
              else
                Icon(icon, size: 18, color: foreground),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _style(14, FontWeight.w700, foreground),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
