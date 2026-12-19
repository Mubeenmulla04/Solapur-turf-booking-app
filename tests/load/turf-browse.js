import http from 'k6/http';
import { check, sleep } from 'k6';

const base = (__ENV.BASE_URL || 'http://localhost:8080').replace(/\/$/, '');
if (!/^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(base) &&
    __ENV.CONFIRM_STAGING !== 'YES') {
  throw new Error('Use an isolated staging server and explicitly set CONFIRM_STAGING=YES.');
}

export const options = {
  stages: [
    { duration: '30s', target: 5 },
    { duration: '1m', target: 20 },
    { duration: '2m', target: 50 },
    { duration: '2m', target: 100 },
    { duration: '30s', target: 0 },
  ],
  thresholds: {
    http_req_duration: ['p(95)<500'],
    http_req_failed: ['rate<0.01'],
    checks: ['rate>0.99'],
  },
};

export default function () {
  const res = http.get(base + '/api/turfs?page=1&limit=10', {
    tags: { endpoint: 'turf_list' },
    timeout: '10s',
  });
  check(res, {
    'HTTP 200': (r) => r.status === 200,
    'response has data array': (r) => {
      try { return Array.isArray(r.json('data')); } catch (_) { return false; }
    },
  });
  sleep(2 + Math.random() * 3);
}
