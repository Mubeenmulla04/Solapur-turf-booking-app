#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="$REPO_ROOT/.local-dev"

API_URL=""
MODE_FLAG="--debug"
ENABLE_LOGGING="true"
ALLOW_LOCAL="false"

for arg in "$@"; do
  case "$arg" in
    --local) ALLOW_LOCAL="true" ;;
    --release) MODE_FLAG="--release"; ENABLE_LOGGING="false" ;;
    http://*|https://*) API_URL="$arg" ;;
    *)
      echo "Unknown argument: $arg" >&2
      echo "Usage: $0 [--local] [--release] [https-tunnel-or-api-url]" >&2
      exit 1
      ;;
  esac
done

if [[ -z "$API_URL" && -f "$STATE_DIR/tunnel-url.txt" ]]; then
  API_URL="$(cat "$STATE_DIR/tunnel-url.txt")"
fi
if [[ -z "$API_URL" && "$ALLOW_LOCAL" == "true" ]]; then
  API_URL="http://10.0.2.2:8080/api"
fi
if [[ -z "$API_URL" ]]; then
  echo "Usage: $0 [--local] [--release] <https-tunnel-or-api-url>" >&2
  exit 1
fi

API_URL="${API_URL%/}"
if [[ "$API_URL" != */api ]]; then
  API_URL="${API_URL}/api"
fi

if [[ -z "${RAZORPAY_KEY_ID:-}" && -f "$REPO_ROOT/deploy/.env" ]]; then
  RAZORPAY_KEY_ID="$(grep -E '^\s*RAZORPAY_KEY_ID=' "$REPO_ROOT/deploy/.env" | head -n1 | cut -d'=' -f2- | tr -d '\r' || true)"
fi
RZP_KEY="${RAZORPAY_KEY_ID:-rzp_test_1DP5mmOlF5G5ag}"
if [[ "$RZP_KEY" == rzp_live_* ]]; then
  echo "Refusing live Razorpay key in demo APK." >&2
  exit 1
fi

cd "$REPO_ROOT/solapur_turf_app"
flutter build apk "$MODE_FLAG" \
  --dart-define="API_BASE_URL=${API_URL}" \
  --dart-define="RAZORPAY_KEY_ID=${RZP_KEY}" \
  --dart-define="ENABLE_LOGGING=${ENABLE_LOGGING}"
echo "APK built in $REPO_ROOT/solapur_turf_app/build/app/outputs/flutter-apk/"
