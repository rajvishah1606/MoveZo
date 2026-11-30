import 'package:flutter/material.dart';
import '../constants/common_font.dart';

/// Validation outside the input's fixed-height decoration, so errors can wrap.
class InlineFieldValidation extends StatelessWidget {
  const InlineFieldValidation({
    super.key,
    required this.child,
    required this.listenable,
    required this.validator,
    required this.enabled,
    this.errorAbove = false,
  });
  final Widget child;
  final Listenable listenable;
  final String? Function() validator;
  final bool enabled;

  /// Places the message immediately above the field instead of below it.
  final bool errorAbove;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: listenable,
    builder: (context, _) {
      final error = enabled ? validator() : null;
      final errorWidget = error == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 4),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: Fonts.sizeRegular,
                  ),
                ),
              ),
            );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (errorAbove && errorWidget != null) errorWidget,
          child,
          if (!errorAbove && error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: Fonts.sizeRegular,
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
