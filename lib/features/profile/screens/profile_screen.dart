import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:flutter/material.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import 'package:flutter/services.dart';
import '../../../core/utils/image_url_resolver.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:movezo/core/constants/color_constant.dart';
import 'package:movezo/features/address/screens/saved_addresses_screen.dart';
import 'package:movezo/features/address/provider/address_provider.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/services/notification_permission_service.dart';
import '../../../core/widgets/movezo_confirm_dialog.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../../delete_account/screens/delete_account_screen.dart';
import '../../language/screens/language_screen.dart';
import '../../my profile/screens/my_profile_screen.dart';
import '../provider/profile_provider.dart';
import 'legal_information_screen.dart';
import '../../../core/services/published_content.dart';
import '../../notifications/services/notification_preferences_api.dart';
import '../../../core/services/shared_preferences.dart';
import '../../home/provider/home_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with WidgetsBindingObserver {
  bool _notificationsEnabled = true;
  bool _savingNotifications = false;

  /// False while the phone stops MoveZo from showing notifications.
  bool _phoneAllowsNotifications = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPushSetting();
    _checkPhonePermission();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchProfile();
      context.read<AddressProvider>().fetchAddresses();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the permission prompt or from the phone settings.
    if (state == AppLifecycleState.resumed) _checkPhonePermission();
  }

  Future<void> _checkPhonePermission() async {
    final access = await NotificationPermissionService.instance.status();
    _showPhonePermission(access);
  }

  void _showPhonePermission(NotificationAccess access) {
    if (!mounted) return;
    setState(
      () => _phoneAllowsNotifications =
          access == NotificationAccess.allowed ||
          access == NotificationAccess.unknown,
    );
  }

  Future<void> _fetchProfile({bool force = false}) async {
    final provider = context.read<ProfileProvider>();
    await provider.fetchProfile(force: force);
    if (!mounted || provider.errorMessage == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage!),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// Switch state: the server value from `/auth/me`
  /// `notificationPreferences.channels.fcm` (loaded by Home) when present,
  /// else the last value confirmed on this device.
  Future<void> _loadPushSetting() async {
    final server = NotificationPreferencesApi.pushFrom(
      context.read<HomeProvider>().user?.notificationPreferences,
    );
    if (server != null) {
      await AppPreferences.setPushNotificationsEnabled(server);
    }
    final enabled = server ?? await NotificationPreferencesApi.pushEnabled();
    if (mounted && !_savingNotifications) {
      setState(() => _notificationsEnabled = enabled);
    }
  }

  /// Turning alerts on also asks the phone for permission, and offers the
  /// phone settings when the system prompt can no longer be shown.
  Future<void> _onNotificationsSwitch(bool enabled) async {
    var access = NotificationAccess.unknown;
    if (enabled) {
      setState(() => _savingNotifications = true);
      access = await NotificationPermissionService.instance.request();
      if (!mounted) return;
      _showPhonePermission(access);
    }
    await _setNotifications(enabled);
    if (!mounted || access != NotificationAccess.blocked) return;
    final openSettings = await showMovezoConfirmDialog(
      context,
      title: 'notifications_blocked_title'.tr(),
      message: 'notifications_blocked_message'.tr(),
      cancelLabel: 'cancel'.tr(),
      confirmLabel: 'open_settings'.tr(),
    );
    if (openSettings) {
      await NotificationPermissionService.instance.openSettings();
    }
  }

  /// Push alerts on/off via `PATCH /notifications/preferences`
  /// (`channels.fcm`). The switch moves at once and flips back on failure.
  Future<void> _setNotifications(bool enabled) async {
    final previous = _notificationsEnabled;
    setState(() {
      _notificationsEnabled = enabled;
      _savingNotifications = true;
    });
    try {
      final confirmed = await NotificationPreferencesApi().setPushEnabled(
        enabled,
      );
      if (mounted) setState(() => _notificationsEnabled = confirmed);
    } catch (_) {
      if (!mounted) return;
      setState(() => _notificationsEnabled = previous);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('notification_preferences_failed'.tr())),
        );
    } finally {
      if (mounted) setState(() => _savingNotifications = false);
    }
  }

  Future<void> _refresh() async {
    await Future.wait([
      _fetchProfile(force: true),
      context.read<AddressProvider>().fetchAddresses(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<ProfileProvider>();
    final addressState = context.watch<AddressProvider>();
    final hasGstin = profileState.gstin.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: "profile_business",
        subtitle: "profile_subtitle",
        // Profile is a dashboard tab: back returns to the Home tab.
        onBack: () => context.read<DashboardProvider>().updateIndex(0),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _refresh,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: MovezoLayout.pageHorizontalPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // const SizedBox(height: 16),
                    // _buildHeader(context),
                    // const SizedBox(height: 20),
                    _buildIdentityCard(context, profileState),
                    const SizedBox(height: 24),
                    _buildSectionHeader("business_info".tr()),
                    _buildMenuCard([
                      _buildMenuRow(
                        icon: CommonImages.gstin,
                        title: "gstin".tr(),
                        subtitle: hasGstin
                            ? profileState.gstin.localizeDigits(context)
                            : '',
                        // Surepass-verified GSTIN: green VERIFIED badge.
                        badgeText: profileState.isGstinVerified
                            ? 'verified'.tr()
                            : null,
                        badgeColor: const Color(0xFF00A73A),
                        badgeBackgroundColor: const Color(0xFFE7F8EC),
                        actionText: hasGstin ? null : 'add_gstin'.tr(),
                        outlinedAction: !hasGstin,
                        showChevron: !hasGstin,
                        onTap: hasGstin ? null : _showAddGstin,
                      ),
                      _buildMenuRow(
                        icon: CommonImages.map_Point,
                        title: "saved_addresses".tr(),
                        subtitle: "addresses_subtitle".tr(),
                        actionText: "addresses_count"
                            .tr(args: [addressState.addressCount.toString()])
                            .localizeDigits(context),
                        showChevron: true,
                        onTap: () {
                          AppNavigator.pushRoute(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SavedAddressesScreen(),
                            ),
                          );
                        },
                      ),
                    ]),
                    const SizedBox(height: 20),
                    _buildSectionHeader("others".tr()),
                    _buildMenuCard([
                      _buildMenuRow(
                        icon: CommonImages.language,
                        title: "language".tr(),
                        subtitle: "lang_subtitle".tr(),
                        actionText: context.locale.languageCode == 'hi'
                            ? "lang_hi".tr()
                            : context.locale.languageCode == 'gu'
                            ? "lang_gu".tr()
                            : "lang_en".tr(),
                        showChevron: true,
                        onTap: () {
                          AppNavigator.pushRoute(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LanguageScreen(),
                            ),
                          );
                        },
                      ),
                      _buildMenuRow(
                        icon: CommonImages.notification,
                        title: "notifications".tr(),
                        subtitle: "notifications_subtitle".tr(),
                        trailing: Switch(
                          value:
                              _notificationsEnabled &&
                              _phoneAllowsNotifications,
                          activeTrackColor: colorsecondary,
                          onChanged: _savingNotifications
                              ? null
                              : _onNotificationsSwitch,
                        ),
                      ),
                      _buildMenuRow(
                        icon: CommonImages.privacyPolicy,
                        title: "privacy_policy".tr(),
                        subtitle: "privacy_policy_subtitle".tr(),
                        showChevron: true,
                        onTap: () => _openLegal(
                          titleKey: 'privacy_policy',
                          bodyKey: 'privacy_content_pending',
                          loadDocuments: PublishedContentApi().privacyPolicies,
                        ),
                      ),
                      _buildMenuRow(
                        icon: CommonImages.termsCondition,
                        title: "terms_and_conditions".tr(),
                        subtitle: "terms_and_conditions_subtitle".tr(),
                        showChevron: true,
                        onTap: () => _openLegal(
                          titleKey: 'terms_and_conditions',
                          bodyKey: 'terms_content_pending',
                          loadDocuments:
                              PublishedContentApi().termsAndConditions,
                        ),
                      ),
                      _buildMenuRow(
                        icon: CommonImages.phone,
                        title: "help_support".tr(),
                        subtitle: "help_subtitle".tr(),
                        showChevron: true,
                        // Admin-published Help & Support description
                        // (`GET /help-and-support`) on its own page.
                        onTap: () => _openLegal(
                          titleKey: 'help_support',
                          bodyKey: 'help_support_content_pending',
                          loadDocuments: PublishedContentApi().helpAndSupport,
                          pageKey: const ValueKey('profile-help-support-page'),
                        ),
                      ),
                      _buildMenuRow(
                        icon: CommonImages.logout,
                        title: "logout".tr(),
                        subtitle: "logout_subtitle".tr(),
                        titleColor: colorregulartext,
                        showChevron: true,
                        onTap: () => _showLogoutDialog(context),
                      ),
                      _buildMenuRow(
                        icon: CommonImages.user,
                        title: "delete_account".tr(),
                        subtitle: "delete_account_subtitle".tr(),
                        titleColor: Theme.of(context).colorScheme.error,
                        showChevron: true,
                        onTap: () => AppNavigator.pushRoute(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const DeleteAccountScreen(),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            if (profileState.isLoading)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(minHeight: 2),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildIdentityCard(BuildContext context, ProfileProvider state) {
    return GestureDetector(
      onTap: () => AppNavigator.pushRoute(
        context,
        MaterialPageRoute(builder: (_) => const MyProfileScreen()),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade100),
        ),
        child: Row(
          children: [
            _ProfileAvatar(imageUrl: state.profileImage),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          "${state.firstName} ${state.lastName}".trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF1F1F1F),
                            fontWeight: FontWeight.w700,
                            fontFamily: Fonts.helveticaBold,
                            fontSize: Fonts.sizeBold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  // No email on the account: no empty line (and gap) here.
                  if (state.email.trim().isNotEmpty)
                    Text(
                      state.email.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorLightBlack,
                        fontWeight: FontWeight.w400,
                        fontFamily: Fonts.helveticaRegular,
                        fontSize: Fonts.sizeRegular,
                      ),
                    ),
                  Text(
                    state.phone.localizeDigits(context),
                    style: TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: Color(0xFF1F1F1F),
          fontWeight: FontWeight.w700,
          fontFamily: Fonts.helveticaBold,
          fontSize: Fonts.sizeBold,
        ),
      ),
    );
  }

  Widget _buildMenuCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        children: List.generate(children.length * 2 - 1, (index) {
          if (index.isOdd) {
            return Divider(height: 1, color: Colors.grey.shade100);
          }
          return children[index ~/ 2];
        }),
      ),
    );
  }

  Widget _buildMenuRow({
    required String icon,
    required String title,
    required String subtitle,
    String? badgeText,
    Color? badgeColor,
    Color? badgeBackgroundColor,
    String? actionText,
    bool outlinedAction = false,
    Widget? trailing,
    bool showChevron = false,
    Color titleColor = Colors.black,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFFEFF1FD),
              child: ShaderMask(
                shaderCallback: (Rect bounds) {
                  return primaryGradient.createShader(bounds);
                },
                blendMode: BlendMode.srcIn,
                child: Image.asset(
                  icon,
                  height: 18,
                  width: 18,
                  color: Colors.white, // Required for ShaderMask
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: titleColor,
                      fontWeight: FontWeight.w700,
                      fontFamily: Fonts.satoshiBold,
                      fontSize: Fonts.sizeBold,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: Fonts.sizeRegular,
                        color: Colors.grey.shade500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (badgeText != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: badgeBackgroundColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: Fonts.sizeBold,
                    fontWeight: FontWeight.w700,
                    fontFamily: Fonts.satoshiBold,
                  ),
                ),
              ),
            if (actionText != null)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: outlinedAction ? 12 : 0,
                  vertical: outlinedAction ? 8 : 0,
                ),
                decoration: outlinedAction
                    ? BoxDecoration(
                        border: Border.all(color: colorPrimary),
                        borderRadius: BorderRadius.circular(8),
                      )
                    : null,
                child: Text(
                  actionText,
                  style: TextStyle(
                    fontSize: Fonts.sizeBold,
                    color: outlinedAction
                        ? colorPrimary
                        : const Color(0xFF2563EB),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (trailing != null) trailing,
            if (showChevron && trailing == null)
              Icon(Icons.chevron_right, size: 18, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }

  void _openLegal({
    required String titleKey,
    required String bodyKey,
    Future<List<PublishedContent>> Function()? loadDocuments,
    Key? pageKey,
  }) {
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => LegalInformationScreen(
          key: pageKey,
          titleKey: titleKey,
          bodyKey: bodyKey,
          loadDocuments: loadDocuments,
        ),
      ),
    );
  }

  Future<void> _showAddGstin() async {
    final added = await showMovezoModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddGstinSheet(),
    );
    if (added == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('gstin_added_success'.tr())));
    }
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Consumer<ProfileProvider>(
          builder: (context, provider, child) {
            return AlertDialog(
              backgroundColor: colorWhite,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                "logout_title".tr(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              content: Text("logout_message".tr(), textAlign: TextAlign.center),
              contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              actionsPadding: EdgeInsets.zero,
              actions: [
                const Divider(height: 1),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: provider.isLoggingOut
                              ? null
                              : () => Navigator.pop(dialogContext),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              "cancel".tr(),
                              style: const TextStyle(
                                color: Colors.grey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(width: 1, color: Colors.grey.shade300),
                      Expanded(
                        child: InkWell(
                          onTap: provider.isLoggingOut
                              ? null
                              : () => provider.logout(dialogContext),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: provider.isLoggingOut
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    "confirm".tr(),
                                    style: TextStyle(
                                      color: colorsecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final resolved = ImageUrlResolver.resolve(imageUrl);
    return CircleAvatar(
      radius: 26,
      backgroundColor: const Color(0xFFEFF1FD),
      backgroundImage: resolved.isEmpty ? null : NetworkImage(resolved),
      child: resolved.isEmpty
          ? const AppImageIcon(CommonImages.user, color: Color(0xFF64748B))
          : null,
    );
  }
}

class _AddGstinSheet extends StatefulWidget {
  const _AddGstinSheet();

  @override
  State<_AddGstinSheet> createState() => _AddGstinSheetState();
}

class _AddGstinSheetState extends State<_AddGstinSheet> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = _controller.text.trim().toUpperCase();
    if (!RegExp(r'^[0-9A-Z]{15}$').hasMatch(value)) {
      setState(() => _error = 'invalid_gstin'.tr());
      return;
    }
    // CA-08: verified with Surepass and saved to the account in one call
    // (`POST /users/me/business/gstin/verify`), so GST invoices unlock.
    final result = await context.read<ProfileProvider>().verifyAndSaveGstin(
      value,
    );
    if (!mounted) return;
    if (result.verified) {
      Navigator.pop(context, true);
      return;
    }
    setState(() => _error = 'office_gstin_verify_failed'.tr());
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          18,
          MovezoLayout.pageHorizontalPadding,
          20 + keyboardInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                onPressed: provider.isSavingGstin
                    ? null
                    : () => Navigator.pop(context),
                icon: const AppImageIcon(CommonImages.clear),
              ),
            ),
            CircleAvatar(
              radius: 46,
              backgroundColor: const Color(0xFFEFF1FD),
              child: Image.asset(CommonImages.gstin, width: 48, height: 48),
            ),
            const SizedBox(height: 18),
            Text(
              'add_gstin'.tr(),
              style: const TextStyle(
                color: Color(0xFF1F1F1F),
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'add_gstin_description'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: Fonts.sizeRegular,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 22),
            MovezoTextField(
              controller: _controller,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[0-9A-Za-z]')),
                LengthLimitingTextInputFormatter(15),
              ],
              decoration: InputDecoration(
                hintText: 'gstin'.tr(),
                errorText: _error,
                filled: true,
                fillColor: const Color(0xFFF5F7FA),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ElevatedButton(
                  onPressed: provider.isSavingGstin ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    disabledBackgroundColor: Colors.transparent,
                  ),
                  child: provider.isSavingGstin
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.2,
                          ),
                        )
                      : Text(
                          'confirm'.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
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
