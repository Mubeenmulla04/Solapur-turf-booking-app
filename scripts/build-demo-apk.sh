#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="$REPO_ROOT/.local-dev"

API_URL="${1:-}"
if [[ -z "$API_URL" && -f "$STATE_DIR/tunnel-url.txt" ]]; then
  API_URL="$(cat "$STATE_DIR/tunnel-url.txt")"
fi
if [[ -z "$API_URL" ]]; then
  echo "Usage: $0 <https-tunnel-or-api-url>" >&2
  exit 1
fi

API_URL="${API_URL%/}"
if [[ "$API_URL" != */api ]]; then
  API_URL="${API_URL}/api"
fi

RZP_KEY="${RAZORPAY_KEY_ID:-rzp_test_1DP5mmOlF5G5ag}"
if [[ "$RZP_KEY" == rzp_live_* ]]; then
  echo "Refusing live Razorpay key in demo APK." >&2
  exit 1
fi

cd "$REPO_ROOT/solapur_turf_app"
flutter build apk --debug \
  --dart-define="API_BASE_URL=${API_URL}" \
  --dart-define="RAZORPAY_KEY_ID=${RZP_KEY}" \
  --dart-define="ENABLE_LOGGING=true"
echo "APK built at $REPO_ROOT/solapur_turf_app/build/app/outputs/flutter-apk/app-debug.apk"
