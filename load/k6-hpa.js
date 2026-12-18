// Load test for the HPA drill (variant hpa_cpu_target = 50 %).
//   docker run --rm -i -e BASE_URL=http://<alb-dns> grafana/k6 run - < load/k6-hpa.js
// Ramps to 40 virtual users for 3 minutes on the read API and the password check
// (CPU work), then stops so the HPA can scale back down.
import http from "k6/http";
import { check, sleep } from "k6";

const BASE = __ENV.BASE_URL;

export const options = {
  stages: [
    { duration: "30s", target: 40 },
    { duration: "3m", target: 40 },
    { duration: "15s", target: 0 },
  ],
  thresholds: {
    http_req_failed: ["rate<0.02"], // same limit as the 5xx alert
    http_req_duration: ["p(95)<400"], // same limit as the p95 alert
  },
};

export default function () {
  const list = http.get(`${BASE}/api/items`);
  check(list, { "list 200": (r) => r.status === 200 });
  const pw = http.post(
    `${BASE}/api/admin/check-password`,
    JSON.stringify({ password: "Tutor!ng-Sess10n" }),
    { headers: { "Content-Type": "application/json" } },
  );
  check(pw, { "check 200": (r) => r.status === 200 });
  sleep(0.1);
}
