import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/push/push_registration_service.dart';
import '../../../routes/app_navigator.dart';
import '../../../routes/app_pages.dart';
import '../../../core/services/shared_preferences.dart';
import '../model/otp_session_model.dart';
import '../../referral/services/referral_service.dart';
import '../../dashboard/provider/dashboard_provider.dart';
import '../../../core/services/api_error_message.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OtpProvider extends ChangeNotifier {
  OtpProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService() {
    otpInputFocus.addListener(notifyListeners);
  }

  /// One real text field drives all five boxes. A per-box field cannot see
  /// Backspace pressed in an empty box (soft keyboards send no key event),
  /// so a single field is the reliable way to delete backwards.
  final TextEditingController otpInput = TextEditingController();
  final FocusNode otpInputFocus = FocusNode();

  /// Index of the box that receives the next digit (the last box once full).
  int get activeBox => otpInput.text.length.clamp(0, otpLength - 1);

  static const otpLength = 5;

  /// Splits the typed/pasted/deleted [value] across the five boxes.
  void onOtpInputChanged(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    final text = digits.length > otpLength
        ? digits.substring(0, otpLength)
        : digits;
    if (text != otpInput.text) {
      otpInput.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    for (var i = 0; i < otpLength; i++) {
      otpControllers[i].text = i < text.length ? text[i] : '';
    }
    notifyListeners();
  }

  final List<TextEditingController> otpControllers = List.generate(
    5,
    (_) => TextEditingController(),
  );

  final ApiService _apiService;

  bool _isLoading = false;
  bool validationSubmitted = false;
  String? get otpError => otpControllers.map((c) => c.text).join().length == 5
      ? null
      : 'Please enter full 5-digit OTP';
  bool _isResending = false;
  int _resendSeconds = 30;
  Timer? _resendTimer;
  OtpSessionModel? _session;
  bool get isLoading => _isLoading;
  bool get isResending => _isResending;
  int get resendSeconds => _resendSeconds;
  bool get canResend =>
      _resendSeconds == 0 && !_isResending && !resendLimitReached && !isLocked;

  /// Wrong codes allowed before verification locks.
  static const maxWrongAttempts = 3;

  /// How long verification stays locked. Business rule to confirm; the
  /// backend must enforce the same limit and is the real authority.
  static const lockDuration = Duration(minutes: 15);

  int _wrongAttempts = 0;
  DateTime? _lockedUntil;
  Timer? _lockTimer;
  String _lockPhone = '';

  bool get isLocked =>
      _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  /// `mm:ss` left on the lock.
  String get lockRemainingLabel {
    final left = _lockedUntil?.difference(DateTime.now()) ?? Duration.zero;
    final total = left.isNegative ? 0 : left.inSeconds + 1;
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _lockKey(String phone) => 'otp_lock_until_$phone';
  String _attemptsKey(String phone) => 'otp_wrong_attempts_$phone';

  /// Restores the lock saved for [phone], so closing and reopening the app
  /// does not clear it.
  Future<void> loadLock(String? phone) async {
    _lockPhone = phone?.trim() ?? '';
    _wrongAttempts = 0;
    _lockedUntil = null;
    _lockTimer?.cancel();
    if (_lockPhone.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      _wrongAttempts = prefs.getInt(_attemptsKey(_lockPhone)) ?? 0;
      final until = prefs.getInt(_lockKey(_lockPhone));
      if (until != null) {
        final at = DateTime.fromMillisecondsSinceEpoch(until);
        if (at.isAfter(DateTime.now())) {
          _lockedUntil = at;
        } else {
          await _clearLock(prefs);
        }
      }
    }
    _watchLock();
    notifyListeners();
  }

  Future<void> _clearLock([SharedPreferences? prefs]) async {
    _wrongAttempts = 0;
    _lockedUntil = null;
    if (_lockPhone.isEmpty) return;
    prefs ??= await SharedPreferences.getInstance();
    await prefs.remove(_attemptsKey(_lockPhone));
    await prefs.remove(_lockKey(_lockPhone));
  }

  void _watchLock() {
    _lockTimer?.cancel();
    if (!isLocked) return;
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isLocked) {
        timer.cancel();
        unawaited(_clearLock());
      }
      notifyListeners();
    });
  }

  Future<void> _lock() async {
    _lockedUntil = DateTime.now().add(lockDuration);
    clearInputs();
    if (_lockPhone.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        _lockKey(_lockPhone),
        _lockedUntil!.millisecondsSinceEpoch,
      );
      await prefs.setInt(_attemptsKey(_lockPhone), _wrongAttempts);
    }
    _watchLock();
  }

  Future<void> _recordWrongAttempt() async {
    _wrongAttempts++;
    if (_wrongAttempts >= maxWrongAttempts) return _lock();
    if (_lockPhone.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_attemptsKey(_lockPhone), _wrongAttempts);
    }
  }

  /// At most this many resends in an hour.
  static const maxResendsPerHour = 5;
  final List<DateTime> _resends = [];

  bool get resendLimitReached {
    final hourAgo = DateTime.now().subtract(const Duration(hours: 1));
    _resends.removeWhere((at) => at.isBefore(hourAgo));
    return _resends.length >= maxResendsPerHour;
  }

  /// Verify is enabled only when every box is filled.
  bool get isComplete => otpInput.text.length == otpLength;
  OtpSessionModel? get session => _session;

  String get resendTimerLabel =>
      '00:${_resendSeconds.toString().padLeft(2, '0')}';

  void startResendCountdown() {
    _resendTimer?.cancel();
    _resendSeconds = 30;
    notifyListeners();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendSeconds <= 1) {
        _resendSeconds = 0;
        timer.cancel();
      } else {
        _resendSeconds--;
      }
      notifyListeners();
    });
  }

  Future<void> resendOtp(BuildContext context, {String? phone}) async {
    if (!canResend || phone == null || phone.trim().isEmpty) return;
    _isResending = true;
    notifyListeners();
    try {
      final language = context.locale.languageCode;
      await _apiService.post('${ApiEndpoints.resendOtp}?language=$language', {
        'phone': phone.trim(),
      });
      _resends.add(DateTime.now());
      clearInputs();
      startResendCountdown();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('otp_resent'.tr()),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        _showSnackBar(context, userFacingError(error));
      }
    } finally {
      _isResending = false;
      notifyListeners();
    }
  }

  Future<void> verifyOtpCode(
    BuildContext context, {
    String? phone,
    String? email,
  }) async {
    if (isLocked) return;
    final otp = otpControllers.map((e) => e.text).join();

    validationSubmitted = true;
    notifyListeners();
    if (otpError != null) {
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final body = <String, dynamic>{"otp": otp};
      if (phone != null && phone.isNotEmpty) body['phone'] = phone;
      //if (email != null && email.isNotEmpty) body['email'] = email;

      // 1. Call Verify OTP API
      final response = await _apiService.post(ApiEndpoints.verifyOtp, body);

      await _clearLock();

      // 2. Parse and retain the authenticated session through a typed model.
      final session = OtpSessionModel.fromResponse(response);
      _session = session;

      // 3. Persist the exact tokens represented by the model.
      await AppPreferences.saveSession(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );

      // Register this phone for push; never blocks sign-in.
      unawaited(PushRegistrationService.instance.register());

      // A referral code typed at signup is applied now the account is active.
      unawaited(ReferralService().applyPendingSignupCode());

      if (!context.mounted) return;

      clearInputs();

      // Login and registration both end here: always open on the Home tab,
      // not the tab left selected before logout (e.g. Profile).
      context.read<DashboardProvider>().updateIndex(0);
      AppNavigator.pushAndRemoveUntil(context, Routes.dashboard);
    } catch (e) {
      // The server says too many tries (429 / 423), or a wrong code (4xx).
      final status = e is ApiException ? e.statusCode : 0;
      final serverLocked = status == 429 || status == 423;
      final wrongCode = status >= 400 && status < 500 && !serverLocked;
      if (serverLocked) {
        _wrongAttempts = maxWrongAttempts;
        await _lock();
      } else if (wrongCode) {
        await _recordWrongAttempt();
      }
      if (context.mounted && !isLocked) {
        final left = maxWrongAttempts - _wrongAttempts;
        _showSnackBar(
          context,
          wrongCode && left > 0
              ? '${userFacingError(e)} ${'otp_attempts_left'.tr(args: ['$left'])}'
              : userFacingError(e),
        );
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  /// Empties the boxes and hides the error until Verify is tapped again. This
  /// provider outlives the screen, so the flag must not carry over.
  void clearInputs() {
    validationSubmitted = false;
    for (final controller in otpControllers) {
      controller.clear();
    }
    otpInput.clear();
    otpInputFocus.requestFocus();
    notifyListeners();
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _lockTimer?.cancel();
    for (final controller in otpControllers) {
      controller.dispose();
    }
    otpInput.dispose();
    otpInputFocus.dispose();
    super.dispose();
  }
}
