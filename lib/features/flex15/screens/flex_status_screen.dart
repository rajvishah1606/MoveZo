import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/legal_consent.dart';
import '../../../routes/app_navigator.dart';
import '../../finding_driver/screens/finding_driver_screen.dart';
import '../../finding_driver/widgets/booking_menu_actions.dart';
import '../../office_shifting/widgets/office_flow_widgets.dart';
import '../model/flex_models.dart';
import '../provider/flex_status_provider.dart';
import '../widgets/flex_sheets.dart';

const _purpleBorder = Color(0xFFA990F0);
const _greenSoft = Color(0xFFEFFAF2);
const _greenBorder = Color(0xFFA8E0B8);
const _amber = Color(0xFF8A5A00);
const _amberSoft = Color(0xFFFFF7E6);
const _amberBorder = Color(0xFFF2D59B);
const _ink = Color(0xFF1F1F1F);
const _muted = Color(0xFF6F6F6F);
const _line = Color(0xFFE6E6EA);

TextStyle _style(double size, FontWeight weight, [Color color = _ink]) =>
    TextStyle(
      fontFamily: Fonts.fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.35,
    );

/// Track Shipment for a Flex booking (spec mocks C-2 and C-3): matching
/// countdown before a partner is assigned, then the matched or no-match
/// result. The server decides the state; Send now and Cancel are offered
/// while it is matching.
class FlexStatusScreen extends StatelessWidget {
  const FlexStatusScreen({
    required this.loadId,
    this.windowEndsAt,
    this.farePaise,
    this.windowMinutes = 15,
    this.vehicleName,
    this.provider,
    super.key,
  });

  final String loadId;
  final DateTime? windowEndsAt;

  /// Normal fare of the booking; amounts are hidden without it.
  final int? farePaise;
  final int windowMinutes;
  final String? vehicleName;

  /// Injected in tests; the screen otherwise owns its provider.
  final FlexStatusProvider? provider;

  @override
  Widget build(BuildContext context) {
    final view = _FlexStatusView(
      farePaise: farePaise,
      windowMinutes: windowMinutes,
      vehicleName: vehicleName,
    );
    final injected = provider;
    if (injected != null) {
      return ChangeNotifierProvider.value(value: injected, child: view);
    }
    return ChangeNotifierProvider(
      create: (_) =>
          FlexStatusProvider(loadId: loadId, initialWindowEndsAt: windowEndsAt)
            ..start(),
      child: view,
    );
  }
}

class _FlexStatusView extends StatefulWidget {
  const _FlexStatusView({
    required this.farePaise,
    required this.windowMinutes,
    required this.vehicleName,
  });

  final int? farePaise;
  final int windowMinutes;
  final String? vehicleName;

  @override
  State<_FlexStatusView> createState() => _FlexStatusViewState();
}

