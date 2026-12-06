import 'package:movezo/core/widgets/movezo_text_field.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/widgets/inline_field_validation.dart';
import '../../../core/widgets/movezo_info_button.dart';
import '../../../core/widgets/selected_chip_scroll_view.dart';
import '../../../routes/app_navigator.dart';
import '../../dashboard/navigation/dashboard_navigation.dart';

const officeFont = Fonts.fontFamily;
const officeBlue = Color(0xFF1648FF);
const officeDarkBlue = Color(0xFF262AC1);

class OfficeFlowScaffold extends StatelessWidget {
  const OfficeFlowScaffold({
    required this.title,
    required this.step,
    required this.body,
    required this.buttonLabel,
    required this.onContinue,
    this.progressLabels,
    this.subtitle,
    this.isLoading = false,
    this.errorMessage,
    this.continueEnabled = true,
    super.key,
  });

  final String title;
  final int step;
  final Widget body;
  final String buttonLabel;
  final VoidCallback onContinue;
  final List<String>? progressLabels;
  final String? subtitle;
  final bool isLoading;
  final String? errorMessage;

  /// False disables the Continue button (e.g. nothing to move yet).
  final bool continueEnabled;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: OfficeFlowAppBar(
        title: title,
        subtitle: subtitle,
        exitToHome: true,
      ),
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
              OfficeProgressHeader(activeStep: step, labels: progressLabels),
              const SizedBox(height: 25),
              body,
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: OfficePrimaryButton(
          label: buttonLabel,
          onPressed: onContinue,
          isLoading: isLoading,
          enabled: continueEnabled,
          errorMessage: errorMessage,
        ),
      ),
    );
  }
}

class OfficeFlowAppBar extends StatelessWidget implements PreferredSizeWidget {
  const OfficeFlowAppBar({
    required this.title,
    this.subtitle,
    this.exitToHome = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool exitToHome;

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
            OfficeBackButton(
              onTap: () => exitToHome
                  ? DashboardNavigation.returnToHome(context)
                  : AppNavigator.pop(context),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: officeText(14, FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle ?? 'office_shifting_subtitle'.tr(),
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: officeText(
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

class OfficeBackButton extends StatelessWidget {
  const OfficeBackButton({required this.onTap, super.key});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CommonAppBarButton.back(onTap: onTap);
  }
}

class OfficeProgressHeader extends StatelessWidget {
  const OfficeProgressHeader({
    required this.activeStep,
    this.labels,
    super.key,
  });
  final int activeStep;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final resolvedLabels =
        labels ??
        [
          'office_company_details',
          'office_scope',
          'office_sites',
          'office_survey',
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
            // Figma step widths: 99, 99, 66 and 39 px with 6 px gaps.
            flex: const [99, 99, 66, 39][index.clamp(0, 3)],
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
                    style: officeText(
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

/// "Skip" beside a primary button: leaves the flow for the Home tab.
class SkipToHomeButton extends StatelessWidget {
  const SkipToHomeButton({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 45,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFD8D8D8)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      onPressed: () => DashboardNavigation.returnToHome(context),
      child: Text(
        'btn_skip'.tr(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: officeText(12, FontWeight.w700, const Color(0xFF4F4F53)),
      ),
    ),
  );
}

class OfficePrimaryButton extends StatelessWidget {
  const OfficePrimaryButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.leadingIcon,
    this.errorMessage,
    this.enabled = true,
    this.secondary,
    super.key,
  });
  final String label;
  final VoidCallback onPressed;
  final bool isLoading;

  /// A second action to the left, such as [SkipToHomeButton]. It stays usable
  /// while this button is disabled or loading.
  final Widget? secondary;

  /// False greys the button out and ignores taps (required fields missing).
  final bool enabled;
  final Widget? leadingIcon;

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
                    child: OfficeInlineMessage(message: errorMessage!),
                  )
                : const SizedBox(width: double.infinity),
          ),
          if (secondary == null)
            _button()
          else
            Row(
              children: [
                Expanded(child: secondary!),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: _button()),
              ],
            ),
        ],
      ),
    );
  }

  Widget _button() {
    return Semantics(
      button: true,
      enabled: enabled,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : 0.45,
        child: _material(),
      ),
    );
  }

  Widget _material() {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isLoading || !enabled ? null : onPressed,
        child: Ink(
          height: 45,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [officeBlue, officeDarkBlue],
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
                    if (leadingIcon != null) ...[
                      leadingIcon!,
                      const SizedBox(width: 7),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: officeText(16, FontWeight.w700, Colors.white),
                      ),
                    ),
                    if (leadingIcon == null) ...[
                      const SizedBox(width: 9),
                      const Icon(
                        Icons.arrow_forward,
                        size: 18,
                        color: Colors.white,
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Full-width gradient CTA used inside Office bottom sheets; the same 45 px
/// button as [OfficePrimaryButton] without the bottom-bar surface.
class OfficeSheetButton extends StatelessWidget {
  const OfficeSheetButton({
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
            colors: [officeBlue, officeDarkBlue],
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: officeText(16, FontWeight.w700, Colors.white),
          ),
        ),
      ),
    ),
  );
}

