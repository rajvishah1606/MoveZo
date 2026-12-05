import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../provider/orders_provider.dart';
import 'rebook_flow.dart';

/// "Book Again" on a finished (completed or cancelled) order; shows progress
/// while it works. Full width by default, or a small button when [compact].
class BookAgainButton extends StatefulWidget {
  const BookAgainButton({
    required this.order,
    this.compact = false,
    this.onBook = bookAgain,
    super.key,
  });

  final ShipmentOrder order;

  /// A small button sized to its label, for order cards.
  final bool compact;

  /// Overridable for tests.
  final Future<void> Function(BuildContext context, ShipmentOrder order) onBook;

  @override
  State<BookAgainButton> createState() => _BookAgainButtonState();
}

class _BookAgainButtonState extends State<BookAgainButton> {
  /// One booking at a time, whichever button was tapped.
  static bool _running = false;
  bool _busy = false;

  Future<void> _book() async {
    if (_running) return;
    _running = true;
    setState(() => _busy = true);
    try {
      await widget.onBook(context, widget.order);
    } finally {
      _running = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    final radius = BorderRadius.circular(compact ? 8 : 10);
    return SizedBox(
      width: compact ? null : double.infinity,
      height: compact ? 30 : 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: primaryGradient,
          borderRadius: radius,
        ),
        child: TextButton(
          key: ValueKey('book-again-${widget.order.tripId ?? widget.order.id}'),
          onPressed: _busy ? null : _book,
          style: TextButton.styleFrom(
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
            minimumSize: compact ? const Size(0, 30) : null,
            tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
            shape: RoundedRectangleBorder(borderRadius: radius),
          ),
          child: _busy
              ? SizedBox.square(
                  dimension: compact ? 14 : 18,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  'book_again'.tr(),
                  maxLines: 1,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? Fonts.sizeRegular : Fonts.sizeBold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }
}
