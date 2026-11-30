import 'package:flutter/material.dart';

// Visible Figma footer effects: black 10%/-1/1 and black 9%/-2/2.
const movezoBottomSurfaceShadows = <BoxShadow>[
  BoxShadow(color: Color(0x1A000000), offset: Offset(0, -1), blurRadius: 1),
  BoxShadow(color: Color(0x17000000), offset: Offset(0, -2), blurRadius: 2),
];
const movezoBottomSurfaceDecoration = BoxDecoration(
  color: Colors.white,
  boxShadow: movezoBottomSurfaceShadows,
);

Color colorPrimary = Color(0xFF1E40AF);
Color colorsecondary = Color(0xFF0B39FB);
Color colorbackground = Color(0xFFF9F9F9);
Color colorbackgroundForBox = Color(0xFFFEFFFE);
Color colortextDark = Color(0xFF0D1B2A);
Color colortext = Color(0xFF4C4C4C);
Color colorregulartext = Color(0xFF1F1F1F);
Color colorWhite = Color(0xffffffff);
Color colorGreen = Color(0xff51c452);
Color colorLightOrange = Color(0xfffff9f2);
Color colorDarkGrey = Color(0xff9e9e9e);
Color colorLightGrey = Color(0xfff2f2f2);
Color colorBlack = Color(0xff000000);
Color colorblacklight = Color(0xff333333);
Color colorLightBlack = Color(0xFF5D5D5D);
Color colorborder = Color(0xffC7C5CC);
Color colorborderlight = Color(0xff777777);
Color colorDashedBorder = Color(0xffE1E1E1);
Color colorPlaceHolder = Color(0xff4F4F53);
Color colorLabel = Color(0xff5D5D5D);
Color colorTextInService = Color(0xff6F6F6F);
const Color colorAppBarButtonBorder = Color(0xFFEFEFEF);
Color shimmerBaseColor = Colors.grey[300]!;
Color shimmerHighlightColor = Colors.grey[100]!;

// Vehicle selection design tokens.
//const Color vehicleCardColor = Color(0xFFFFFFFF);
const Color vehicleSelectedCardColor = Color(0xFFF1F4FF);
const Color vehicleSelectedGradientStartColor = Color(0x1A1648FF);
const Color vehicleSelectedGradientEndColor = Color(0x001648FF);
const Color vehicleCardBorderColor = Color(0xFFF0F0F0);
const Color vehicleTitleColor = Color(0xFF202124);
const Color vehicleBodyColor = Color(0xFF4F4F53);
const Color vehicleChipColor = Color(0xFFDDE2FF);
const Color vehicleEtaColor = Color(0xFF00A73A);
const Color vehicleUnavailableTextColor = Color(0xFFD92D20);
const Color vehicleUnavailableCardColor = Color(0xFFF2F2F4);
const Color vehicleChipTextColor = Color(0xFF2439C8);
const Color vehicleSavingColor = Color(0xFF15931B);
const Color vehicleSavingBackgroundColor = Color(0xFFDDF5D9);
const Color vehicleCapacityIconBackgroundColor = Color(0xFFF0F2FF);

// const double vehicleTitleFontSize = 16;
// // const double vehicleBodyFontSize = 10;
// const double vehicleEstimateLabelFontSize = 12;
// const double vehiclePriceFontSize = 20;

LinearGradient primaryGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF1648FF), Color(0xFF262AC1)],
);
