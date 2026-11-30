class CustomerProfileModel {
  const CustomerProfileModel({
    required this.name,
    required this.email,
    required this.phone,
    required this.dob,
    required this.businessName,
    required this.gstin,
    this.profileImage = '',
    this.gstinVerified = false,
    this.gstinLegalName = '',
    this.gstinTradeName = '',
  });

  final String name;
  final String email;
  final String phone;
  final String dob;
  final String businessName;
  final String gstin;
  final String profileImage;

  /// True when the saved [gstin] passed the Surepass check
  /// (`gstVerificationStatus: verified`).
  final bool gstinVerified;

  /// Registered name from the saved Surepass result, when sent.
  final String gstinLegalName;

  /// Trade name from the saved Surepass result, when sent.
  final String gstinTradeName;

  factory CustomerProfileModel.fromJson(Map<String, dynamic> json) {
    final firstName = _text(json['firstName']);
    final lastName = _text(json['lastName']);
    final combinedName = [
      firstName,
      lastName,
    ].where((part) => part.isNotEmpty).join(' ');

    return CustomerProfileModel(
      name: _text(json['name']).isNotEmpty
          ? _text(json['name'])
          : _text(json['fullName']).isNotEmpty
          ? _text(json['fullName'])
          : combinedName,
      email: _text(json['email']),
      phone: _text(json['phone']),
      dob: _text(json['dob']),
      businessName: _text(json['businessName']),
      gstin: _text(json['gstin']),
      gstinVerified: _gstinVerified(json),
      gstinLegalName: _gstinName(json, const [
        'legal_name',
        'business_name',
        'trade_name',
      ]),
      gstinTradeName: _gstinName(json, const ['trade_name']),
      profileImage: _firstImageText([
        json['profileImageKey'],
        json['profileImage'],
        json['profileImageUrl'],
        json['avatar'],
        json['avatarUrl'],
        json['image'],
      ]),
    );
  }

  Map<String, dynamic> toUpdateJson() => {
    'name': name,
    'email': email,
    'dob': dob,
    'businessName': businessName,
    'gstin': gstin,
  };

  static String _text(dynamic value) => value?.toString().trim() ?? '';

  static Map<String, dynamic> _business(Map<String, dynamic> json) =>
      json['business'] is Map
      ? Map<String, dynamic>.from(json['business'] as Map)
      : const {};

  static bool _gstinVerified(Map<String, dynamic> json) {
    final gstin = _text(json['gstin']).toUpperCase();
    if (gstin.isEmpty) return false;
    for (final source in [json, _business(json)]) {
      for (final key in const ['gstinVerified', 'isGstinVerified']) {
        if (source[key] == true) return true;
      }
      final status = _text(
        source['gstVerificationStatus'] ?? source['gst_verification_status'],
      ).toLowerCase();
      if (status == 'verified') {
        // A saved Surepass result for a different GSTIN does not count.
        final details = source['surepassGstinDetails'];
        final checked = details is Map
            ? _text(details['gstin']).toUpperCase()
            : '';
        return checked.isEmpty || checked == gstin;
      }
    }
    return false;
  }

  static String _gstinName(Map<String, dynamic> json, List<String> keys) {
    for (final source in [json, _business(json)]) {
      final details = source['surepassGstinDetails'];
      if (details is! Map) continue;
      for (final key in keys) {
        final value = _text(details[key]);
        if (value.isNotEmpty && value != 'null') return value;
      }
    }
    return '';
  }

  static String _firstImageText(List<dynamic> values) {
    for (final value in values) {
      final text = value is Map
          ? _firstImageText([
              value['url'],
              value['path'],
              value['key'],
              value['location'],
            ])
          : _text(value);
      if (text.isNotEmpty) return text;
    }
    return '';
  }
}
