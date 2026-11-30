# Movezo Customer App: Architecture Overview

Branch `feature/movezo-complete-engineering-audit`, commit `aa0af7c` (30 Nov 2026). Static reading only: the app was not built or run, and no API calls were made. Every statement below was checked against the code; file:line references point to this commit.

Size: 242 Dart files, about 58,000 lines under `lib/`, and 146 `*_test.dart` files under `test/`.

> **`docs/PROJECT_REFERENCE.md` is out of date in several places.** Its header says "about 13,100 lines across 78 files" (reviewed 2026-08-06). §1 and the §2 provider table call orders "mock memory", but `OrdersProvider` uses `GET /trips/active` and `/trips/history` (`orders_provider.dart:680-719`). §4 says Login posts `{phone, fcmToken: ""}`, but the code sends only `phone` (`login_provider.dart:55`). The provider table also leaves out `SupportTicketProvider` and `RecentAddressProvider`, which `main.dart:104,108` registers.

---

## 1. Entry point (`lib/main.dart`)

1. `main()` (`main.dart:70-121`):
   - locks the app to portrait (`:73`);
   - initialises `EasyLocalization` (`:74`) and Firebase push (`:75`, `initializeFirebasePush`);
   - re-registers the FCM token without waiting for it (`:78`);
   - picks the start locale from the device: `en`, `hi` or `gu`, else English (`:80-84`).
2. Widget tree: `EasyLocalization` → `SessionScope` (`core/widgets/session_scope.dart`) → `MultiProvider` (19 global `ChangeNotifierProvider`s, `:95-115`) → `MyApp`.
3. `MyApp` (`:123-175`) builds a `MaterialApp`:
   - one light theme, `buildMovezoTheme()`, used for both `theme` and `darkTheme`;
   - a builder chain `LocaleRefresh` → `AppTextScaleLock` (blocks system font scaling) → `AppSystemSafeArea` → `ConnectivityBanner`;
   - `initialRoute: '/'`. After logout or session expiry, `startAtLogin` replaces the initial routes with Login only (`:163-170`).
4. Startup routing is in `StartingScreen` (`features/starting/screen/starting_screen.dart:27-48`):
   - it always waits 5 s (`:29`), then reads the access token;
   - with a token it opens `DashboardScreen`, without one it opens `SplashScreen`, the onboarding;
   - it does not check whether the token is still valid, and it does not look for an active booking;
   - **it prints the access token with `print()`** (`:34`). See audit SEC-02.
   - `AppPreferences.onboardingKey` exists but nothing reads it, so onboarding shows again after every logout.

## 2. Navigation and routing

- Named routes are in `lib/routes/app_pages.dart:25-43` and `app_routes.dart`: `/`, `/splash`, `/login`, `/signup`, `/otp`, `/dashboard`, `/orders`, `/language`, `/live-tracking`, `/epod-invoice`, `/rate-trip`, `/pickup-location-save`, `/drop-location-save`, `/office-shifting`, `/home-shifting`, `/notifications`.
- `AppNavigator` (`lib/routes/app_navigator.dart`) wraps all push calls. The global `navigatorKey` lets non-widget code (session expiry, notification taps) navigate. No feature file calls `Navigator.push*` directly. A few still call `Navigator.pop` or `maybePop`, for example `finding_driver_screen.dart:282`.
- Most of the booking flow uses typed `MaterialPageRoute`s through `AppNavigator.pushRoute`, not named routes. Main chain:
  - `DashboardScreen` with 4 tabs in an `IndexedStack` (`dashboard_screen.dart:95-98`): Home, Orders, Support, Profile;
  - Home → `RouteSelectorCard` → `PlaceSearchScreen` → pickup and drop detail screens → `FareEstimationScreen` ("Add More Details") → `VehicleSelectionScreen`;
  - then either `FindingDriverScreen` → `LiveTrackingScreen` → `CustomerPaymentScreen` → `EpodInvoiceScreen` → Rate Trip;
  - or `FlexStatusScreen` for a Flex 15 booking.
