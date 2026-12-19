# Module & File Inventory (Phase 00 Verified)

**Repository Tracked Totals (`git ls-files`):** **487 files**
- Backend handwritten Java (`src/main/java`): **192 files**
- Backend test Java (`src/test/java`): **6 files**
- Flutter handwritten Dart (`lib/` excluding codegen): **114 files**
- Flutter generated Dart (`*.freezed.dart`, `*.g.dart`): **30 files**
- Flutter tests (`test/` + `integration_test/`): **4 files**
- Flyway SQL migrations (`src/main/resources/db/migration/`): **3 files** (`V1`, `V2`, `V3`)
- `solapur_turf_app/assets/`: `5` image files (`app-logo.jpeg`, `app-logo1.jpeg`, `splash-logo.jpeg`, `splash-logo1.jpeg`, `turf-logo.png`) + `2` `.gitkeep` placeholders. Local `backend-springboot/uploads/` has `0` files.
- `TODO`/`FIXME` count in handwritten source: **0**.

## Application Modules Mapping (`M01`–`M26`)
- `M01` Architecture & Build Config (`common/`, `config/`, `pom.xml`, `main.dart`, `app_constants.dart`)
- `M02` Auth & Session Security (`auth/`)
- `M03` User Profile & Preferences (`user/`, `features/profile/`)
- `M04` Turf Management & Discovery (`turf/Turf*`, `features/turf/`)
- `M05` Slot Availability & Dynamic Pricing (`turf/Slot*`, `turf/Availability*`, `turf/Pricing*`, `owner_slots_screen.dart`, `owner_dynamic_pricing_screen.dart`)
- `M06` Booking Engine & Concurrency (`booking/`, `features/booking/`)
- `M07` Razorpay Payments & Webhooks (`payment/`)
- `M08` Cancellations & Refunds (`refund/`, `user_refunds_screen.dart`, `admin_refunds_screen.dart`)
- `M09` Wallet & Transactions (`wallet/`, `user_wallet_screen.dart`, `wallet_provider.dart`)
- `M10` Customer App Experience (`features/user/`, `booking_history_screen.dart`, `turf_detail_screen.dart`, `user_sessions_screen.dart`)
- `M11` Owner Management & Dashboard (`features/owner/`, `OwnerController`, `OwnerService`)
- `M12` Admin Dashboard (`features/admin/`, `admin/AdminController`)
- `M13` Settlements & Commission (`settlement/`, `owner_settlement_screen.dart`, `settlement_report_screen.dart`)
- `M14` Teams & Tournaments (`team/`, `tournament/`, `features/teams/`, `features/tournaments/`)
- `M15` Notifications & Email (`notification/`, `notification_service.dart`, `notifications` table)
- `M16` PostgreSQL & Flyway Migrations (`db/migration/`, `database/`, Repository fetch plans)
- `M17` API Contracts & Consistency (Controller response wrappers, pagination, sort validation)
- `M18` UI/UX Lifecycle & Device Compatibility (Controller disposal, `mounted` checks, `AnnotatedRegion`, themes, layout checks)
- `M19` Security Review & Access Control (`RateLimitingFilter`, `EnvironmentValidator`, `SecurityConfig`, PII masking)
- `M20` Code Cleanup & Dependency Optimization (`scripts/` legacy removal, dead files/deps, safe library patches)
- `M21` Local Environment & Android Manifest (`scripts/`, `deploy/`, `Dockerfile`, `android/app/src/main/AndroidManifest.xml`, `build.gradle.kts`)
- `M22` Automated, Manual & E2E QA (`src/test/`, `solapur_turf_app/test/`, `integration_test/`)
- `M23` Regression, Local Performance (`k6`) & Final Acceptance (`tests/load/solapur-turf-load.js`)
- `M24` Reviews & File Management (`ReviewService`, `FileStorageService`, `FileController`, `features/reviews/`)
- `M25` Audit Logs, Settings & Local Backups (`AuditLogService`, `PlatformSettings`, `DatabaseBackupService`, `backup-restore-test.ps1`)
- `M26` Owner Subscription & KYC Onboarding (`OwnerController`, `OwnerService`, `AuthResponseModel`)
