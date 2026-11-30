# Movezo Customer App: Code Audit

Branch `feature/movezo-complete-engineering-audit`, commit `aa0af7c` (30 Nov 2026). Static reading only: nothing was built or run, and no calls were made to the live API. Each defect cites file:line in this commit. Paths are relative to `lib/` unless they start with `android/`, `ios/`, `assets/` or `pubspec.yaml`. Secret values are not reproduced.

The QA runs of 29 Nov used builds from 15:57/15:59 that day. This commit already contains fixes for several of those findings; the Phase 3 table marks them "fixed in code, retest".

Severity: **C** critical · **H** high · **M** medium · **L** low.

---

## 1. Security

| ID | Sev | Defect | Where |
|---|---|---|---|
| SEC-01 | H | **Hard-coded Google API keys** in source and config (values not shown here). (a) Android key and (b) iOS key as Dart constants. (c) The same Android key in the manifest `com.google.android.geo.API_KEY`. (d) The iOS Maps key passed in code. (e) The Firebase Web/Android key and (f) the Firebase iOS key in the Firebase config files (normal for Firebase, but they should be restricted in the console). The Android key is restricted to the package name and signing SHA-1 (comment at `google_places_service.dart:20-24`). Release builds are signed with the debug key (SEC-06), so that restriction is tied to a debug keystore. The headers `X-Android-Package` and `X-Android-Cert` are added by the client (`core/services/google_api_headers.dart:21-30`), and anyone who extracts the key from the APK can copy them. | (a), (b) `core/services/google_places_service.dart:25-26` · (c) `android/app/src/main/AndroidManifest.xml:25-27` · (d) `ios/Runner/AppDelegate.swift:12` · (e) `android/app/google-services.json:18` · (f) `ios/Runner/GoogleService-Info.plist:6` |
| SEC-02 | H | **The access token is printed to the console on every start.** `print()` is not removed in release builds and shows up in Android logcat. | `features/starting/screen/starting_screen.dart:34` |
| SEC-03 | H | **Tokens are stored in plain SharedPreferences**: `access_token`, `refresh_token` and `user_data`. `flutter_secure_storage` is not a dependency. | `core/services/shared_preferences.dart:54-76, 82-112`; `pubspec.yaml` |
| SEC-04 | M | `android:allowBackup` is not set, so the platform default applies. Check whether the tokens (SEC-03) and the PII (SEC-05) end up in Android device backups. | `android/app/src/main/AndroidManifest.xml:8-11` |
| SEC-05 | M | **Personal data in plain SharedPreferences**: up to 20 recent bookings with sender and receiver names and phone numbers, kept for Book Again. | `features/order/rebook/booking_memory.dart:33-45` (`_limit = 20`, `:13`) |
| SEC-06 | H | **Release signing uses the debug keystore** (the template TODO is still there). There is no release keystore or `key.properties`, so the build cannot go to Play as is. | `android/app/build.gradle.kts:38-42` |
| SEC-07 | M | **One 401 from any endpoint logs the customer out.** There is no refresh-token flow: the refresh token is saved but never read for a refresh. The header variable that holds the *access* token is named `refreshToken`. Socket errors containing "UNAUTHORIZED" also log the customer out. This is the mechanism behind QA T6 (Share Tracking → "Session expired" → signed out). | `core/services/api_service.dart:27-38, 64-66`; `core/services/auth_session_manager.dart:16-48`; `features/finding_driver/provider/finding_driver_provider.dart:1341-1343` |
| SEC-08 | L | Debug logging. `AppLogger` runs only in `kDebugMode`, and it redacts keys matching `authorization`, `access/refresh token`, `password` and `otp` (`core/utils/app_logger.dart:9-12, 110-122`). Phone numbers, names and addresses in request and response bodies are **not** redacted, but are logged only in debug builds. `debugPrint` (which still prints in release) writes the full Google Places error bodies. | `core/services/google_places_service.dart:60-62, 93-95` |
| SEC-09 | L | Flex terms acceptance is recorded for a document the customer was not shown. The app displays `legal-documents/flex-15` but posts acceptance for slug `customer-flex-rules` at version `max(server, '1.3')`. When the server sends no version, the app still records acceptance of 1.3. | `core/services/published_content.dart:105-108`; `features/flex15/service/flex_api.dart:16, 50-55`; `features/flex15/model/flex_models.dart:43-60` |

## 2. Active trip restoration

**How the app decides where to go on start.**

- `StartingScreen` waits a fixed 5 s, then checks only whether an access token exists. With one it opens `DashboardScreen`, without one `SplashScreen`.
- It does not validate the token, look up a booking, or reconnect the socket (`features/starting/screen/starting_screen.dart:27-48`).

**Does Home show an active trip?** Yes, but only for a *trip*.

- `HomeActiveOrderSection` (`features/home/widgets/home_active_order_section.dart:19-20`) is inserted at `features/home/screens/home_screen.dart:106`.
- It renders `OrdersProvider.activeOrder`:
  - the result of **`GET /api/v2/trips/active`** (`core/constants/api_endpoints.dart:82`; `features/order/provider/orders_provider.dart:680-697`);
  - otherwise the newest history entry that is in transit and has a driver (`orders_provider.dart:515-521`).
- Tapping it opens Live Tracking (`features/order/order_navigation.dart:12-29`).

