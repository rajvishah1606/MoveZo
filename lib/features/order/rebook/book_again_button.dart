import 'package:movezo/core/widgets/movezo_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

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
    return MovezoButton(
      key: ValueKey('book-again-${widget.order.tripId ?? widget.order.id}'),
      label: 'book_again'.tr(),
      onPressed: _book,
      loading: _busy,
      compact: widget.compact,
    );
  }
}
