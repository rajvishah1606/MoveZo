// lib/features/profile/provider/profile_provider.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/utlis/dob_format.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/push/push_registration_service.dart';
import '../../../core/services/shared_preferences.dart';
import '../../../core/utils/app_logger.dart';
import '../model/customer_profile_model.dart';
import '../../../core/widgets/session_scope.dart';
import '../../../core/services/api_error_message.dart';

class ProfileProvider with ChangeNotifier {
  ProfileProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  bool _isLoggingOut = false;
  bool get isLoggingOut => _isLoggingOut;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isUploadingImage = false;
  bool _isSavingGstin = false;
  bool _hasLoaded = false;
  String? _errorMessage;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isUploadingImage => _isUploadingImage;
  bool get isSavingGstin => _isSavingGstin;

  /// The last save stopped because Surepass did not verify the GSTIN.
  bool _gstinCheckFailed = false;
  bool get gstinCheckFailed => _gstinCheckFailed;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;

  // Blank until the authenticated profile is loaded, so a customer never sees
  // someone else's (or sample) details.
  String _firstName = '';
  String _lastName = '';
  String _phone = '';
  String _dob = '';
  String _email = '';
  String _profileImage = '';

  String _businessName = '';
  String _gstin = '';
  bool _gstinVerified = false;
  String _gstinLegalName = '';
  String _gstinCompanyName = '';
  final int _teamCount = 5;

  // Getters
  String get firstName => _firstName;
  String get lastName => _lastName;
  String get fullName => '$_firstName $_lastName'.trim();
  String get phone => _phone;
  String get dob => _dob;
  String get email => _email;
  String get profileImage => _profileImage;
  String get businessName => _businessName;
  String get gstin => _gstin;

  /// The saved [gstin] passed the Surepass check, so it is never asked again.
  bool get isGstinVerified => _gstinVerified && _gstin.isNotEmpty;

  /// Whether the signed-in customer has a verified GSTIN, rebuilding the
  /// caller when it changes. False when no [ProfileProvider] is above
  /// [context] or the profile has not loaded, so GST-only UI stays hidden.
  static bool hasVerifiedGstin(BuildContext context) {
    try {
      return Provider.of<ProfileProvider>(context).isGstinVerified;
    } on ProviderNotFoundException {
      return false;
    }
  }

  /// Loads the profile if a [ProfileProvider] is registered (no-op otherwise).
  static void ensureLoaded(BuildContext context) {
    try {
      context.read<ProfileProvider>().fetchProfile();
    } on ProviderNotFoundException {
      return;
    }
  }

  String get gstinLegalName => _gstinLegalName;

  /// Company name for forms: GSTIN trade/legal name, else the saved
  /// business name.
  String get gstinCompanyName => _gstinCompanyName.isNotEmpty
      ? _gstinCompanyName
      : _gstinLegalName.isNotEmpty
      ? _gstinLegalName
      : _businessName;
  int get teamCount => _teamCount;

  // Form Controllers
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController dobController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController businessNameController = TextEditingController();
  final TextEditingController gstinController = TextEditingController();

  void initControllers() {
    firstNameController.text = _firstName;
    lastNameController.text = _lastName;
    phoneController.text = _phone;
    dobController.text = DobFormat.display(_dob);
    emailController.text = _email;
    businessNameController.text = _businessName;
    gstinController.text = _gstin;
  }

  /// Logged-in customer's mobile as the 10 local digits receiver fields
  /// accept (drops a `+91` / leading country code and any separators).
  String get localMobileNumber {
    final digits = _phone.replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }

  /// Puts the customer's own name and 10-digit mobile into empty receiver
  /// fields. Uses only the loaded profile, never the placeholder values, and
  /// never overwrites text the user already entered.
  void fillReceiverDetails(
    TextEditingController name,
    TextEditingController phone,
  ) {
    if (!_hasLoaded) return;
    if (name.text.trim().isEmpty && fullName.isNotEmpty) name.text = fullName;
    final mobile = localMobileNumber;
    if (phone.text.trim().isEmpty && mobile.length == 10) phone.text = mobile;
  }

  Future<void>? _profileLoad;

  /// Loads the profile once. A caller arriving while a load is in flight
  /// waits for that same load instead of returning before data arrives.
  Future<void> fetchProfile({bool force = false}) {
    if (_profileLoad != null) return _profileLoad!;
    if (_hasLoaded && !force) return Future.value();
    return _profileLoad = _loadProfile().whenComplete(
      () => _profileLoad = null,
    );
  }

