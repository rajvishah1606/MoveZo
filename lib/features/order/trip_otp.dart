import '../finding_driver/provider/finding_driver_provider.dart';
import 'provider/orders_provider.dart';

/// The one place that decides which pickup OTP to show for a trip, so Home
/// and Live Tracking can never show different codes.
///
/// A code can arrive from the customer socket (`pickup:otp`, or on a status
/// event) and from the pickup OTP endpoint. When both are known the one that
/// arrived last wins, since a newer code replaces an older one; with only one,
/// that one is shown.
String? pickupOtpFor(
  int? tripId, {
  required FindingDriverProvider socket,
  required OrdersProvider orders,
}) {
  final fromSocket = socket.socketPickupOtpForTrip(tripId);
  final fromApi = orders.pickupOtpForTrip(tripId);
  if (fromSocket == null) return fromApi;
  if (fromApi == null) return fromSocket;
  final socketAt = socket.socketPickupOtpAt(tripId);
  final apiAt = orders.pickupOtpAt(tripId);
  if (socketAt == null) return fromApi;
  if (apiAt == null) return fromSocket;
  return apiAt.isAfter(socketAt) ? fromApi : fromSocket;
}
