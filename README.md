# Solapur Turf Booking App

Full-stack sports facility discovery, concurrency-safe slot booking, 100% online Razorpay test/live payments, refund/settlement accounting, and tournament management platform built with **Java 21 LTS + Spring Boot 3.4**, **PostgreSQL**, and **Flutter**.

---

## Architecture Overview

- **Backend (`backend-springboot/`):** Modular monolith organized by business domain (`auth`, `user`, `turf`, `booking`, `payment`, `refund`, `wallet`, `settlement`, `notification`, `admin`, `team`, `tournament`, `common`, `config`), Flyway schema migrations (`V1`–`V3`), PostgreSQL `btree_gist` exclusion constraints against double/overlapping bookings, server-side Razorpay order + HMAC-SHA256 webhook verification, durable refund/settlement ledgers, and `Asia/Kolkata` business timezone handling.
- **Mobile App (`solapur_turf_app/`):** Flutter application with Riverpod state management, GoRouter role guards (`/user/*`, `/owner/*`, `/admin/*`), Dio automatic single-flight refresh-token rotation, `--dart-define` API configuration, and 100% online checkout (`FULL_ONLINE` for all new bookings while preserving historical records).
- **Zero-Cost Remote Demo Environment:** Local PostgreSQL + Mailpit (`127.0.0.1:1025`/`8025`) + Spring Boot API + Cloudflare Quick Tunnel (`trycloudflare.com`) + custom Android APK build scripts.

---

## One-Command Local & Remote Demo Startup

### Windows (PowerShell)

```powershell
# Start PostgreSQL check, Mailpit, Spring Boot (dev profile + Flyway), and Cloudflare Quick Tunnel:
.\scripts\dev-start.ps1

# Build Android APK pointing at the active Cloudflare HTTPS URL:
.\scripts\build-demo-apk.ps1

# Stop tunnel, backend, and Mailpit cleanly without touching PostgreSQL volumes/data:
.\scripts\dev-stop.ps1
```

### Linux / macOS (Bash)

```bash
./scripts/dev-start.sh
./scripts/build-demo-apk.sh https://<your-tunnel>.trycloudflare.com/api
./scripts/dev-stop.sh
```

> **Note:** Configure `--dart-define=API_BASE_URL=https://.../api` at build time rather than editing source files. Never hardcode temporary `trycloudflare.com` URLs into Git.

---

## Key Business & Security Guarantees

- **100% Online Booking Payments:** New customer bookings accept online gateway checkout (`FULL_ONLINE`) only. Historical records from legacy payment methods (`CASH_AT_VENUE`, `PARTIAL_ONLINE`, ₹50 advance, `WALLET`) are preserved cleanly for viewing and reconciliation.
- **No Double Bookings:** Protected at both service lock level and PostgreSQL `excl_bookings_no_overlap` GiST index, with automatic 10-minute `PENDING` reservation expiry.
- **Zero Public Admin Tools:** PostgreSQL (`5432`) and Mailpit (`1025`/`8025`) bind strictly to `127.0.0.1`; dev/test seeding endpoints are disabled when Cloudflare Quick Tunnel is active.
- **CI Quality Gates:** Backend PostgreSQL integration suite (`./mvnw -B clean verify`), Flutter strict analyzer (`flutter analyze --no-pub --fatal-infos`), Flutter tests, Android debug APK build, and Trivy secret/vulnerability scanning in `.github/workflows/quality-checks.yml`.

---

## Documentation

- [Complete Project Audit](docs/COMPLETE_PROJECT_AUDIT.md)
- [Implementation Report](docs/IMPLEMENTATION_REPORT.md)
- [Test Report](docs/TEST_REPORT.md)
- [Security Report](docs/SECURITY_REPORT.md)
- [Performance Report](docs/PERFORMANCE_REPORT.md)
- [Local Development Guide](docs/LOCAL_DEVELOPMENT.md)
- [Cloudflare Quick Tunnel Setup](docs/CLOUDFLARE_SETUP.md)
- [Demo APK Testing Guide](docs/DEMO_TESTING.md)
- [Production Release Gates](docs/PRODUCTION_RELEASE.md)
