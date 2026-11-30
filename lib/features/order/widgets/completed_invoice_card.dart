import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/common_font.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../profile/provider/profile_provider.dart';
import '../provider/orders_provider.dart';
import '../rebook/book_again_button.dart';
import 'order_card_parts.dart';

/// A finished (delivered or cancelled) order (design "My Orders",
/// 2026-11-21): driver header with status pill, route and time, amount on the
/// right, and the invoice number when there is one.
///
/// [framed] draws its own white card; inside the My Orders panel it is a flat
/// row separated by dividers.
class CompletedInvoiceCard extends StatelessWidget {
  const CompletedInvoiceCard({
    super.key,
    required this.order,
    this.onTap,
    this.framed = true,
  });

  final ShipmentOrder order;
  final VoidCallback? onTap;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final price = order.price;
    final isCancelled = order.status == OrderStatus.cancelled;
    return OrderCardFrame(
      framed: framed,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrderCardHeader(order: order),
          const OrderSectionDivider(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: OrderRouteBlock(
                  order: order,
                  showContacts: true,
                  // Beside Book Again instead, below.
                  showTime: !isCancelled,
                ),
              ),
              if (price != null) ...[
                const SizedBox(width: 12),
                OrderPriceText(price: price),
              ],
            ],
          ),
          if (isCancelled) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: OrderTimeText(order: order)),
                const SizedBox(width: 12),
                BookAgainButton(order: order, compact: true),
              ],
            ),
          ],
          if (order.invoiceNumber != null && !isCancelled) ...[
            const SizedBox(height: 8),
            _InvoiceNumberLine(number: order.invoiceNumber!),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// "Invoice No. INV-123" for everyone; "GST Invoice INV-123" only when the
/// customer's GSTIN is verified.
class _InvoiceNumberLine extends StatelessWidget {
  const _InvoiceNumberLine({required this.number});

  final String number;

  @override
  Widget build(BuildContext context) {
    final isGst = ProfileProvider.hasVerifiedGstin(context);
    return Text.rich(
      key: const ValueKey('order-invoice-number'),
      TextSpan(
        children: [
          TextSpan(
            text: '${(isGst ? 'gst_invoice' : 'invoice_no').tr()} ',
            style: TextStyle(color: Colors.grey.shade500),
          ),
          TextSpan(
            text: number.localizeDigits(context),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B),
            ),
          ),
        ],
      ),
      style: const TextStyle(fontSize: Fonts.sizeRegular),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