/// `#FAFAFB` 6 px-radius inner panel used inside Office cards.
class OfficePanel extends StatelessWidget {
  const OfficePanel({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
    decoration: BoxDecoration(
      color: const Color(0xFFFAFAFB),
      borderRadius: BorderRadius.circular(6),
    ),
    child: child,
  );
}

/// Figma 34×21 switch shared by Office cards.
class OfficeSwitch extends StatelessWidget {
  const OfficeSwitch({required this.value, required this.onChanged, super.key});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 34,
    height: 21,
    child: FittedBox(
      fit: BoxFit.fill,
      child: SizedBox(
        width: 52,
        height: 32,
        child: Switch(
          value: value,
          onChanged: onChanged,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          activeTrackColor: officeBlue,
          activeThumbColor: Colors.white,
        ),
      ),
    ),
  );
}

/// Red inline error banner used above Office CTAs.
class OfficeInlineMessage extends StatelessWidget {
  const OfficeInlineMessage({required this.message, super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1F1),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFFE5484D)),
    ),
    child: Text(
      message,
      style: officeText(10, FontWeight.w500, const Color(0xFFB42318)),
    ),
  );
}

class OfficeInputField extends StatelessWidget {
  const OfficeInputField({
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
    this.validationEnabled = false,
    this.fillColor = const Color(0xFFF9F8F9),
    this.borderColor,
    this.hint,
    this.liveValidationAt,
    super.key,
  });

  /// Placeholder for the empty state. With a hint the label stays a caption
  /// above the value so the placeholder is visible.
  final String? hint;

  /// Before submit, show this field's error only once the value reaches this
  /// many characters (e.g. 10 for a phone), not on every keystroke.
  final int? liveValidationAt;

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
  final bool validationEnabled;
  final Color fillColor;
  final Color? borderColor;

  bool get _showsErrors {
    final length = controller.text.trim().length;
    if (validationEnabled) return true;
    final at = liveValidationAt;
    return at == null ? length > 0 : length >= at;
  }

  @override
  Widget build(BuildContext context) {
    final validate = validator;
    if (validate == null) return _field(borderColor);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final enabled = _showsErrors;
        final hasError = enabled && validate(controller.text) != null;
        return InlineFieldValidation(
          enabled: enabled,
          listenable: controller,
          validator: () => validate(controller.text),
          child: _field(hasError ? officeErrorColor : borderColor),
        );
      },
    );
  }

  Widget _field(Color? border) {
    return _OfficeFloatingField(
      fillColor: fillColor,
      borderColor: border,
      hint: hint,
      label: label,
      controller: controller,
      leading: leading,
      trailing: trailing,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      maxLines: maxLines,
      readOnly: readOnly,
      onTap: onTap,
      validator: validator,
    );
  }
}

/// Outline and message colour for invalid Office fields.
const officeErrorColor = Color(0xFFD92D20);

/// Office field with a floating label: while empty and unfocused the label
/// rests on the value line, vertically centred with the icon; on focus or once
/// a value exists it animates up into the small caption above the input.
class _OfficeFloatingField extends StatefulWidget {
  const _OfficeFloatingField({
    required this.label,
    required this.controller,
    required this.textCapitalization,
    required this.maxLines,
    required this.readOnly,
    required this.fillColor,
    this.borderColor,
    this.hint,
    this.leading,
    this.trailing,
    this.keyboardType,
    this.inputFormatters,
    this.onTap,
    this.validator,
  });

  final Color fillColor;
  final Color? borderColor;
  final String? hint;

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

  @override
  State<_OfficeFloatingField> createState() => _OfficeFloatingFieldState();
}

class _OfficeFloatingFieldState extends State<_OfficeFloatingField> {
  final _focusNode = FocusNode();

