import 'package:flutter/material.dart';
import '../../../core/utils/app_logger.dart';
import '../models/user_profile_model.dart';

class EditProfileProvider extends ChangeNotifier {
  late final TextEditingController firstNameController;
  late final TextEditingController lastNameController;
  late final TextEditingController phoneController;
  late final TextEditingController dobController;
  late final TextEditingController emailController;

  String _avatarUrl =
      'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=300';

  String get avatarUrl => _avatarUrl;

  EditProfileProvider() {
    firstNameController = TextEditingController(text: "Jayesh");
    lastNameController = TextEditingController(text: "Chandnani");
    phoneController = TextEditingController(text: "+1 234 567 8900");
    dobController = TextEditingController(text: "15/08/1998");
    emailController = TextEditingController(text: "jayesh@example.com");
  }

  void updateAvatar(String newUrl) {
    _avatarUrl = newUrl;
    notifyListeners();
  }

  void saveProfileData() {
    // Construct updated model or perform API update call
    final updatedProfile = UserProfileModel(
      firstName: firstNameController.text.trim(),
      lastName: lastNameController.text.trim(),
      phone: phoneController.text.trim(),
      dob: dobController.text.trim(),
      email: emailController.text.trim(),
      avatarUrl: _avatarUrl,
    );

    AppLogger.debug(
      "Profile saved: ${updatedProfile.firstName} ${updatedProfile.lastName}",
    );
    notifyListeners();
  }

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    phoneController.dispose();
    dobController.dispose();
    emailController.dispose();
    super.dispose();
  }
}
