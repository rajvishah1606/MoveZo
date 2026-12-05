import 'package:flutter/material.dart';
import '../../../core/constants/common_font.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../provider/language_provider.dart';
import '../../../core/utils/image_url_resolver.dart';

class LanguageScreen extends StatelessWidget {
  const LanguageScreen({this.onContinue, super.key});

  /// First start, before Login: the screen has no back button and a
  /// Continue button that calls this once a language is chosen.
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final languageProvider = context.watch<LanguageProvider>();
    final currentLanguageCode = context.locale.languageCode;

    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: "language_title",
        subtitle: "choose_language_subtitle",
        showBackButton: onContinue == null,
      ),
      bottomNavigationBar: onContinue == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  MovezoLayout.pageHorizontalPadding,
                  8,
                  MovezoLayout.pageHorizontalPadding,
                  16,
                ),
                child: SizedBox(
                  height: 54,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: primaryGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ElevatedButton(
                      key: const ValueKey('language-continue'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: onContinue,
                      child: Text(
                        'continue'.tr(),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: colorWhite,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
      body: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: MovezoLayout.pageHorizontalPadding,
          vertical: 16,
        ),
        child: GridView.builder(
          itemCount: languageProvider.languages.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, // 2 Columns exactly like the mockup image
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 1.15, // Square/rectangular card ratio matching UI
          ),
          itemBuilder: (context, index) {
            final lang = languageProvider.languages[index];
            final bool isSelected = currentLanguageCode == lang.languageCode;

            return GestureDetector(
              onTap: () async {
                await context.read<LanguageProvider>().changeLanguage(
                  context,
                  lang.languageCode,
                );
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Main Language Card Card Box
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF2563EB)
                            : Colors.grey.shade200,
                        width: isSelected ? 2.0 : 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Flag Clip
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.network(
                              ImageUrlResolver.resolve(lang.flagUrl),
                              width: 65,
                              height: 42,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  Container(
                                    width: 65,
                                    height: 42,
                                    color: Colors.grey.shade300,
                                    child: const Icon(
                                      Icons.flag,
                                      color: Colors.white,
                                    ),
                                  ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Language Text Description
                          Text(
                            lang.name,
                            style: TextStyle(
                              fontSize: isSelected
                                  ? Fonts.sizeBold
                                  : Fonts.sizeRegular,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isSelected
                                  ? const Color(0xFF2563EB)
                                  : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Top Right Checkbox Indicator Badge
                  if (isSelected)
                    Positioned(
                      top: -4,
                      right: -4,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Color(0xFF2563EB),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
