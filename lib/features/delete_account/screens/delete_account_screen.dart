import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../../../routes/app_navigator.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import '../../profile/provider/profile_provider.dart';
import '../provider/delete_account_provider.dart';
import '../services/account_deletion_blockers.dart';
import '../widgets/account_data_summary.dart';
import '../widgets/delete_account_otp_sheet.dart';

/// Profile › Delete Account: preconditions, what is deleted and kept, reason,
/// confirmation and OTP, then a request that MoveZo reviews.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({this.apiService, super.key});

  final ApiService? apiService;

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  late final DeleteAccountProvider _provider;

  /// Owned here so the typed text survives a trip to the blocked state.
  final _details = TextEditingController();

  @override
  void initState() {
    super.initState();
    final profile = context.read<ProfileProvider>();
    _provider = DeleteAccountProvider(
      apiService: widget.apiService,
      loadMobile: () async {
        await profile.fetchProfile();
        return profile.localMobileNumber;
      },
    );
    // Loading may notify the profile's listeners, so not during this build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _provider.load();
    });
  }

  @override
  void dispose() {
    _provider.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    FocusScope.of(context).unfocus();
    final sent = await _provider.sendOtp(language: context.locale.languageCode);
    if (!mounted) return;
    if (sent) {
      await showDeleteAccountOtpSheet(context, _provider);
    } else if (_provider.hasFailed) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _provider.errorMessage ?? 'delete_account_failed'.tr(),
            ),
          ),
        );
    }
  }

  void _viewOrders() {
    context.read<DashboardProvider>().updateIndex(1);
    AppNavigator.popToFirst(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: colorbackground,
    appBar: const CommonAppBar(title: 'delete_account'),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _provider,
        builder: (context, _) => switch (_provider.stage) {
          DeleteAccountStage.loading => const Center(
            child: CircularProgressIndicator(),
          ),
          DeleteAccountStage.loadFailed => _page([
            _text(_provider.errorMessage ?? 'delete_account_load_failed'.tr()),
            const SizedBox(height: 16),
            _primaryButton(
              key: 'delete-account-retry',
              labelKey: 'retry',
              onPressed: _provider.load,
            ),
          ]),
          DeleteAccountStage.blocked => _blocked(),
          DeleteAccountStage.form => _form(),
          DeleteAccountStage.submitted => _submitted(),
        },
      ),
    ),
  );

  Widget _page(List<Widget> children) => SingleChildScrollView(
    padding: const EdgeInsets.all(MovezoLayout.pageHorizontalPadding),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _text(String value) => Text(value, style: DeleteAccountCard.bodyStyle);

  Widget _blocked() {
    String label(DeletionBlocker blocker) =>
        (switch (blocker.type) {
              DeletionBlockerType.trip => 'delete_account_blocker_trip',
              DeletionBlockerType.driverSearch =>
                'delete_account_blocker_search',
              DeletionBlockerType.shifting => 'delete_account_blocker_shifting',
            }.tr(
              args: blocker.type == DeletionBlockerType.driverSearch
                  ? null
                  : [blocker.reference],
            ))
            // No Order ID: drop the dangling colon.
            .replaceFirst(RegExp(r':\s*$'), '');

    return _page([
      DeleteAccountCard(
        titleKey: 'delete_account_blocked_title',
        children: [
          _text('delete_account_blocked_body'.tr()),
          const SizedBox(height: 10),
          for (final blocker in _provider.blockers)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 18,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _text(label(blocker))),
                ],
              ),
            ),
          _text('delete_account_help'.tr()),
        ],
      ),
      if (_provider.blockers.any(
        (blocker) => blocker.type == DeletionBlockerType.trip,
      )) ...[
        _primaryButton(
          key: 'delete-account-orders',
          labelKey: 'delete_account_view_orders',
          onPressed: _viewOrders,
        ),
        const SizedBox(height: 8),
      ],
      OutlinedButton(
        key: const ValueKey('delete-account-check-again'),
        onPressed: _provider.load,
        child: Text('delete_account_check_again'.tr()),
      ),
      const SizedBox(height: 16),
      const AccountDataSummary(),
    ]);
  }

  Widget _form() {
    final error = Theme.of(context).colorScheme.error;
    final other = _provider.reason == DeletionReason.other;
    return _page([
      _text('delete_account_intro'.tr().localizeDigits(context)),
      const SizedBox(height: 12),
      DeleteAccountCard(
        titleKey: 'delete_account_before_title',
        children: [_text('delete_account_before_body'.tr())],
      ),
      const AccountDataSummary(),
      DeleteAccountCard(
        titleKey: 'delete_account_reason_title',
        children: [
          RadioGroup<DeletionReason>(
            groupValue: _provider.reason,
            onChanged: _provider.selectReason,
            child: Column(
              children: [
                for (final reason in DeletionReason.values)
                  RadioListTile<DeletionReason>(
                    key: ValueKey('delete-account-reason-${reason.name}'),
                    value: reason,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: _text(reason.labelKey.tr()),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          MovezoTextField(
            key: const ValueKey('delete-account-details'),
            controller: _details,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [
              LengthLimitingTextInputFormatter(
                DeleteAccountProvider.maxDetailsLength,
              ),
            ],
            decoration: InputDecoration(
              hintText:
                  (other
                          ? 'delete_account_details_required_hint'
                          : 'delete_account_details_hint')
                      .tr()
                      .localizeDigits(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: _provider.updateDetails,
          ),
        ],
      ),
      Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          key: const ValueKey('delete-account-acknowledge'),
          value: _provider.acknowledged,
          onChanged: (value) => _provider.setAcknowledged(value ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: _text('delete_account_confirmation'.tr()),
        ),
      ),
      const SizedBox(height: 12),
      _primaryButton(
        key: 'delete-account-send-otp',
        labelKey: 'delete_account_send_otp',
        color: error,
        busy: _provider.isBusy,
        onPressed: _provider.canContinue ? _sendOtp : null,
      ),
    ]);
  }

  Widget _submitted() {
    final requestedAt = _provider.request?.createdAt;
    return _page([
      DeleteAccountCard(
        titleKey: 'delete_account_requested_title',
        children: [
          _text('delete_account_requested_body'.tr().localizeDigits(context)),
          if (requestedAt != null) ...[
            const SizedBox(height: 10),
            _text(
              'delete_account_requested_on'
                  .tr(args: [DateFormat('d MMM yyyy').format(requestedAt)])
                  .localizeDigits(context),
            ),
          ],
          const SizedBox(height: 10),
          _text('delete_account_privacy_contact'.tr()),
        ],
      ),
      _primaryButton(
        key: 'delete-account-done',
        labelKey: 'delete_account_done',
        onPressed: () => AppNavigator.pop(context),
      ),
      const SizedBox(height: 16),
      const AccountDataSummary(),
    ]);
  }

  Widget _primaryButton({
    required String key,
    required String labelKey,
    required VoidCallback? onPressed,
    Color? color,
    bool busy = false,
  }) => FilledButton(
    key: ValueKey(key),
    style: FilledButton.styleFrom(
      backgroundColor: color ?? colorPrimary,
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    onPressed: busy ? null : onPressed,
    child: busy
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          )
        : Text(labelKey.tr(), textAlign: TextAlign.center),
  );
}
