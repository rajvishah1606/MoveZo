/// What the Phase 1 launch offers. One place to switch a feature on when the
/// owner approves it, instead of hiding it screen by screen.
abstract final class LaunchScope {
  /// Eco Delivery, Smart Return Saver and Capacity Share discounts on Add
  /// More Details (and the Green Choice / Save More / Pooling chips they
  /// produce on Vehicle Selection). Off: since 28 Nov 2026 the only
  /// incentives are the Launch Offer, customer referral credits, partner
  /// referrals and the Flex 15 wait pay.
  static const bool valueAddedDiscounts = false;

  /// The customer chooses With OTP / Without OTP when booking (owner item 6).
  /// Off until the backend accepts `pickupOtpRequired` / `deliveryOtpRequired`
  /// on the estimate (backend gap G-10); a test build can turn it on with
  /// `--dart-define=OTP_CHOICE=true`.
  static const bool otpChoice = bool.fromEnvironment('OTP_CHOICE');
}