- Home Shifting and Office Shifting have full flows (`features/home_shifting`, `features/office_shifting`), but their Home tiles are marked `soon: true` and open `ComingSoonScreen` (`home/widgets/services_grid_matrix.dart:72-98`). The named routes `/home-shifting` and `/office-shifting` are still registered.
- Notification taps always open My Notifications, never the trip itself (`core/services/push/notification_tap_router.dart:47-66`).

## 3. State management (provider)

`provider` with `ChangeNotifier`. There is no repository or service-locator layer.

**Global providers** (`main.dart:96-114`):

| Area | Providers |
|---|---|
| Sign-in | `LoginProvider`, `RegistrationProvider`, `OtpProvider` |
| Navigation and Home | `DashboardProvider`, `HomeProvider`, `VehicleBannerProvider` |
| Orders and support | `OrdersProvider`, `SupportTicketProvider` |
| Account | `ProfileProvider`, `LanguageProvider`, `AddressProvider`, `RecentAddressProvider` |
| Booking | `DropLocationProvider`, `FareEstimationProvider`, `VehicleSelectionProvider`, `FindingDriverProvider` |
| Other | `HomeShiftingProvider`, `OfficeShiftingProvider`, `ConnectivityProvider` |

**Screen-local providers** (these replace the global instance below them):

- `SplashScreen`, `DropLocationScreen`, `VehicleSelectionScreen` (`vehicle_selection_screen.dart:65`, so the global `VehicleSelectionProvider` is never used by that screen), `NotificationsScreen` and `FlexStatusScreen`.
- `FlexBookingProvider` is created and disposed inside `runFlexBooking` (`flex15/flex_booking_flow.dart:28,135`).

**`FindingDriverProvider`** (`finding_driver/provider/finding_driver_provider.dart`, 1,884 lines) is the centre of the live booking. It owns:

- both Socket.IO connections;
- booking, load and trip state, plus the status-to-stage mapping;
- cancel, change drop, Get Another Driver, SOS and trip chat;
- ETA and driver position.

Its state lives only in memory. It is lost on app restart and reset on logout by `SessionScope`.

## 4. API layer

- **Endpoints.** All are in `lib/core/constants/api_endpoints.dart`:
  - REST base `https://api.movezo.in/api/v2` (`:5`);
  - socket host `https://api.movezo.in` (`:6`);
  - S3 image base (`:3-4`);
  - one v3 call, `GET /api/v3/legal-documents/{slug}` (`:54-55`);
  - the public web page `cancellationPolicyPage` (`:58-59`);
  - commented-out ngrok URLs remain at `:8-9`.
- **`ApiService`** (`lib/core/services/api_service.dart`). This is the only `package:http` client for the Movezo API.
  - Methods: `get`, `getBytes`, `post`, `multipartPost`, `multipartPatch`, `patch`, `delete`. There is no PUT.
  - 30 s timeout. Timeouts and `ClientException` are mapped to `NetworkException`.
  - Errors come back as `ApiException(statusCode, message, errorCode)`.
  - `_apiMessage` picks the server message (`:107-127`). The English fallbacks are hard-coded (`:92-105`).
  - Each provider or service creates its own `ApiService()`; there is no shared instance.
- **Other HTTP clients** (third-party only):
  - `core/services/google_places_service.dart` uses `package:http` against Google Places.
  - `core/services/google_routes_service.dart:27` creates its own `http.Client`.
- **Screens and widgets that call the API directly instead of going through a provider or service:**

