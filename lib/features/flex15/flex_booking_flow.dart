import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../routes/app_navigator.dart';
import '../fare estimation/model/pricing_estimate_request.dart';
import '../finding_driver/provider/finding_driver_provider.dart';
import '../order/rebook/booking_memory.dart';
import '../home/provider/home_provider.dart';
import '../referral/screens/refer_earn_screen.dart';
import 'provider/flex_booking_provider.dart';
import 'screens/flex_status_screen.dart';
import 'widgets/flex_sheets.dart';

/// Runs the customer Flex 15 booking from Vehicle Selection:
/// Flex quote → eligibility → rules (if required) → what the partner is paid →
/// choose vehicle → Flex status. Every outcome that stops the flow shows its
/// own message, so callers only need to return.
Future<void> runFlexBooking(
  BuildContext context, {
  required PricingEstimateRequest request,
  required String vehicleClass,
  String? vehicleName,
  List<XFile> files = const [],
  String? receiverName,
  String? receiverPhone,
}) async {
  final flex = FlexBookingProvider();
  final messenger = ScaffoldMessenger.of(context);
  void say(String text, {bool referAction = false}) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        action: referAction
            ? SnackBarAction(
                label: 'refer_earn_title'.tr(),
                onPressed: () => AppNavigator.pushRoute(
                  context,
                  MaterialPageRoute(builder: (_) => const ReferEarnScreen()),
                ),
              )
            : null,
      ),
    );
  try {
    var eligibility = await flex.prepare(
      request: request,
      vehicleClass: vehicleClass,
      files: files,
    );
    if (!context.mounted) return;
    if (eligibility == null) {
      say(flex.error ?? 'flex_unavailable'.tr());
      return;
    }
    // Flex is paid online: pick Wallet or Razorpay, then check again with
    // onlinePayment=true.
    if (eligibility.needsOnlinePayment) {
      final method = await showFlexPaymentSheet(context);
      if (method == null || !context.mounted) return;
      eligibility = await flex.selectPaymentMethod(method);
      if (!context.mounted) return;
      if (eligibility == null) {
        say(flex.error ?? 'flex_unavailable'.tr());
        return;
      }
    }
    // The first-booking rules sheet already shows the amount on its "Agree &
    // book" button, so a customer who just agreed is not asked again.
    var agreedToRules = false;
    if (eligibility.onlyNeedsTerms) {
      final quoteBeforeRules = flex.quote;
      final accepted = await showFlexRulesSheet(
        context,
        // Flex 15 is the normal fare.
        payNowPaise: quoteBeforeRules == null
            ? null
            : (quoteBeforeRules.total * 100).round(),
        windowMinutes: eligibility.windowMinutes,
      );
      if (!accepted || !context.mounted) return;
      eligibility = await flex.acceptRules();
      if (!context.mounted) return;
      if (eligibility == null) {
        say(flex.error ?? 'flex_unavailable'.tr());
        return;
      }
      agreedToRules = true;
    }
    if (!eligibility.eligible) {
      say(
        flexLockedMessage(eligibility),
        referAction: eligibility.needsReferrals,
      );
      return;
    }
    final quote = flex.quote;
    if (quote == null) {
      say('flex_unavailable'.tr());
      return;
    }
    if (!agreedToRules) {
      final accepted = await showFlexConfirmSheet(
        context,
        eligibility: eligibility,
        fareRupees: quote.total,
        paymentMethod: flex.paymentMethod,
      );
      if (!accepted || !context.mounted) return;
    }

    // Same tracking setup as an instant booking, against the Flex quote.
    final tracking = context.read<FindingDriverProvider>();
    tracking.prepareBooking(
      flex.estimate!,
      vehicleClass: vehicleClass,
      vehicleName: vehicleName,
      receiverName: receiverName,
      receiverPhone: receiverPhone,
      senderName: context.read<HomeProvider>().pickupContactName,
      senderPhone: context.read<HomeProvider>().pickupContactPhone,
    );
    if (!await tracking.connect()) {
      if (context.mounted) {
        say(tracking.socketError ?? 'connection_failed'.tr());
      }
      return;
    }
    if (!context.mounted) return;
    final loadId = await flex.book();
    if (!context.mounted) return;
    if (loadId == null) {
      if (flex.error != null) say(flex.error!);
      return;
    }
    tracking.setLoadId(loadId);
    // Kept so Book Again can repeat it.
    await BookingMemory.remember(
      request: request,
      vehicleClass: vehicleClass,
      loadId: loadId,
      receiverName: receiverName,
      receiverPhone: receiverPhone,
      senderName: tracking.bookingSenderName,
      senderPhone: tracking.bookingSenderPhone,
    );
    if (!context.mounted) return;
    await AppNavigator.pushRoute(
      context,
      MaterialPageRoute(
        builder: (_) => FlexStatusScreen(
          loadId: loadId,
          windowEndsAt: flex.windowEndsAt,
          farePaise: (quote.total * 100).round(),
          windowMinutes: eligibility!.windowMinutes,
          vehicleName: vehicleName,
        ),
      ),
    );
  } finally {
    flex.dispose();
  }
}
