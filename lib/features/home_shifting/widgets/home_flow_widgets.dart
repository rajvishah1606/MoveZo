import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:movezo/core/widgets/movezo_text_field.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../dashboard/navigation/dashboard_navigation.dart';

const homeShiftingFont = Fonts.fontFamily;
const homeShiftingBlue = Color(0xFF1648FF);
const homeShiftingDarkBlue = Color(0xFF262AC1);
const homeShiftingSectionBackground = Color(0xFFFAFAFB);
const homeShiftingSelectedBackground = Color(0xFFEFF1FD);
const homeShiftingOptionBorder = Color(0xFFD8D8D8);

class HomeFlowScaffold extends StatelessWidget {
  const HomeFlowScaffold({
    required this.title,
    required this.step,
    required this.body,
    required this.buttonLabel,
    required this.onContinue,
    this.progressLabels,
    this.subtitle,
    this.isLoading = false,
    this.errorMessage,
    this.showProgress = true,
    super.key,
  });

  final String title;
  final bool showProgress;
  final int step;
  final Widget body;
  final String buttonLabel;
  final VoidCallback onContinue;
  final List<String>? progressLabels;
  final String? subtitle;
  final bool isLoading;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: HomeFlowAppBar(title: title, subtitle: subtitle),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            6,
            MovezoLayout.pageHorizontalPadding,
            20,
          ),
          child: Column(
            children: [
              if (showProgress) ...[
                HomeProgressHeader(activeStep: step, labels: progressLabels),
                const SizedBox(height: 25),
              ],
              body,
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: HomePrimaryButton(
          label: buttonLabel,
          onPressed: onContinue,
          isLoading: isLoading,
          errorMessage: errorMessage,
        ),
      ),
    );
  }
}

class HomeFlowAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HomeFlowAppBar({required this.title, this.subtitle, super.key});

  final String title;
  final String? subtitle;

  @override
  Size get preferredSize => const Size.fromHeight(85);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 85,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: colorbackground,
      titleSpacing: 0,
      title: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: MovezoLayout.pageHorizontalPadding,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            HomeBackButton(
              onTap: () => DashboardNavigation.returnToHome(context),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: homeShiftingText(14, FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle ?? 'home_shifting_subtitle'.tr(),
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: homeShiftingText(
                      10,
                      FontWeight.w400,
                      const Color(0xFF75787E),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 34, height: 34),
          ],
        ),
      ),
    );
  }
}

class HomeBackButton extends StatelessWidget {
  const HomeBackButton({required this.onTap, super.key});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CommonAppBarButton.back(onTap: onTap);
  }
}

