# Code Quality, Cleanup & Architecture Audit

## Static Check Baseline (`2026-12-16`)
- `flutter analyze --no-pub --fatal-infos`: `No issues found!` (`112.7s`).
- Backend `mvn compile` compiles cleanly (`192` main + `6` test files), but leaves unused imports, `@Deprecated` method, and H2 test warning (`open-in-view`).

## Tracked Code Quality, Duplication & Dead Code Findings
- **Android Manifest Blocker (`BUG-003`):** `solapur_turf_app/android/app/src/main/AndroidManifest.xml` lacks `INTERNET` & `POST_NOTIFICATIONS`; `build.gradle.kts` signs release with debug keys (`targetSdk 34`).
- **Dockerfile Bug (`BUG-018`):** `backend-springboot/Dockerfile` specifies JDK 17 vs Java 21 LTS in `pom.xml`.
- **Exception Handling Gaps (`BUG-014`):** Missing `IllegalArgumentException` & `PropertyReferenceException` handlers in `GlobalExceptionHandler`; `SettlementReportScreen` & `CreateTournamentScreen` catch `on AppException` instead of `DioException`.
- **Flutter Lifecycle Leaks (`BUG-023`):** `7` undisposed dialog/sheet `TextEditingController`s; `12+` post-`await` `ref.invalidate` calls before `mounted`; `build()`-time `SystemChrome` calls across `12+` screens; `_cancelling` never set `true` in `BookingHistoryScreen`; `.substring(0, 8)` short-ID crash; `main.dart` failing `dotenv.load('.env')`.
- **Stub / Mock Controls:** `UserSessionsScreen` mock devices, `UserHomeScreen`/`TurfBrowseScreen` mock notifications, `TeamDetailScreen` 3 dead buttons + fake copy, `OwnerProfileScreen` 6 dead links, `OwnerBookingsScreen` filter snackbar, `AdminBookingsScreen` search no-op, `AdminTournamentsScreen` gear no-op, `TournamentDetailScreen` `"coming soon"`, inverted favorite SnackBar in `TurfDetailScreen`.
- **Duplicate / Unused Code & Files:** Obsolete scripts (`start-webhook-test.ps1`, `setup-monitoring.sh`, `validate-env.sh`, `run_backend.ps1`), drifted `database/schema.sql` + `performance_indexes.sql`, stale root security docs (`SECURITY_AUDIT_*`, `backend-springboot/SECURITY.md`), duplicated change-password endpoints, duplicate `/admin/audit-log`, 4 unused Flutter core files, 6 dead GoRouter routes bypassed via `Navigator.push`, unused `turf-logo.png` (1.9 MB — verify refs before removal!), 10 unused Java imports, and deprecated `EncryptedSharedPreferences` / `Geolocator.getCurrentPosition()`.
