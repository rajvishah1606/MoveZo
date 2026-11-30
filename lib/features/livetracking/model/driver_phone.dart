const _phoneKeys = [
  'phone',
  'phoneNumber',
  'mobile',
  'mobileNumber',
  'contactNumber',
  'contactPhone',
];

/// Dialable driver phone number for the live-tracking Call button.
///
/// Reads the socket's assigned-driver map first, then the driver map nested
/// in the trip payload (`driver` / `assignedDriver` / `driverDetails`), then
/// flat `driverPhone`-style trip keys. Keeps a leading `+` and digits only;
/// returns null when no usable number is present.
String? driverPhoneFrom(
  Map<String, dynamic>? driver, [
  Map<String, dynamic>? trip,
]) {
  final candidates = <Object?>[
    for (final key in _phoneKeys) driver?[key],
    for (final nested in const ['driver', 'assignedDriver', 'driverDetails'])
      if (trip?[nested] is Map)
        for (final key in _phoneKeys) (trip![nested] as Map)[key],
    trip?['driverPhone'],
    trip?['driverPhoneNumber'],
    trip?['driverMobile'],
  ];
  for (final value in candidates) {
    final phone = _normalize(value);
    if (phone != null) return phone;
  }
  return null;
}

String? _normalize(Object? value) {
  final raw = value?.toString().trim() ?? '';
  if (raw.isEmpty) return null;
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length < 6) return null;
  return raw.startsWith('+') ? '+$digits' : digits;
}