class HomeProgressHeader extends StatelessWidget {
  const HomeProgressHeader({required this.activeStep, this.labels, super.key});
  final int activeStep;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final resolvedLabels =
        labels ??
        [
          'home_step_locations',
          'home_step_date',
          'home_step_inventory',
          'home_step_services',
        ];
    return Container(
      height: 52,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: List.generate(resolvedLabels.length, (index) {
          final complete = index <= activeStep;
          final color = complete
              ? const Color(0xFF0043CE)
              : const Color(0xFFD0E2FF);
          return Expanded(
            // Figma step widths: 130, 65, 73 and 35 px with 6 px gaps.
            flex: const [130, 65, 73, 35][index.clamp(0, 3)],
            child: Padding(
              padding: EdgeInsets.only(
                right: index == resolvedLabels.length - 1 ? 0 : 6,
              ),
              child: Column(
                children: [
                  Text(
                    resolvedLabels[index].tr(),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: homeShiftingText(
                      8,
                      FontWeight.w400,
                      const Color(0xFF6F6F6F),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    width: 3,
                    height: 3,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    height: 3,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(64),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class HomePrimaryButton extends StatelessWidget {
  const HomePrimaryButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.errorMessage,
    super.key,
  });
  final String label;
  final VoidCallback onPressed;
  final bool isLoading;

  /// API/validation failure shown directly above the button so it is always
  /// visible, however far the page content scrolls.
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        MovezoLayout.pageHorizontalPadding,
        20,
        MovezoLayout.pageHorizontalPadding,
        20,
      ),
      decoration: movezoBottomSurfaceDecoration,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: errorMessage?.isNotEmpty == true
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: HomeInlineMessage(
                      message: errorMessage!,
                      isError: true,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          _button(),
        ],
      ),
    );
  }

  Widget _button() {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isLoading ? null : onPressed,
        child: Ink(
          height: 45,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [homeShiftingBlue, homeShiftingDarkBlue],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: isLoading
              ? const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: homeShiftingText(
                          16,
                          FontWeight.w700,
                          Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    const Icon(
                      Icons.arrow_forward,
                      size: 18,
                      color: Colors.white,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Full-width gradient CTA used inside Home Shifting bottom sheets; it is the
/// same 45 px button as [HomePrimaryButton] without the bottom-bar surface.
class HomeSheetButton extends StatelessWidget {
  const HomeSheetButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    borderRadius: BorderRadius.circular(10),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onPressed,
      child: Ink(
        height: 45,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [homeShiftingBlue, homeShiftingDarkBlue],
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: homeShiftingText(16, FontWeight.w700, Colors.white),
          ),
        ),
      ),
    ),
  );
}

class HomeInlineMessage extends StatelessWidget {
  const HomeInlineMessage({
    required this.message,
    this.isError = false,
    super.key,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: isError ? const Color(0xFFFFF1F1) : const Color(0xFFF1F5FF),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: isError ? const Color(0xFFE5484D) : homeShiftingBlue,
      ),
    ),
    child: Text(
      message,
      style: homeShiftingText(
        10,
        FontWeight.w500,
        isError ? const Color(0xFFB42318) : homeShiftingDarkBlue,
      ),
    ),
  );
}

class HomeInputField extends StatefulWidget {
  const HomeInputField({
    required this.label,
    required this.controller,
    this.leading,
    this.trailing,
    this.keyboardType,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.maxLines = 1,
    this.readOnly = false,
    this.onTap,
    this.validator,
    this.minHeight,
    this.borderRadius = 8,
    this.contentPadding = const EdgeInsets.fromLTRB(10, 7, 8, 6),
    this.labelFontSize = 10,
    this.textFontSize = 12,
    this.fillColor = const Color(0xFFF9F8F9),
    this.leadingSize = const Size(20, 20),
    this.leadingGap = 8,
    this.labelGap = 3,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final Widget? leading;
  final Widget? trailing;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final int maxLines;
  final bool readOnly;
  final VoidCallback? onTap;
  final FormFieldValidator<String>? validator;
  final double? minHeight;
  final double borderRadius;
  final EdgeInsets contentPadding;
  final double labelFontSize;
  final double textFontSize;
  final Color fillColor;
  final Size leadingSize;
  final double leadingGap;
  final double labelGap;

  @override
  State<HomeInputField> createState() => _HomeInputFieldState();
}

class _HomeInputFieldState extends State<HomeInputField> {
  final _focusNode = FocusNode();

  /// The label floats as a caption once the field is focused or has a value;
  /// otherwise it rests on the value line, centred beside the icon.
  bool get _floating =>
      _focusNode.hasFocus || widget.controller.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_refresh);
    widget.controller.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant HomeInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_refresh);
    widget.controller.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _focusNode.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final floating = _floating;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.readOnly) {
          widget.onTap?.call();
        } else {
          _focusNode.requestFocus();
        }
      },
      child: Container(
        constraints: BoxConstraints(
          minHeight: widget.minHeight ?? (widget.maxLines > 1 ? 60 : 48),
        ),
        padding: widget.contentPadding,
        decoration: BoxDecoration(
          color: widget.fillColor,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.leading != null) ...[
              SizedBox(
                width: widget.leadingSize.width,
                height: widget.leadingSize.height,
                child: FittedBox(child: widget.leading!),
              ),
              SizedBox(width: widget.leadingGap),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedSize(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topLeft,
                    child: floating
                        ? Padding(
                            padding: EdgeInsets.only(bottom: widget.labelGap),
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: homeShiftingText(
                                widget.labelFontSize,
                                FontWeight.w400,
                                const Color(0xFF4F4F53),
                              ),
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                  MovezoTextField(
                    controller: widget.controller,
                    focusNode: _focusNode,
                    readOnly: widget.readOnly,
                    onTap: widget.onTap,
                    maxLines: widget.maxLines,
                    minLines: 1,
                    keyboardType: widget.keyboardType,
                    inputFormatters: widget.inputFormatters,
                    textCapitalization: widget.textCapitalization,
                    style: homeShiftingText(
                      widget.textFontSize,
                      FontWeight.w400,
                    ),
                    decoration: InputDecoration(
                      hintText: floating ? null : widget.label,
                      hintMaxLines: 1,
                      hintStyle: homeShiftingText(
                        widget.textFontSize,
                        FontWeight.w400,
                        const Color(0xFF8A8A8E),
                      ),
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      errorStyle: const TextStyle(fontSize: 0, height: 0),
                    ),
                    validator: widget.validator,
                  ),
                ],
              ),
            ),
            if (widget.trailing != null) ...[
              const SizedBox(width: 6),
              widget.trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class HomeCard extends StatelessWidget {
  const HomeCard({
    required this.child,
    this.padding = const EdgeInsets.all(15),
    this.borderRadius = 10,
    this.border,
    this.color = const Color(0xFFFEFFFE),
    super.key,
  });
  final Widget child;
  final EdgeInsets padding;
  final double borderRadius;
  final BoxBorder? border;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(borderRadius),
      border: border,
    ),
    child: child,
  );
}

class HomeQuantityTile extends StatelessWidget {
  const HomeQuantityTile({
    required this.name,
    required this.count,
    required this.onDecrease,
    required this.onIncrease,
    this.imagePath,
    super.key,
  });

  final String name;
  final int count;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final String? imagePath;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(5, 8, 5, 5),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: homeShiftingOptionBorder, width: 0.8),
      borderRadius: BorderRadius.circular(3),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox(
          height: 28,
          child: imagePath == null
              ? const Icon(
                  Icons.inventory_2_outlined,
                  size: 26,
                  color: homeShiftingBlue,
                )
              : Image.asset(imagePath!, fit: BoxFit.contain),
        ),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: homeShiftingText(8, FontWeight.w400),
        ),
        // Scales down for multi-digit counts on narrow tiles.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _HomeCountButton(icon: Icons.remove, onTap: onDecrease),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Text(
                  '$count',
                  style: homeShiftingText(10, FontWeight.w400),
                ),
              ),
              _HomeCountButton(icon: Icons.add, onTap: onIncrease),
            ],
          ),
        ),
      ],
    ),
  );
}