| File:line | Call |
|---|---|
| `features/order/screens/trip_invoice_screen.dart:154` | `ApiService().getBytes(link, requiresAuth: true)`, the invoice PDF download |
| `features/order/rebook/rebook_flow.dart:30-58` | creates `ApiService()`, `GET /trips/{id}` and `GET /loads/{id}` (UI flow helper) |
| `features/order/rebook/open_search_check.dart:16-21` | creates `ApiService()`, `GET /loads/{id}` for up to 3 remembered loads (called from the Vehicle Selection button handler) |
| `features/home/screens/add_stops_screen.dart:127`, `vehicle selection/screens/vehicle_selection_screen.dart:507`, `home_shifting/screens/home_shifting_flow_screens.dart:1826` | create `GoogleRoutesService()` inside the screen |
| `services/screens/place_search_screen.dart:41` | owns a `GooglePlacesService` |
| `finding_driver/screens/finding_driver_screen.dart:349`, `livetracking/screens/live_tracking_screen.dart:144` | create a `GoogleRoutesService` (injectable) |

- **Business logic in widgets.** The Find Driver button in `vehicle_selection_screen.dart:189-332` runs, in this order: the open-search check, the pickup-mode choice, the Flex branch, socket connect, choose-vehicle and `BookingMemory`. The Home and Office shifting screens call sockets and providers from their button handlers (`home_shifting_flow_screens.dart:1626-1634, 1753-1766`).

## 5. Authentication

- **OTP login.**
  - Login posts `{phone: "+91…"}` to `POST /auth/otp/request?language=xx` (`login/provider/login_provider.dart:55-61`).
  - `OtpScreen` takes a 5-digit code (`otp/provider/otp_provider.dart:31`) and posts `{otp, phone}` to `POST /auth/otp/verify` (`:152-157`).
  - Resend: `POST /auth/otp/resend`, at most 5 per hour, counted on the client only (`:74-81`).
  - Registration: `POST /auth/register`, then the same OTP screen.
- **Token storage.**
  - `accessToken` and `refreshToken` go into **plain `SharedPreferences`** (`core/services/shared_preferences.dart:54-76, 101-112`), as does the user JSON (`:82-95`).
  - `flutter_secure_storage` is not a dependency (`pubspec.yaml`).
  - The Android manifest does not set `android:allowBackup` (`AndroidManifest.xml:8-11`), so the platform default applies.
- **Refresh token.** It is stored but never used.
  - The only read of a token for requests is `getAccessToken()`. In `_getHeaders` the access token is held in a variable named `refreshToken` (`api_service.dart:27-38`).
  - No refresh endpoint is called anywhere.
  - `AppPreferences.isLoggedIn()` checks the refresh token (`shared_preferences.dart:183-186`), but nothing calls it.
- **401 handling.**
  - Any 401 on a request with `requiresAuth: true` (or an explicit `token`) calls `AuthSessionManager.handleUnauthorized()` (`api_service.dart:64-66`).
  - That clears the session, removes the FCM token, shows a "Session expired" dialog and resets the whole provider tree to Login (`core/services/auth_session_manager.dart:16-48`).
  - A socket error containing "UNAUTHORIZED" does the same (`finding_driver_provider.dart:1341-1343`).
  - There is no retry or refresh first, so **one 401 from any endpoint signs the customer out**.
- **Logout.** `ProfileProvider.logout` (`profile/provider/profile_provider.dart:452-470`):
  1. calls `POST /auth/logout`;
  2. clears **all** SharedPreferences, including the language choice and the push installation id;
  3. deletes the FCM token;
  4. ends the `SessionScope`.

## 6. Socket.IO (`socket_io_client ^3.1.2`)

All socket code is in `FindingDriverProvider`.

- **`/customer` namespace** (`:553-651`):
  - websocket transport, reconnection on;
  - the token is sent both as `Authorization: Bearer` and in `auth.token`;
  - `connect()` resolves only when the server emits `connected` (10 s timeout, `:644-651`).
  - Events handled: `booking:status`, `driver:assigned`, `trip:status`, `trip:location`, `delivery:otp`, `payment.collected`, the `home-shifting:*` and `shifting:*` events, `pod:uploaded`, `payment:status` and `chat:*`.
  - `onAny` forwards every event to `StatusNotifier`, which raises a local notification.
