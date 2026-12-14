import 'package:movezo/core/widgets/movezo_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';

class StickySubmitButton extends StatelessWidget {
  final VoidCallback onSubmit;
  final bool isLoading;

  const StickySubmitButton({
    super.key,
    required this.onSubmit,
    this.isLoading = false,
  });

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
      width: double.infinity,
      child: MovezoButton(
        label: 'submit'.tr(),
        onPressed: onSubmit,
        loading: isLoading,
        trailingIcon: Icons.arrow_forward,
      ),
    );
  }
}
