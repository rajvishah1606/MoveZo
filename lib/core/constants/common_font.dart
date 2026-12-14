import 'package:flutter/painting.dart';

class Fonts {
  static const String rootPath = "assets/fonts/satoshi/";

  static const String fontFamily = "Satoshi";

  // The one text scale of both MoveZo apps (customer and driver). Use only
  // these sizes; change a value here to change it everywhere.
  /// Badges and timestamps.
  static const double sizeCaption = 10;

  /// Body text, hints and inputs (regular / medium weight).
  static const double sizeRegular = 12;

  /// Emphasised text, card titles and every button label (semi-bold / bold).
  static const double sizeBold = 14;

  /// Popup, sheet and section titles.
  static const double sizeTitle = 16;

  /// Auth page titles, OTP digits and amounts.
  static const double sizeHeading = 20;

  /// The single largest figure or headline of a screen.
  static const double sizeDisplay = 24;

  /// Snaps a design [size] to the scale: below 15, semi-bold and heavier text
  /// uses [sizeBold] and everything else [sizeRegular].
  static double sizeFor(double size, FontWeight? weight) {
    if (size >= 23) return sizeDisplay;
    if (size >= 19) return sizeHeading;
    if (size > 15) return sizeTitle;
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
