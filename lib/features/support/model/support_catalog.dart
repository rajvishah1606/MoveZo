import '../../../core/constants/common_images.dart';

/// `POST /disputes` reason slugs (the trip Need help sheet and the Office
/// Support / Dispute form send these; Help & Support uses support tickets).
abstract final class SupportReason {
  static const delayedDelivery = 'delayed_delivery';
  static const damageToGoods = 'damage_to_goods';
  static const incorrectCharges = 'incorrect_charges';
  static const shortPickupDelivery = 'short_pickup_delivery';
  static const communication = 'communication';
  static const other = 'other';
}

/// What a support row does when tapped.
enum SupportIssueAction {
  /// Opens the Raise Query form.
  raiseQuery,

  /// Opens My Support Tickets.
  tickets,
}

/// One issue inside a help category. [titleKey]/[subtitleKey] are
/// translation keys.
class SupportIssue {
  const SupportIssue({
    required this.id,
    required this.titleKey,
    required this.subtitleKey,
    required this.image,
    this.action = SupportIssueAction.raiseQuery,
  });

  final String id;
  final String titleKey;
  final String subtitleKey;

  /// `CommonImages` asset shown in the row/tile badge.
  final String image;

  final SupportIssueAction action;
}

/// A Help & Support category tile and its issue list.
class SupportCategory {
  const SupportCategory({
    required this.id,
    required this.titleKey,
    required this.image,
    required this.issues,
    required this.apiCategory,
    this.banner,
  });

  final String id;

  /// Full-width banner artwork for the category page; categories without
  /// artwork fall back to the plain light banner.
  final String? banner;

  /// `category` sent to `POST /support/tickets`
  /// (`GET /support/tickets/categories` ids).
  final String apiCategory;
  final String titleKey;

  /// `CommonImages` asset shown in the row/tile badge.
  final String image;
  final List<SupportIssue> issues;
}

const _myTickets = SupportIssue(
  id: 'my_tickets',
  titleKey: 'support_my_tickets',
  subtitleKey: 'support_my_tickets_subtitle',
  image: CommonImages.ticket,
  action: SupportIssueAction.tickets,
);

