import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/common_images.dart';

class MovezoLogo extends StatelessWidget {
  const MovezoLogo({
    super.key,
    this.widthFactor = 0.62,
    this.minWidth = 180,
    this.maxWidth = 250,
  });

  // Exact cropped aspect ratio of the high-resolution Figma export.
  static const double _aspectRatio = 2180 / 960;

  final double widthFactor;
  final double minWidth;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final shortestSide = MediaQuery.sizeOf(context).shortestSide;
    final width = math.min(
      maxWidth,
      math.max(minWidth, shortestSide * widthFactor),
    );
    return Semantics(
      image: true,
      label: 'MoveZo',
      child: SizedBox(
        width: width,
        height: width / _aspectRatio,
        child: Image.asset(
          CommonImages.movzologo,
          width: width,
          height: width / _aspectRatio,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}