| ID | Sev | Defect | Where |
|---|---|---|---|
| ACT-01 | H | **A booking that is still searching for a driver is lost on restart.** `FindingDriverProvider` state lives only in memory. Only trips are fetched (`/trips/active`, `/trips/history`); loads without a trip are never listed. After restart the customer cannot see or cancel a searching booking. The only trace is `BookingMemory`, which is used just for the "second booking?" warning. Matches QA M7, D4 and X9. | `orders_provider.dart:555-590, 680-719`; `features/order/rebook/open_search_check.dart:13-33` |
| ACT-02 | H | **Cancel on a restored trip fails.** Trip snapshots (`applyTripSnapshot`) never set `_loadId`. After a restart, cancelling an active trip from Live Tracking before arrival returns `booking_not_ready` ("Your booking is still being set up…"), which is misleading. | `finding_driver_provider.dart:1416-1506` (no `_loadId` assignment), `1703-1714` |
| ACT-03 | M | The socket is not connected at start. Assignment, cancel and payment events after a restart arrive only once Live Tracking is opened or a new booking starts. Until then the app relies on push. | `finding_driver_provider.dart:531` (`connect()` callers: `vehicle selection/screens/vehicle_selection_screen.dart:269`, `livetracking/screens/live_tracking_screen.dart:475`) |
| ACT-04 | M | **Trip snapshots for a different trip are ignored.** If the provider still holds an earlier trip, opening another trip from My Orders keeps the old trip's status and stage. `canCancel`, the stepper and the payment navigation then reflect the wrong trip. | `finding_driver_provider.dart:1421-1422` |
| ACT-05 | M | **History status defaults to "Delivered"** for any status not in `_runningStatuses`. `reached_destination` and `at_stop` are missing from that set. Trips stuck at `reached_destination` (QA S10) therefore appear as Delivered in history. | `orders_provider.dart:285-311` |
| ACT-06 | L | `loadOrders` returns early while a load is in progress (`if (_isLoading) return;`), so a refresh asked for during a load is dropped. Orders refresh only on Home or Orders tab change, app resume and pull-to-refresh; no socket event refreshes them. This matches QA A26 and X10 (stale "In Transit" or duplicate rows until pull). | `orders_provider.dart:555-556`; `home_screen.dart:66-87`; `dashboard/screens/dashboard_screen.dart:61-66` |
| ACT-07 | L | A notification tap always opens My Notifications, never the trip. | `core/services/push/notification_tap_router.dart:47-66` |

## 3. Duplicate booking protection

**Protection that exists.**

- `VehicleSelectionProvider.chooseVehicle` returns early while `_isFindingDriver` is true (`vehicle selection/provider/vehicle_selection_provider.dart:268-271`).
- The Find Driver button is disabled while `isFindingDriver || isStartingBooking` (`vehicle_selection_screen.dart:184-191`).
- Flex: `FlexBookingProvider.book` checks `isBusy` and reuses `_loadId` (`flex15/provider/flex_booking_provider.dart:102-119`).
- A warning appears when one of the last 3 loads made **on this phone** is still `searching_driver` (`order/rebook/open_search_check.dart:13-52`).

**No idempotency key exists.** There is no idempotency key or request id anywhere in `lib/` (searched for `idempot`, `X-Request-Id`, `requestId`). `POST /loads/choose-vehicle` sends only `{estimateId, vehicleClass, searchRadiusKm}` (`vehicle_selection_provider.dart:273-277`).

| ID | Sev | Defect | Where |
|---|---|---|---|
| DUP-01 | H | **The Find Driver button turns back on in the middle of the flow.** The handler sets `setStartingBooking(true)` around `confirmSecondBooking`, then `false` (`vehicle_selection_screen.dart:219-221`). It then awaits `needsPickupModeChoice()` and the pickup-mode sheet plus `setPickupMode` (which writes to prefs), with the button enabled (`:225-233`), and sets `true` again only at `:240` or `:268`. A second tap in that window starts a parallel flow. `chooseVehicle` blocks only *concurrent* calls, not sequential ones, so two loads can be created. The server has no idempotency key to catch this. This is the likely code path behind QA X4. | `vehicle selection/screens/vehicle_selection_screen.dart:189-332` |
| DUP-02 | M | "Search again" and "Get Another Driver" cancel the old load and then post `choose-vehicle` again with the *same* `estimateId`, without an idempotency key. The new load id is not saved to `BookingMemory`, so the open-search warning cannot see it. If the cancel succeeds and the re-book fails, the customer is left with a cancelled booking. | `finding_driver_provider.dart:1752-1798`; `finding_driver/screens/finding_driver_screen.dart:251-265` |
| DUP-03 | M | The open-search check uses only `BookingMemory` on this phone, and a failed check counts as "no open search". Bookings from another device or after reinstall are not seen. | `order/rebook/open_search_check.dart:13-33` |
| DUP-04 | L | Labels "Finding Driver..." and "Find Driver" are hard-coded English. | `vehicle_selection_screen.dart:186-187` |

## 4. Error handling

