#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="$REPO_ROOT/.local-dev"
PORT="${1:-8080}"
mkdir -p "$STATE_DIR"

if ! command -v cloudflared >/dev/null 2>&1; then
  echo "[tunnel-start] cloudflared is not installed." >&2
  exit 1
fi

curl -fsS "http://127.0.0.1:${PORT}/api/health" >/dev/null

if [[ -f "$STATE_DIR/tunnel.pid" ]] && kill -0 "$(cat "$STATE_DIR/tunnel.pid")" 2>/dev/null; then
  kill "$(cat "$STATE_DIR/tunnel.pid")" || true
  sleep 1
fi

nohup cloudflared tunnel --no-autoupdate --url "http://127.0.0.1:${PORT}" \
  >"$STATE_DIR/cloudflared.log" 2>"$STATE_DIR/cloudflared.err.log" &
echo $! >"$STATE_DIR/tunnel.pid"

TUNNEL_URL=""
for _ in $(seq 1 30); do
  TUNNEL_URL="$(grep -Eo 'https://[a-zA-Z0-9-]+\.trycloudflare\.com' "$STATE_DIR/cloudflared.log" "$STATE_DIR/cloudflared.err.log" 2>/dev/null | head -n1 || true)"
  if [[ -n "$TUNNEL_URL" ]]; then
    break
  fi
  sleep 1
done

if [[ -z "$TUNNEL_URL" ]]; then
  tail -n 20 "$STATE_DIR/cloudflared.err.log" >&2 || true
  if grep -qE '429|Tunnelstore request failed' "$STATE_DIR/cloudflared.err.log" 2>/dev/null; then
    echo "[tunnel-start] Cloudflare Quick Tunnel provisioning returned HTTP 429 (rate-limited). Wait a few minutes and re-run ./scripts/tunnel-start.sh, or run ./scripts/dev-start.sh --no-tunnel." >&2
  else
    echo "[tunnel-start] Failed to obtain trycloudflare.com URL." >&2
  fi
  rm -f "$STATE_DIR/tunnel.pid"
  exit 1
fi

printf '%s' "$TUNNEL_URL" >"$STATE_DIR/tunnel-url.txt"
echo "[tunnel-start] Cloudflare HTTPS Tunnel: $TUNNEL_URL"
