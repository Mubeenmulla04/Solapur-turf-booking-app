# Local Development Environment Setup (`100% Zero-Cost Local Scope`)

1. **Prerequisites Verified Locally (`2026-12-16`):**
   - Java JDK `21.0.7`, Maven Wrapper `backend-springboot/mvnw.cmd`
   - Flutter `3.38.7` / Dart `3.10.7` (`C:\flutter`)
   - PostgreSQL `17.6` on `localhost:5432` (`turf_booking_db`, `turf_dev_db`, `turf_test_db`)
   - Mailpit SMTP (`127.0.0.1:1025`) & Web UI (`127.0.0.1:8025`)
   - Android SDK at `C:\Users\Mubin\AppData\Local\Android\Sdk` (`android-35` Google PlayStore x86_64 image present; `cmdline-tools` / AVD not yet created — `adb devices` empty)
2. **Start Local Backend & Mailpit:**
   ```powershell
   .\scripts\dev-start.ps1 -NoTunnel
   ```
   Verify health: `GET http://127.0.0.1:8080/api/health` -> `HTTP 200 UP`, Swagger UI `http://127.0.0.1:8080/swagger-ui/index.html`, Mailpit `http://127.0.0.1:8025`.
3. **Run Local Flutter App (Emulator / Physical USB LAN):**
   ```powershell
   cd solapur_turf_app
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080/api --dart-define=RAZORPAY_KEY_ID=rzp_test_1DP5mmOlF5G5ag
   ```
   Or build emulator APK: `.\scripts\build-demo-apk.ps1 -AllowLocal`.
4. **Stop Stack Safely (Preserves PostgreSQL Data):**
   ```powershell
   .\scripts\dev-stop.ps1
   ```
5. **Run Automated Checks:**
   - Backend: `cd backend-springboot && .\mvnw.cmd -B clean verify`
   - Flutter: `cd solapur_turf_app && flutter analyze --no-pub --fatal-infos && flutter test --no-pub`
6. **Synthetic Local Dev Users (`dev` profile only):**
   `customer@solapur.com / Customer@1234`, `owner@solapur.com / Owner@1234`, `admin@solapur.com / Admin@1234`.