| ID | Sev | Defect | Where |
|---|---|---|---|
| ERR-01 | H | **Raw validation objects shown to users.** `validationErrors.first.toString()` turns a map into "{field: pincode, code: VALIDATION_PINCODE_MATCHES, message: …}". This is the root cause of the Drop Location toast in the Figma report. | `core/services/api_service.dart:113-117` |
| ERR-02 | M | **Raw socket errors shown.** `_socketError` is set to `payload.toString()` when the payload has no `message`, and is then shown in snackbars. Other fixed English strings: "Customer access token not found", "Customer socket connection timed out", "Unable to connect customer socket". | `finding_driver_provider.dart:542, 648, 1335-1336`; shown at `vehicle_selection_screen.dart:279-280`, `flex15/flex_booking_flow.dart:99`, `order/rebook/rebook_flow.dart:191`, `home_shifting/screens/home_shifting_flow_screens.dart:1634, 1766` |
| ERR-03 | M | Server error messages pass straight to the UI, with English fallbacks. `ApiException.message` (the server text) is shown as is, and the fallbacks in `_fallbackMessage` and `userFacingError` are English-only. Hindi and Gujarati users see English errors. | `api_service.dart:92-105`; `core/services/api_error_message.dart:15-37`; for example `vehicle_selection_provider.dart:281-283` |
| ERR-04 | M | **Untranslated UI strings.** `statusLabel` (the Live Tracking subtitle and Finding Driver status) is English-only. The OTP error "Please enter full 5-digit OTP" and the provider error "Estimate or selected vehicle is missing" are fixed English. So are the pickup labels "House No (optional)" and "Apartment (optional)", and an image error containing `$error`. There are 82 hard-coded `label:` / `title:` / `message:` strings in total, most in the shifting screens. | `finding_driver_provider.dart:299-317`; `live_tracking_screen.dart:871-876`; `otp/provider/otp_provider.dart:60-62`; `vehicle_selection_provider.dart:264`; `pickup_location/screens/pickup_location_save.dart:751, 762`; `office_shifting/screens/office_shifting_operations_screens.dart:851` |
| ERR-05 | L | 58 Hindi values are identical to English (mostly `office_*` keys), so those strings are probably untranslated. Key sets in `en`, `hi` and `gu` match (1,205 keys each). | `assets/translations/hi.json`, `gu.json` |
| ERR-06 | L | Flex booking stops silently when the customer closes the rules or confirm sheet, and also when `flex.book()` fails with a null `error`. QA F6 ("returns to vehicle selection with no message") fits this. | `flex15/flex_booking_flow.dart:59, 83, 104-109` |

## 5. Hard-coded or fake data

| ID | Sev | Defect | Where |
|---|---|---|---|
| FAKE-01 | H | **A fake savings banner is shown on every booking**: "Original Earnings ₹1,680 · Rate (Smart Saver) ₹1,420 · You Save ₹260" on Add More Details. | `fare estimation/screens/fare_estimation_screen.dart:1642-1678`, rendered at `:405` |
| FAKE-02 | H | **Discount options outside the 4 approved incentives** are live on Add More Details and sent to pricing: Eco Delivery "Green Choice" and Smart Return Saver with "Save up to 10%". The info text promises 4–12% off. Vehicle cards also show "Green Choice", "Save More" and "Pooling N% off" chips. | `fare_estimation_screen.dart:1289-1400` (called `:401`); `fare estimation/model/pricing_estimate_request.dart:120-124`; `assets/translations/en.json:291-296, 594-597`; `vehicle_selection_provider.dart:72-86` |
| FAKE-03 | M | **Vehicle specs table matches only legacy class names.** `VehicleSpec.forClass` matches exact names (`two_wheeler`, `three_wheeler`, `tata_ace`, `pickup_8ft`, `truck_14ft`). Live codes such as `two_wheeler_scooter`, `two_wheeler_ev`, `three_wheeler_cargo`, `pickup_9ft`, `eicher_14ft` and `truck_17ft` get "Capacity on request / Vehicle dimensions vary". Their names come from title-casing the code ("Two Wheeler Ev"). This explains "7 of 9 vehicles" in QA and the Figma report. | `vehicle selection/model/vehicle_spec.dart:61-69`; `vehicle_selection_provider.dart:29-66` |
| FAKE-04 | M | **Policy values are hard-coded on the client**: free waiting minutes and extra stops per vehicle. The comment says "the API does not send them". | `core/constants/vehicle_policy.dart:1-37` |
| FAKE-05 | M | **The tax invoice PDF is built on the device.** It uses a fixed SAC code, a "Movezo" seller block with no legal name, GSTIN or address, and a heuristic that guesses which line carries GST. A legal invoice should come from the server (QA E1, E2). | `order/services/invoice_pdf.dart:29, 102-120, 204-230, 355` |
| FAKE-06 | M | The shifting flows (behind "Soon") contain fixed movers, ratings and prices, for example "Raj Patel 4.8 ₹12,520", "GST (18%) ₹85" and "₹19,837". | `office_shifting/screens/office_shifting_bids_screen.dart:19-24, 267`; `office_shifting/screens/office_shifting_operations_screens.dart:548, 1306, 1608`; `home_shifting/screens/home_shifting_flow_screens.dart:1417, 2368, 2531-2539, 2593` |
| FAKE-07 | L | Placeholder driver names "Driver #id" appear when the server sends no name. | `finding_driver_provider.dart:1188`; `live_tracking_screen.dart:1372` |
| FAKE-08 | L | App version `'1.0.0'` is hard-coded in the Flex terms acceptance and push registration. `pubspec.yaml` is still `1.0.0+1`, so builds cannot be told apart (QA F5). | `flex15/service/flex_api.dart:19`; `core/services/push/push_registration_service.dart:56`; `pubspec.yaml:19` |
| FAKE-09 | L | Flex eligibility always asks with `onlinePayment=true`, while the Flex booking sends `paymentMethod: 'CASH'` (Phase 1 is direct payment to the partner). | `core/constants/api_endpoints.dart:47`; `flex15/service/flex_api.dart:67` |

## 6. Dead code and duplicate folders

