# Functional & Non-Functional Requirements Baseline

## Core Business Rules
1. **100% Online Booking Checkout:** All new customer bookings must use `FULL_ONLINE` (`ONLINE`). Legacy `CASH`, `PARTIAL_ONLINE_CASH`, `CASH_ON_BOOKING`, and `WALLET` booking attempts on new bookings are rejected (`400 Bad Request`).
2. **Historical Data Preservation:** Historical `turf_booking_db` records (`5` users, `2` owners, `2` turfs, `27` bookings including `22` `CASH_ON_BOOKING` confirmed, `2` `PARTIAL_ONLINE_CASH` cancelled, `2` `CASH_ON_BOOKING` cancelled, `1` `FULL_ONLINE` cancelled) must remain intact and queryable.
3. **Strict Double & Overlap Booking Prevention:** Enforced by pessimistic turf locking + PostgreSQL `btree_gist` `excl_bookings_no_overlap` + owner maintenance/blocked slot verification.
4. **Reservation Expiry:** Unpaid `PENDING` reservations hold for `10` minutes (`booking.reservation.expiry-minutes=10`) and expire automatically to `EXPIRED`.
5. **Business Timezone:** `Asia/Kolkata` across dates, slot windows, expiries, cancellation tiers, and settlements.
6. **Verified Financials:** Server-calculated quotes, Razorpay Test Mode order verification & HMAC webhook verification, late-payment capture exception recording, captured-cap refund enforcement (`>=48h: 100%`, `24-48h: 50%`, `2-24h: 25%`, `<2h: 0%`, configurable min hours, 100% on owner cancellation), wallet ledger parity (`creditTopUp`, `creditRefund`, `debitFunds`), and unique `settlement_items` preventing double payouts (`gross - refunds - commission - gatewayFee`).
7. **Complete Role Workflows Locally:** Customer, Owner, and Admin workflows, plus Teams, Tournaments, Reviews, and Notifications must work end-to-end on `localhost` + local PostgreSQL + Mailpit without static mocks or broken links.
8. **Zero-Cost Strict Local Scope:** No paid plans, live money, hosting, cloud infra, Cloudflare, or unauthorized Git pushes.
