import 'dart:math';
import 'delivery_slot.dart';

class InputValidators {
  const InputValidators._();

  static String? required(String? value, String message) =>
      value == null || value.trim().isEmpty ? message : null;

  /// Indian mobile numbers are 10 digits and start with 6, 7, 8 or 9, so
  /// numbers such as 1234567890 or 0123456789 are rejected.
  static final RegExp indianMobilePattern = RegExp(r'^[6-9]\d{9}$');

  /// One digit repeated ten times is never a real number.
  static final RegExp _sameDigits = RegExp(r'^(\d)\1{9}$');

  static bool isValidIndianMobile(String? value) {
    final number = value?.trim() ?? '';
    return indianMobilePattern.hasMatch(number) &&
        !_sameDigits.hasMatch(number);
  }

  /// Validates the local part of an Indian mobile number.
  ///
  /// The country code is rendered separately by [MovezoPhoneNumberField], so
  /// callers should pass only the digits entered by the user.
  static String? mobileNumber(
    String? value, {
    String requiredMessage = 'Please enter your mobile number',
    String invalidMessage =
        'Please enter a valid 10-digit mobile number (starts with 6-9)',
  }) {
    final error = required(value, requiredMessage);
    if (error != null) return error;
    return isValidIndianMobile(value) ? null : invalidMessage;
  }

  static String? email(
    String? value, {
    String requiredMessage = 'Please enter your email address',
    String invalidMessage = 'Please enter a valid email address',
    bool optional = false,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty && optional) return null;
    final error = required(trimmed, requiredMessage);
    if (error != null) return error;
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(trimmed)
        ? null
        : invalidMessage;
  }

  static String? addressLine(String? value, String requiredMessage) {
    final error = required(value, requiredMessage);
    if (error != null) return error;
    return value!.trim().length < 3 ? requiredMessage : null;
  }

  static String? cityOrState(
    String? value,
    String requiredMessage,
    String invalidMessage,
  ) {
    final error = required(value, requiredMessage);
    if (error != null) return error;
    return RegExp(
          r"^[A-Za-z\u0900-\u097F\u0A80-\u0AFF .'-]+$",
        ).hasMatch(value!.trim())
        ? null
        : invalidMessage;
  }

  static String? indianPincode(
    String? value,
    String requiredMessage,
    String invalidMessage,
  ) {
    final error = required(value, requiredMessage);
    if (error != null) return error;
    return RegExp(r'^[1-9][0-9]{5}$').hasMatch(value!.trim())
        ? null
        : invalidMessage;
  }

  // Field rules of the customer form-validation sheet (FV-001 onwards).

  /// Letters of any script with spaces, dots, apostrophes and hyphens.
  static final RegExp _personName = RegExp(
    r"^\p{L}[\p{L}\p{M} .'\-]*$",
    unicode: true,
  );

  /// A company or job title: also digits and `& , ( ) /`.
  static final RegExp _businessName = RegExp(
    r"^[\p{L}\p{M}\p{N} &.,'()\-/]+$",
    unicode: true,
  );

  /// House, shop or unit number: letters, digits, `/` and `-`.
  static final RegExp _unitNumber = RegExp(
    r'^[\p{L}\p{M}\p{N} /\-]*$',
    unicode: true,
  );

  static final RegExp gstinPattern = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
  );

  static const int emailMaxLength = 254;

  /// [message] unless the trimmed value is [min] to [max] characters long.
  /// An empty value passes when [optional].
  static String? length(
    String? value,
    String message, {
    int min = 1,
    required int max,
    bool optional = false,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return optional ? null : message;
    final count = text.runes.length;
    return count < min || count > max ? message : null;
  }

  static String? personName(
    String? value,
    String message, {
    int min = 2,
    int max = 30,
    bool optional = false,
  }) {
    final error = length(
      value,
      message,
      min: min,
      max: max,
      optional: optional,
    );
    final text = value?.trim() ?? '';
    if (error != null || text.isEmpty) return error;
    return _personName.hasMatch(text) ? null : message;
  }

  static String? businessName(
    String? value,
    String message, {
    int min = 2,
    int max = 100,
    bool optional = false,
  }) {
    final error = length(
      value,
      message,
      min: min,
      max: max,
      optional: optional,
    );
    final text = value?.trim() ?? '';
    if (error != null || text.isEmpty) return error;
    return _businessName.hasMatch(text) ? null : message;
  }

  static String? unitNumber(
    String? value,
    String message, {
    int max = 20,
    bool optional = true,
  }) {
    final error = length(value, message, max: max, optional: optional);
    final text = value?.trim() ?? '';
    if (error != null || text.isEmpty) return error;
    return _unitNumber.hasMatch(text) ? null : message;
  }

  /// A 15-character GSTIN; only the format, not whether it is registered.
  static String? gstin(String? value, String message, {bool optional = true}) {
    final text = value?.trim().toUpperCase() ?? '';
    if (text.isEmpty) return optional ? null : message;
    return gstinPattern.hasMatch(text) ? null : message;
  }

  static bool isAdult(DateTime birth, {DateTime? now}) {
    final today = now ?? DateTime.now();
    return !DateTime(
      birth.year + 18,
      birth.month,
      birth.day,
    ).isAfter(DateTime(today.year, today.month, today.day));
  }

  /// Route points closer than this are the same place.
  static const double samePlaceMeters = 100;

  static bool isSamePlace(
    double latitudeA,
    double longitudeA,
    double latitudeB,
    double longitudeB,
  ) =>
      metersBetween(latitudeA, longitudeA, latitudeB, longitudeB) <
      samePlaceMeters;

  /// An order's drop must be at least this far (straight line) from pickup.
  static const double minDropMeters = 1000;

  static bool isDropTooClose(
    double pickupLatitude,
    double pickupLongitude,
    double dropLatitude,
    double dropLongitude,
  ) =>
      metersBetween(
        pickupLatitude,
        pickupLongitude,
        dropLatitude,
        dropLongitude,
      ) <
      minDropMeters;

  /// Straight-line distance between two points.
  static double metersBetween(
    double latitudeA,
    double longitudeA,
    double latitudeB,
    double longitudeB,
  ) {
    double radians(double degrees) => degrees * pi / 180;
    final dLat = radians(latitudeB - latitudeA);
    final dLng = radians(longitudeB - longitudeA);
    final h =
        pow(sin(dLat / 2), 2) +
        cos(radians(latitudeA)) *
            cos(radians(latitudeB)) *
            pow(sin(dLng / 2), 2);
    return 2 * 6371000 * asin(min(1, sqrt(h)));
  }

  /// The translation key of what is wrong with a scheduled pickup, or null. A
  /// pickup is the start of one of the [DeliverySlots].
  static String? scheduleErrorKey(DateTime pickup, {DateTime? now}) {
    final from = now ?? DateTime.now();
    final day = DateTime(pickup.year, pickup.month, pickup.day);
    if (day.isAfter(DeliverySlots.days(now: from).last)) {
      return 'v_schedule_range';
    }
    if (!DeliverySlots.isOpen(pickup, now: from)) return 'v_schedule_lead';
    if (!DeliverySlots.isSlotStart(pickup)) return 'v_schedule_slot';
    return null;
  }
}
