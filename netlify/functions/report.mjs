// POST /api/report  { area, kind, message, source, line, route, v }  -> 204
// Browser error reports, only while ERROR_REPORTING is "on" in Netlify (otherwise 204 and nothing is read or kept).
// Everything is cut down and scrubbed again here (see ../lib/report.mjs); the body is never logged as it came.
import { reportingOn, scrub } from '../lib/report.mjs';
const none = () => new Response(null, { status: 204, headers: { 'Cache-Control': 'no-store' } });
export default async (req) => {
  if (req.method !== 'POST' || !reportingOn()) return none();
  try {
    const raw = await req.text();
    if (raw.length > 2000) return none();
    const b = JSON.parse(raw || '{}');
    console.error('[askolar-error]', JSON.stringify({ side: 'browser', kind: scrub(b.kind, 20), message: scrub(b.message, 200), source: scrub(String(b.source || '').split('/').pop().split('?')[0], 60),
      line: Number(b.line) || 0, route: scrub(String(b.route || '').split('/').slice(0, 3).join('/'), 60), v: scrub(b.v, 20) }));
  } catch (e) {}
  return none();
};
export const config = { path: '/api/report' };
