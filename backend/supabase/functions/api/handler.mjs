// The Askolar API: one Edge Function, the addresses of docs/restructure/openapi.yaml.
// Nothing here is used by the website or the app until it is deployed and they are switched over.
import { ApiError, corsHeaders, errorResponse, scrub } from '../_shared/http.mjs';
import { client } from '../_shared/supabase.mjs';
import * as accounts from './accounts.mjs';
import * as services from './services.mjs';

export const ROUTES = [
  ['POST', '/signup', accounts.signup],
  ['POST', '/users', accounts.createUsers],
  ['POST', '/users/{id}/password', accounts.resetPassword],
  ['PATCH', '/users/{id}', accounts.updateUser],
  ['DELETE', '/users/{id}', accounts.deleteUser],
  ['PUT', '/users/{id}/role', accounts.setRole],
  ['GET', '/setup', accounts.setupCheck],
  ['POST', '/setup', accounts.setupFirstAdmin],
  ['POST', '/payments/checkout', services.checkout],
  ['GET', '/payments/return', services.paymentReturn],
  ['POST', '/payments/webhook/chapa', services.chapaWebhook],
  ['POST', '/classroom/{id}/join', services.joinClassroom],
  ['POST', '/classroom/{id}/start', services.startClassroom],
  ['POST', '/report-cards/publish', services.publishReportCards],
  ['POST', '/competitions/{id}/certificates', services.issueCertificates],
  ['GET', '/jobs/{id}', services.getJob],
  ['POST', '/reports', services.reports],
];
const compiled = ROUTES.map(([method, path, run]) => ({ method, run, pattern: new RegExp('^' + path.replace('{id}', '([^/]+)') + '/?$') }));

export const createApi = ({ env, fetch: fetchFn = fetch, log = console.error }) => async req => {
  const cors = corsHeaders(req, env);
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  let res;
  try {
    // /functions/v1/api/v1/x reaches the function as /api/v1/x; a rewrite from the site may send /api/x
    const path = new URL(req.url).pathname.replace(/^.*?\/api(?=\/|$)/, '').replace(/^\/v1(?=\/|$)/, '') || '/';
    const found = compiled.map(r => ({ r, m: r.pattern.exec(path) })).filter(x => x.m);
    if (!found.length) throw new ApiError('not_found', 'There is nothing at this address.');
    const hit = found.find(x => x.r.method === req.method);
    if (!hit) res = new Response(JSON.stringify({ code: 'invalid', message: 'This address does not accept that method.' }),
      { status: 405, headers: { 'Content-Type': 'application/json', Allow: found.map(x => x.r.method).join(', ') } });
    else res = await hit.r.run({ env, fetch: fetchFn, log, db: client(env, fetchFn) }, req, { id: hit.m[1] });
  } catch (e) {
    if (!(e instanceof ApiError)) log('[askolar-error]', JSON.stringify({ side: 'api', name: scrub(e?.name || 'Error', 40), message: scrub(e?.message || e) }));
    res = errorResponse(e);
  }
  for (const [k, v] of Object.entries(cors)) res.headers.set(k, v);
  return res;
};
