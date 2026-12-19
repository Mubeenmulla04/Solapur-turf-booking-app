# Dependency Matrix & Upgrade Compatibility Audit

## Backend (`backend-springboot/pom.xml`) — Verified via `mvnw versions:display-dependency-updates`
| Dependency | Current | Latest Available | Action Plan (Zero Breaking Migrations) |
|---|---:|---:|---|
| Java / Spring Boot | `21 LTS` / `3.4.0` | `4.2.0` | Retain Boot `3.4.0` (do NOT jump to Boot 4 major rewrite). |
| `org.postgresql:postgresql` | `42.7.4` | `42.7.15` | Safe patch upgrade in cleanup phase (`PH27`). |
| `io.jsonwebtoken:jjwt-*` | `0.12.6` | `0.13.0` | Safe minor upgrade if tested cleanly (`PH27`). |
| `com.razorpay:razorpay-java` | `1.4.6` | `1.4.10` | Safe patch upgrade (`PH27`). |
| `com.google.firebase:firebase-admin` | `9.2.0` | `9.12.0` | Declare explicit `com.google.auth` alongside safe minor bump. |
| `com.h2database:h2` | `2.3.232` (`runtime`) | `2.5.252` | **Fix scope to `<scope>test</scope>`** (`M01-T02`). |
| `org.flywaydb:flyway-*` | `10.20.1` | `13.14.0` | Keep Boot-managed `10.20.1` for PostgreSQL 17 stability. |

## Flutter (`solapur_turf_app/pubspec.yaml`) — Verified via `flutter pub outdated`
| Package | Current | Latest Available | Notes / Action |
|---|---:|---:|---|
| `dio` | `5.9.1` | `5.11.1` | Safe minor bump (`PH27`). |
| `razorpay_flutter` | `1.4.1` | `1.4.7` | Safe patch bump (`PH27`). |
| `geolocator` | `14.0.2` | `14.2.0` | Modernize `LocationSettings` API call (`PH24`/`PH27`). |
| `flutter_riverpod` / `go_router` / `firebase_*` / `freezed` | `2.6.1` / `14.8.1` / `3.15.2` / `2.5.8` | Major bumps (`3.5` / `18.2` / `5.3` / `4.0`) | **Hold majors** to avoid unnecessary full-app rewrites (`Section 9`). |
| `hooks_riverpod`, `flutter_hooks`, `connectivity_plus`, `lottie`, `shimmer` | Listed in `pubspec.yaml` | — | Audit references and remove unused packages cleanly (`PH27`). |
