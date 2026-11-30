import 'package:flutter/material.dart';

/// Draws one of the app's image assets in place of a Material [Icon]: same
/// square [size] (default from the surrounding [IconTheme], else 24) and,
/// for monochrome line icons, recoloured to [color] or the surrounding
/// [IconTheme] colour — so it drops into buttons, list tiles and rows that
/// already style their icons. Multi-colour artwork (e.g. the support
/// illustration) passes `tint: false` to keep its own colours.
class AppImageIcon extends StatelessWidget {
  const AppImageIcon(
    this.asset, {
    this.size,
    this.color,
    this.tint = true,
    this.semanticLabel,
    super.key,
  });

  final String asset;
  final double? size;
  final Color? color;
  final bool tint;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: dimension,
      child: Image.asset(
        asset,
        width: dimension,
        height: dimension,
        fit: BoxFit.contain,
        semanticLabel: semanticLabel,
        excludeFromSemantics: semanticLabel == null,
        color: tint ? (color ?? theme.color) : null,
        colorBlendMode: tint ? BlendMode.srcIn : null,
        filterQuality: FilterQuality.medium,
        // Keep layout stable if an asset ever fails to load.
        errorBuilder: (_, _, _) => SizedBox.square(dimension: dimension),
      ),
    );
  }
}
