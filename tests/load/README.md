# Staging load test

Install k6 and start an isolated backend with representative synthetic turf data and PostgreSQL. Never use live customer data, production credentials or live payment gateways.

Run locally:
```sh
k6 run tests/load/turf-browse.js
```
For a dedicated staging host only:
```sh
k6 run -e BASE_URL=https://your-staging-host.example -e CONFIRM_STAGING=YES tests/load/turf-browse.js
```

The six-minute workload ramps to 100 virtual users browsing turf listings. Targets: p95 below 500 ms, HTTP failure rate below 1%, checks above 99%. Record hardware, database size, CPU, memory, connection pool, request rate, latency and 429 responses. Shared-IP rate limiting may dominate results; record this separately and do not weaken production controls.

This is a read-only baseline, not proof of booking throughput. Before claiming 1,000 bookings/day capacity, implement authenticated concurrent booking tests with synthetic accounts and overlapping slots, verify database invariants, test payment sandbox retries and refunds, and run a sustained workload. Stop if staging resources are exhausted. No test has been executed by adding these files.