class _FlexStatusViewState extends State<_FlexStatusView> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Display-only: re-renders the remaining time. Window state itself
    // always comes from the server.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _sendNow(FlexStatusProvider provider) async {
    final confirmed = await showFlexSendNowSheet(
      context,
      farePaise: widget.farePaise,
    );
    if (!confirmed || !mounted) return;
    final ok = await provider.sendNow();
    final error = provider.error;
    if (!mounted || ok || error == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          // A translation key, or the server's own message.
          content: Text(
            error == 'flex_send_now_unavailable' ? error.tr() : error,
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FlexStatusProvider>();
    final status = provider.status;
    final sentNow = provider.sentNow || status?.state == FlexState.sentNow;
    final cancelled = status?.state == FlexState.cancelled;
    final matched = !sentNow && (status?.isMatched ?? false);
    final unmatched =
        !sentNow && !matched && status?.state == FlexState.unmatched;
    final matching = !sentNow && !matched && (status?.isWindowOpen ?? false);

    return Scaffold(
      backgroundColor: colorbackground,
      appBar: OfficeFlowAppBar(
        title: 'flex_track_title'.tr(),
        subtitle: [
          if (status?.orderReference case final reference?)
            'finding_trip_title'.tr(args: [reference]),
          ?widget.vehicleName,
          'Flex 15',
        ].join(' · '),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          12,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        children: [
          if (status == null)
            _Message('flex_status_loading'.tr())
          else if (cancelled)
            _Message('flex_status_cancelled'.tr())
          else if (sentNow)
            _Message('flex_status_send_now_done'.tr())
          else if (matched)
            ..._matched(status)
          else if (unmatched)
            ..._unmatched(status)
          else if (matching)
            ..._matching(provider, status)
          else
            _Message('flex_status_window_over'.tr()),
          if (provider.error != null && status == null) ...[
            const SizedBox(height: 12),
            Text(
              provider.error!,
              style: _style(12, FontWeight.w500, const Color(0xFFD32F2F)),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            8,
            MovezoLayout.pageHorizontalPadding,
            8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (matching) ...[
                _Outlined(
                  key: const ValueKey('flex-send-now'),
                  label: provider.isSendingNow
                      ? 'flex_send_now_working'.tr()
                      : widget.farePaise == null
                      ? 'flex_send_now_confirm'.tr()
                      : 'flex_send_now_fare'.tr(
                          args: [flexRupees(widget.farePaise!)],
                        ),
                  color: colorsecondary,
                  onPressed: provider.isSendingNow
                      ? null
                      : () => _sendNow(provider),
                ),
                const SizedBox(height: 8),
              ],
              // No partner yet, so cancelling is free.
              if (matching || unmatched && !(status?.partnerAssigned ?? false))
                _Outlined(
                  key: const ValueKey('flex-cancel'),
                  label: 'flex_cancel_free'.tr(),
                  color: const Color(0xFFD32F2F),
                  onPressed: () =>
                      cancelBookingFromMenu(context, searching: true),
                ),
              if (status != null && !matching && !cancelled)
                OfficePrimaryButton(
                  key: const ValueKey('flex-view-booking'),
                  label: 'flex_view_booking'.tr(),
                  onPressed: () => AppNavigator.pushRoute(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const FindingDriverScreen(),
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              InkWell(
                key: const ValueKey('flex-terms-link'),
                onTap: () =>
                    openLegalDocument(context, LegalDocument.flexTerms),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    'flex_read_full'.tr(),
                    textAlign: TextAlign.center,
                    style: _style(
                      12,
                      FontWeight.w600,
                      colorsecondary,
                    ).copyWith(decoration: TextDecoration.underline),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mock C-2: banner, countdown ring, what is happening and the amounts.
  List<Widget> _matching(FlexStatusProvider provider, FlexLoadStatus status) {
    final endsAt = provider.windowEndsAt;
    var left = endsAt?.difference(DateTime.now());
    if (left != null && left.isNegative) left = Duration.zero;
    final window = Duration(minutes: widget.windowMinutes);
    return [
      _Banner(
        text: 'flex_finding_match'.tr(),
        color: flexPurple,
        background: flexPurpleSoft,
        border: _purpleBorder,
      ),
      const SizedBox(height: 20),
      Center(
        child: SizedBox.square(
          dimension: 180,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: left == null
                    ? null
                    : (left.inSeconds / window.inSeconds).clamp(0.0, 1.0),
                strokeWidth: 9,
                color: flexPurple,
                backgroundColor: flexPurpleSoft,
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _clock(left),
                      key: const ValueKey('flex-countdown'),
                      style: _style(34, FontWeight.w700, flexPurple),
                    ),
                    Text(
                      'flex_left_to_match'.tr(),
                      style: _style(12, FontWeight.w400, _muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      Text(
        endsAt == null
            ? 'flex_no_partner_yet'.tr()
            : '${'flex_no_partner_yet'.tr()} '
                  '${'flex_match_ends'.tr(args: [_time(endsAt)])}',
        style: _style(12, FontWeight.w400, _muted),
      ),
      if (status.payablePaise ?? widget.farePaise case final payable?) ...[
        const SizedBox(height: 12),
        _Card(children: [_amount('flex_you_pay_partner'.tr(), payable)]),
      ],
    ];
  }

  /// Mock C-3: the matched banner, the extra parcel and the final amount.
  List<Widget> _matched(FlexLoadStatus status) {
    final payable = status.payablePaise ?? widget.farePaise;
    return [
      _Banner(
        text: 'flex_matched'.tr(),
        color: flexGreen,
        background: _greenSoft,
        border: _greenBorder,
      ),
      const SizedBox(height: 10),
      _Card(
        children: [
          Text(
            'flex_extra_parcel'.tr(),
            style: _style(13, FontWeight.w400, _muted),
          ),
        ],
      ),
      if (payable != null) ...[
        const SizedBox(height: 10),
        _Card(
          children: [
            _amount('flex_you_pay_partner'.tr(), payable),
            const SizedBox(height: 4),
            Text(
              'flex_check_name'.tr(),
              style: _style(12, FontWeight.w400, _muted),
            ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _unmatched(FlexLoadStatus status) => [
    _Banner(
      text: 'flex_no_match'.tr(),
      color: _amber,
      background: _amberSoft,
      border: _amberBorder,
    ),
    const SizedBox(height: 10),
    if (!status.partnerAssigned) _Message('flex_finding_partner'.tr()),
    if (status.payablePaise ?? widget.farePaise case final payable?) ...[
      const SizedBox(height: 10),
      _Card(children: [_amount('flex_you_pay_partner'.tr(), payable)]),
    ],
  ];

  Widget _amount(String label, int paise) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(label, style: _style(14, FontWeight.w400))),
        Text(
          flexRupees(paise).localizeDigits(context),
          style: _style(15, FontWeight.w700),
        ),
      ],
    ),
  );

  String _clock(Duration? left) {
    if (left == null) return '--:--';
    final m = left.inMinutes.toString().padLeft(2, '0');
    final s = (left.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s'.localizeDigits(context);
  }

  String _time(DateTime at) =>
      intl.DateFormat('h:mm a').format(at.toLocal()).localizeDigits(context);
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.text,
    required this.color,
    required this.background,
    required this.border,
  });

  final String text;
  final Color color;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: border, width: 1.2),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(text, style: _style(14, FontWeight.w700, color)),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => _Card(
    children: [
      Text(
        text,
        textAlign: TextAlign.center,
        style: _style(14, FontWeight.w700),
      ),
    ],
  );
}

class _Outlined extends StatelessWidget {
  const _Outlined({
    required this.label,
    required this.color,
    required this.onPressed,
    super.key,
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(50),
      foregroundColor: color,
      side: BorderSide(color: color.withValues(alpha: 0.7), width: 1.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: _style(14, FontWeight.w700, color),
    ),
  );
}