/// Categories shown on the Help & Support tab, in grid order.
const supportCategories = <SupportCategory>[
  SupportCategory(
    id: 'bookings',
    apiCategory: 'bookings_orders',
    titleKey: 'support_cat_bookings',
    banner: CommonImages.bookingOrderBanner,
    image: CommonImages.bookingsOrders,
    issues: [
      SupportIssue(
        id: 'booking_not_confirmed',
        titleKey: 'support_issue_booking_not_confirmed',
        subtitleKey: 'support_issue_booking_not_confirmed_sub',
        image: CommonImages.calendar_icon,
      ),
      _myTickets,
      SupportIssue(
        id: 'cancel_booking',
        titleKey: 'support_issue_cancel_booking',
        subtitleKey: 'support_issue_cancel_booking_sub',
        image: CommonImages.clear,
      ),
      SupportIssue(
        id: 'order_status',
        titleKey: 'support_issue_order_status',
        subtitleKey: 'support_issue_order_status_sub',
        image: CommonImages.On_time_Delivery,
      ),
      SupportIssue(
        id: 'wrong_price',
        titleKey: 'support_issue_wrong_price',
        subtitleKey: 'support_issue_wrong_price_sub',
        image: CommonImages.rupees,
      ),
      SupportIssue(
        id: 'damage_missing',
        titleKey: 'support_issue_damage_missing',
        subtitleKey: 'support_issue_damage_missing_sub',
        image: CommonImages.protect_shipment,
      ),
      SupportIssue(
        id: 'other_booking',
        titleKey: 'support_issue_other_booking',
        subtitleKey: 'support_issue_other_booking_sub',
        image: CommonImages.chat_Dots,
      ),
    ],
  ),
  SupportCategory(
    id: 'payments',
    apiCategory: 'payment_wallet',
    titleKey: 'support_cat_payments',
    image: CommonImages.paymentWallet,
    issues: [
      SupportIssue(
        id: 'payment_failed',
        titleKey: 'support_issue_payment_failed',
        subtitleKey: 'support_issue_payment_failed_sub',
        image: CommonImages.rupees,
      ),
      SupportIssue(
        id: 'refund_status',
        titleKey: 'support_issue_refund_status',
        subtitleKey: 'support_issue_refund_status_sub',
        image: CommonImages.rupees,
      ),
      SupportIssue(
        id: 'wrong_price',
        titleKey: 'support_issue_wrong_price',
        subtitleKey: 'support_issue_wrong_price_sub',
        image: CommonImages.rupees,
      ),
      SupportIssue(
        id: 'invoice',
        titleKey: 'support_issue_invoice',
        subtitleKey: 'support_issue_invoice_sub',
        image: CommonImages.termsCondition,
      ),
    ],
  ),
  SupportCategory(
    id: 'vehicle',
    apiCategory: 'vehicle_documents',
    titleKey: 'support_cat_vehicle',
    image: CommonImages.vehicleDocuments,
    issues: [
      SupportIssue(
        id: 'driver_late',
        titleKey: 'support_issue_driver_late',
        subtitleKey: 'support_issue_driver_late_sub',
        image: CommonImages.clock_Circle,
      ),
      SupportIssue(
        id: 'driver_behaviour',
        titleKey: 'support_issue_driver_behaviour',
        subtitleKey: 'support_issue_driver_behaviour_sub',
        image: CommonImages.user,
      ),
      SupportIssue(
        id: 'wrong_vehicle',
        titleKey: 'support_issue_wrong_vehicle',
        subtitleKey: 'support_issue_wrong_vehicle_sub',
        image: CommonImages.vehicleMiniTruck,
      ),
      SupportIssue(
        id: 'documents',
        titleKey: 'support_issue_documents',
        subtitleKey: 'support_issue_documents_sub',
        image: CommonImages.gstin,
      ),
    ],
  ),
  SupportCategory(
    id: 'account',
    apiCategory: 'account',
    titleKey: 'support_cat_account',
    image: CommonImages.user,
    issues: [
      SupportIssue(
        id: 'update_profile',
        titleKey: 'support_issue_update_profile',
        subtitleKey: 'support_issue_update_profile_sub',
        image: CommonImages.editPen,
      ),
      SupportIssue(
        id: 'login_problem',
        titleKey: 'support_issue_login_problem',
        subtitleKey: 'support_issue_login_problem_sub',
        image: CommonImages.phone,
      ),
      SupportIssue(
        id: 'gst_business',
        titleKey: 'support_issue_gst_business',
        subtitleKey: 'support_issue_gst_business_sub',
        image: CommonImages.gstin,
      ),
    ],
  ),
  SupportCategory(
    id: 'safety',
    // No damage category on the backend; damage is about a booking.
    apiCategory: 'bookings_orders',
    titleKey: 'support_cat_safety',
    image: CommonImages.damageClaim,
    issues: [
      SupportIssue(
        id: 'damage_missing',
        titleKey: 'support_issue_damage_missing',
        subtitleKey: 'support_issue_damage_missing_sub',
        image: CommonImages.protect_shipment,
      ),
      SupportIssue(
        id: 'short_delivery',
        titleKey: 'support_issue_short_delivery',
        subtitleKey: 'support_issue_short_delivery_sub',
        image: CommonImages.packing_icon,
      ),
      SupportIssue(
        id: 'insurance_claim',
        titleKey: 'support_issue_insurance_claim',
        subtitleKey: 'support_issue_insurance_claim_sub',
        image: CommonImages.privacyPolicy,
      ),
    ],
  ),
  SupportCategory(
    id: 'other',
    apiCategory: 'other',
    titleKey: 'support_cat_other',
    image: CommonImages.others,
    issues: [
      SupportIssue(
        id: 'app_problem',
        titleKey: 'support_issue_app_problem',
        subtitleKey: 'support_issue_app_problem_sub',
        image: CommonImages.notification,
      ),
      SupportIssue(
        id: 'feedback',
        titleKey: 'support_issue_feedback',
        subtitleKey: 'support_issue_feedback_sub',
        image: CommonImages.chat_Square,
      ),
      SupportIssue(
        id: 'something_else',
        titleKey: 'support_issue_something_else',
        subtitleKey: 'support_issue_something_else_sub',
        image: CommonImages.chat_Dots,
      ),
    ],
  ),
];

/// Translation key of the issue a ticket's `issueType` came from, or null for
/// an unknown slug.
String? supportIssueTitleKey(String? issueType) {
  for (final category in supportCategories) {
    for (final issue in category.issues) {
      if (issue.id == issueType) return issue.titleKey;
    }
  }
  return null;
}

/// Translation key of the first category sending [apiCategory].
String? supportCategoryTitleKey(String? apiCategory) {
  for (final category in supportCategories) {
    if (category.apiCategory == apiCategory) return category.titleKey;
  }
  return null;
}

/// "booking_not_confirmed" → "Booking not confirmed" for slugs the app does
/// not know.
String humanizeSupportSlug(String slug) {
  final words = slug.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  return words.isEmpty ? slug : words[0].toUpperCase() + words.substring(1);
}
