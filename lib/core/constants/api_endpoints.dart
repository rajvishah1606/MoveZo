// lib/core/constants/api_endpoints.dart
class ApiEndpoints {
  static const String imageBaseUrl =
      'https://movezo-s3-live.s3.ap-south-1.amazonaws.com/';
  static const String baseUrl = 'https://api.movezo.in/api/v2';
  static const String baseUrlSocket = 'https://api.movezo.in';

  // static const String baseUrlSocket = 'https://jailhouse-quickly-undecided.ngrok-free.dev';
  // static const String baseUrl = 'https://jailhouse-quickly-undecided.ngrok-free.dev/api/v2';

  /// `GET` own referral code and totals; `POST {referralCode}` applies
  /// another customer's code (authenticated, after signup).
  static const String referralsMe = '$baseUrl/referrals/me';
  static const String referralsApply = '$baseUrl/referrals/apply';
  static const String referralsHistory = '$baseUrl/referrals/history';

  static const String requestOtp = '$baseUrl/auth/otp/request';
  static const String resendOtp = '$baseUrl/auth/otp/resend';
  static const String registerCustomer = '$baseUrl/auth/register';
  static const String verifyOtp = '$baseUrl/auth/otp/verify';
  static const String getUserDetails = '$baseUrl/auth/me';
  static const String customerProfile = '$baseUrl/users/me';

  /// `POST {gstin}` — verifies with Surepass and saves it to the account.
  static const String verifyCustomerGstin =
      '$customerProfile/business/gstin/verify';
  static const String customerProfileImage = '$customerProfile/profile-image';
  static const String customerAddresses = '$baseUrl/users/me/addresses';
  static String customerAddress(String id) => '$customerAddresses/$id';
  static const String recentAddresses = '$baseUrl/users/me/recent-addresses';
  static const String pricingEstimate = '$baseUrl/pricing/estimate';
  static const String goodsTypes = '$baseUrl/goods-types';
  static const String vehicleBanners = '$baseUrl/vehicle-banners';

  /// `GET /vehicle-banners?page=1&limit=20` — the Home promo banners.
  static String vehicleBannersPage({int page = 1, int limit = 20}) => Uri.parse(
    vehicleBanners,
  ).replace(queryParameters: {'page': '$page', 'limit': '$limit'}).toString();
  static String vehicleBanner(String id) => '$vehicleBanners/$id';
  static const String loadWeightOptions = '$baseUrl/load-weight-options';
  static const String chooseLoadVehicle = '$baseUrl/loads/choose-vehicle';
  static String load(String loadId) => '$baseUrl/loads/$loadId';

  /// Mid-trip destination change (customer).
  static String tripDestination(int tripId) =>
      '$baseUrl/trips/$tripId/destination';
  static String tripDestinationChanges(int tripId) =>
      '$baseUrl/trips/$tripId/destination-changes';

  // MoveZo Flex 15 (Wait & Save) customer APIs.
  /// `onlinePayment=true` only once the customer has chosen online payment;
  /// until then it is left out (never `false`: the backend reads that as a
  /// refusal of online payment, not as "not chosen yet").
  static String flexEligibility({
    required String estimateId,
    required String vehicleClass,
    bool onlinePayment = false,
  }) => Uri.parse('$baseUrl/flex/eligibility')
      .replace(
        queryParameters: {
          'estimateId': estimateId,
          'vehicle': vehicleClass,
          if (onlinePayment) 'onlinePayment': 'true',
        },
      )
      .toString();

  /// `GET` the current Flex 15 terms (`documentSlug`, `documentVersion`,
  /// text). The customer accepts exactly what this returns.
  static const String flexTerms = '$baseUrl/flex/terms';
  static const String flexTermsAccept = '$baseUrl/flex/terms/accept';

  /// `GET` (public, no auth) — one published legal document, e.g. `flex-15`.
  static String legalDocument(String slug) =>
      '$baseUrlSocket/api/v3/legal-documents/$slug';

