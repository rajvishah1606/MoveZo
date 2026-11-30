class UserProfileModel {
  final String firstName;
  final String lastName;
  final String phone;
  final String dob;
  final String email;
  final String avatarUrl;

  UserProfileModel({
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.dob,
    required this.email,
    required this.avatarUrl,
  });

  UserProfileModel copyWith({
    String? firstName,
    String? lastName,
    String? phone,
    String? dob,
    String? email,
    String? avatarUrl,
  }) {
    return UserProfileModel(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      phone: phone ?? this.phone,
      dob: dob ?? this.dob,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }
}