- **`/realtime` namespace** (`:657-695`):
  - events `trip:location`, `eta:update`, `trip:status`, `delivery:otp`, `payment.collected`;
  - on (re)connect it calls `onRealtimeReconnected`, and Live Tracking then re-polls the REST snapshot.
- **When it connects.** Only from booking flows: the Vehicle Selection button (`vehicle_selection_screen.dart:269`), the Flex flow, the shifting screens, `LiveTrackingScreen._initializeTracking` (`live_tracking_screen.dart:472-489`) and trip chat. It does **not** connect at app start or on Home.
- **Polling fallback.** Live Tracking polls `GET /tracking/{tripId}` every 10 s and `GET /trips/{tripId}` on every third poll (`live_tracking_screen.dart:491-526`). Shifting bookings also poll `GET /shifting/bookings/{id}` every 5 s.

## 7. Push notifications

- **Setup.** `firebase_core` and `firebase_messaging`, plus `flutter_local_notifications` for foreground and data-only messages.
  - `initializeFirebasePush` runs on Android and iOS only (`core/services/push/firebase_push.dart:81-107`). A background handler is registered (`:56-75`).
  - Android config: `android/app/google-services.json`, project `movezo-57100`, package `com.movezo.app`.
  - iOS config: `ios/Runner/GoogleService-Info.plist`. iOS also has a Live Activity extension, `com.movezo.app.LiveActivity`, deployment target 16.2.
- **Registration.** `PushRegistrationService` posts `{token, platform, appVersion: '1.0.0', deviceId}` to `POST /config/devices`. It runs after OTP verify and on every start (`push_registration_service.dart:69-127`). `appVersion` is a hard-coded constant (`:56`).
- **Permission.** `NotificationPermissionService`, via `permission_handler`, asks on the first Home frame (`home/screens/home_screen.dart:50-54`).
- **Taps** open My Notifications (§2).

## 8. Location

- Uses `geolocator` (through `core/services/current_location_service.dart`), `geocoding`, `google_maps_flutter`, Google Places for search and Google Routes for road polylines.
- Permissions:
  - Android: `ACCESS_FINE_LOCATION` and `ACCESS_COARSE_LOCATION` (`AndroidManifest.xml:4-5`); no background location.
  - iOS: When-In-Use and Always usage strings (`ios/Runner/Info.plist:53-63`). The only background mode is `remote-notification`.
- `HomeProvider.getCurrentLocation` runs on Home after the notification prompt. It retries when the app resumes (`home_screen.dart:81-87`).

## 9. Local persistence

- **SharedPreferences only.** `sqflite` and `path` are declared in `pubspec.yaml`, but no file under `lib/` imports `sqflite`.
- Keys:

| Key | Where | Holds |
|---|---|---|
| `access_token`, `refresh_token`, `user_data` | `shared_preferences.dart:14-17` | session |
| `onboarding_seen`, `language_selected` | `shared_preferences.dart:11-12` | never read |
| `pickup_mode_default` | `shared_preferences.dart:18` | Instant / Flex choice |
| `push_notifications_enabled` | `shared_preferences.dart:19` | push switch |
| `recent_bookings` | `shared_preferences.dart:20` | up to 20 bookings for Book Again, **with sender and receiver names and phone numbers** (`order/rebook/booking_memory.dart:33-45`) |
| `vehicle_image_urls` | `core/services/vehicle_image_cache.dart:15` | image URL cache |
| `locale` | `core/services/push/push_texts.dart:20` | push text locale |
| `push_installation_id` | `push_registration_service.dart:58` | device id |

## 10. Localization