- **Two utility folders.** `core/utils/` (logger, image URL, name, phone mask, vehicle category) and the misspelt `core/utlis/` (validators, ETA, slots, localisation extension, toast) are both in use.
- **Feature folders with spaces**: `features/edit profile`, `features/my profile`, `features/fare estimation`, `features/vehicle selection`. They are imported as `%20` URIs (`main.dart:11, 22`).
- **Odd placement and file names.** `lib/services/screens/place_search_screen.dart` sits outside `core/` and `features/`. File names are not snake_case: `pickup_location/widget/PickupMap.dart`, `pickup_location/screens/FullScreenMapPicker.dart`, `drop_location/screens/DropLoactionSave.dart` (misspelt), and the class `PickUpLoactionSave`.
- **Files that nothing imports:**
  - `features/edit profile/provider/profile_provider.dart` (`EditProfileProvider`, a second "profile" provider);
  - `features/edit profile/widgets/edit_profile_header.dart`;
  - `features/home/widgets/active_shipment_tracker_card.dart` (fake "4.8", "ORD-458921");
  - `features/home/widgets/bottom_referral_box.dart`;
  - `features/home/widgets/horizontal_vehicle_slider.dart`;
  - `features/home/widgets/quick_action_shortcuts_matrix.dart`;
  - `features/home/widgets/vehicle_submit_action_row.dart`;
  - `features/pickup_location/widget/PickupMap.dart`.
- **Methods that nothing calls:**
  - `OrdersProvider.raiseSos` (`orders_provider.dart:657`);
  - `FindingDriverProvider.updateTrackingDetails`, commented "Simulate status update", and `cancelSearch` (`finding_driver_provider.dart:1640-1655`);
  - `AppPreferences.isLoggedIn`, `isOnboardingSeen` and `isLanguageSelected`;
  - the global `VehicleSelectionProvider` (`main.dart:111`), which the screen replaces with its own (`vehicle_selection_screen.dart:65`);
  - `HomeProvider`'s legacy vehicle list "Cycle / Bike / Ace…" (`home/provider/home_provider.dart:124-144`).
- **Commented-out blocks**: `home_screen.dart:110-152`, `login/provider/login_provider.dart:68-93`, many in `pickup_location_save.dart`, and the ngrok URLs at `api_endpoints.dart:8-9`.
- **Declared but unused packages**: `sqflite`, `path`, `google_sign_in`, `google_maps_webservice2`, `google_maps_flutter_web`.
- **Unreleased modules.** Home and Office Shifting add about 12,800 lines behind "Soon" tiles (`home/widgets/services_grid_matrix.dart:72-98`), and their named routes are still registered (`routes/app_pages.dart:39-41`). They cannot simply be deleted: the core Rate Trip screen reuses `OfficeRateTripScreen` (`livetracking/screens/rate_trip_screen.dart:16`), and core booking code (`FindingDriverProvider`) carries the shifting socket logic.
- **Unreleased tab.** My Orders has a "Bidding" tab, which is outside launch scope (`order/screens/orders_screen.dart:71-95`).

## 7. Flex 15

**What the code applies now** (after the 28/29 Nov changes, `PROJECT_REFERENCE` change log 2026-11-29):

- **Label.** `pickup_mode_wait_save` = "Flex 15 · Flexible pickup", badge "FLEX 15 · FLEXIBLE PICKUP" (`en.json:627, 962`). ✔
- **Fare.** The normal fare is shown from the server Flex quote (`quote.total`). The copy says "Normal fare. No discount or saving" (`en.json:628, 968`; `flex15/flex_booking_flow.dart:50-84`). The client applies no discount. ✔
- **Referral unlock and monthly limit.** The client does not compute either. It only shows the reasons the server returns. Text for `flex_reason_monthly_booking_limit_reached` and `flex15_expired_or_not_activated` is still in `en.json:949-950`, and appears only if the backend sends those reasons. ✔ on the client; the backend must stop sending them.
- **Availability.** Flex is offered only for two-wheelers and not for scheduled bookings (`vehicle_selection_provider.dart:150-152`).

| ID | Sev | Defect | Where |
|---|---|---|---|
| FLX-01 | H | **Terms can be accepted when they are not shown.** If `GET /api/v3/legal-documents/flex-15` has nothing, the page shows "will be published here soon", yet "Agree & book" still records acceptance (see SEC-09). | `core/widgets/legal_consent.dart:24, 34`; `flex15/flex_booking_flow.dart:49-67` |
| FLX-02 | M | Flex is offered whenever the vehicle is a two-wheeler. There is no signal for "partners are short" (QA F3). | `vehicle_selection_provider.dart:150-155` |
| FLX-03 | L | Leftover naming: the enum is `PickupMode.waitAndSave`, the key `pickup_mode_wait_save`, and comments say "Wait & Save". The Flex quote sends `wait15Minutes: false`. | `vehicle selection/model/pickup_mode.dart:13`; `pricing_estimate_request.dart:78, 135` |

## 8. Launch offer and pricing

- **The client shows backend values.** Every price comes from the server quote: `VehicleQuote.total` (`fare estimation/model/pricing_estimate_response.dart:212`) and the completed trip's `fareDetails` (`order/model/trip_fare.dart`). The client does not calculate fares.
- **The client does some arithmetic of its own:**
  - `FareSummary` rebuilds "Trip fare = total + listed savings". It adds a "Taxes & other charges" line for any part of the total the breakdown does not itemise, and rounds the payable amount (`finding_driver/widgets/fare_summary_sheet.dart:54-103`).
  - The invoice PDF splits tax by guessing (FAKE-05).
- **No launch-offer model.** Nothing in `lib/` refers to "launch". Discounts are read only as `smartReturn`, `capacityShare`, `ecoDelivery` and `youSave` (`pricing_estimate_response.dart:234-255, 307-320`).
  - A Launch Offer line is not shown on its own.
  - If the server sends it alongside a smart-return discount, `FareSummary` leaves it out.
  - Goods Handling has a line before booking (`fare_line_goods_handling`) but none on the post-trip bill, because `TripFare` reads only `tripFare`, `movezoFee`, `tax` and `total` (`trip_fare.dart:14-40`). This is QA A21.
