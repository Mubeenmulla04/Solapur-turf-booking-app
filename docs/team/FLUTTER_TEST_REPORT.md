# Flutter Build, Static Analysis & Test Report (Local Environment)

**SDK Environment Verified:** Flutter `3.38.7` · Dart `3.10.7` (`D:\Nexflow website\solapur_turf_app`)

---

## 1. Local Command Execution Results

| Check | Exact Command | Outcome | Observed Metrics / Notes |
|---|---|---|---|
| **Static Analysis** | `flutter analyze --no-pub --fatal-infos` | **PASSED (`exit 0`)** | **`No issues found!`** (`112.7s` in latest audit run). |
| **Unit, Widget & Workflow Tests** | `flutter test --no-pub` | **PASSED (`exit 0`)** | **`17/17 All tests passed!`** (against mocked `HttpClientAdapter` stubs). |
| **Local Debug APK Build** | `flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:8080/api --dart-define=RAZORPAY_KEY_ID=rzp_test_1DP5mmOlF5G5ag --dart-define=ENABLE_LOGGING=true` | **PASSED (`exit 0`)** | Built `solapur_turf_app/build/app/outputs/flutter-apk/app-debug.apk` in `435.1s` (`186,329,061` bytes / `177.7 MB`, SHA-256 `A068927DF9DCE2BC77BC10D9AD2E0F2CA1681474253B9BF0AA7078D373145219`). |
| **Android Emulator / Device `integration_test`** | `flutter emulators`, `adb devices` | **BLOCKED Locally** | `No emulators available` and `adb: NOT_FOUND`. `integration_test/app_flow_test.dart` compiles cleanly (`flutter analyze`) and shares its assertions via `test/multi_role_workflow_test.dart`, but interactive AVD/handset run is pending device setup. |

---

## 2. Suite Inventory (`17/17` Passing Tests)

1. **`test/widget_test.dart` (9 tests):** `AppFormatters` time-to-minute conversion, slot adjacency/gap checks, whole/fractional durations, booking status formatting.
2. **`test/hardening_test.dart` (7 tests):**
   - `AppConstants.normalizeApiBaseUrl` (`trycloudflare.com` & host normalization to `/api`).
   - `BookingStatus` & `PaymentMethod` parsing (`EXPIRED` + historical `CASH`/`PARTIAL_ONLINE_CASH`/`WALLET`).
   - `CacheInterceptor` caching `/turfs` while bypassing `/slots` and `/bookings`.
   - `UnauthorizedInterceptor` clearing tokens & calling `onUnauthorized` when refresh unavailable.
   - `ErrorInterceptor` mapping `connectionError` and `connectionTimeout` -> `NetworkException`.
   - `UserRefundsScreen` rendering mock refunds + `gatewayRefundId`.
   - `OwnerSlotsScreen` rendering owner turfs dropdown + slot grid.
3. **`test/multi_role_workflow_test.dart` (1 multi-step test):** `LoginScreen` -> `UserRefundsScreen` -> `OwnerSlotsScreen` -> `AdminRefundsScreen` (refund + payment exceptions tabs) using `MockWorkflowBackendAdapter`.

---

## 3. Verified Code & Manifest Risks Identified by Audit

- **Release Manifest Network Blocker (`main/AndroidManifest.xml`):** `android.permission.INTERNET` and `POST_NOTIFICATIONS` are omitted from `main/AndroidManifest.xml` (present only in `debug/` and `profile/`), breaking network connectivity in release APKs (`BUG-003`).
- **Contract / Runtime Gaps Untested in `flutter test` Today:**
  - `CreateTournamentScreen` missing leading `/` (`'tournaments'`) + payload mismatch (`BUG-009`).
  - `TeamRemoteDatasource` inverted `ApiResponse` unwrap on `GET/POST /teams*` (`BUG-008`).
  - `TournamentDetailScreen` wrong `/tournaments/register` URL & stub `TEAMS` tab (`BUG-009`).
  - `UserWalletScreen` hardcoded `500` + missing `['data']` unwrap (`BUG-011`).
  - `OwnerSettlementScreen` (`COMPLETED`) vs Admin (`PROCESSED`) status check (`BUG-013`).
  - `SettlementReportScreen` & `CreateTournamentScreen` `on AppException` catch vs `DioException` (`BUG-013`).
  - Missing Booking Reschedule UI (`BUG-012`), stale `_pendingBookingId` on slot toggle (`BUG-012`), `7` undisposed dialog controllers & `12+` unguarded async `ref.invalidate` calls (`BUG-023`).
- **Unverified End-to-End Interactive Features:** Physical Android device gesture flows and live Razorpay SDK checkout modal remain unverified until `M22-T04` runs on an AVD or USB handset.