  Future<void> _loadProfile() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiService.get(
        ApiEndpoints.customerProfile,
        requiresAuth: true,
      );
      _applyProfile(CustomerProfileModel.fromJson(_profileJson(response)));
      _hasLoaded = true;
    } catch (error) {
      _errorMessage = _readableError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateProfile() async {
    if (_isSaving) return false;
    _isSaving = true;
    _errorMessage = null;
    _gstinCheckFailed = false;
    notifyListeners();

    // CA-08: a new or still-unverified GSTIN is checked with Surepass first,
    // so only verified numbers reach the account (GST invoices need one).
    final gstin = gstinController.text.trim().toUpperCase();
    if (gstin.isNotEmpty && !(isGstinVerified && gstin == _gstin)) {
      final check = await verifyAndSaveGstin(gstin);
      if (!check.verified) {
        _gstinCheckFailed = true;
        _isSaving = false;
        notifyListeners();
        return false;
      }
    }
    final keepVerified = isGstinVerified && gstin == _gstin;

    final name = [
      firstNameController.text.trim(),
      lastNameController.text.trim(),
    ].where((part) => part.isNotEmpty).join(' ');
    final update = CustomerProfileModel(
      name: name,
      email: emailController.text.trim(),
      phone: _phone,
      dob: _apiDate(dobController.text),
      businessName: businessNameController.text.trim(),
      gstin: gstin,
    );

    try {
      final response = await _apiService.patch(
        ApiEndpoints.customerProfile,
        update.toUpdateJson(),
        requiresAuth: true,
      );
      final json = _tryProfileJson(response);
      _applyProfile(
        json == null ? update : CustomerProfileModel.fromJson(json),
        fallbackPhone: _phone,
      );
      // A PATCH reply without the verification flag must not undo it.
      if (keepVerified && _gstin == gstin) _gstinVerified = true;
      _hasLoaded = true;
      return true;
    } catch (error) {
      _errorMessage = _readableError(error);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> uploadProfileImage(String filePath) async {
    if (_isUploadingImage) return false;
    _isUploadingImage = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiService.multipartPatch(
        ApiEndpoints.customerProfileImage,
        fields: const {},
        files: {'file': filePath},
        requiresAuth: true,
      );
      final uploadedImage = _profileImageFromResponse(response);
      if (uploadedImage.isNotEmpty) _profileImage = uploadedImage;
      final json = _tryProfileJson(response);
      if (json != null) {
        _applyProfile(CustomerProfileModel.fromJson(json));
      }
      if (_profileImage.isEmpty) {
        await fetchProfile(force: true);
      }
      return true;
    } catch (error) {
      _errorMessage = _readableError(error);
      return false;
    } finally {
      _isUploadingImage = false;
      notifyListeners();
    }
  }

  Future<bool> updateGstin(String value) async {
    if (_isSavingGstin) return false;
    final gstin = value.trim().toUpperCase();
    _isSavingGstin = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final response = await _apiService.patch(ApiEndpoints.customerProfile, {
        'gstin': gstin,
      }, requiresAuth: true);
      final json = _tryProfileJson(response);
      if (json != null) {
        final returnedProfile = CustomerProfileModel.fromJson(json);
        _applyProfile(returnedProfile);
        if (returnedProfile.gstin.isEmpty) {
          _gstin = gstin;
          gstinController.text = gstin;
        }
      } else {
        // Saved without a check (Profile edit): it is verified again later.
        if (gstin != _gstin) _gstinVerified = false;
        _gstin = gstin;
        gstinController.text = gstin;
      }
      return true;
    } catch (error) {
      _errorMessage = _readableError(error);
      return false;
    } finally {
      _isSavingGstin = false;
      notifyListeners();
    }
  }

  /// Verifies [value] with Surepass and saves it to the account
  /// (`POST /users/me/business/gstin/verify`). Only an active, verified
  /// result for the same GSTIN counts.
  Future<GstinCheckResult> verifyAndSaveGstin(String value) async {
    final gstin = value.trim().toUpperCase();
    _isSavingGstin = true;
    notifyListeners();
    try {
      final response = await _apiService.post(
        ApiEndpoints.verifyCustomerGstin,
        {'gstin': gstin},
        requiresAuth: true,
      );
      final data = response is Map && response['data'] is Map
          ? Map<String, dynamic>.from(response['data'] as Map)
          : null;
      final returned = data?['gstin']?.toString().trim().toUpperCase();
      final state = data?['verification_status']
          ?.toString()
          .trim()
          .toLowerCase();
      final registration =
          data?['gstin_status']?.toString().trim().toLowerCase() ?? '';
      final verified =
          data != null &&
          (returned == null || returned.isEmpty || returned == gstin) &&
          state == 'verified' &&
          (registration.isEmpty || registration == 'active');
      if (!verified) return const GstinCheckResult.failed();
      String pick(List<String> keys) {
        for (final key in keys) {
          final text = data[key]?.toString().trim() ?? '';
          if (text.isNotEmpty && text != 'null') return text;
        }
        return '';
      }

      final name = pick(const ['legal_name', 'business_name', 'trade_name']);
      // Company / trade name field: the trade name, else the legal name.
      final company = pick(const ['trade_name', 'legal_name', 'business_name']);
      _gstin = gstin;
      gstinController.text = gstin;
      _gstinVerified = true;
      _gstinLegalName = name;
      _gstinCompanyName = company;
      return GstinCheckResult.verified(name, companyName: company);
    } catch (error) {
      AppLogger.debug('GSTIN verification failed: $error');
      return const GstinCheckResult.failed();
    } finally {
      _isSavingGstin = false;
      notifyListeners();
    }
  }

  void _applyProfile(CustomerProfileModel profile, {String? fallbackPhone}) {
    final normalizedName = profile.name.trim();
    if (normalizedName.isNotEmpty) {
      final parts = normalizedName.split(RegExp(r'\s+'));
      _firstName = parts.first;
      _lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    }
    _email = profile.email.isEmpty ? _email : profile.email;
    _phone = profile.phone.isEmpty ? (fallbackPhone ?? _phone) : profile.phone;
    // Null/missing optional values are parsed as empty strings. They must
    // replace any previously loaded value rather than showing sample or stale
    // data in Edit Profile.
    _dob = profile.dob;
    _businessName = profile.businessName;
    // An authenticated profile with an empty GSTIN is a valid “not added”
    // state and must replace the pre-load fallback value.
    _gstin = profile.gstin;
    _gstinVerified = profile.gstinVerified;
    _gstinLegalName = profile.gstinLegalName;
    _gstinCompanyName = profile.gstinTradeName;
    _profileImage = profile.profileImage.isEmpty
        ? _profileImage
        : profile.profileImage;
    initControllers();
  }

  Map<String, dynamic> _profileJson(dynamic response) {
    final result = _tryProfileJson(response);
    if (result == null) throw const FormatException('Profile data is missing');
    return result;
  }

  Map<String, dynamic>? _tryProfileJson(dynamic value) {
    if (value is! Map) return null;
    final map = Map<String, dynamic>.from(value);
    const profileKeys = {
      'name',
      'fullName',
      'firstName',
      'email',
      'phone',
      'dob',
      'businessName',
      'gstin',
      'profileImageKey',
      'profileImage',
      'profileImageUrl',
      'avatar',
      'avatarUrl',
      'image',
    };
    if (map.keys.any(profileKeys.contains)) return map;
    for (final key in const ['data', 'user', 'profile', 'result']) {
      final nested = _tryProfileJson(map[key]);
      if (nested != null) return nested;
    }
    return null;
  }

  String _profileImageFromResponse(dynamic value) {
    if (value is String) return value.trim();
    if (value is! Map) return '';
    for (final key in const [
      'profileImageKey',
      'profileImage',
      'profileImageUrl',
      'avatar',
      'avatarUrl',
      'image',
      'url',
      'path',
      'key',
      'location',
    ]) {
      final result = _profileImageFromResponse(value[key]);
      if (result.isNotEmpty) return result;
    }
    for (final key in const ['data', 'user', 'profile', 'result']) {
      final result = _profileImageFromResponse(value[key]);
      if (result.isNotEmpty) return result;
    }
    return '';
  }

  String _apiDate(String value) {
    final cleaned = value.trim().replaceAll('/', '-');
    final parts = cleaned.split('-');
    if (parts.length != 3) return cleaned;
    return '${int.tryParse(parts[0]) ?? parts[0]}-${int.tryParse(parts[1]) ?? parts[1]}-${parts[2]}';
  }

  String _readableError(Object error) {
    if (error is ApiException) return error.message;
    return userFacingError(error);
  }

  // -------------------------------------------------------------
  // LOGOUT FUNCTION
  // -------------------------------------------------------------
  // lib/features/profile/provider/profile_provider.dart

  Future<void> logout(BuildContext context) async {
    _isLoggingOut = true;
    notifyListeners();
    final endSession = SessionScope.endSessionOf(context);

    try {
      final String? token = await AppPreferences.getAccessToken();
      await _apiService.post(ApiEndpoints.logout, {}, token: token);
    } catch (e) {
      AppLogger.debug("Logout notice: $e");
    } finally {
      // Local logout must always complete, including when the server session
      // already expired or the network is unavailable.
      await AppPreferences.clearAll();
      unawaited(PushRegistrationService.instance.unregister());
      // Discards this and every other provider, then opens Login.
      endSession();
    }
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    phoneController.dispose();
    dobController.dispose();
    emailController.dispose();
    businessNameController.dispose();
    gstinController.dispose();
    super.dispose();
  }
}

/// Outcome of [ProfileProvider.verifyAndSaveGstin].
class GstinCheckResult {
  const GstinCheckResult.verified(this.legalName, {this.companyName = ''})
    : verified = true;
  const GstinCheckResult.failed()
    : verified = false,
      legalName = '',
      companyName = '';

  final bool verified;

  /// Registered name from Surepass (may be empty).
  final String legalName;

  /// Trade name (else legal name) for the company name field.
  final String companyName;
}
