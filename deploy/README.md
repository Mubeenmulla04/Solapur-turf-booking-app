# Deployment & Local Environment Guide

## Files

- `compose.dev.yaml`: Zero-cost local development stack (PostgreSQL + Mailpit + optional containerized backend). All ports bind to `127.0.0.1` only so database and mail UI are never exposed publicly.
- `compose.yaml`: Staging/production container template (`prod` profile, loopback-bound backend, private PostgreSQL network).
- `.env.example`: Template for local development environment variables (synthetic data, Razorpay Test Mode, Mailpit).

## Security Rules

1. Never bind PostgreSQL (`5432`) or Mailpit (`1025`, `8025`) to `0.0.0.0` or expose them through Cloudflare Tunnel.
2. Only `http://localhost:8080` (the Spring Boot API) may be exposed via `cloudflared` Quick Tunnel for remote APK demos.
3. Never use `rzp_live_*` keys in `dev` or `test` profiles, and never commit `.env` files to Git.
4. Keep `DDL_AUTO=validate` and let Flyway manage all schema changes deterministically.
