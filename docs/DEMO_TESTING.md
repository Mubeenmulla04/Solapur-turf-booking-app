# Remote Demo APK Build & Testing Guide

---

## 1. Building the Remote Demo APK

First start the local backend + Cloudflare Quick Tunnel:
```powershell
.\scripts\dev-start.ps1
```

Then build the Android demo APK targeting the active tunnel URL recorded in `.local-dev/tunnel-url.txt`:
```powershell
.\scripts\build-demo-apk.ps1
```

Optional overrides:
- `.\scripts\build-demo-apk.ps1 -ApiUrl https://custom-slug.trycloudflare.com/api`
- `.\scripts\build-demo-apk.ps1 -AllowLocal` *(uses Android emulator loopback `http://10.0.2.2:8080/api` when no tunnel is active)*
- `./scripts/build-demo-apk.sh https://<slug>.trycloudflare.com/api`

The script passes:
- `--dart-define=API_BASE_URL=<normalized /api URL>`
- `--dart-define=RAZORPAY_KEY_ID=<rzp_test_* key>` (aborts if `rzp_live_*` is passed)
- `--dart-define=ENABLE_LOGGING=true`

**Output Path:** `solapur_turf_app/build/app/outputs/flutter-apk/app-debug.apk`

> **Important:** Because Quick Tunnel URLs change whenever `cloudflared` restarts, build the APK while your demo session tunnel is active, or supply an explicit `-ApiUrl`. Keep `.\scripts\dev-start.ps1` running on your laptop during physical device remote testing.

---

## 2. Installing on an Android Device

### Via USB (`adb`)
```powershell
adb install -r "solapur_turf_app\build\app\outputs\flutter-apk\app-debug.apk"
```

### Direct Sideload (External Network / Mobile Data Demo)
1. Transfer `app-debug.apk` cleanly to the test Android phone.
2. Enable **Install unknown apps** for the file manager/browser on the phone.
3. Disconnect phone from laptop Wi-Fi and switch to **4G/5G Mobile Data** (or another Wi-Fi network) to verify cross-network connectivity via Cloudflare HTTPS.

---

## 3. Synthetic Demo Accounts (`dev` Profile Only)

Seeded by `DevDataInitializer` into `turf_dev_db` only when running with `dev`/`local` profiles:

| Role | Email | Password | Intended Test Workflows |
|---|---|---|---|
| **Customer (`USER`)** | `customer@solapur.com` | `Customer@1234` | Turf discovery, slot pricing, `FULL_ONLINE` checkout, 10-min reservation timer, cancellation, `/user/refunds` tracking, forgot-password OTP via Mailpit |
| **Turf Owner (`OWNER`)** | `owner@solapur.com` | `Owner@1234` | Dashboard KPIs, today/upcoming bookings (Cash Collect hidden for `FULL_ONLINE`), `/owner/slots` availability calendar & maintenance blocking, `/owner/settlements` |
| **Administrator (`ADMIN`)** | `admin@solapur.com` | `Admin@1234` | User/owner approvals, turf approvals, `/admin/bookings` admin refund trigger, `/admin/refunds` & Payment Exceptions tab, `/admin/settlements` net breakdown & `+ Generate`, audit logs |

**Seeded Demo Turf:** `Solapur Premier Demo Turf` (`isActive=true`, `isVerified=true`).

---

## 4. Manual Physical-Device Test Checklist

1. **Splash & Role Login:** Launch APK -> Sign in as Customer -> confirm GoRouter redirects to `/user/home` (and blocks direct navigation to `/owner/*` or `/admin/*`).
2. **Slot Discovery & 100% Online Checkout:** Select `Solapur Premier Demo Turf`, pick a future free slot, confirm payment option shows `Full Online Payment` only (no ₹50 advance, no Cash at Venue, no Wallet pay).
3. **Reservation Expiry & Payment Status Verification:** Create a `PENDING` reservation; observe the 10:00 countdown banner and `Verify Status` reconciliation button (`POST /api/payments/reconcile/{bookingId}`).
4. **Password Reset OTP via Mailpit:** Tap Forgot Password for `customer@solapur.com`, then inspect `http://127.0.0.1:8025` on the host machine to retrieve the 6-digit OTP email sent by local SMTP (`127.0.0.1:1025`).
5. **Owner Workflow:** Log in as `owner@solapur.com`, open **Slots** (`OwnerSlotsScreen`), toggle `BLOCKED`/`AVAILABLE` on a future slot, and check **Settlements** (`OwnerSettlementScreen`).
6. **Admin Workflow:** Log in as `admin@solapur.com`, open **Refunds & Exceptions** (`AdminRefundsScreen`) and **Settlement Report** (`SettlementReportScreen`) to inspect net deductions.
7. **External-Network Check & Razorpay Test Mode SDK UI:** Note that automated curl/PowerShell tests verified Cloudflare HTTPS connectivity from this workstation; interactive Razorpay SDK WebView checkout requires a physical Android device / emulator with Play Services / browser connectivity using your `rzp_test_*` test credentials.