- **Unapproved discount toggles** are sent to pricing: see FAKE-02.

## 9. Cancellation (no customer cancel after partner arrival)

**What is implemented.**

- `FindingDriverProvider.canCancel` returns false once the status is `arrived`, `at_pickup` or any later status (`finding_driver_provider.dart:249-269`).
- The Live Tracking menu shows "Cancel shipment" only when `canCancel` is true (`live_tracking_screen.dart:975`).
- `cancelBooking` checks again and refuses with `cancel_not_allowed_after_arrival` (`finding_driver_provider.dart:1698-1702`).

| ID | Sev | Defect | Where |
|---|---|---|---|
| CAN-01 | H | **The client rule depends on in-memory state.** After a restart, or when Live Tracking is opened from My Orders, `_bookingStatus` is null and the stage is `idle`, so `canCancel` is **true** until the first poll arrives (immediately, then every 10 s). If the provider holds another trip, the snapshot is ignored (ACT-04). In both cases the menu can offer Cancel after arrival. The server must refuse the cancel; in QA X1 it accepted. | `finding_driver_provider.dart:249-269, 1421-1422`; `live_tracking_screen.dart:491-526` |
| CAN-02 | M | Only the exact strings `arrived` and `at_pickup` block cancelling at pickup. Any other arrival code from the backend (for example `driver_arrived` or `arrived_at_pickup`) would leave cancel open. The status list must match the backend enum. | `finding_driver_provider.dart:250-264`; `livetracking/utils/pickup_arrival.dart:7` |
| CAN-03 | M | Arrival is often learned only from REST polling (every 10 s) when no `trip:status` event is relayed. That leaves a window of up to 10 s after arrival in which Cancel is still offered. | `live_tracking_screen.dart:131` (`_tripPollInterval`) |
| CAN-04 | M | **Cancel can target the wrong booking.** Cancel uses the provider's current `_loadId` or `_shiftingBookingId`, not the trip on screen. A Live Tracking screen opened for an older order while a newer booking is active would cancel the newer booking. After a restart it fails instead (ACT-02). | `finding_driver_provider.dart:1703-1709`; menu `live_tracking_screen.dart:975-980` |
| CAN-05 | L | The cancel sheet shows a "free" line for instant bookings that can still be cancelled. It never shows an amount (QA X2). | `finding_driver/widgets/booking_menu_actions.dart:37-43` |

---

## Phase 3: QA findings mapped to code (customer app only)

Sources: `MovezoApiQA/reports/app-run-2026-11-29/findings.md` (IDs A, X, Y, M, F, S, E, D, T) and `MovezoApiQA/reports/figma-comparison/figma-vs-app.md` (IDs `FIG-n` = item n of "The 20 most important differences"; `FIG-1a/<file>` and `FIG-1c/<files>` = rows of tables 1a and 1c).

"Fixed in code" means this commit already changes the behaviour; the fix has not been verified on a device. "Frontend-fixable?" values: **yes**, **needs backend**, **needs design asset**, or a combination.

### A. App-run findings (29 Nov 2026)

