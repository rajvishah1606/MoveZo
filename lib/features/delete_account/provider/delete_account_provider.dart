import 'package:flutter/foundation.dart';

import '../../../core/services/api_error_message.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utils/app_logger.dart';
import '../services/account_deletion_api.dart';
import '../services/account_deletion_blockers.dart';

enum DeleteAccountStage { loading, loadFailed, blocked, form, submitted }

/// Why the customer is leaving. [apiText] is what MoveZo's reviewers read, so
/// it stays English in every language.
enum DeletionReason {
  notNeeded('delete_account_reason_not_needed', 'I no longer need the service'),
  otherAccount('delete_account_reason_other_account', 'I have another account'),
  serviceProblem(
    'delete_account_reason_service',
    'I had a problem with the service',
  ),
  privacy('delete_account_reason_privacy', 'I am concerned about my privacy'),
  other('delete_account_reason_other', '');

  const DeletionReason(this.labelKey, this.apiText);

  final String labelKey;
  final String apiText;
}

/// State of the Delete Account screen: preconditions, reason, confirmation,
/// OTP check and the deletion request.
class DeleteAccountProvider extends ChangeNotifier {
  DeleteAccountProvider({
    required Future<String> Function() loadMobile,
    ApiService? apiService,
  }) : _loadMobile = loadMobile,
       _api = AccountDeletionApi(apiService: apiService),
       _blockerCheck = AccountDeletionBlockers(apiService: apiService);

  /// `minLength` / `maxLength` of the request's `reason`.
  static const minReasonLength = 5;
  static const maxDetailsLength = 1900;

  /// The signed-in customer's 10-digit mobile number.
  final Future<String> Function() _loadMobile;
  final AccountDeletionApi _api;
  final AccountDeletionBlockers _blockerCheck;

  DeleteAccountStage _stage = DeleteAccountStage.loading;
  List<DeletionBlocker> _blockers = const [];
  AccountDeletionRequest? _request;
  DeletionReason? _reason;
  String _details = '';
  bool _acknowledged = false;
  bool _busy = false;
  bool _otpVerified = false;
  bool _disposed = false;
  String _phone = '';
  String? _errorMessage;
  bool _failed = false;

  DeleteAccountStage get stage => _stage;
  List<DeletionBlocker> get blockers => _blockers;
  AccountDeletionRequest? get request => _request;
  DeletionReason? get reason => _reason;
  bool get acknowledged => _acknowledged;
  bool get isBusy => _busy;

  /// The OTP is used up; a failed submission is retried without a new one.
  bool get isOtpVerified => _otpVerified;
  String get phone => _phone;
  String? get errorMessage => _errorMessage;

  /// The last action failed; [errorMessage] may still be null.
  bool get hasFailed => _failed;

  String get reasonText {
    final details = _details.trim();
    final reason = _reason;
    if (reason == null || reason == DeletionReason.other) return details;
    return details.isEmpty ? reason.apiText : '${reason.apiText}: $details';
  }

  bool get canContinue =>
      !_busy &&
      _acknowledged &&
      _reason != null &&
      reasonText.length >= minReasonLength;

  void selectReason(DeletionReason? value) {
    _reason = value;
    notifyListeners();
  }

  void updateDetails(String value) {
    _details = value;
    notifyListeners();
  }

  void setAcknowledged(bool value) {
    _acknowledged = value;
    notifyListeners();
  }

  /// Shows an earlier request if one is open, else checks the preconditions.
  Future<void> load() async {
    _stage = DeleteAccountStage.loading;
    _errorMessage = null;
    notifyListeners();
    try {
      _request = await _api.openRequest();
      if (_request != null) {
        _stage = DeleteAccountStage.submitted;
      } else {
        final mobile = await _loadMobile();
        if (mobile.length != 10) {
          throw StateError('Signed-in mobile number is unavailable');
        }
        _phone = '+91$mobile';
        _blockers = await _blockerCheck.check();
        _stage = _blockers.isEmpty
            ? DeleteAccountStage.form
            : DeleteAccountStage.blocked;
      }
    } catch (error) {
      AppLogger.debug('Unable to open account deletion: $error');
      _errorMessage = error is ApiException ? error.message : null;
      _stage = DeleteAccountStage.loadFailed;
    }
    notifyListeners();
  }

  /// Checks the preconditions again, then sends the confirmation OTP. True
  /// when the code is on its way.
  Future<bool> sendOtp({required String language}) async {
    if (!canContinue) return false;
    return _run(() async {
      _blockers = await _blockerCheck.check();
      if (_blockers.isNotEmpty) {
        _stage = DeleteAccountStage.blocked;
        return false;
      }
      await _api.requestOtp(_phone, language: language);
      _otpVerified = false;
      return true;
    });
  }

  Future<bool> resendOtp({required String language}) => _run(() async {
    await _api.resendOtp(_phone, language: language);
    return true;
  });

  /// Verifies [otp] and submits the deletion request.
  Future<bool> confirm(String otp) => _run(() async {
    if (!_otpVerified) {
      await _api.verifyOtp(_phone, otp);
      _otpVerified = true;
    }
    try {
      await _api.submit(reasonText);
      _request = AccountDeletionRequest(
        status: 'pending',
        createdAt: DateTime.now(),
      );
    } on ApiException catch (error) {
      // 409: either a request is already open, or the server refuses it.
      if (error.statusCode != 409) rethrow;
      _request = await _api.openRequest();
      if (_request == null) rethrow;
    }
    _stage = DeleteAccountStage.submitted;
    return true;
  });

  /// Runs one action at a time and keeps its failure for the screen.
  /// [errorMessage] stays null when there is no readable message.
  Future<bool> _run(Future<bool> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _failed = false;
    _errorMessage = null;
    notifyListeners();
    try {
      return await action();
    } catch (error) {
      AppLogger.debug('Account deletion step failed: $error');
      _errorMessage = userFacingError(error, fallback: '');
      if (_errorMessage!.isEmpty) _errorMessage = null;
      _failed = true;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
