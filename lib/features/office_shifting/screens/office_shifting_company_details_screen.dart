import 'package:movezo/routes/app_navigator.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/utlis/input_validators.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../../profile/provider/profile_provider.dart';
import '../provider/office_shifting_provider.dart';
import '../widgets/office_flow_widgets.dart';
import 'office_shifting_scope_screen.dart';

class OfficeShiftingCompanyDetailsScreen extends StatefulWidget {
  const OfficeShiftingCompanyDetailsScreen({super.key});

  @override
  State<OfficeShiftingCompanyDetailsScreen> createState() =>
      _OfficeShiftingCompanyDetailsScreenState();
}

class _OfficeShiftingCompanyDetailsScreenState
    extends State<OfficeShiftingCompanyDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final OfficeShiftingProvider _office;

  @override
  void initState() {
    super.initState();
    _office = context.read<OfficeShiftingProvider>();
    _office.gstinController.addListener(_onGstinChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _prefillGstin());
  }

  @override
  void dispose() {
    _office.gstinController.removeListener(_onGstinChanged);
    super.dispose();
  }

  /// CA-60: a verified GSTIN in Account is shown greyed and never checked
  /// again; an unverified saved one is filled in and checked once.
  Future<void> _prefillGstin() async {
    final profile = context.read<ProfileProvider?>();
    if (profile == null) return;
    await profile.fetchProfile();
    // A load already running elsewhere returns at once; wait for it.
    for (var i = 0; i < 50 && profile.isLoading && mounted; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted ||
        _office.gstinController.text.trim().isNotEmpty ||
        _office.gstinStatus != OfficeGstinStatus.none) {
      return;
    }
    final saved = profile.gstin.trim().toUpperCase();
    if (saved.isEmpty) return;
    if (profile.isGstinVerified &&
        OfficeShiftingProvider.gstinPattern.hasMatch(saved)) {
      _office.useSavedGstin(
        saved,
        legalName: profile.gstinLegalName,
        companyName: profile.gstinCompanyName,
      );
    } else {
      _office.gstinController.text = saved;
    }
  }

  void _onGstinChanged() => _office.onGstinEdited(_checkGstin);

  /// Verifies with Surepass and saves the GSTIN to Account.
  Future<({bool verified, String legalName, String companyName})> _checkGstin(
    String gstin,
  ) async {
    final profile = context.read<ProfileProvider?>();
    if (profile == null) {
      return (verified: false, legalName: '', companyName: '');
    }
    final result = await profile.verifyAndSaveGstin(gstin);
    return (
      verified: result.verified,
      legalName: result.legalName,
      companyName: result.companyName,
    );
  }

  void _continue() {
    FocusScope.of(context).unfocus();
    setState(() => _validationSubmitted = true);
    final provider = context.read<OfficeShiftingProvider>();
    // Required: company, contact name, a 10-digit contact number. GSTIN and
    // role are optional, but an entered GSTIN must be valid.
    if (!_requiredFilled(provider) ||
        _gstinError(provider.gstinController.text) != null ||
        _phoneError(provider.contactNumberController.text) != null) {
      return;
    }

    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(builder: (_) => const OfficeShiftingScopeScreen()),
    );
  }

  bool _validationSubmitted = false;

  static bool _requiredFilled(OfficeShiftingProvider provider) => [
    provider.companyNameController,
    provider.contactNameController,
    provider.contactNumberController,
  ].every((field) => field.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OfficeShiftingProvider>();

    return Scaffold(
      backgroundColor: colorbackground,
      appBar: OfficeFlowAppBar(
        title: 'office_shifting'.tr(),
        // Step 1 of the 4-step stepper below (bar unchanged).
        subtitle: 'office_step_subtitle'
            .tr(args: ['1', '4', 'office_step_company_details'.tr()])
            .localizeDigits(context),
        exitToHome: true,
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              MovezoLayout.pageHorizontalPadding,
              6,
              MovezoLayout.pageHorizontalPadding,
              20,
            ),
            child: Column(
              children: [
                const OfficeProgressHeader(activeStep: 0),
                const SizedBox(height: 25),
                _CompanyDetailsCard(
                  provider: provider,
                  validationEnabled: _validationSubmitted,
                  onRetryGstin: () => provider.verifyGstin(_checkGstin),
                ),
                const SizedBox(height: 22),
                _PreferenceCard(
                  assetPath: 'assets/images/office_shifting/leaf.svg',
                  title: 'office_eco_delivery'.tr(),
                  badge: 'office_green_choice'.tr(),
                  subtitle: 'office_eco_delivery_subtitle'.tr(),
                  value: provider.isEcoDelivery,
                  onChanged: provider.setEcoDelivery,
                ),
                const SizedBox(height: 8),
                _SmartReturnCard(provider: provider),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        // Disabled until Company name, Contact name and Contact no. are filled.
        child: ListenableBuilder(
          listenable: Listenable.merge([
            provider.companyNameController,
            provider.contactNameController,
            provider.contactNumberController,
          ]),
          builder: (context, _) => OfficePrimaryButton(
            key: const ValueKey('office-company-continue'),
            label: 'continue'.tr(),
            enabled: _requiredFilled(provider),
            onPressed: _continue,
            errorMessage: provider.errorMessage,
          ),
        ),
      ),
    );
  }
}