  /// The Cancellation & Refund Policy page (not on the documents API).
  static const String cancellationPolicyPage =
      'https://movezo.in/legal/cancellation-refund';
  static String flexLoad(String loadId) => '$baseUrl/flex/loads/$loadId';
  static String flexSendNow(String loadId) =>
      '$baseUrl/orders/$loadId/flex/send-now';
  static String cancelLoad(String loadId) => '${load(loadId)}/cancel';
  static const String shifting = '$baseUrl/shifting';
  static const String createHomeShiftingBooking =
      '$shifting/home-shifting/bookings';
  static const String homeShiftingDateOptions =
      '$shifting/home-shifting/date-options';
  static const String homeShiftingInventoryOptions =
      '$shifting/home-shifting/inventory/options';
  static String shiftingBooking(String bookingId) =>
      '$shifting/bookings/$bookingId';
  static const String createShiftingBooking = '$shifting/bookings';
  static String officeShifting(String bookingId, String path) =>
      '${shiftingBooking(bookingId)}/office-shifting/$path';
  static String homeShifting(String bookingId, String path) =>
      '${shiftingBooking(bookingId)}/home-shifting/$path';
  static String cancelShiftingBooking(String bookingId) =>
      '${shiftingBooking(bookingId)}/cancel';
  static String tripEpod(int tripId) => '$baseUrl/trips/$tripId/epod';
  static String tripEpodPdf(int tripId) => '$baseUrl/trips/$tripId/epod/pdf';
  static const String activeTrip = '$baseUrl/trips/active';
  static String tripHistory({int page = 1, int limit = 20, String? status}) {
    final uri = Uri.parse('$baseUrl/trips/history').replace(
      queryParameters: {
        'page': '$page',
        'limit': '$limit',
        if (status != null) 'status': status,
      },
    );
    return uri.toString();
  }

  static String tripDetails(int tripId) => '$baseUrl/trips/$tripId';

  /// `GET` the ratings of a trip; `POST {rating, tags?, comment?,
  /// targetType?}` rates its driver.
  static String tripRating(int tripId) => '$baseUrl/trips/$tripId/rating';

  /// `GET` a user's overall driver or shipper rating.
  static String userRatings(int userId) => '$baseUrl/users/$userId/ratings';
  static String tripPickupOtp(int tripId) =>
      '$baseUrl/trips/$tripId/otp/pickup';
  static String tripSos(int tripId) => '$baseUrl/trips/$tripId/sos';
  static const String disputes = '$baseUrl/disputes';

  /// `GET` (public, no auth) — active privacy policies.
  static const String privacyPolicy = '$baseUrl/privacy-policy';

  /// `GET` (public, no auth) — active customer Terms & Conditions.
  static const String termsAndConditions = '$baseUrl/terms-and-conditions';

  /// `GET` (public, no auth) — published Help & Support content.
  static const String helpAndSupport = '$baseUrl/help-and-support';

  /// `GET ?page&limit&search&category` (public, no auth) — active FAQs.
  static const String faqs = '$baseUrl/faqs';

  /// Customer support tickets (Help & Support → Raise Query / My Tickets).
  static const String supportTickets = '$baseUrl/support/tickets';
  static const String supportTicketCategories =
      '$baseUrl/support/tickets/categories';
  static String supportTicket(String ticketId) =>
      '$supportTickets/${Uri.encodeComponent(ticketId)}';

  /// Absolute URL for a ticket attachment path such as
  /// `/api/v2/support/tickets/{id}/attachments/0` (needs the bearer token).
  static String supportAttachmentUrl(String path) =>
      path.startsWith('http') ? path : '$baseUrlSocket$path';

  /// `GET ?page&limit&unreadOnly` — in-app notifications (My Notifications).
  static const String notifications = '$baseUrl/notifications';

  /// `POST {notificationIds: [...]}` or `{all: true}`.
  static const String markNotificationsRead = '$baseUrl/notifications/read';

  /// `POST {token, platform, appVersion?, deviceName?, deviceId?}` — registers
  /// this phone's FCM token for the signed-in customer.
  static const String registerDevice = '$baseUrl/config/devices';

  /// `PATCH {channels: {inApp, fcm, whatsapp, sms}, types: {...}}`; omitted
  /// settings keep their values.
  static const String notificationPreferences =
      '$baseUrl/notifications/preferences';
  static String get customerSocket {
    final uri = Uri.parse(baseUrlSocket);
    return uri
        .replace(path: '/customer', query: null, fragment: null)
        .toString();
  }

  /// Customer V2 live tracking (handoff 2026-11-20): Socket.IO namespace
  /// that publishes `trip:location`, `eta:update` and `trip:status`.
  static String get realtimeSocket => Uri.parse(
    baseUrlSocket,
  ).replace(path: '/realtime', query: null, fragment: null).toString();

  /// `GET` — latest driver position, ETA and status for a customer's trip.
  static String trackingSnapshot(int tripId) => '$baseUrl/tracking/$tripId';

  static String recentAddress(String id) => '$recentAddresses/$id';
  static String get logout => '$baseUrl/auth/logout';

  /// `GET` (public, no auth) — published Delete Account instructions.
  static const String deleteAccountInstructions = '$baseUrl/delete-account';

  /// `GET` the customer's deletion requests; `POST {reason}` (5–2000
  /// characters) submits one for admin review.
  static const String accountDeletionRequests =
      '$deleteAccountInstructions/requests';

  /// `GET` the customer's home and office shifting bookings.
  static const String myShiftingBookings = '$shifting/bookings/mine';
}
