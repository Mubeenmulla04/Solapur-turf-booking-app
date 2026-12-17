# Production Release Gates

Do not merge `security/production-hardening` to `main` or deploy to production until every gate below is verified in your target environment.

## Pre-Production & Security Checklist

- [ ] Rotate all previously exposed credentials (`JWT_SECRET`, `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, `SPRING_MAIL_PASSWORD`, DB passwords, Firebase/Google Drive credentials) and consider Git history scrubbing (`git filter-repo`) if repository remains public.
- [ ] Configure `SPRING_PROFILES_ACTIVE=prod` with `DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `JWT_SECRET` (64+ chars), `RAZORPAY_KEY_ID` (`rzp_live_*`), `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, strict `ALLOWED_ORIGINS`, SMTP, and Firebase credentials in a secret manager.
- [ ] Provision managed HTTPS reverse proxy (TLS, forward headers), private PostgreSQL (`127.0.0.1` / VPC private subnet only), and encrypted offsite backup + persistent upload storage.
- [ ] Restore a production-representative backup dump into staging, apply Flyway migrations (`V1`–`V4`), verify row parity, and keep `DDL_AUTO=validate`.
- [ ] Run OWASP ZAP dynamic scan against isolated staging environment and review latest GitHub Actions Trivy `secret`/`misconfig`/`vuln` scan outputs.

## Dev / Verification Gates Completed on `security/production-hardening`

- [x] `.\mvnw.cmd -B clean verify` passes (`24/24` tests including real PostgreSQL concurrency, reschedule rejection, financial ledger, rate limiting, and auth/security tests).
- [x] `flutter analyze --no-pub --fatal-infos` passes with `0` issues and `flutter test --no-pub` passes `24/24` tests.
- [x] 100 concurrent slot contention test passes (`1` booked, `99` rejected) with GiST `excl_bookings_no_overlap` constraint.
- [x] Full online checkout enforced on all new bookings while preserving legacy historical records (`turf_booking_db`: `27` bookings intact).
- [x] Local backup + restore parity check passes across all 24 tables (`.\scripts\backup-restore-test.ps1 -SourceDb turf_booking_db`).
- [x] Isolated local `k6` load benchmark passes (`65.90 req/s`, `p95 = 175.91 ms`, `0.00%` unexpected errors).
- [x] Live local 3-role E2E suite passes `49` API checks with `0` HTTP `500` errors (`dev` profile + PostgreSQL 17 + Mailpit).
- [x] All 3 GitHub Actions CI jobs (`Backend Build, Flyway & PostgreSQL Tests`, `Flutter Analyze, Test & Debug APK`, `Dependency & Secret Vulnerability Scan`) pass green on `security/production-hardening` (Run `49522596952`).

## Pending Physical Device & Release Operations

- [ ] Perform full manual QA across all 3 roles (Customer Razorpay SDK test checkout, Owner slot/settlement workflow, Admin refunds/settlements) on an Android phone over external cellular network using Quick Tunnel demo APK ([DEMO_TESTING.md](DEMO_TESTING.md)).
- [ ] Approve draft Pull Request before merging to `main`.
- [ ] Configure Android release keystore signing outside Git, production `API_BASE_URL` & Firebase `google-services.json`, Play Console Data Safety / Privacy Policy / Account Deletion links, and internal test App Bundle (`flutter build appbundle`) before release.

Starting infrastructure estimate for staging validation: 2 vCPU, 4 GB RAM, private PostgreSQL, and HTTPS reverse proxy; benchmark against staging traffic before committing capacity. No paid hosting purchase is authorized by this document.
