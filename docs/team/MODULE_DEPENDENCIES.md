# Module Dependencies & Parallel Development Architecture

```mermaid
flowchart LR
    M01["M01 Core & Exception Handling"] --> M02["M02 Auth & Security"]
    M01 --> M16["M16 PostgreSQL & Flyway V4"]
    M16 --> M04["M04 Turf Listing & Admin Verify"]
    M16 --> M05["M05 Slots & Pricing DTOs"]
    M16 --> M08["M08 Refunds Query Fix"]
    M02 --> M03["M03 User Profile & Meta"]
    M02 --> M19["M19 RateLimit & Validator"]
    M02 --> M26["M26 Owner KYC & Subscription"]
    M04 --> M05
    M05 --> M06["M06 Booking Engine & Reschedule"]
    M06 --> M07["M07 Razorpay & Order Types"]
    M07 --> M08
    M08 --> M09["M09 Wallet Closed Loop"]
    M07 --> M13["M13 Settlements & Status Align"]
    M08 --> M13
    M01 --> M24["M24 Reviews & File Storage"]
    M01 --> M25["M25 Audit Logs, Settings & Backups"]
    M03 --> M14["M14 Teams & Tournaments"]
    M07 --> M14
    M02 --> M15["M15 FCM & Email/Notifications"]
    M04 --> M10["M10 Customer Flutter App"]
    M06 --> M10
    M08 --> M10
    M09 --> M10
    M24 --> M10
    M05 --> M11["M11 Owner Dashboard"]
    M13 --> M11
    M26 --> M11
    M08 --> M12["M12 Admin Dashboard"]
    M13 --> M12
    M25 --> M12
    M10 --> M18["M18 Flutter Lifecycle & UI Polish"]
    M11 --> M18
    M12 --> M18
    M17["M17 API Contract Alignment"] --> M10
    M17 --> M11
    M17 --> M12
    M20["M20 Cleanup & Deps"] --> M21["M21 Local Setup & Android Manifest"]
    M18 --> M22["M22 Automated & E2E Testing"]
    M21 --> M22
    M14 --> M22
    M15 --> M22
    M19 --> M22
    M22 --> M23["M23 Final Local Project Verification"]
```

---

## Parallel Team Waves (Zero Merge Conflicts)

| Wave | Team Tracks Working in Parallel | File-Ownership Isolation Rule | Blocking Prerequisites |
|---|---|---|---|
| **Wave 1 — Core Foundations** | **Track A:** Architect (`M01`, `M19`)<br>**Track B:** PG Engineer (`M16`)<br>**Track C:** DevOps/Mobile Config (`M20`, `M21`) | `common/` & `config/` vs `db/migration/` & `database/` vs `scripts/`, `android/`, `pubspec.yaml`, root docs | None — starts immediately |
| **Wave 2 — Backend Domain Repairs** | **Track A:** Security Backend (`M02`, `M26`)<br>**Track B:** Booking/Turf/Pay Backend (`M04`, `M05`, `M06`, `M07`)<br>**Track C:** Financial Backend (`M08`, `M09`, `M13`, `M25`)<br>**Track D:** Social/Notify Backend (`M14` BE, `M15` BE, `M24`) | Strict domain package boundary (`auth/` vs `turf/`/`booking/`/`payment/` vs `refund/`/`wallet/`/`settlement/`/`admin/` vs `team/`/`tournament/`/`notification/`) | Wave 1 (`M01`, `M16`) merged first |
| **Wave 3 — Flutter Client Alignment** | **Track E:** Customer Flutter (`M03`, `M10`, `M18`)<br>**Track F:** Owner Flutter (`M11`, `M26` FE)<br>**Track G:** Admin Flutter (`M12`, `M25` FE)<br>**Track H:** Teams/Tournaments/Notifications Flutter (`M14` FE, `M15` FE) | Strict feature folder isolation under `solapur_turf_app/lib/features/*` (`core/network/` locked by `M17` API contract sign-off first) | Wave 2 API contracts (`M17`) frozen |
| **Wave 4 — Hardening QA & Sign-Off** | **Track I:** Backend PG QA (`M22-T01/T02`)<br>**Track J:** Flutter & Android Emulator QA (`M22-T03/T04`)<br>**Track K:** Local Perf & Release Check (`M23`) | Exclusive test files (`src/test/java/**`, `solapur_turf_app/test/**`, `tests/load/**`) | Wave 3 merged & green |
