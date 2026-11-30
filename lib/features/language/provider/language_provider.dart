import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

class LanguageModel {
  final String name;
  final String languageCode;
  final String flagUrl;

  LanguageModel({
    required this.name,
    required this.languageCode,
    required this.flagUrl,
  });
}

class LanguageProvider extends ChangeNotifier {
  // Define only your supported languages
  final List<LanguageModel> _languages = [
    LanguageModel(
      name: "English",
      languageCode: "en",
      flagUrl: "https://flagcdn.com/w160/in.png", // UK Flag
    ),
    LanguageModel(
      name: "हिन्दी",
      languageCode: "hi",
      flagUrl: "https://flagcdn.com/w160/in.png", // India Flag
    ),
    LanguageModel(
      name: "ગુજરાતી",
      languageCode: "gu",
      flagUrl: "https://flagcdn.com/w160/in.png", // India Flag
    ),
  ];

  List<LanguageModel> get languages => _languages;

  /// Changes the application language globally and updates UI state
  Future<void> changeLanguage(BuildContext context, String languageCode) async {
    Locale newLocale = Locale(languageCode);
    await context.setLocale(newLocale);
    notifyListeners(); // Forces UI update across the whole app
  }
}
