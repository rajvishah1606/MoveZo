# Developer handover — customer app branch `feature/movezo-complete-engineering-audit`

Base: `main` @ `aa0af7c` ("First"). Not merged; for review. Built with Flutter 3.44.9 (see `local-setup-macos.md`).

## Changes (one commit each)

| Commit | Change | Tests | Device check (30 Nov, Samsung S10, Live) |
|---|---|---|---|
| docs | `architecture-overview.md`, `customer-app-audit.md` (defects with file:line + 29 Nov QA mapping), `api-inventory.md` (51 paths, 1 not in Swagger) | — | — |
| fix(startup) | Access token no longer printed at start-up; logo waits ≤ 1.2 s (was fixed 5 s) | — | D-03: no token in logcat |
| fix(booking) | `runBookingFlow`: Find Driver runs once per tap, no second load from taps between steps | — | D-08: 3 taps → 1 `choose-vehicle` |
| fix(fare) | Removed hard-coded "₹1,680 / ₹1,420 / You Save ₹260" banner | — | c03: banner gone |
| feat(auth) | `AuthTokenRefresher`: 401 → one shared `POST /auth/refresh` → resend once; only a failed refresh logs out | `api_service_refresh_test.dart` (4) | D-04: 401 → refresh 201 → Home loads |
| feat(home) | `HomeOpenSearchCard`: booking still searching shown on Home with Cancel (QA M7/X9/D4) | `home_open_search_card_test.dart`, `..._empty_test.dart` | D-11 fail before, D-13 pass after; cancelled load 183 |
| fix(scope) | `LaunchScope.valueAddedDiscounts` off: Eco Delivery, Smart Return Saver, Capacity Share hidden and never requested (owner: 4 incentives only) | fare_estimation tests | D-46 |
| fix(ux) | Place search: Google refusal → "Address search isn't working…", network → internet message; expired search shows one hint | finding_driver tests | D-45 |
| fix(vehicles) | Live codes `two_wheeler_*`, `three_wheeler_*`, `eicher_14ft` use the specs sheet; names "2 Wheeler · EV"; no numbers invented for pickup 9 ft / truck 17 ft / bicycle | `vehicle_spec_test.dart` (+2) | D-47 |
| fix(security) | `allowBackup=false` + data extraction rules: tokens not restored on reinstall | — | D-52 (not re-verified) |

`flutter analyze` on changed files: no new issues. `flutter test test/core/services test/features/home test/features/order/open_search_check_test.dart`: all pass. Full suite: the same pre-existing failures as `main` (e.g. `completed_trip_details_screen_test.dart` expects a `book_again` key that is missing).

## Verified on device but not changed

Customer Home shows the active trip after restart (D-26); no cancel after partner arrival (D-20); contact hidden after completion (D-40). Full delivery ORD-184 completed end to end with the partner app.

## Open issues for the team (not fixed here)

1. Release build signed with debug keystore (`android/app/build.gradle.kts`).
2. Google keys hard-coded and restricted to one developer's certificate → Places/Routes 403 on other builds (D-09); the raw Routes error is a debug-only overlay (D-21).
3. Tokens in plain SharedPreferences (backup now off). Decide on `flutter_secure_storage`.
6. Drop OTP only via one-time socket event (D-29) → needs backend G-3.
8. Payment screen says "Cancellation charges may apply" — confirm against the no-charge decision (D-44).
9. Final fare after completion ₹163 vs ₹159 collected (D-41, backend G-4).

Backend contracts needed: `backend-api-gaps.md`.