| Finding ID | Short issue | Likely file(s)/widget | Root cause if visible in code | Frontend-fixable? |
|---|---|---|---|---|
| A3 | Fares: rate card + fee + GST, offer at old caps or 25%, +₹50 | Vehicle Selection price (`VehicleQuote.total`) | The client shows the server `total` unchanged (`pricing_estimate_response.dart:212`) | needs backend |
| A4 | Bike not offered | `VehicleSelectionProvider` | The client filters only by stop limit (`vehicle_selection_provider.dart:113-119`); Bike is missing from the server quote | needs backend |
| A5 | No fare breakdown before booking | `vehicle_selection_screen.dart:136-147` | Fixed in code: "View breakup" now shown; Launch Offer and Goods Handling lines are not modelled (§8) | yes (+ backend fields) |
| A6 | Wait & Save saving offered | pickup-mode sheet | Fixed in code: copy is now "Flex 15 · Flexible pickup / Normal fare" (`en.json:627-628`) | yes (retest) |
| A9 | Same order shown as Trip #168, TRIP-30 and ORD-168 | `FindingDriverProvider.orderLabel`, `OrdersProvider._displayId`, Live Tracking header | Three fallback formats: `#XXXXXXXX` short load id, `TRIP-<tripId>`, or a server reference (`finding_driver_provider.dart:231-240`; `orders_provider.dart:269-280`; `live_tracking_screen.dart:1910`) | needs backend (one reference) + yes (one formatter) |
| A10 | ETA window already in the past; distance left off | `EtaFormat`, `prepareBooking` | Window now clamped to now (`core/utlis/eta_format.dart:26-35`). Distance left starts from the quote distance (`finding_driver_provider.dart:505-509`) | yes (retest) |
| A11 / A28 / M4 | Stray "50" / "100" under progress | `LinearProgressIndicator` semantics | Fixed in code with `ExcludeSemantics` (`live_tracking_screen.dart:1640`, `finding_driver_screen.dart:708`); `core/widgets/delivery_progress_banner.dart:139` not wrapped | yes (retest) |
| A15 | Home banner advertises shifting | `PromoBannerCard`, `SecondaryPromoBannerBox` | Images come from `GET /vehicle-banners` | needs backend (admin content) |
| A17 | Delivery and login OTP fixed at 12345 | Live Tracking drop OTP badge | The client displays the server value | needs backend |
| A18 | ₹50 Goods Handling on a scooter | quote breakdown | Server `goodsHandlingCharge` (`pricing_estimate_response.dart:297`) | needs backend |
| A19 | Launch offer 25% instead of 20% | — | Server-side | needs backend |
| A20 | Online "Pay Now" page after delivery | `CustomerPaymentScreen`, opened from `live_tracking_screen.dart` `_handleTripLifecycleChange` | Now subtitled "Pay your delivery partner directly" with cash or UPI to the driver. Still a full page with GSTIN field and Pay Now; it waits for the `payment.collected` socket event | yes (CA-131 card) + needs backend event |
| A21 | Bill hides Goods Handling and Launch Offer | `TripFare` | Model has no fields for those lines (`order/model/trip_fare.dart:14-40`) | needs backend fields + yes |
| A22 | "25 min free loading" | payment screen | Fixed in code: per-vehicle minutes from `VehiclePolicy` (`customer_payment_screen.dart:543-551`); table hard-coded (FAKE-04) | yes (retest) |
| A26 | Order listed twice "In Transit" after delivery | `OrdersProvider.ordersHistory` | Dedup only by `tripId`; no live refresh; concurrent loads dropped (ACT-06) | yes |
| A27 | Invoice prefix CRYO | invoice number | Server value | needs backend |
| X1 | Cancel possible after partner arrival | Live Tracking menu, `canCancel` | Gate added in code (§9), but state gaps remain (CAN-01 to CAN-04) and the server accepted the cancel | yes (partly done) + needs backend enforcement |
| X2 | No cost shown before cancelling | `showCancelReasonSheet` | Only a "free" flag (`booking_menu_actions.dart:42`); no fee data | needs backend (fee) + yes |
| X3 | Android back on search opens cancel sheet | `FindingDriverScreen` | Fixed in code: system back shows a hint (`finding_driver_screen.dart:267-275`); app-bar back still opens the cancel sheet (`:277-283`) | yes (retest) |
| X4 | Continue needs two taps; double-booking risk | pickup-mode sheet; Find Driver handler | Continue is `IgnorePointer` until a card is chosen (`vehicle selection/widgets/pickup_mode_sheet.dart:151-160`); Find Driver turns back on mid-flow (DUP-01); no idempotency key | yes + needs backend (idempotency) |
| X8 | No confirmation after cancel | cancel flow | Fixed in code: `showCancelSuccessDialog` (`booking_menu_actions.dart:64`) | yes (retest) |
| X9 | Order cancelled while searching missing from Cancelled tab | `OrdersProvider` | Only `/trips/history` is read; loads without a trip are never listed (ACT-01) | needs backend |
| X10 | Active order shown twice; stale status | `OrdersProvider` | Same as A26; `activeOrder` falls back to history | yes |
| X12 | "Distance ₹0, Discount ₹0" on order view | `order_details_screen.dart:248-266` | Fixed in code: zero rows hidden | yes (retest) |
| X13 | Goods type defaults to Agricultural | `FareEstimationProvider.fetchGoodsTypes` | Fixed in code: no preselection (`fare_estimation_provider.dart:259-263`); Book Again restores the saved type | yes (retest) |
| X14 | Drop of a completed trip not in Recent addresses | `RecentAddressProvider.record` | Recorded only from the pickup and drop detail screens (`pickup_location_save.dart:606`, `DropLoactionSave.dart:239`) | yes / needs backend |
| X15 | App rotates to landscape | `main.dart:73`; manifest `:33` | Fixed in code: portrait lock | yes (retest) |
| Y1 | Partner cancel after arrival cancels the customer's booking | Live Tracking "cancelled by other" | Server cancels instead of re-dispatching | needs backend |
| M1 | At most 3 points; wrong per-vehicle stop limits | `add_stops_screen.dart`, `VehiclePolicy` | Per-vehicle limits now in code, capped at `apiMaxExtraStops = 4` (`vehicle_policy.dart:8, 17-21`), so Ace and pickups cannot reach 5 | yes + needs backend (API limit) |
| M2 | One receiver for the whole trip | `PricingEstimateRequest` | Single `receiverName` and `receiverPhone` (`pricing_estimate_request.dart:130-131`) | needs backend + yes + needs design asset |
| M3 | Search never ends | `FindingDriverScreen` | Client 3-minute timer with Cancel and Search again added (`finding_driver_screen.dart:762-798`); server never expires the load | yes (done) + needs backend |
| M6 | Charged for stops never served | — | Partner app or server | needs backend |
| M7 | Cannot cancel after 3 min; booking gone after restart | `cancelBooking`, `OrdersProvider` | No load listing or restore (ACT-01); after restart `_loadId` is null (ACT-02) | needs backend + yes |
| M9 / D5 | Exact vehicle-type matching | — | Server dispatch | needs backend |
| D1 / D2 / D4 | Order never reaches the partner; stuck searching; cannot cancel | Finding Driver | Server dispatch (P3); customer side as M7 | needs backend |
| F1 | Old "Wait & Save" saving and limit copy | pickup-mode and Flex sheets | Fixed in code (`en.json:627-628, 962-982, 1112-1119`) | yes (retest) |
| F2 | Terms page empty, yet acceptance required | `LegalDocument.flexTerms` | Fallback `flex_terms_pending`; acceptance still posted (FLX-01, SEC-09) | needs backend (publish) + yes (block when not loaded) |
| F3 | Flex offered while partners are nearby | `flexAvailable` | Only checks two-wheeler and not scheduled (`vehicle_selection_provider.dart:150-152`) | needs backend signal |
| F4 | Truck picture on a two-wheeler option | pickup-mode sheet | Fixed in code: selected vehicle image (`pickup_mode_sheet.dart:103, 112`) | yes (retest) |
| F5 | Both builds report 1.0.0 | `pubspec.yaml:19`, version constants | Version never increased; constants hard-coded (FAKE-08) | yes |
| F6 | Flex cannot be booked; no message | `runFlexBooking`, `FlexApi` | Silent returns (ERR-06); acceptance slug and version differ from the displayed document (SEC-09); eligibility `onlinePayment=true` vs booking `CASH` (FAKE-09) | yes + needs backend |
| S1 | Scheduled price equals instant price | pricing request | Client sends only `scheduledAt` (`pricing_estimate_request.dart:116`); no fare-mode flag | needs backend |
| S2 | Scheduled booking behaves as instant | `FindingDriverScreen` | Same searching UI and 3-minute timer; a slot card shows only when `route.scheduledAt` is a slot start (`finding_driver_screen.dart:206-210`) | needs backend + yes + needs design asset |
| S4 | No Reschedule | — | Not implemented (no "reschedul" in `lib/`) | needs backend + yes |
| S6 | Slot buttons react only on the edge | `schedule_pickup_screen.dart:254-292` | `InkWell` covers the whole chip in this commit; not reproducible from code | yes (retest) |
| E1 / E2 | Invoice lacks seller details; trip fare billed as a Movezo line | `order/services/invoice_pdf.dart` | PDF built on the device (FAKE-05) | needs backend (server PDF, CA) + yes |
| E3 | Invoice says PAID though nothing was paid in the app | `invoice_pdf.dart:482-486` | Shows server `paymentStatus` | needs backend |
| E4 | CRYO prefix | — | Server value | needs backend |
| E5 | ePOD shows OTP in clear, typed address as GPS, empty signature box | `epod_invoice_screen.dart:312-368` | Fixed in code: OTP masked, GPS row only with coordinates, signature only if captured | yes (retest) |
| E6 | No confirmation after rating | `OfficeRateTripScreen` (used by Rate Trip) | Fixed in code: `rating_thanks` dialog (`office_shifting_operations_screens.dart:640`) | yes (retest) |
| T2 | New booking while an earlier one is stuck searching | Find Driver handler | Warning only, based on phone-local `BookingMemory` (DUP-03) | needs backend (limit) + yes |
| T5 / T11 | "Driver has arrived" or red waiting timer before arrival | `PickupArrivalTracker`, `DriverArrivalBanner` | Fixed in code: arrival from status only (`livetracking/utils/pickup_arrival.dart:4-29`) | yes (retest) |
| T6 | Share Tracking logs the customer out | `_shareTracking` | Current code reads the link from trip data (`live_tracking_screen.dart:1948-1968`) and calls no v3 share endpoint. The global 401 → logout path remains (SEC-07) | yes (retest) + needs backend (share link) |
| T7 | One tap sends SOS | SOS tile | Fixed in code: `SosConfirmSheet` with category (`live_tracking_screen.dart:1876-1893`; `livetracking/widgets/sos_confirm_sheet.dart`) | yes (retest) |
| T9 | Change drop shows no new fare; nothing happens | `changeDropFromMenu` | No re-quote before confirm (`booking_menu_actions.dart:141-180`); success snackbar now shown | needs backend (re-quote) + yes |
| T10 | Same "Home" address listed twice | Saved Addresses | Change log says duplicates are now merged | yes (retest) |
| T14 | No notice of the partner's 3-minute wait | Live Tracking | No socket event handled for it | needs backend + yes |

