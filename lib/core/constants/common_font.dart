import 'package:flutter/painting.dart';

class Fonts {
  static const String rootPath = "assets/fonts/satoshi/";

  static const String fontFamily = "Satoshi";

  // App-wide text sizes: regular/medium copy uses 11, semi-bold and bold 13.
  // Headline and amount styles (16+) keep their own sizes.
  static const double sizeRegular = 11;
  static const double sizeBold = 13;

  /// Sizes at or above this are headlines/amounts and keep their design size.
  static const double headlineThreshold = 15;

  /// Maps a design [size] to the app-wide scale for [weight]: below
  /// [headlineThreshold], semi-bold and heavier text uses [sizeBold] and
  /// everything else [sizeRegular]; headline sizes are returned unchanged.
  static double sizeFor(double size, FontWeight? weight) {
    if (size <= 0 || size >= headlineThreshold) return size;
    final isBold = weight != null && weight.value >= FontWeight.w600.value;
    return isBold ? sizeBold : sizeRegular;
  }

  /// Global text styles. Use these (or [sizeRegular] / [sizeBold]) instead
  /// of hard-coded font sizes so every screen follows the app-wide scale.
  static TextStyle regular({
    Color color = const Color(0xFF1F1F1F),
    FontWeight weight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: sizeRegular,
    fontWeight: weight,
    color: color,
    height: 1.15,
  );

  static TextStyle bold({
    Color color = const Color(0xFF1F1F1F),
    FontWeight weight = FontWeight.w700,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: sizeBold,
    fontWeight: weight,
    color: color,
    height: 1.15,
  );

  static const String satoshiLight = fontFamily;
  static const String satoshiRegular = fontFamily;
  static const String satoshiMedium = fontFamily;
  static const String satoshiBold = fontFamily;
  static const String satoshiBlack = fontFamily;

  // Compatibility aliases keep existing screens on the registered Satoshi
  // family while their semantic constant names are migrated incrementally.
  static const String helveticaRegular = satoshiRegular;
  static const String helveticaBold = satoshiBold;
  static const String helveticaSemiBold = satoshiMedium;
}
