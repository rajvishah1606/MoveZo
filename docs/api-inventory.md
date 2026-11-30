# API inventory — MovezoCustomerApp-git

Generated 2026-11-30 by MovezoApiQA/tools/app-endpoints.mjs against Swagger snapshot movezo-openapi-2026-11-30.json (468 paths).

Paths the app builds: **51**. In Swagger: **50**. Not in Swagger: **1**.

## Not found in Swagger

These calls will 404 or rely on undocumented routes. Check each with the backend team.

| Path | Used by |
|---|---|
| `/api/v2/shifting` | ApiEndpoints.shifting |

## Matched

| Path | Swagger methods | Used by |
|---|---|---|
| `/api/v2/auth/me` | GET | ApiEndpoints.getUserDetails |
| `/api/v2/auth/otp/request` | POST | ApiEndpoints.requestOtp |
| `/api/v2/auth/otp/resend` | POST | ApiEndpoints.resendOtp, lib/features/otp/provider/otp_provider.dart |
| `/api/v2/auth/otp/verify` | POST | ApiEndpoints.verifyOtp |
| `/api/v2/auth/register` | POST | ApiEndpoints.registerCustomer |
| `/api/v2/config/devices` | POST | ApiEndpoints.registerDevice |
| `/api/v2/disputes` | POST GET | ApiEndpoints.disputes |
| `/api/v2/faqs` | GET | ApiEndpoints.faqs |
| `/api/v2/flex/eligibility` | GET | ApiEndpoints.flexEligibility |
| `/api/v2/flex/loads/{p}` | GET | ApiEndpoints.flexLoad |
| `/api/v2/flex/terms/accept` | POST | ApiEndpoints.flexTermsAccept |
| `/api/v2/goods-types` | GET | ApiEndpoints.goodsTypes |
| `/api/v2/help-and-support` | GET | ApiEndpoints.helpAndSupport |
| `/api/v2/load-weight-options` | GET | ApiEndpoints.loadWeightOptions |
| `/api/v2/loads/choose-vehicle` | POST | ApiEndpoints.chooseLoadVehicle |
| `/api/v2/loads/{p}` | GET PATCH | ApiEndpoints.load |
| `/api/v2/notifications` | GET | ApiEndpoints.notifications |
| `/api/v2/notifications/preferences` | PATCH | ApiEndpoints.notificationPreferences |
| `/api/v2/notifications/read` | POST | ApiEndpoints.markNotificationsRead |
| `/api/v2/orders/{p}/flex/send-now` | POST | ApiEndpoints.flexSendNow |
| `/api/v2/pricing/estimate` | POST | ApiEndpoints.pricingEstimate |
| `/api/v2/privacy-policy` | GET | ApiEndpoints.privacyPolicy |
| `/api/v2/shifting/bookings` | POST | ApiEndpoints.createShiftingBooking |
| `/api/v2/shifting/bookings/{p}` | GET PATCH | ApiEndpoints.shiftingBooking |
| `/api/v2/shifting/home-shifting/bookings` | POST | ApiEndpoints.createHomeShiftingBooking |
| `/api/v2/shifting/home-shifting/date-options` | GET | ApiEndpoints.homeShiftingDateOptions |
| `/api/v2/shifting/home-shifting/inventory/options` | GET | ApiEndpoints.homeShiftingInventoryOptions |
| `/api/v2/support/tickets` | POST GET | ApiEndpoints.supportTickets, lib/features/support/provider/support_ticket_provider.dart |
| `/api/v2/support/tickets/categories` | GET | ApiEndpoints.supportTicketCategories |
| `/api/v2/support/tickets/{p}` | GET | ApiEndpoints.supportTicket |
| `/api/v2/terms-and-conditions` | GET | ApiEndpoints.termsAndConditions |
| `/api/v2/tracking/{p}` | GET | ApiEndpoints.trackingSnapshot |
| `/api/v2/trips/active` | GET | ApiEndpoints.activeTrip |
| `/api/v2/trips/{p}` | GET | ApiEndpoints.tripDetails |
| `/api/v2/trips/{p}/epod` | GET | ApiEndpoints.tripEpod |
| `/api/v2/trips/{p}/epod/pdf` | GET | ApiEndpoints.tripEpodPdf |
| `/api/v2/trips/{p}/otp/pickup` | POST | ApiEndpoints.tripPickupOtp |
| `/api/v2/trips/{p}/rating` | POST GET | ApiEndpoints.tripRating |
| `/api/v2/trips/{p}/sos` | POST | ApiEndpoints.tripSos |
| `/api/v2/users/me` | GET PATCH | ApiEndpoints.customerProfile |
| `/api/v2/users/me/addresses` | GET POST | ApiEndpoints.customerAddresses |
| `/api/v2/users/me/addresses/{p}` | GET PATCH DELETE | ApiEndpoints.customerAddress |
| `/api/v2/users/me/business/gstin/verify` | POST | ApiEndpoints.verifyCustomerGstin |
| `/api/v2/users/me/profile-image` | PATCH | ApiEndpoints.customerProfileImage |
| `/api/v2/users/me/recent-addresses` | GET POST DELETE | ApiEndpoints.recentAddresses |
| `/api/v2/users/me/recent-addresses/{p}` | GET DELETE | ApiEndpoints.recentAddress |
| `/api/v2/users/{p}/ratings` | GET | ApiEndpoints.userRatings |
| `/api/v2/vehicle-banners` | GET | ApiEndpoints.vehicleBanners |
| `/api/v2/vehicle-banners/{p}` | GET | ApiEndpoints.vehicleBanner |
| `/api/v3/legal-documents/{p}` | GET | ApiEndpoints.legalDocument |