class _CompanyDetailsCard extends StatelessWidget {
  const _CompanyDetailsCard({
    required this.provider,
    required this.validationEnabled,
    required this.onRetryGstin,
  });

  final OfficeShiftingProvider provider;
  final bool validationEnabled;
  final VoidCallback onRetryGstin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFEFFFE),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          _OfficeTextField(
            fieldKey: const ValueKey('office-company-name'),
            label: 'office_company_trade_name'.tr(),
            hint: 'office_hint_company'.tr(),
            controller: provider.companyNameController,
            validator: _companyError,
            textCapitalization: TextCapitalization.words,
            validationEnabled: validationEnabled,
          ),
          const SizedBox(height: 10),
          _GstinField(
            provider: provider,
            validationEnabled: validationEnabled,
            onRetry: onRetryGstin,
          ),
          const SizedBox(height: 10),
          _OfficeTextField(
            fieldKey: const ValueKey('office-contact-name'),
            label: 'office_contact_name'.tr(),
            hint: 'office_hint_contact_name'.tr(),
            controller: provider.contactNameController,
            textCapitalization: TextCapitalization.words,
            validator: _contactNameError,
            validationEnabled: validationEnabled,
          ),
          const SizedBox(height: 10),
          _OfficeTextField(
            fieldKey: const ValueKey('office-contact-number'),
            label: 'office_contact_number'.tr(),
            hint: 'office_hint_contact_number'.tr(),
            liveValidationAt: 10,
            controller: provider.contactNumberController,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            validator: _phoneError,
            validationEnabled: validationEnabled,
          ),
          const SizedBox(height: 10),
          _OfficeTextField(
            fieldKey: const ValueKey('office-role'),
            label: 'office_role'.tr(),
            hint: 'office_hint_role'.tr(),
            controller: provider.roleController,
            validator: _roleError,
          ),
          const SizedBox(height: 12),
          _PreferenceRow(
            assetPath: 'assets/images/office_shifting/buildings.svg',
            title: 'office_business_account'.tr(),
            subtitle: 'office_business_account_subtitle'.tr(),
            value: provider.isBusinessAccount,
            onChanged: provider.setBusinessAccount,
          ),
          if (provider.invoiceWithoutGstin)
            Padding(
              key: const ValueKey('office-invoice-without-gstin'),
              padding: const EdgeInsets.only(top: 8, left: 38),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    'office_invoice_without_gstin'.tr(),
                    style: officeText(10, FontWeight.w500, _warningText),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// GSTIN is optional; an entered one must match the GSTIN format.
String? _gstinError(String? value) {
  final gstin = value?.trim().toUpperCase() ?? '';
  if (gstin.isEmpty) return null;
  return OfficeShiftingProvider.gstinPattern.hasMatch(gstin)
      ? null
      : 'office_gstin_invalid'.tr();
}

String? _contactNameError(String? value) {
  if ((value?.trim() ?? '').isEmpty) return 'office_required_field'.tr();
  return InputValidators.personName(value, 'v_contact_name'.tr(), max: 50);
}

/// The job title is optional.
String? _roleError(String? value) =>
    InputValidators.businessName(value, 'v_role'.tr(), max: 50, optional: true);

String? _companyError(String? value) {
  if ((value?.trim() ?? '').isEmpty) return 'office_required_field'.tr();
  return InputValidators.businessName(value, 'v_company'.tr());
}

String? _phoneError(String? value) {
  final phone = value?.trim() ?? '';
  if (phone.isEmpty) return 'office_required_field'.tr();
  return InputValidators.isValidIndianMobile(phone)
      ? null
      : 'office_phone_invalid'.tr();
}

const _verifiedGreen = Color(0xFF12B76A);
const _verifiedChipFill = Color(0xFFECFDF3);
const _failedRed = Color(0xFFD92D20);
const _warningText = Color(0xFFB54708);

/// CA-60 GSTIN field: saved+verified (greyed, Verified ✓ chip, Change),
/// auto-check at 15 valid characters, result line below, and a Verify
/// button only to retry after a failure.
class _GstinField extends StatelessWidget {
  const _GstinField({
    required this.provider,
    required this.validationEnabled,
    required this.onRetry,
  });

  final OfficeShiftingProvider provider;
  final bool validationEnabled;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final status = provider.gstinStatus;
    final saved = status == OfficeGstinStatus.saved;
    final name = provider.gstinLegalName;
    final Widget? trailing = switch (status) {
      OfficeGstinStatus.saved => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _VerifiedChip(),
          TextButton(
            key: const ValueKey('office-gstin-change'),
            onPressed: provider.changeGstin,
            style: _linkStyle,
            child: Text(
              'office_gstin_change'.tr(),
              style: officeText(10, FontWeight.w600, officeBlue),
            ),
          ),
        ],
      ),
      OfficeGstinStatus.checking => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8),
        child: SizedBox.square(
          key: ValueKey('office-gstin-checking'),
          dimension: 14,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      OfficeGstinStatus.verified => const _VerifiedChip(),
      OfficeGstinStatus.failed => TextButton(
        key: const ValueKey('office-gstin-verify'),
        onPressed: onRetry,
        style: _linkStyle,
        child: Text(
          'office_verify'.tr(),
          style: officeText(10, FontWeight.w600, officeBlue),
        ),
      ),
      OfficeGstinStatus.none => null,
    };
    final String? result = switch (status) {
      OfficeGstinStatus.verified =>
        name.isEmpty
            ? 'office_gstin_verified'.tr()
            : 'office_gstin_verified_as'.tr(args: [name]),
      OfficeGstinStatus.failed => 'office_gstin_verify_failed'.tr(),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _OfficeTextField(
          fieldKey: const ValueKey('office-gstin'),
          label: 'office_gstin'.tr(),
          controller: provider.gstinController,
          readOnly: saved,
          fillColor: saved ? const Color(0xFFEFF0F2) : null,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z]')),
            LengthLimitingTextInputFormatter(15),
          ],
          hint: 'office_hint_gstin'.tr(),
          liveValidationAt: 15,
          validator: _gstinError,
          // Capped and scaled down so longer translations never squeeze
          // the GSTIN value off the field.
          suffix: trailing == null
              ? null
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: trailing,
                  ),
                ),
          validationEnabled: validationEnabled,
        ),
        if (result != null)
          Padding(
            key: const ValueKey('office-gstin-result'),
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Semantics(
              liveRegion: true,
              child: Text(
                result,
                style: officeText(
                  10,
                  FontWeight.w600,
                  status == OfficeGstinStatus.verified
                      ? _verifiedGreen
                      : _failedRed,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

final _linkStyle = TextButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 8),
  minimumSize: const Size(0, 32),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

class _VerifiedChip extends StatelessWidget {
  const _VerifiedChip();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('office-gstin-verified-chip'),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: _verifiedChipFill,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      'office_gstin_verified'.tr(),
      style: officeText(10, FontWeight.w700, _verifiedGreen),
    ),
  );
}

class _OfficeTextField extends StatelessWidget {
  const _OfficeTextField({
    required this.label,
    required this.controller,
    this.keyboardType,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.suffix,
    this.validationEnabled = false,
    this.validator,
    this.readOnly = false,
    this.fillColor,
    this.fieldKey,
    this.hint,
    this.liveValidationAt,
  });

  final String? hint;
  final int? liveValidationAt;

  final bool readOnly;
  final Color? fillColor;
  final Key? fieldKey;

  final String label;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final Widget? suffix;
  final bool validationEnabled;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return OfficeInputField(
      key: fieldKey,
      label: label,
      controller: controller,
      readOnly: readOnly,
      fillColor: fillColor ?? const Color(0xFFF9F8F9),
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      trailing: suffix,
      hint: hint,
      liveValidationAt: liveValidationAt,
      validator:
          validator ??
          (value) => value == null || value.trim().isEmpty
              ? 'office_required_field'.tr()
              : null,
      validationEnabled: validationEnabled,
    );
  }
}

