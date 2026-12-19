# Local Development Guide — Solapur Turf Booking App

This environment runs completely free (`₹0`) using local PostgreSQL, Mailpit for OTP/transactional email capture, local persistent filesystem uploads/backups, and optional Cloudflare Quick Tunnel for mobile device demos.

---

## 1. Prerequisites

| Tool | Required Version / Purpose | Windows / Cross-Platform |
|---|---|---|
| **JDK** | Java 21 LTS (Temurin or Oracle JDK 21) | `java -version` |
| **PostgreSQL** | PostgreSQL 16+ / 17 local service (`psql`, `pg_dump`, `pg_restore`) | Loopback `localhost:5432` |
| **Mailpit** | Local SMTP (`127.0.0.1:1025`) & Web UI (`127.0.0.1:8025`) | Winget `axllent.mailpit` or Docker `deploy/compose.dev.yaml` |
| **Flutter SDK** | Flutter 3.38+ + Android SDK (`compileSdk`, platform tools) | `flutter doctor` |
| **cloudflared** | Cloudflare Quick Tunnel binary (`trycloudflare.com`) | `winget install --id Cloudflare.cloudflared` |
| **Docker** *(optional)* | For `deploy/compose.dev.yaml` if not using native PostgreSQL | Docker Desktop / Engine |

---

## 2. Environment Configuration (`deploy/.env`)

1. Do **not** commit `deploy/.env` (already in `.gitignore`).
2. `.\scripts\dev-start.ps1` automatically copies [`deploy/.env.example`](../deploy/.env.example) to `deploy/.env` on first launch if missing.
3. Defaults in `deploy/.env`:
   - Uses local PostgreSQL database `turf_dev_db` (keeping any existing historical `turf_booking_db` untouched).
   - Uses `SPRING_PROFILES_ACTIVE=dev`, `FLYWAY_ENABLED=true`, `DDL_AUTO=validate`.
   - Uses synthetic Razorpay Test Mode placeholder/test keys (`rzp_test_*`). **Startup aborts if `rzp_live_*` is detected in dev.**
   - Uses Mailpit on `127.0.0.1:1025` with zero external email cost.

---

## 3. Starting & Stopping the Stack

### Start Everything (Backend + Mailpit + Cloudflare Quick Tunnel)

```powershell
.\scripts\dev-start.ps1
```

Options:
- `.\scripts\dev-start.ps1 -NoTunnel`: Runs local backend + Mailpit + PostgreSQL only without opening a Cloudflare Quick Tunnel.
- `.\scripts\dev-start.ps1 -Rebuild`: Forces `mvnw package` rebuild before starting the JVM.

Linux/macOS equivalent:
```bash
./scripts/dev-start.sh
```

What `dev-start` performs:
1. Verifies Java, `psql`, `mailpit`, and (when enabled) `cloudflared`.
2. Loads `deploy/.env` and blocks any accidental `rzp_live_*` credentials.
3. Starts the Windows PostgreSQL service if stopped, verifies connectivity, and creates `turf_dev_db` if absent.
4. Starts Mailpit strictly bound to `127.0.0.1:1025` and `127.0.0.1:8025`.
5. Starts `solapur-turf-backend-0.0.1-SNAPSHOT.jar` with `dev` profile, applying Flyway migrations (`V1`–`V4`) and seeding synthetic demo users/turfs via `DevDataInitializer`.
6. Polls `http://127.0.0.1:8080/api/health` and records the active JVM PID in `.local-dev/backend.pid`.
7. Launches Cloudflare Quick Tunnel (`.\scripts\tunnel-start.ps1`), writes `.local-dev/tunnel-url.txt` and `.local-dev/demo-config.json`, and displays local/remote URLs.

### Safe Shutdown

```powershell
.\scripts\dev-stop.ps1
```
Linux/macOS:
```bash
./scripts/dev-stop.sh
```
Stops the Quick Tunnel, Spring Boot JVM, and Mailpit process trees cleanly. **PostgreSQL databases and volumes are never deleted.**

---

## 4. Database Separation & Backups

- **Historical DB:** `turf_booking_db` — untouched during dev runs.
- **Dev DB:** `turf_dev_db` — seeded automatically in `dev` profile.
- **Test DB:** `turf_test_db` — used by PostgreSQL integration test profile `pgtest` (`mvnw clean verify`).
- **Verified Backup & Restore Drill:**
  ```powershell
  .\scripts\backup-restore-test.ps1 -SourceDb turf_booking_db
  ```
  Produces custom-format `pg_dump` + `.sha256` manifest under `.local-dev/backups/` and restores into an isolated temporary `turf_backup_verify_db` verifying exact table row parity before dropping the temporary verification DB.

---

## 5. Spring Profiles Isolation

| Profile | Purpose | `ddl-auto` | Demo Seeder | Public Swagger |
|---|---|---|---|---|
| `dev` | Local dev & remote Quick Tunnel demo | `validate` (Flyway) | Enabled (`app.seed-demo-data=true`) | Enabled |
| `test` | H2 Spring context sanity check (`SolapurTurfBackendApplicationTests`) | `create-drop` | Disabled | Disabled |
| `pgtest` | Real PostgreSQL integration & concurrency suite | `validate` (Flyway) | Disabled | Disabled |
| `prod` | Staging/production deployment template | `validate` (Flyway) | Disabled | Disabled |

Never run `test` seeding or `TEST_ENDPOINTS_ENABLED=true` while `CLOUDFLARE_TUNNEL_ACTIVE=true` — `EnvironmentValidator` aborts startup on that combination.