  bool get _floating =>
      widget.hint != null ||
      _focusNode.hasFocus ||
      widget.controller.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_refresh);
    widget.controller.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant _OfficeFloatingField oldWidget) {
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
        constraints: BoxConstraints(minHeight: widget.maxLines > 1 ? 60 : 43),
        padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
        decoration: BoxDecoration(
          color: widget.fillColor,
          borderRadius: BorderRadius.circular(
            widget.borderColor == null ? 8 : 10,
          ),
          border: widget.borderColor == null
              ? null
              : Border.all(color: widget.borderColor!),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.leading != null) ...[
              SizedBox(
                width: 20,
                height: 20,
                child: FittedBox(child: widget.leading!),
              ),
              const SizedBox(width: 8),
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
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: officeText(
                                8,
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
                    style: officeText(11.5, FontWeight.w400),
                    decoration: InputDecoration(
                      hintText: widget.hint ?? (floating ? null : widget.label),
                      hintMaxLines: 1,
                      hintStyle: officeText(
                        11.5,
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

class OfficeCard extends StatelessWidget {
  const OfficeCard({
    required this.child,
    this.padding = const EdgeInsets.all(15),
    super.key,
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: const Color(0xFFFEFFFE),
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );
}

class OfficeQuantityTile extends StatelessWidget {
  const OfficeQuantityTile({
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
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFD8D8D8)),
      borderRadius: BorderRadius.circular(3),
    ),
    child: Column(
      children: [
        Container(
          width: 52,
          height: 33,
          decoration: BoxDecoration(
            color: const Color(0xFFEFF2FF),
            borderRadius: BorderRadius.circular(4),
          ),
          child: imagePath == null
              ? const Icon(Icons.inventory_2_outlined, color: officeBlue)
              : Image.asset(imagePath!, fit: BoxFit.cover),
        ),
        const SizedBox(height: 5),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: officeText(8, FontWeight.w400),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _OfficeCountButton(icon: Icons.remove, onTap: onDecrease),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Text('$count', style: officeText(10, FontWeight.w400)),
            ),
            _OfficeCountButton(icon: Icons.add, onTap: onIncrease),
          ],
        ),
      ],
    ),
  );
}

class _OfficeCountButton extends StatelessWidget {
  const _OfficeCountButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F0F0),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Icon(icon, size: 10),
    ),
  );
}

class OfficeOtherItemCard extends StatelessWidget {
  const OfficeOtherItemCard({
    required this.title,
    required this.description,
    this.imagePath,
    this.icon = Icons.chair_alt,
    this.onRemove,
    super.key,
  });

  final String title;
  final String description;
  final String? imagePath;
  final IconData icon;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFF2F2F2)),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Container(
            width: 60,
            height: 55,
            color: const Color(0xFFECE7E3),
            child: imagePath == null
                ? Icon(icon, color: const Color(0xFF80634F))
                : Image.asset(imagePath!, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: officeText(10, FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: officeText(8, FontWeight.w400, const Color(0xFF4F4F53)),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: onRemove,
          child: const Icon(Icons.cancel, color: officeBlue, size: 17),
        ),
      ],
    ),
  );
}

/// Office Shifting text is rendered 2 px larger than the Figma value for
/// readability, matching Home Shifting. Pass the Figma size; the increase is
/// applied here so every Office page stays consistent.
const officeTextSizeIncrease = 2.0;

TextStyle officeText(
  double size,
  FontWeight weight, [
  Color color = const Color(0xFF1F1F1F),
]) => TextStyle(
  fontFamily: officeFont,
  fontSize: Fonts.sizeFor(size + officeTextSizeIncrease, weight),
  fontWeight: weight,
  color: color,
  height: 1.15,
);

/// Office preferred time slots shared by the Sites and Survey steps.
const officeTimeSlots = [
  '9:00 AM – 11:00 AM',
  '11:00 AM – 1:00 PM',
  '2:00 PM – 4:00 PM',
  '4:00 PM – 6:00 PM',
];

const _officeWeekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _officeMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "14 May" style display used by Office date chips and summaries.
String officeShortDate(DateTime date) =>
    '${date.day} ${_officeMonths[date.month - 1]}';

/// Preferred-date panel: the next five days starting with `Today`, plus the
/// Figma calendar button for any date up to a year ahead. A picked date
/// outside the quick choices takes the last chip's place.
class OfficeDateChoicePanel extends StatelessWidget {
  const OfficeDateChoicePanel({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.info,
    this.firstDayOffset = 0,
    this.lastDayOffset = 365,
    super.key,
  });
  final String label;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelected;
  final MovezoInfo? info;

  /// The bookable days, counted from today.
  final int firstDayOffset;
  final int lastDayOffset;

  DateTime _day(DateTime today, int offset) =>
      DateTime(today.year, today.month, today.day + offset);

  String _chipLabel(DateTime date, DateTime today) {
    final title = DateUtils.isSameDay(date, today)
        ? 'office_today'.tr()
        : _officeWeekdays[date.weekday - 1];
    return '$title\n${officeShortDate(date)}';
  }

