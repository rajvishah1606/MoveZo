import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../provider/orders_provider.dart';
import 'rebook_flow.dart';

/// "Book Again" on a finished (completed or cancelled) order; shows progress
/// while it works. [compact] is the size used on the My Orders cards.
class BookAgainButton extends StatefulWidget {
  const BookAgainButton({
    required this.order,
    this.compact = false,
    this.onBook = bookAgain,
    super.key,
  });

  final ShipmentOrder order;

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
      width: double.infinity,
      height: compact ? 44 : 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: primaryGradient,
          borderRadius: radius,
        ),
        child: TextButton(
          key: ValueKey('book-again-${widget.order.tripId ?? widget.order.id}'),
          onPressed: _busy ? null : _book,
          style: TextButton.styleFrom(
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 16),
            shape: RoundedRectangleBorder(borderRadius: radius),
          ),
          child: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  'book_again'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 14.5 : Fonts.sizeBold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }
}
