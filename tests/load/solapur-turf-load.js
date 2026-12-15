import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend } from 'k6/metrics';

const BASE_URL = __ENV.BASE_URL || 'http://127.0.0.1:8080';

const browseLatency = new Trend('browse_latency_ms');
const bookingLatency = new Trend('booking_latency_ms');
const unexpectedErrors = new Rate('unexpected_errors');

export const options = {
  scenarios: {
    browse_discovery: {
      executor: 'ramping-vus',
      startVUs: 5,
      stages: [
        { duration: '10s', target: 15 },
        { duration: '25s', target: 25 },
        { duration: '10s', target: 0 },
      ],
      exec: 'browseTurfs',
    },
    booking_peak: {
      executor: 'constant-vus',
      vus: 8,
      duration: '35s',
      startTime: '5s',
      exec: 'bookAndContend',
    },
  },
  thresholds: {
    http_req_duration: ['p(95)<600'],
    browse_latency_ms: ['p(95)<400'],
    booking_latency_ms: ['p(95)<800'],
    unexpected_errors: ['rate<0.01'],
  },
};

export function setup() {
  const turfsRes = http.get(`${BASE_URL}/api/turfs`);
  let turfId = null;
  if (turfsRes.status === 200) {
    try {
      const parsed = JSON.parse(turfsRes.body);
      const data = parsed.data;
      const list = Array.isArray(data) ? data : (data && data.content ? data.content : []);
      if (list.length > 0) {
        turfId = list[0].turfId || list[0].id;
      }
    } catch (_) {}
  }

  // Register a pool of load-test customers (synthetic accounts; <= 5 to respect auth rate limit)
  const tokens = [];
  for (let i = 0; i < 5; i++) {
    const email = `k6_user_${i}_${Date.now()}@loadtest.local`;
    const phone = `95${String(10000000 + i + Math.floor(Math.random() * 80000000)).slice(0, 8)}`;
    const reg = http.post(
      `${BASE_URL}/api/auth/register`,
      JSON.stringify({
        email,
        phone,
        password: 'LoadUser@123',
        fullName: `K6 User ${i}`,
        role: 'USER',
      }),
      { headers: { 'Content-Type': 'application/json' } }
    );
    if (reg.status === 201 || reg.status === 200) {
      const body = JSON.parse(reg.body);
      if (body.data && body.data.accessToken) {
        tokens.push(body.data.accessToken);
      }
    }
  }

  const d = new Date(Date.now() + 7 * 86400 * 1000);
  const futureDate = d.toISOString().slice(0, 10);
  return { turfId, tokens, futureDate };
}

export function browseTurfs(data) {
  const tRes = http.get(`${BASE_URL}/api/turfs`);
  browseLatency.add(tRes.timings.duration);
  const ok1 = check(tRes, {
    'GET /api/turfs 200': (r) => r.status === 200,
  });

  let ok2 = true;
  if (data.turfId) {
    const sRes = http.get(`${BASE_URL}/api/slots/available?turfId=${data.turfId}&date=${data.futureDate}`);
    browseLatency.add(sRes.timings.duration);
    ok2 = check(sRes, {
      'GET /api/slots/available 200': (r) => r.status === 200,
    });
  }

  unexpectedErrors.add(!(ok1 && ok2));
  sleep(0.4);
}

export function bookAndContend(data) {
  if (!data.turfId || !data.tokens || data.tokens.length === 0) {
    sleep(0.5);
    return;
  }

  const token = data.tokens[(__VU - 1) % data.tokens.length];
  const hour = 6 + ((__ITER + __VU) % 15);
  const start = `${String(hour).padStart(2, '0')}:00:00`;
  const end = `${String(hour + 1).padStart(2, '0')}:00:00`;

  const dayOffset = 7 + ((__VU + Math.floor(__ITER / 5)) % 15);
  const d = new Date(Date.now() + dayOffset * 86400 * 1000);
  const bookingDate = d.toISOString().slice(0, 10);

  const res = http.post(
    `${BASE_URL}/api/bookings`,
    JSON.stringify({
      turfId: data.turfId,
      bookingDate,
      startTime: start,
      endTime: end,
      paymentMethod: 'FULL_ONLINE',
    }),
    {
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
    }
  );
  bookingLatency.add(res.timings.duration);

  // Valid outcomes under contention/rate-limit/max-bookings: 201, 409, 400 (max bookings/user), 429
  const acceptable = res.status === 201 || res.status === 409 || res.status === 400 || res.status === 429;
  check(res, {
    'POST /api/bookings no 5xx': (r) => acceptable,
  });
  unexpectedErrors.add(!acceptable);
  sleep(0.5);
}
