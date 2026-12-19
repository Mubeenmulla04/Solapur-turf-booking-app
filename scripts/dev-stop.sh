#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="$REPO_ROOT/.local-dev"

for name in tunnel backend mailpit; do
  pid_file="$STATE_DIR/${name}.pid"
  if [[ -f "$pid_file" ]]; then
    pid="$(cat "$pid_file")"
    if kill -0 "$pid" 2>/dev/null; then
      kill "$pid" || true
      echo "[dev-stop] Stopped $name (PID $pid)"
    fi
    rm -f "$pid_file"
  fi
done

rm -f "$STATE_DIR/tunnel-url.txt"

if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  if [[ -f "$REPO_ROOT/deploy/compose.dev.yaml" ]]; then
    docker compose --env-file "${REPO_ROOT}/deploy/.env" -f "$REPO_ROOT/deploy/compose.dev.yaml" stop >/dev/null 2>&1 || true
  fi
fi

echo "[dev-stop] Databases and volumes were preserved safely."
