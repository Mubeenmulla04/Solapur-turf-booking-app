# Local Development & Testing Setup Guide (₹0 Zero-Cost Scope)

This guide covers running and testing the **Solapur Turf Booking App** completely on your local machine using zero paid infrastructure.

---

## 1. Local Architecture & Ports

| Service | Host & Port | Purpose |
|---|---|---|
| **Spring Boot API (`dev`)** | `http://127.0.0.1:8080/api` | Modular monolith REST API (`Java 21 LTS`, Flyway `validate`) |
| **OpenAPI / Swagger UI** | `http://127.0.0.1:8080/swagger-ui/index.html` | Interactive local API explorer (`dev` profile) |
| **PostgreSQL 17** | `localhost:5432` | `turf_dev_db` (dev), `turf_test_db` (`pgtest`), `turf_booking_db` (preserved historical data) |
| **Mailpit (Local SMTP + UI)** | SMTP `127.0.0.1:1025` / Web `http://127.0.0.1:8025` | Captures password-reset OTP and booking emails with zero email cost |
| **Flutter Android Client** | Android Emulator `http://10.0.2.2:8080/api` (or LAN IP `http://<PC-IP>:8080/api`) | Connected locally without external hosting |

---

## 2. Verified Software Prerequisites

- **Java:** JDK 21 LTS (`java -version` -> verified `21.0.7`).
- **PostgreSQL:** PostgreSQL 16/17 with `psql`, `pg_dump`, `pg_restore`.
- **Mailpit:** Local `mailpit` binary (or Docker Compose via [compose.dev.yaml](file:///D:/Nexflow%20website/deploy/compose.dev.yaml)).
- **Flutter SDK:** Flutter `3.38+` + Android SDK + Android Studio Emulator (`flutter doctor`).
- **k6 (Optional Load Testing):** Local load testing directly against `127.0.0.1:8080`.

---

## 3. Starting & Stopping Locally (Windows)

```powershell
# 1. Start PostgreSQL check, Mailpit, and Spring Boot backend locally (no external tunnel):
.\scripts\dev-start.ps1 -NoTunnel

# 2. Build local Android Emulator APK pointing cleanly to host loopback 10.0.2.2:
.\scripts\build-demo-apk.ps1 -AllowLocal

# Or run directly on Android Emulator / USB phone on same Wi-Fi:
cd solapur_turf_app
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api --dart-define=RAZORPAY_KEY_ID=rzp_test_1DP5mmOlF5G5ag

# 3. Stop local backend and Mailpit without touching PostgreSQL databases:
.\scripts\dev-stop.ps1
```

---

## 4. Database Initialization & Backup Verification

- **Separate DBs:**
  - `turf_booking_db`: Preserved historical database (`5` users, `2` owners, `2` turfs, `27` bookings).
  - `turf_dev_db`: Fresh development DB auto-created by `dev-start.ps1`, migrated via Flyway `V1`–`V3`, seeded with synthetic demo accounts (`customer@solapur.com`, `owner@solapur.com`, `admin@solapur.com`).
  - `turf_test_db`: Isolated PostgreSQL integration test DB used by `@ActiveProfiles("pgtest")`.
- **Verify Local Backup & Restore:**
  ```powershell
  .\scripts\backup-restore-test.ps1 -SourceDb turf_booking_db
  ```

---

## 5. Automated Build & Verification Commands

```powershell
# Backend compile, unit + PostgreSQL concurrency/financial/security tests:
cd backend-springboot
.\mvnw.cmd -B clean verify

# Flutter static analysis, tests, and local debug APK build:
cd ..\solapur_turf_app
flutter pub get
flutter analyze --no-pub --fatal-infos
flutter test --no-pub
flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:8080/api --dart-define=RAZORPAY_KEY_ID=rzp_test_1DP5mmOlF5G5ag
```

---

## 6. Synthetic Dev Accounts (`dev` Profile Only)

| Role | Email | Password |
|---|---|---|
| **Customer (`USER`)** | `customer@solapur.com` | `Customer@1234` |
| **Turf Owner (`OWNER`)** | `owner@solapur.com` | `Owner@1234` |
| **Administrator (`ADMIN`)** | `admin@solapur.com` | `Admin@1234` |

**Razorpay Test Mode:** Use synthetic Razorpay Test keys (`rzp_test_*`). Never put `rzp_live_*` keys, real customer emails, or real payment credentials in local `.env` files.
