# Repository Engineering Charter & Session Protocol (`Solapur-turf-booking-app`)

**Scope:** Strictly local development & verification (`localhost:8080`, local PostgreSQL 17, Mailpit `127.0.0.1:1025/8025`, Razorpay Test Mode `rzp_test_*`). Never perform deployment, hosting, cloud/Cloudflare setup, domain work, paid services, or live payments.

---

## 1. Authoritative Development Tracking (`docs/development/`)
- Authoritative progress tracker: [docs/development/MASTER_TASK_TRACKER.md](docs/development/MASTER_TASK_TRACKER.md)
- Live checkpoint & next task: [docs/development/CURRENT_PROGRESS.md](docs/development/CURRENT_PROGRESS.md)
- Active defect register: [docs/development/BUG_TRACKER.md](docs/development/BUG_TRACKER.md)
- Architectural decisions: [docs/development/DECISION_LOG.md](docs/development/DECISION_LOG.md)
- Test evidence: [docs/development/TEST_RESULTS.md](docs/development/TEST_RESULTS.md)

## 2. Mandatory Session Start Protocol
1. Read `AGENTS.md`.
2. Read `docs/development/CURRENT_PROGRESS.md`.
3. Read `docs/development/MASTER_TASK_TRACKER.md`.
4. Read `docs/development/BUG_TRACKER.md`.
5. Read relevant `docs/development/TEST_RESULTS.md` entries.
6. Read `docs/development/DECISION_LOG.md`.
7. Check `git status` and uncommitted changes.
8. Identify last `VERIFIED` / `COMPLETED` task.
9. Identify any `FAILED` / `BLOCKED` tasks.
10. Resume from the next dependency-ready `PENDING` / `FAILED` task without repeating completed work unnecessarily.

## 3. Task Status Vocabulary & Completion Math
Allowed statuses ONLY:
`NOT_INSPECTED`, `PENDING`, `IN_PROGRESS`, `IMPLEMENTED_UNVERIFIED`, `TESTING`, `FAILED`, `BLOCKED`, `NEEDS_REVIEW`, `VERIFIED`, `COMPLETED`, `NOT_APPLICABLE`.

- Keep **only one primary implementation task `IN_PROGRESS`** at a time.
- Prioritization: `P0` (Critical local blocker/security/financial) > `P1` (Major business logic) > `P2` (Secondary/usability) > `P3` (Cleanup).
- Never mark a task `COMPLETED` from code presence alone; every applicable DB, API, UI, integration, negative, and regression check must pass with recorded command evidence.
- **Verified Completion Formula:** `(Count of VERIFIED or COMPLETED applicable leaf tasks) / (Total applicable leaf tasks) × 100`.

## 4. Mandatory Execution Rules
- Preserve Spring Boot 3.4 / Java 21 LTS, PostgreSQL, Flyway, Flutter 3.38 / Riverpod / Dio / GoRouter stack.
- Maintain **100% online payments (`FULL_ONLINE` / `ONLINE`)** on all new customer bookings while preserving historical data (`turf_booking_db`: 27 legacy bookings).
- Never destroy existing PostgreSQL data (`turf_booking_db`); run destructive tests against `turf_test_db` or `turf_dev_db`.
- Never suppress warnings, skip/weaken tests, hide exceptions, fake test outputs, commit credentials, or push to GitHub without explicit authorization.
- Follow phases strictly (`PHASE 00` -> `PHASE 30`) and execute continuously across independent tasks until all locally verifiable work is complete or genuinely blocked.
