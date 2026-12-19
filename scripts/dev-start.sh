#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="$REPO_ROOT/.local-dev"
mkdir -p "$STATE_DIR"

NO_TUNNEL="${NO_TUNNEL:-false}"
if [[ "${1:-}" == "--no-tunnel" ]]; then
  NO_TUNNEL="true"
fi

echo "[dev-start] Preparing deploy/.env..."
if [[ ! -f "$REPO_ROOT/deploy/.env" ]]; then
  cp "$REPO_ROOT/deploy/.env.example" "$REPO_ROOT/deploy/.env"
fi
set -a
# shellcheck disable=SC1091
source "$REPO_ROOT/deploy/.env"
set +a

if [[ "${RAZORPAY_KEY_ID:-}" == rzp_live_* ]]; then
  echo "[dev-start] ERROR: Refusing live Razorpay key in local dev." >&2
  exit 1
fi

if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  echo "[dev-start] Starting Postgres & Mailpit via Docker Compose..."
  docker compose --env-file "$REPO_ROOT/deploy/.env" -f "$REPO_ROOT/deploy/compose.dev.yaml" up -d postgres mailpit
else
  echo "[dev-start] Docker not running; expecting local PostgreSQL & Mailpit on localhost..."
fi

DB_HOST="${PGHOST:-localhost}"
DB_PORT="${POSTGRES_PORT:-5432}"
DB_USER="${DB_USERNAME:-postgres}"
DB_PASS="${DB_PASSWORD:-root}"
DB_NAME="${POSTGRES_DB:-turf_dev_db}"
export PGPASSWORD="$DB_PASS"

echo "[dev-start] Waiting for PostgreSQL at ${DB_HOST}:${DB_PORT}..."
db_ready=0
for _ in $(seq 1 20); do
  if psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d postgres -c "SELECT 1;" >/dev/null 2>&1; then
    db_ready=1
    break
  fi
  sleep 1
done
if [[ "$db_ready" -ne 1 ]]; then
  echo "[dev-start] ERROR: PostgreSQL is not reachable at ${DB_HOST}:${DB_PORT}." >&2
  exit 1
fi

psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d postgres -tc "SELECT 1 FROM pg_database WHERE datname='$DB_NAME'" | grep -q 1 || \
  psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d postgres -c "CREATE DATABASE $DB_NAME;"

JAR_PATH="$REPO_ROOT/backend-springboot/target/solapur-turf-backend-0.0.1-SNAPSHOT.jar"
if [[ ! -f "$JAR_PATH" || "${REBUILD:-false}" == "true" ]]; then
  echo "[dev-start] Packaging Spring Boot JAR..."
  (cd "$REPO_ROOT/backend-springboot" && ./mvnw -B -q -DskipTests package)
fi

if [[ -f "$STATE_DIR/backend.pid" ]] && kill -0 "$(cat "$STATE_DIR/backend.pid")" 2>/dev/null; then
  kill "$(cat "$STATE_DIR/backend.pid")" || true
  sleep 2
fi

export SPRING_PROFILES_ACTIVE=dev
export DB_URL="jdbc:postgresql://${DB_HOST}:${DB_PORT}/${DB_NAME}"
export DB_USERNAME="$DB_USER"
export DB_PASSWORD="$DB_PASS"
export FLYWAY_ENABLED=true
export DDL_AUTO=validate
export SEED_DEMO_DATA=true
export APP_SEED_DEMO_DATA=true
export TEST_ENDPOINTS_ENABLED=false
export CLOUDFLARE_TUNNEL_ACTIVE="$([ "$NO_TUNNEL" = "true" ] && echo false || echo true)"
export UPLOAD_DIR="$REPO_ROOT/backend-springboot/uploads"
export BACKUP_LOCAL_DIR="$STATE_DIR/backups"
mkdir -p "$UPLOAD_DIR" "$BACKUP_LOCAL_DIR"

nohup java -jar "$JAR_PATH" >"$STATE_DIR/backend.log" 2>"$STATE_DIR/backend.err.log" &
echo $! >"$STATE_DIR/backend.pid"

PORT="${SERVER_PORT:-8080}"
echo "[dev-start] Waiting for http://127.0.0.1:${PORT}/api/health ..."
be_ready=0
for _ in $(seq 1 60); do
  if curl -fsS "http://127.0.0.1:${PORT}/api/health" >/dev/null 2>&1; then
    echo "[dev-start] Backend is UP!"
    be_ready=1
    break
  fi
  sleep 2
done
if [[ "$be_ready" -ne 1 ]]; then
  echo "[dev-start] ERROR: Backend did not become healthy at http://127.0.0.1:${PORT}/api/health" >&2
  tail -n 40 "$STATE_DIR/backend.err.log" 2>/dev/null || true
  tail -n 40 "$STATE_DIR/backend.log" 2>/dev/null || true
  exit 1
fi

if [[ "$NO_TUNNEL" != "true" ]]; then
  "$REPO_ROOT/scripts/tunnel-start.sh" "$PORT"
fi