class _PreferenceCard extends StatelessWidget {
  const _PreferenceCard({
    required this.assetPath,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.badge,
  });

  final String assetPath;
  final String title;
  final String subtitle;
  final String? badge;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: _PreferenceRow(
        assetPath: assetPath,
        title: title,
        subtitle: subtitle,
        badge: badge,
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}

class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({
    required this.assetPath,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.badge,
  });

  final String assetPath;
  final String title;
  final String subtitle;
  final String? badge;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
            color: Color(0xFFEFF1FD),
            shape: BoxShape.circle,
          ),
          child: SvgPicture.asset(assetPath),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: officeText(10, FontWeight.w700),
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E4FF),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        badge!,
                        style: officeText(6.5, FontWeight.w400, officeDarkBlue),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: officeText(8, FontWeight.w400, const Color(0xFF4F4F53)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        _CompactSwitch(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _CompactSwitch extends StatelessWidget {
  const _CompactSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 21,
      child: FittedBox(
        fit: BoxFit.fill,
        child: Switch(
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          value: value,
          onChanged: onChanged,
          activeTrackColor: const Color(0xFF1648FF),
          activeThumbColor: Colors.white,
          inactiveTrackColor: const Color(0xFFB7BAC0),
          inactiveThumbColor: Colors.white,
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
    );
  }
}

class _SmartReturnCard extends StatelessWidget {
  const _SmartReturnCard({required this.provider});

  final OfficeShiftingProvider provider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          _PreferenceRow(
            assetPath: 'assets/images/office_shifting/repeat.svg',
            title: 'office_smart_return'.tr(),
            badge: 'office_save_more'.tr(),
            subtitle: 'office_smart_return_subtitle'.tr(),
            value: provider.isSmartReturnSaver,
            onChanged: provider.setSmartReturnSaver,
          ),
          if (provider.isSmartReturnSaver) ...[
            const SizedBox(height: 10),
            _PickupFlexibility(provider: provider),
          ],
        ],
      ),
    );
  }
}

class _PickupFlexibility extends StatelessWidget {
  const _PickupFlexibility({required this.provider});

  final OfficeShiftingProvider provider;

  @override
  Widget build(BuildContext context) {
    const options = [1, 2, 4, 5];
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  'office_pickup_flexibility'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: officeText(8, FontWeight.w400),
                ),
              ),
              const SizedBox(width: 4),
              const MovezoInfoButton(info: MovezoInfo.officePickupFlexibility),
              const Spacer(),
              Flexible(
                child: Text(
                  'office_save_up_to_12'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: officeText(
                    8,
                    FontWeight.w400,
                    const Color(0xFF050A30),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: options.map((hours) {
              final selected = provider.pickupFlexibilityHours == hours;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: hours == options.last ? 0 : 6,
                  ),
                  child: InkWell(
                    onTap: () => provider.setPickupFlexibility(hours),
                    borderRadius: BorderRadius.circular(3),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFEFF1FD)
                            : const Color(0xFFFEFEFE),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: selected
                              ? officeDarkBlue
                              : const Color(0xFFD8D8D8),
                          width: 0.8,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '±$hours ${'office_hour'.tr()}',
                          style: officeText(8, FontWeight.w400),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