### B. Figma vs app (customer)

| Finding ID | Short issue | Likely file(s)/widget | Root cause if visible in code | Frontend-fixable? |
|---|---|---|---|---|
| FIG-1 | Online payment page after delivery | `payment/screens/customer_payment_screen.dart` | Old screen kept (see A20) | yes + needs design asset (CA-131 final) |
| FIG-2 | Old Flex wording | Flex sheets | Fixed in code (F1) | yes (retest) |
| FIG-3 | Flex terms placeholder | `legal_consent.dart` | F2 / FLX-01 | needs backend |
| FIG-4 | App built from the original screens, not the CA redraws | all screens | Product decision on which design is the reference | needs design asset (decision) |
| FIG-5 | Raw developer errors (customer: pincode validation) | `ApiService._apiMessage` | `validationErrors.first.toString()` (ERR-01) | yes |
| FIG-7 | Cancel sheet: no cost, no "Keep shipment" | `cancel_booking_sheets.dart` | X2 | yes + needs backend |
| FIG-11 | 5-digit OTP; ePOD shows digits | `otp_provider.dart:31`; ePOD | OTP length set by server; ePOD fixed in code (E5) | needs backend / yes |
| FIG-12 | Home: no Active Orders card, no Launch Offer | `HomeActiveOrderSection`, Home | Section exists but only for trips (ACT-01); no offer UI or field | yes + needs backend + needs design asset |
| FIG-13 | Vehicle list: cut names, "Capacity on request", no ETA | `VehicleModel`, `VehicleSpec` | FAKE-03; no ETA in quote | yes + needs backend (ETA) |
| FIG-14 | Multi-stop: no "Stop x of 3", no fee per stop, one receiver | `add_stops_screen.dart` | M1 / M2 | yes + needs backend |
| FIG-15 | Scheduled booking ends on the instant Searching screen | Finding Driver | S2 | needs backend + yes |
| FIG-16 | SOS has no sheet; Share has no sheet | Live Tracking | SOS fixed in code (T7); share uses the system share with a server link | yes (retest) + needs backend |
| FIG-17 | ePOD "Photo optional", GPS, signature (customer part) | `epod_invoice_screen.dart` | Fixed in code (E5) | yes (retest) |
| FIG-20 | After a partner cancel, all 4 steps ticked incl. Delivered | Live Tracking | Body now switches to `_buildCancelled` (`live_tracking_screen.dart:936, 985`); only when the screen shows the live booking or the order is cancelled | yes (retest) |
| FIG-1a/home | No Active Orders, offer strip or Refer card; generic avatar | `home_screen.dart` | See FIG-12 | yes + needs design asset |
| FIG-1a/profile | Old "Profile / Business" layout | `profile/screens/profile_screen.dart` | Built from old frame 3:14368 | yes |
| FIG-1a/my-profile | Read-only page with Date of Birth | `my profile/screens/my_profile_screen.dart` | Old frame 3:12173 | yes |
| FIG-1a/saved-addresses | Old card layout; "Home" twice | `address/screens/saved_addresses_screen.dart` | Duplicates merged in code (T10) | yes |
| FIG-1a/language | Full page of flag cards | `language/screens/language_screen.dart` | Old frame 3:12365 | yes |
| FIG-1a/notifications | Old tabs incl. Wallet; test pushes | `notifications/screens/notifications_screen.dart` | Old frame; list content from server | yes + needs backend (clean data) |
| FIG-1a/orders | Shipments / Bidding / Cancelled tabs; CRYO | `order/screens/orders_screen.dart:71-95` | Old tabs; Bidding out of scope | yes + needs backend (prefix) |
| FIG-1a/order-detail | Different fare lines; "Contact unavailable" | `completed_trip_details_screen.dart`, `TripFare` | Shows server `fareDetails` lines only | yes + needs backend |
| FIG-1a/support-tab, support-cat-*, support-tickets | Old hub; "Payment & Wallet"; Damage shows Bookings FAQs | `support/screens/*` | Old frames; FAQ category mapping not checked | yes + needs backend (FAQ categories) |
| FIG-1a/help-support | Text document instead of help hub | `profile/screens/legal_information_screen.dart` | Profile → Help opens the published `GET /help-and-support` text | yes + needs design asset |
| FIG-1c/c02-c04 | Drop form; raw pincode error | `DropLoactionSave.dart`; `api_service.dart:116` | ERR-01 | yes |
| FIG-1c/c05-c07 | Add More Details differs (weight, goods type, extras) | `fare_estimation_screen.dart` | Old layout; FAKE-01 and FAKE-02 on the same page | yes + needs design asset |
| FIG-1c/c08-c10 | Vehicle Selection: 9 vehicles, cut names, no ETA or offer | `vehicle_selection_screen.dart:888-1120` | FAKE-03 | yes + needs backend |
| FIG-1c/c11,f09 | "How soon" sheet: no prices | `pickup_mode_sheet.dart` | Copy fixed; no price on the options | yes |
| FIG-1c/f15 | Flex Terms page placeholder | `legal_consent.dart:24` | F2 | needs backend |
| FIG-1c/c12 | Searching: no "Cancel search (free)" button | `finding_driver_screen.dart` | Cancel only in the menu and after the timeout | yes |
| FIG-1c/m08 | "Taking longer" with no options | `finding_driver_screen.dart:762-798` | Fixed in code | yes (retest) |
| FIG-1c/x03 | Order view: Insurance line, "Not available" | `order_details_screen.dart:248-280` | Rows now hidden at 0; Insurance still listed when non-zero | yes |
| FIG-1c/c13-c16 | Tracking: blank avatar, no rating or plate, labels cut | `live_tracking_screen.dart` | Driver photo and rating not rendered | yes + needs backend (photo, rating) |
| FIG-1c/driver-waiting | No free-time countdown or charge | `livetracking/widgets/driver_arrival_banner.dart` | Banner shows elapsed time only | yes + needs backend (charge rule) |
| FIG-1c/x13,x22 | Cancel in ••• menu, not on the driver card | `live_tracking_screen.dart:950-981` | Layout choice | yes |
| FIG-1c/x-01-x-04 | Change drop: no search, no fare delta | `booking_menu_actions.dart:141-180` | T9 | needs backend + yes |
| FIG-1c/c-10,c-11 | Share Tracking logs out | `_shareTracking` | T6 / SEC-07 | yes + needs backend |
| FIG-1c/o-01 | SOS has no sheet | SOS tile | Fixed in code (T7) | yes (retest) |
| FIG-1c/c17,c18 | Payment page (old design) | `customer_payment_screen.dart` | A20 | yes + needs design asset |
| FIG-1c/e05-e07 | ePOD old layout | `epod_invoice_screen.dart` | Partly fixed (E5) | yes |
| FIG-1c/e08,e09 | Rate screen old layout | `OfficeRateTripScreen` | Old frame 3:11022 | yes |
| FIG-1c/m01-m05 | Multi-stop entry and details | `add_stops_screen.dart`, fare form | M1 / M2 | yes + needs backend |
| FIG-1c/s01-s07 | Schedule as a full page (2-hour slots correct) | `schedule_pickup_screen.dart` | Design choice | yes (if wanted) |
| FIG-1c/s12,s16 | Scheduled booked screen not built | — | S2 | needs backend + yes |
| FIG-1c/y08,y09 | Cancelled by partner shows Delivered ticked | Live Tracking | FIG-20 | yes (retest) |
| FIG-1c/x27 | Cancelled tab: no who, when, reason or fee | `order_card_parts.dart` | Fields not in the trip payload | needs backend + yes |
| findings.md "Figma comparison" (Vehicle Selection 3:10098, Live Tracking 3:10302, Payment 3:10161) | Layout differs; capacity missing; progress shown as a number; three-line bill | as FIG-13, A11, A21 | as cited there | yes / needs backend |
