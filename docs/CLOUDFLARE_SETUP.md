# Cloudflare Quick Tunnel Setup (Zero-Cost Remote Demo)

Cloudflare Quick Tunnels (`*.trycloudflare.com`) expose only the local Spring Boot backend over HTTPS (`443` -> `http://127.0.0.1:8080`) without buying a domain or Cloudflare paid plan.

---

## 1. Architecture & Exposure Boundary

```text
Remote Flutter Android APK (Mobile / External Wi-Fi)
          │
          │ HTTPS (*.trycloudflare.com)
          ▼
Cloudflare Edge & Quick Tunnel
          │
          │ 127.0.0.1:8080
          ▼
Spring Boot Backend (dev profile, rate-limited, X-Request-Id, HSTS/CSP headers)
          │
          ├── 127.0.0.1:5432 PostgreSQL (NEVER exposed)
          └── 127.0.0.1:1025/8025 Mailpit (NEVER exposed)
```

---

## 2. Installing `cloudflared`

On Windows:
```powershell
winget install --id Cloudflare.cloudflared
```

If winget is unavailable, official Windows binary installation can place `cloudflared.exe` under `%LOCALAPPDATA%\Programs\solapur-turf-tools\cloudflared.exe`, which `scripts/tunnel-start.ps1` and `scripts/dev-start.ps1` add to `PATH` automatically.

---

## 3. Starting & Detecting the Tunnel URL

Normally started automatically by `.\scripts\dev-start.ps1`. Standalone usage (requires healthy backend on port `8080`):
```powershell
.\scripts\tunnel-start.ps1
```
Linux/macOS:
```bash
./scripts/tunnel-start.sh 8080
```

What `tunnel-start.ps1` handles:
1. Verifies `http://127.0.0.1:8080/api/health` is up before spawning `cloudflared`.
2. Launches `cloudflared tunnel --no-autoupdate --url http://127.0.0.1:8080`.
3. Extracts `https://<random-slug>.trycloudflare.com` from `cloudflared` stderr/stdout and waits until `Registered tunnel connection` appears in `.local-dev/cloudflared.err.log`.
4. Pre-warms Windows DNS resolver (`ipconfig /flushdns` + `1.1.1.1` check) to avoid negative NXDOMAIN caching on fresh ephemeral subdomains.
5. Writes gitignored configuration files:
   - `.local-dev/tunnel-url.txt`
   - `.local-dev/demo-config.json` (`tunnelUrl`, `apiBaseUrl`, `webhookUrl`)

---

## 4. Configuring Razorpay Test Webhook (Optional per Session)

Because Quick Tunnel URLs change every time `cloudflared` restarts:
1. Copy the **Razorpay Webhook** URL printed by `dev-start.ps1` (e.g., `https://<slug>.trycloudflare.com/api/payments/webhook`).
2. Open Razorpay Dashboard (**Test Mode** -> **Account & Settings** -> **Webhooks**).
3. Update the test webhook endpoint to the new HTTPS URL and keep the signing secret aligned with `RAZORPAY_WEBHOOK_SECRET` in `deploy/.env`.
4. Note: `RazorpayWebhookFilter` no longer depends on a hardcoded IP allowlist, so webhook traffic forwarded over Cloudflare Quick Tunnel succeeds when signed with valid HMAC-SHA256 `X-Razorpay-Signature`.

---

## 5. Limitations & Operational Rules

- **Ephemeral URLs:** Every tunnel restart assigns a new `*.trycloudflare.com` hostname. Always rebuild or launch the Flutter demo client with the new URL (`.\scripts\build-demo-apk.ps1`).
- **Not Production Hosting:** Quick Tunnels do not guarantee uptime SLA or static DNS; do not run `k6` load tests against `trycloudflare.com` (run load tests locally against `http://127.0.0.1:8080`).
- **Locked Dev Endpoints:** When `CLOUDFLARE_TUNNEL_ACTIVE=true`, `EnvironmentValidator` forbids `TEST_ENDPOINTS_ENABLED=true`, and `/api/test/**` remains disabled (returns HTTP `404`).
- **Trusted Proxy IP Handling:** `TrustedIpResolver` only reads `CF-Connecting-IP` and `X-Forwarded-For` when the immediate socket peer is loopback (`127.0.0.1`/`::1`).