class _HomeCountButton extends StatelessWidget {
  const _HomeCountButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      width: 19,
      height: 19,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F0F0),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Icon(icon, size: 11),
    ),
  );
}

class HomeOtherItemCard extends StatelessWidget {
  const HomeOtherItemCard({
    required this.title,
    required this.description,
    this.imagePath,
    this.image,
    this.icon = Icons.chair_alt,
    this.onRemove,
    super.key,
  });

  final String title;
  final String description;
  final String? imagePath;
  final Widget? image;
  final IconData icon;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFF2F2F2)),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Container(
            width: 70,
            height: 70,
            color: const Color(0xFFECE7E3),
            child:
                image ??
                (imagePath == null
                    ? Icon(icon, color: const Color(0xFF80634F))
                    : Image.asset(imagePath!, fit: BoxFit.cover)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
              Text(title, style: homeShiftingText(10, FontWeight.w700)),
              const SizedBox(height: 5),
              Text(
                description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: homeShiftingText(
                  8,
                  FontWeight.w400,
                  const Color(0xFF4F4F53),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, right: 4),
          child: InkWell(
            onTap: onRemove,
            customBorder: const CircleBorder(),
            child: Container(
              width: 15,
              height: 15,
              decoration: const BoxDecoration(
                color: homeShiftingBlue,
                shape: BoxShape.circle,
              ),
              child: const AppImageIcon(
                CommonImages.clear,
                color: Colors.white,
                size: 10,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Home Shifting text is rendered 2 px larger than the Figma value for
/// readability. Pass the Figma size; the increase is applied here so every
/// Home Shifting page stays consistent.
const homeShiftingTextSizeIncrease = 2.0;

TextStyle homeShiftingText(
  double size,

  FontWeight weight, [
  Color color = const Color(0xFF1F1F1F),
]) => TextStyle(
  fontFamily: homeShiftingFont,
  fontSize: Fonts.sizeFor(size + homeShiftingTextSizeIncrease, weight),
  fontWeight: weight,
  color: color,
  height: 1.15,
);
