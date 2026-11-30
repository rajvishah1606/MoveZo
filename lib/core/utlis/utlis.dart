import 'package:flutter/material.dart';
import '../constants/common_font.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../constants/color_constant.dart';

class Utils {
  static getCircularLoading() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [CircularProgressIndicator(color: colorPrimary)],
    );
  }

  static showToastMessage(message) {
    Fluttertoast.showToast(
      msg: message,
      gravity: ToastGravity.TOP,
      toastLength: Toast.LENGTH_LONG,
      timeInSecForIosWeb: 1,
      backgroundColor: colorPrimary.withOpacity(0.9),
      textColor: colorWhite,
      fontSize: Fonts.sizeRegular,
    );
  }
}