- `easy_localization` with JSON files in `assets/translations/` (`en.json`, `hi.json`, `gu.json`), 1,205 keys each. The three files have the same key set.
- 58 longer strings in `hi.json` are identical to English, mostly the `office_*` keys, so they are probably untranslated.
- Every `'key'.tr()` literal in `lib/` exists in `en.json`.
- Hard-coded English user-facing text remains in several places (audit ERR-04). Examples:
  - `ApiService` fallbacks;
  - `FindingDriverProvider.statusLabel` (`:299-317`);
  - Find Driver labels (`vehicle_selection_screen.dart:186-187`);
  - socket error strings;
  - the OTP validation message (`otp_provider.dart:60-62`);
  - pickup form labels (`pickup_location/screens/pickup_location_save.dart:751,762`);
  - large parts of the shifting screens.

## 11. Theme and design tokens

- **Theme.** `buildMovezoTheme()` (`main.dart:48-68`): light only, font family Satoshi, and `ColorScheme.fromSeed(Colors.blue)`. Android `values-night` styles and iOS `UIUserInterfaceStyle = Light` force light mode.
- **Colours.** `lib/core/constants/color_constant.dart`, for example `colorPrimary #1E40AF`, `colorsecondary #0B39FB` and `colorbackground #F9F9F9`.
  - They are mutable top-level `Color` variables, not `const`.
  - 730 inline `Color(0x…)` literals in `lib/` bypass these tokens.
- **Type.** `lib/core/constants/common_font.dart` sets 11 px regular, 13 px bold and a headline threshold of 15. The Satoshi family is declared in `pubspec.yaml`. Helvetica TTFs are used for the invoice PDF.
- **Layout.** `lib/core/constants/layout_constants.dart` has `pageHorizontalPadding = 25`.
- **Shared widgets.** `lib/core/widgets/`: buttons, text fields, bottom sheet, confirm dialog, dashed line and border, route timeline, legal consent, connectivity banner, and others.

## 12. Assets

```
assets/
  fonts/                  Helvetica(.ttf, -Bold.ttf) for the PDF
    satoshi/              10 Satoshi OTFs
  images/                 86 files (about 19 MB in total)
    home_shifting/
    office_shifting/
    vehicles/
  translations/           en.json, hi.json, gu.json
  help_supportBanner.png  (loose file at the assets root)
```

`pubspec.yaml` declares `assets/`, the image subfolders, the translations and the two Helvetica fonts.

## 13. Android configuration (`android/app/build.gradle.kts`, `AndroidManifest.xml`)

- **IDs.** `applicationId` and `namespace` are `com.movezo.app` (`build.gradle.kts:11,28`).
- **SDK levels.** `minSdk = flutter.minSdkVersion` and `targetSdk = flutter.targetSdkVersion` (`:31-32`); both follow the Flutter SDK defaults, with no explicit values. `compileSdk = flutter.compileSdkVersion`. Java and Kotlin target 17, with core library desugaring on.
- **Version.** `versionCode` and `versionName` come from `pubspec.yaml` `version: 1.0.0+1` and have never been increased.
- **Signing.** **The release build is signed with the debug keys:** `signingConfig = signingConfigs.getByName("debug")` (`build.gradle.kts:38-42`, with the Flutter template TODO still in place). There is no `key.properties` and no release keystore config.
- **Permissions** (main manifest, `:3-6`): `INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`. There is no `CAMERA` permission; `image_picker` is used for photos.
- **Manifest metadata.** Firebase default notification icon, colour and channel `movezo_updates`.
  - **The Google Maps API key is hard-coded** in `com.google.android.geo.API_KEY` (`:25-27`).
  - `MainActivity` is portrait-only (`:33`).
  - Package queries: `DIAL` (tel) and `PROCESS_TEXT`.
  - `allowBackup`, `usesCleartextTraffic` and `networkSecurityConfig` are not set.
- **iOS** (for completeness): bundle `com.movezo.app`, Runner deployment target 15.6. The Google Maps key is passed in code (`ios/Runner/AppDelegate.swift:12`). The RunnerTests target still uses the old bundle id `com.app.movezo.movezo.RunnerTests`.