  Future<void> _pick(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final first = _day(today, firstDayOffset);
    // A range that ends before it starts leaves only its first day.
    final end = _day(today, lastDayOffset);
    final last = end.isBefore(first) ? first : end;
    final current = selected;
    final picked = await showDatePicker(
      context: context,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      initialDate:
          current != null && !current.isBefore(first) && !current.isAfter(last)
          ? current
          : first,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final days = (lastDayOffset - firstDayOffset + 1).clamp(1, 5);
    final dates = List.generate(days, (i) => _day(today, firstDayOffset + i));
    final current = selected;
    if (current != null && !dates.contains(current)) dates.last = current;
    final labels = {for (final date in dates) _chipLabel(date, today): date};
    return OfficeChoicePanel(
      label: label,
      values: labels.keys.toList(),
      selected: current == null ? '' : _chipLabel(current, today),
      onSelected: (value) => onSelected(labels[value]!),
      trailingIcon: CommonImages.calendar_icon,
      onTrailingTap: () => _pick(context),
      info: info,
    );
  }
}

/// Preferred-time panel: [officeTimeSlots] plus the Figma clock button for an
/// exact time, which then shows as its own selected chip. [onSelected]
/// receives the display label and the API code (`HH:mm-HH:mm` or `HH:mm`).
class OfficeTimeChoicePanel extends StatelessWidget {
  const OfficeTimeChoicePanel({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.info,
    super.key,
  });
  final String label;
  final String selected;
  final void Function(String label, String? code) onSelected;
  final MovezoInfo? info;

  Future<void> _pick(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 11, minute: 0),
    );
    if (picked == null || !context.mounted) return;
    onSelected(
      MaterialLocalizations.of(context).formatTimeOfDay(picked),
      '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
    );
  }

  @override
  Widget build(BuildContext context) => OfficeChoicePanel(
    label: label,
    values: [
      ...officeTimeSlots,
      if (selected.isNotEmpty && !officeTimeSlots.contains(selected)) selected,
    ],
    selected: selected,
    onSelected: (value) {
      if (officeTimeSlots.contains(value)) onSelected(value, null);
    },
    trailingIcon: CommonImages.clock_Circle,
    onTrailingTap: () => _pick(context),
    info: info,
  );
}

class OfficeChoicePanel extends StatelessWidget {
  const OfficeChoicePanel({
    super.key,
    required this.label,
    required this.values,
    required this.selected,
    required this.onSelected,
    this.trailingIcon,
    this.onTrailingTap,
    this.info,
  });
  final String label;
  final List<String> values;
  final String selected;
  final ValueChanged<String> onSelected;
  final String? trailingIcon;
  final VoidCallback? onTrailingTap;

  /// Popup for the title's (i); without it the icon is decorative.
  final MovezoInfo? info;

  static const _chipWidth = 60.0;
  static const _chipHeight = 40.0;

  @override
  Widget build(BuildContext context) => OfficePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(child: Text(label, style: officeText(9, FontWeight.w700))),
            const SizedBox(width: 4),
            if (info != null)
              MovezoInfoButton(info: info!)
            else
              SvgPicture.asset(
                MovezoInfoButton.iconAsset,
                width: 10,
                height: 10,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            // Fixed 60×40 chips scroll sideways; the picker button stays put.
            Expanded(
              child: SelectedChipScrollView(
                selectedIndex: values.indexOf(selected),
                itemCount: values.length,
                itemExtent: _chipWidth,
                child: Row(
                  children: [
                    for (var index = 0; index < values.length; index++) ...[
                      if (index > 0) const SizedBox(width: 6),
                      SizedBox(
                        width: _chipWidth,
                        height: _chipHeight,
                        child: _chip(values[index]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (trailingIcon != null) ...[
              const SizedBox(width: 6),
              InkWell(
                onTap: onTrailingTap,
                borderRadius: BorderRadius.circular(3),
                child: Container(
                  width: 40,
                  height: _chipHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F1F1F),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Image.asset(
                    trailingIcon!,
                    width: 20,
                    height: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );

  Widget _chip(String value) {
    final isSelected = selected == value;
    final lines = value.split('\n');
    final weekday = lines.length == 2 ? lines.first : null;
    final caption = lines.last;
    return InkWell(
      onTap: () => onSelected(value),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF1FD) : Colors.white,
          border: Border.all(
            color: isSelected ? officeDarkBlue : const Color(0xFFD8D8D8),
            width: 0.8,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: weekday == null
              ? Text(
                  value.replaceFirstMapped(
                    RegExp(r'\s+([–—-])\s+'),
                    (match) => ' ${match[1]}\n',
                  ),
                  textAlign: TextAlign.center,
                  style: officeText(8, FontWeight.w400),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(weekday, style: officeText(9, FontWeight.w700)),
                    const SizedBox(height: 1),
                    Text(caption, style: officeText(8, FontWeight.w400)),
                  ],
                ),
        ),
      ),
    );
  }
}
