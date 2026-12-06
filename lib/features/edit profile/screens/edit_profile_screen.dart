import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/dob_format.dart';
import '../../../core/utlis/input_validators.dart';
import '../../../core/utlis/upper_case_formatter.dart';
import '../widgets/editable_avatar.dart';
import '../widgets/profile_input_field.dart';
import '../widgets/sticky_submit_button.dart';
import '../../profile/provider/profile_provider.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final profileProvider = context.watch<ProfileProvider>();

    return Scaffold(
      backgroundColor: colorbackground,
      appBar: const CommonAppBar(
        title: "edit_profile",
        subtitle: "profile_subtitle",
      ),
      body: Form(
        key: _formKey,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: MovezoLayout.pageHorizontalPadding,
                  ),
                  child: Column(
                    children: [
                      // const SizedBox(height: 16),
                      // EditProfileHeader(),
                      // const SizedBox(height: 24),
                      EditableAvatar(
                        avatarUrl: profileProvider.profileImage,
                        isLoading: profileProvider.isUploadingImage,
                        onCameraTap: () =>
                            _pickAndUploadImage(context, profileProvider),
                      ),
                      const SizedBox(height: 32),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: ProfileInputField(
                                    label: "first_name".tr(),
                                    controller:
                                        profileProvider.firstNameController,
                                    inputFormatters: _limit(30),
                                    validator: (value) =>
                                        InputValidators.personName(
                                          value,
                                          'v_first_name'.tr(),
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ProfileInputField(
                                    label: "last_name".tr(),
                                    controller:
                                        profileProvider.lastNameController,
                                    inputFormatters: _limit(30),
                                    validator: (value) =>
                                        InputValidators.personName(
                                          value,
                                          'v_last_name'.tr(),
                                          min: 1,
                                          optional: true,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ProfileInputField(
                              label: "phone".tr(),
                              controller: profileProvider.phoneController,
                              keyboardType: TextInputType.phone,
                              readOnly: true,
                            ),
                            const SizedBox(height: 16),
                            ProfileInputField(
                              label: "dob".tr(),
                              controller: profileProvider.dobController,
                              validator: _dobError,
                              icon: Icons.calendar_month_outlined,
                              keyboardType: TextInputType.number,
                              hintText: 'dd/mm/yyyy',
                              // Typing adds the "/" by itself; the calendar
                              // icon still opens the picker.
                              inputFormatters: const [DobInputFormatter()],
                              onIconTap: () => _pickDate(
                                context,
                                profileProvider.dobController,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ProfileInputField(
                              label: "email".tr(),
                              controller: profileProvider.emailController,
                              keyboardType: TextInputType.emailAddress,
                              inputFormatters: _limit(
                                InputValidators.emailMaxLength,
                              ),
                              validator: (value) => InputValidators.email(
                                value,
                                optional: true,
                                invalidMessage: 'v_email'.tr(),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ProfileInputField(
                              label: 'business_name'.tr(),
                              controller:
                                  profileProvider.businessNameController,
                              inputFormatters: _limit(100),
                              validator: (value) =>
                                  InputValidators.businessName(
                                    value,
                                    'v_company'.tr(),
                                    optional: true,
                                  ),
                            ),
                            const SizedBox(height: 16),
                            ProfileInputField(
                              label: 'gstin'.tr(),
                              controller: profileProvider.gstinController,
                              textCapitalization: TextCapitalization.characters,
                              inputFormatters: [
                                const UpperCaseTextFormatter(),
                                ..._limit(15),
                              ],
                              validator: (value) =>
                                  InputValidators.gstin(value, 'v_gstin'.tr()),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              StickySubmitButton(
                isLoading: profileProvider.isSaving,
                onSubmit: () async {
                  if (!(_formKey.currentState?.validate() ?? true)) {
                    // The marked field may be scrolled out of view.
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(content: Text('v_fix_fields'.tr())),
                      );
                    return;
                  }
                  final success = await profileProvider.updateProfile();
                  if (!context.mounted) return;
                  if (success) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('profile_updated_successfully'.tr()),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          profileProvider.gstinCheckFailed
                              ? 'office_gstin_verify_failed'.tr()
                              : profileProvider.errorMessage ??
                                    'profile_update_failed'.tr(),
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  static List<TextInputFormatter> _limit(int length) => [
    LengthLimitingTextInputFormatter(length),
  ];

  /// Date of birth is optional; an entered one (`dd/mm/yyyy`) must be a
  /// real date and make the customer 18+.
  static String? _dobError(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final date = DobFormat.parse(text);
    // Still being typed, or not a real date such as 31/02/1990.
    if (date == null || text.length < 10) return 'v_dob_format'.tr();
    return InputValidators.isAdult(date) ? null : 'v_dob'.tr();
  }

  Future<void> _pickDate(
    BuildContext context,
    TextEditingController controller,
  ) async {
    final now = DateTime.now();
    final parsed = DobFormat.parse(controller.text);
    final selected = await showDatePicker(
      context: context,
      // Calendar only: the picker's own "Enter Date" box accepted any text
      // (e.g. 1111111111111). Typing happens in the field, with its mask.
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      initialDate: parsed != null && InputValidators.isAdult(parsed)
          ? parsed
          : DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      // Only dates that make the customer at least 18.
      lastDate: DateTime(now.year - 18, now.month, now.day),
    );
    if (selected != null) {
      controller.text = DobFormat.format(selected);
    }
  }

  Future<void> _pickAndUploadImage(
    BuildContext context,
    ProfileProvider provider,
  ) async {
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (image == null) return;
      final extension = image.path.split('.').last.toLowerCase();
      if (const {'gif', 'webp', 'bmp', 'tiff'}.contains(extension) ||
          await image.length() > 5 * 1024 * 1024) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('v_profile_photo'.tr())));
        return;
      }
      final success = await provider.uploadProfileImage(image.path);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'profile_image_updated_successfully'.tr()
                : provider.errorMessage ?? 'profile_image_update_failed'.tr(),
          ),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('profile_image_picker_failed'.tr())),
      );
    }
  }
}
