import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'color_constant.dart';
import 'common_font.dart';
import 'common_images.dart';
import 'layout_constants.dart';

class CommonAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final String? subtitle;
  final Widget? titleWidget;
  final bool showBackButton;
  final VoidCallback? onBack;

  // Optional Action: an image asset path or a Material icon.
  final String? actionIcon;
  final IconData? actionIconData;
  final VoidCallback? onActionTap;

  /// Custom trailing widget (e.g. an outlined Share button); wins over
  /// [actionIcon] / [actionIconData].
  final Widget? actionWidget;

  /// Lines the centred [subtitle] may use before an ellipsis (1 by default;
  /// Help & Support uses 2 for its longer descriptions).
  final int subtitleMaxLines;

  const CommonAppBar({
    super.key,
    this.title,
    this.subtitle,
    this.titleWidget,
    this.showBackButton = true,
    this.onBack,
    this.actionIcon,
    this.actionIconData,
    this.onActionTap,
    this.actionWidget,
    this.subtitleMaxLines = 1,
  }) : assert(title != null || titleWidget != null);

  @override
  Size get preferredSize => const Size.fromHeight(66);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 66,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: colorbackground,
      titleSpacing: 0,
      title: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: MovezoLayout.pageHorizontalPadding,
        ),
        child: Row(
          children: [
            if (showBackButton)
              CommonAppBarButton.back(
                onTap: onBack ?? () => Navigator.pop(context),
              )
            else
              const SizedBox.square(dimension: 34),
            Expanded(child: titleWidget ?? _buildTextTitle()),
            if (actionWidget != null)
              actionWidget!
            else if (actionIcon != null)
              CommonAppBarButton(icon: actionIcon, onTap: onActionTap)
            else if (actionIconData != null)
              CommonAppBarButton.iconData(
                iconData: actionIconData!,
                onTap: onActionTap,
              )
            else
              const SizedBox.square(dimension: 34),
          ],
        ),
      ),
    );
  }

  Widget _buildTextTitle() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title!.tr(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Color(0xFF1F1F1F),
          fontWeight: FontWeight.w700,
          fontFamily: Fonts.helveticaBold,
          fontSize: Fonts.sizeBold,
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 3),
        Text(
          subtitle!.tr(),
          maxLines: subtitleMaxLines,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF75787E),
            fontWeight: FontWeight.w400,
            fontFamily: Fonts.helveticaRegular,
            fontSize: Fonts.sizeRegular,
          ),
        ),
      ],
    ],
  );
}

/// The shared 34px square control used on both sides of MoveZo app bars.
class CommonAppBarButton extends StatelessWidget {
  const CommonAppBarButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
    super.key,
  }) : svgAsset = null,
       iconData = null;

  const CommonAppBarButton.back({required this.onTap, this.tooltip, super.key})
    : icon = null,
      iconData = null,
      svgAsset = CommonImages.appBarArrowLeft;

  const CommonAppBarButton.iconData({
    required IconData this.iconData,
    required this.onTap,
    this.tooltip,
    super.key,
  }) : icon = null,
       svgAsset = null;

  final String? icon;
  final IconData? iconData;
  final String? svgAsset;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 34,
          height: 34,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            border: Border.all(color: colorAppBarButtonBorder),
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: svgAsset != null
              ? SvgPicture.asset(
                  svgAsset!,
                  width: 6,
                  height: 13,
                  fit: BoxFit.contain,
                )
              : iconData != null
              ? Icon(iconData, size: 20, color: Colors.black)
              : Image.asset(icon!, width: 20, height: 20, color: Colors.black),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
