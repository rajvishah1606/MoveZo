class UserModel {
  final int id;
  final String phone;
  final String email;
  final String fullName;
  final String? dob;
  final List<String> roles;
  final String kycStatus;
  final String verificationStatus;
  final String language;
  final String? businessName;
  final String? gstin;
  final dynamic notificationPreferences;
  final bool isAndroid;
  final bool isIOS;
  final String fcmToken;

  UserModel({
    required this.id,
    required this.phone,
    required this.email,
    required this.fullName,
    this.dob,
    required this.roles,
    required this.kycStatus,
    required this.verificationStatus,
    required this.language,
    this.businessName,
    this.gstin,
    this.notificationPreferences,
    required this.isAndroid,
    required this.isIOS,
    required this.fcmToken,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] ?? 0,
      phone: json['phone'] ?? '',
      email: json['email'] ?? '',
      fullName: json['fullName'] ?? '',
      dob: json['dob'],
      roles: List<String>.from(json['roles'] ?? []),
      kycStatus: json['kycStatus'] ?? '',
      verificationStatus: json['verificationStatus'] ?? '',
      language: json['language'] ?? '',
      businessName: json['businessName'],
      gstin: json['gstin'],
      notificationPreferences: json['notificationPreferences'],
      isAndroid: json['isAndroid'] ?? false,
      isIOS: json['isIOS'] ?? false,
      fcmToken: json['fcmToken'] ?? '',
    );
  }
}
