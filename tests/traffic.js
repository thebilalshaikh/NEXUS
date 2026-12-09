import http from 'k6/http';
import { Counter } from 'k6/metrics';
import { sleep } from 'k6';
const revisions = new Counter('revision_requests');
export const options = {vus: Number(__ENV.VUS || 8), duration: __ENV.DURATION || '6m'};
export default function () {
  const res = http.get((__ENV.BASE_URL || 'http://localhost:8080') + '/api/inventory');
  revisions.add(1, {revision:res.headers['X-Nexus-Revision'] || 'unknown', status:String(res.status)});
  sleep(0.05);
}
