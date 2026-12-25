// The API server and its worker, with a pretend Supabase and a pretend Chapa; and checks that the code agrees with
// the database migrations, the written contract and the error list.   node tests/tools/api_test.mjs
import { readFileSync, readdirSync } from 'node:fs';
import { createHmac } from 'node:crypto';
import { createApi, ROUTES } from '../../backend/supabase/functions/api/handler.mjs';
import { jitsiToken } from '../../backend/supabase/functions/api/services.mjs';
import { createWorker } from '../../backend/supabase/functions/worker/handler.mjs';
import { CODES } from '../../backend/supabase/functions/_shared/http.mjs';

const root = new URL('../../', import.meta.url);
const read = p => readFileSync(new URL(p, root), 'utf8');
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };

const ENV = { SUPABASE_URL: 'https://abc.supabase.co', SUPABASE_SERVICE_ROLE_KEY: 'service', SUPABASE_ANON_KEY: 'anon', SITE_URL: 'https://askolar.example',
  CHAPA_SECRET_KEY: 'CHASECK-test', CHAPA_WEBHOOK_SECRET: 'hook-secret', LOGIN_DOMAIN: 'askolar.example', SETUP_CODE: 'open-sesame', WORKER_SECRET: 'w'.repeat(24) };
const U = n => `${n}${n}${n}${n}${n}${n}${n}${n}-1111-4111-8111-111111111111`;
const REF = 'ask-' + 'a'.repeat(32);
const J = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'Content-Type': 'application/json' } });
const PEOPLE = {
  admin: { id: U(1), username: 'root', role: 'admin', school_id: null },
  head: { id: U(2), username: 'head', role: 'teacher', school_id: 'school-a' },
  teach: { id: U(3), username: 'teach', role: 'teacher', school_id: 'school-a' },
  pupil: { id: U(4), username: 'pupil', role: 'student', school_id: 'school-a' },
  other: { id: U(5), username: 'other', role: 'student', school_id: 'school-b' },
};

// A pretend world. `over` answers a call first; everything asked is kept in `calls`.
const world = (over = () => null) => {
  const calls = [], idem = new Map(), logs = [];
  const f = async (url, opt = {}) => {
    url = String(url);
    const body = opt.body ? JSON.parse(opt.body) : null, method = opt.method || 'GET';
    calls.push({ url, method, body, headers: opt.headers || {} });
    const own = over(url, method, body, opt);
    if (own) return own;
    const token = String(opt.headers?.Authorization || '').replace('Bearer ', '');
    if (url.endsWith('/auth/v1/user')) return PEOPLE[token] ? J({ id: PEOPLE[token].id }) : J({}, 401);
    if (url.includes('/rpc/rate_hit')) return J(0);
    if (url.includes('/rpc/idem_begin')) {
      const k = body.p_person + '|' + body.p_key, r = idem.get(k);
      if (!r) { idem.set(k, { hash: body.p_hash }); return J({ state: 'new' }); }
      if (r.hash !== body.p_hash) return J({ state: 'mismatch' });
      return J(r.status ? { state: 'done', status: r.status, response: r.response } : { state: 'busy' });
    }
    if (url.includes('/rpc/idem_finish')) {
      const k = body.p_person + '|' + body.p_key;
      if (body.p_status) Object.assign(idem.get(k), { status: body.p_status, response: body.p_response }); else idem.delete(k);
      return new Response(null, { status: 204 });
    }
    if (url.includes('/rest/v1/profiles?id=eq.') && method === 'GET') { const id = /id=eq\.([^&]+)/.exec(url)[1]; return J(Object.values(PEOPLE).filter(p => p.id === id)); }
    if (url.includes('/rest/v1/profiles?role=eq.admin')) return J([{ id: U(1) }]);
    if (url.includes('/rest/v1/profiles?username=eq.')) { const n = /username=eq\.([^&]+)/.exec(url)[1]; return J(Object.values(PEOPLE).filter(p => p.username === n)); }
    if (url.includes('/rest/v1/memberships')) return J(url.includes(U(2)) ? [{ id: 1 }] : []);
    if (url.includes('/rest/v1/app_settings')) return J([]);
    if (url.includes('/auth/v1/admin/users') && method === 'POST') return J({ id: U(9) });
    if (method !== 'GET') return J({}, 200);
    return J([]);
  };
  const env = { ...ENV };
  const api = createApi({ env, fetch: f, log: (...a) => logs.push(a.join(' ')) });
  const send = async (method, path, { as, body, headers = {}, raw } = {}) => {
    const res = await api(new Request('https://abc.supabase.co/api/v1' + path, { method,
      headers: { 'Content-Type': 'application/json', 'x-forwarded-for': '196.188.0.1', ...(as ? { Authorization: `Bearer ${as}` } : {}), ...headers },
      body: raw !== undefined ? raw : body === undefined ? undefined : JSON.stringify(body) }));
    const text = await res.text();
    return { status: res.status, headers: res.headers, body: text ? JSON.parse(text) : null };
  };
  const asked = part => calls.filter(c => c.url.includes(part));
  return { send, calls, asked, logs, env, fetch: f };
};

// ---------- the address book ----------
let w = world();
let r = await w.send('GET', '/nothing');
check(r.status === 404 && r.body.code === 'not_found', 'an unknown address');
r = await w.send('GET', '/signup');
check(r.status === 405 && r.headers.get('allow') === 'POST', 'the wrong method says which one to use');
r = await w.send('OPTIONS', '/signup', { headers: { origin: 'https://askolar.example' } });
check(r.status === 204 && r.headers.get('access-control-allow-origin') === 'https://askolar.example', 'the site may call it from a browser');
r = await w.send('OPTIONS', '/signup', { headers: { origin: 'https://elsewhere.example' } });
check(!r.headers.get('access-control-allow-origin'), 'another site may not');
r = await w.send('POST', '/signup', { raw: 'not json' });
check(r.status === 422 && r.body.code === 'invalid', 'a body that is not JSON');
r = await w.send('POST', '/signup', { raw: 'x'.repeat(70000) });
check(r.status === 413 && r.body.code === 'too_large', 'a body that is too large');

// ---------- sign-up ----------
const kid = { as: 'student', independent: true, full_name: 'New Pupil', username: 'newpupil', password: 'secret1' };
w = world();
r = await w.send('POST', '/signup', { body: kid });
const made = w.asked('/auth/v1/admin/users')[0];
check(r.status === 200 && r.body.ok && r.body.role === 'student' && made.body.email === 'newpupil@askolar.example', 'a student signs up');
r = await w.send('POST', '/signup', { body: { ...kid, username: 'pupil' } });
check(r.status === 409 && r.body.code === 'conflict', 'a username that is taken');
r = await w.send('POST', '/signup', { body: { ...kid, as: 'tutor', password: 'short12' } });
check(r.status === 422, 'an adult needs a longer password');
r = await w.send('POST', '/signup', { body: { ...kid, as: 'admin' } });
check(r.status === 200 && r.body.role === 'student', 'nobody signs up as an admin');
w = world(u => u.includes('/rpc/rate_hit') ? J(120) : null);
r = await w.send('POST', '/signup', { body: kid });
check(r.status === 429 && r.body.retry_after === 120 && r.headers.get('retry-after') === '120' && !w.asked('admin/users').length, 'too many tries wait, and nothing is made');
w = world();
const key = { 'Idempotency-Key': 'signup-key-1' };
const first = await w.send('POST', '/signup', { body: kid, headers: key });
const again = await w.send('POST', '/signup', { body: kid, headers: key });
check(first.status === 200 && again.status === 200 && again.headers.get('idempotent-replayed') === 'true' && w.asked('/auth/v1/admin/users').length === 1, 'sent twice, made once');
r = await w.send('POST', '/signup', { body: { ...kid, username: 'another' }, headers: key });
check(r.status === 409, 'the same key for something else is refused');
check(!w.asked('idem_').some(c => JSON.stringify(c.body).includes('secret1')), 'the password is never stored with the key');
w = world((u, m) => u.includes('/rest/v1/profiles?id=eq.' + U(9)) && m === 'PATCH' ? J({}, 500) : null);
r = await w.send('POST', '/signup', { body: kid, headers: key });
check(r.status === 503 && w.calls.some(c => c.method === 'DELETE' && c.url.includes(U(9))), 'a half-made account is removed');
r = await w.send('POST', '/signup', { body: kid, headers: key });
check(r.status === 503 && !r.headers.get('idempotent-replayed'), 'and the failed request can be tried again');

// ---------- accounts ----------
const newUsers = { users: [{ full_name: 'Abel T', role: 'admin' }] };
w = world();
r = await w.send('POST', '/users', { body: newUsers });
check(r.status === 401, 'signed out: no accounts');
r = await w.send('POST', '/users', { as: 'pupil', body: newUsers });
check(r.status === 403 && !w.asked('admin/users').length, 'a student makes no accounts');
r = await w.send('POST', '/users', { as: 'teach', body: newUsers, headers: { 'Idempotency-Key': 'users-key-1' } });
check(r.status === 200 && r.body.created[0].role === 'student' && r.body.created[0].password.length >= 12, 'a teacher can only make students, with a strong password');
r = await w.send('POST', '/users', { as: 'teach', body: newUsers, headers: { 'Idempotency-Key': 'users-key-1' } });
check(r.status === 200 && r.body.created[0].username && !r.body.created[0].password, 'a repeat lists them without the passwords');
r = await w.send('POST', `/users/${PEOPLE.other.id}/password`, { as: 'head', body: {} });
check(r.status === 403, 'no reset across schools');
r = await w.send('POST', `/users/${PEOPLE.head.id}/password`, { as: 'teach', body: {} });
check(r.status === 403, 'a teacher cannot reset a colleague');
r = await w.send('POST', `/users/${PEOPLE.pupil.id}/password`, { as: 'teach', body: {} });
check(r.status === 200 && r.body.password && w.asked('audit_log').length > 0, 'a teacher resets a student, and it is written down');
r = await w.send('PUT', `/users/${PEOPLE.pupil.id}/role`, { as: 'head', body: { role: 'teacher' } });
check(r.status === 403, 'only the admin changes roles');
r = await w.send('PUT', `/users/${PEOPLE.admin.id}/role`, { as: 'admin', body: { role: 'student' } });
check(r.status === 422, 'the admin keeps their own role');
r = await w.send('DELETE', `/users/${PEOPLE.pupil.id}`, { as: 'head' });
check(r.status === 403 && !w.calls.some(c => c.method === 'DELETE'), 'only the admin deletes');
r = await w.send('DELETE', `/users/not-an-id`, { as: 'admin' });
check(r.status === 404, 'a made-up id');

// ---------- setup ----------
w = world();
r = await w.send('GET', '/setup');
check(r.status === 401, 'setup is closed once an admin exists');
r = await w.send('POST', '/setup', { as: 'teach', body: { code: 'open-sesame', username: 'x', password: 'secret1' } });
check(r.status === 403, 'also for a teacher with the code');
r = await w.send('POST', '/setup', { as: 'admin', body: { code: 'wrong', username: 'x', password: 'secret1' } });
check(r.status === 403 && !w.asked('admin/users').length, 'a wrong code');
check(w.asked('rate_hit').some(c => c.body.p_key === 'setup-code:3600:all'), 'guesses at the code are counted for everyone together');
w = world(u => u.includes('role=eq.admin') ? J([]) : u.includes('admin/users?page') ? J({ users: [] }) : null);
r = await w.send('POST', '/setup', { body: { code: 'open-sesame', username: 'first', password: 'secret1' } });
check(r.status === 200 && r.body.action === 'created', 'the first admin is made with the code');

// ---------- payments ----------
const pay = { id: U(7), payer_id: PEOPLE.pupil.id, provider: 'chapa', status: 'pending', amount_minor: 25000, currency: 'ETB', tx_ref: REF, course_id: U(8) };
const chapa = (u, m, b) => u.includes('app_settings?key=eq.payments') ? J([{ value: { chapa: true } }]) : u.includes('/rest/v1/payments') ? J([pay])
  : u.includes('transaction/initialize') ? J({ data: { checkout_url: 'https://checkout.chapa.co/x' } })
  : u.includes('transaction/verify/') ? J({ data: { status: 'success', tx_ref: REF, amount: '250.00', currency: 'ETB', reference: 'CH1' } })
  : u.includes('rpc/record_payment_result') ? J('paid') : null;
w = world(chapa);
r = await w.send('POST', '/payments/checkout', { as: 'pupil', body: { payment_id: U(7) } });
const sent = w.asked('transaction/initialize')[0];
check(r.status === 200 && r.body.checkout_url.startsWith('https://') && sent.body.amount === '250.00', 'checkout opens, with the fee from the database');
check(sent.body.callback_url === 'https://abc.supabase.co/functions/v1/api/v1/payments/return' && sent.body.return_url.startsWith('https://askolar.example/#tutor-course/'), 'Chapa is told where to answer');
check(!/pupil|Person|@/.test(JSON.stringify(sent.body)), 'no name or email goes to Chapa');
r = await w.send('POST', '/payments/checkout', { as: 'teach', body: { payment_id: U(7) } });
check(r.status === 404, 'not someone else\'s payment');
pay.course_id = null;
r = await w.send('POST', '/payments/checkout', { as: 'pupil', body: { payment_id: U(7) } });
const back = w.asked('transaction/initialize').at(-1).body;
check(r.status === 200 && back.return_url === 'https://askolar.example/#my/tutors/mine' && back.customization.description === 'Tutoring fee', 'a tutoring session\'s fee brings the family back to their sessions');
pay.course_id = U(8);
r = await w.send('GET', `/payments/return?trx_ref=${REF}`);
check(r.status === 200 && r.body.status === 'paid' && w.asked('record_payment_result')[0].body.p_amount_minor === 25000, 'the result is asked of Chapa and recorded');
const note = JSON.stringify({ tx_ref: REF });
r = await w.send('POST', '/payments/webhook/chapa', { raw: note, headers: { 'chapa-signature': createHmac('sha256', 'hook-secret').update(note).digest('hex') } });
check(r.status === 200 && r.body.status === 'paid', 'a signed webhook');
const before = w.asked('record_payment_result').length;
r = await w.send('POST', '/payments/webhook/chapa', { raw: note, headers: { 'chapa-signature': createHmac('sha256', 'guess').update(note).digest('hex') } });
check(r.status === 401 && w.asked('record_payment_result').length === before, 'a forged one records nothing');
w.env.CHAPA_SECRET_KEY = '';
r = await w.send('POST', '/payments/checkout', { as: 'pupil', body: { payment_id: U(7) } });
check(r.status === 503 && r.body.code === 'not_enabled', 'no Chapa key: switched off');

// ---------- classroom ----------
const roomAnswer = { room: 'ask-room-1', role: 'guest', name: 'Pupil', started_at: '2026-12-25T10:00:00Z' };
w = world(u => u.includes('rpc/join_classroom') ? J(roomAnswer) : u.includes('rpc/start_classroom') ? J({ message: 'Only the teacher starts the class.' }, 400) : null);
r = await w.send('POST', `/classroom/${U(6)}/join`, { as: 'pupil' });
const rpc = w.asked('rpc/join_classroom')[0];
check(r.status === 200 && r.body.url === 'https://meet.jit.si/ask-room-1' && rpc.headers.Authorization === 'Bearer pupil', 'the database decides, as the person');
r = await w.send('POST', `/classroom/${U(6)}/start`, { as: 'pupil' });
check(r.status === 403 && r.body.message === 'Only the teacher starts the class.', 'its refusal is passed on');
const t = await jitsiToken({ appId: 'app', secret: 's', domain: 'meet.example', room: 'r', name: 'n', host: true, endsAt: 2000, now: 1000 });
const [h, b, s] = t.split('.');
check(createHmac('sha256', 's').update(`${h}.${b}`).digest('base64url') === s && JSON.parse(Buffer.from(b, 'base64url')).exp === 2000, 'the video token is signed correctly');

// ---------- jobs ----------
const job = { id: U(6), kind: 'report_cards_publish', status: 'queued' };
w = world((u, m, b, o) => u.includes('rpc/enqueue_report_cards') ? (o.headers.Authorization === 'Bearer head' ? J(job.id) : J({ code: 'P0001', message: 'Only the school\'s admins publish report cards' }, 400))
  : u.includes('rpc/job_status') ? J(o.headers.Authorization === 'Bearer head' ? job : null) : null);
r = await w.send('POST', '/report-cards/publish', { as: 'head', body: { term_id: U(8) } });
check(r.status === 202 && r.body.id === job.id && r.body.status === 'queued', 'report cards are queued');
r = await w.send('POST', '/report-cards/publish', { as: 'teach', body: { term_id: U(8) } });
check(r.status === 403, 'by the school\'s admin only');
r = await w.send('GET', `/jobs/${job.id}`, { as: 'teach' });
check(r.status === 404, 'nobody else sees the job');

// ---------- error reports, and what is logged ----------
w = world();
r = await w.send('POST', '/reports', { body: { message: 'x' } });
check(r.status === 204 && !w.logs.length && !w.calls.length, 'reporting is off unless switched on');
w.env.ERROR_REPORTING = 'on';
r = await w.send('POST', '/reports', { body: { message: 'failed for abel@example.com 0911 223344' } });
check(r.status === 204 && w.logs.length === 1 && !/abel@|0911/.test(w.logs[0]), 'reports are scrubbed');
w = world(u => { if (u.endsWith('/auth/v1/user')) throw new Error('boom for abel@example.com'); return null; });
r = await w.send('POST', '/users', { as: 'head', body: newUsers });
check(r.status === 500 && r.body.code === 'server_error' && !JSON.stringify(r.body).includes('boom') && !w.logs[0].includes('abel@'), 'an unexpected failure tells the caller nothing inside');

// ---------- the worker ----------
let queue = [{ id: U(6) }, { id: U(7) }];
w = world((u) => u.includes('rpc/claim_jobs') ? J(queue.splice(0, 1)) : u.includes('rpc/run_job') ? J('done') : u.includes('rpc/api_cleanup') ? new Response(null, { status: 204 }) : null);
const worker = createWorker({ env: ENV, fetch: w.fetch });
const work = secret => worker(new Request('https://x/worker', { method: 'POST', headers: secret ? { 'x-worker-secret': secret } : {} }));
let res = await work('guess');
check(res.status === 401 && !w.calls.length, 'the worker needs its secret');
res = await work(ENV.WORKER_SECRET);
check(res.status === 200 && (await res.json()).jobs.done === 2 && w.asked('api_cleanup').length === 1, 'it does the waiting jobs, then cleans');
check((await createWorker({ env: { ...ENV, WORKER_SECRET: '' }, fetch: w.fetch })(new Request('https://x', { method: 'POST' }))).status === 503, 'no secret set: switched off');

// ---------- agreement with the database, the contract and the error list ----------
const dir = new URL('backend/supabase/migrations/', root);
const sql = readdirSync(dir).sort().map(f => readFileSync(new URL(f, dir), 'utf8')).join('\n');
const paramsOf = name => [...sql.matchAll(new RegExp(`create or replace function public\\.${name}\\s*\\(([^)]*)\\)`, 'gi'))].map(m => m[1].split(',').map(p => p.trim().split(/\s+/)[0]).filter(Boolean));
const source = ['_shared/guards.mjs', '_shared/supabase.mjs', 'api/accounts.mjs', 'api/services.mjs', 'worker/handler.mjs'].map(f => read('backend/supabase/functions/' + f)).join('\n');
const used = [...source.matchAll(/(?:rpc\(|rpcAs\([^,]+, |queued\(ctx, req, |asCaller\(ctx, who, )'([a-z_]+)', \{([^}]*)\}/g)]
  .map(m => [m[1], [...m[2].matchAll(/\b(p_[a-z_]+)\b/g)].map(x => x[1])]);
used.push(['join_classroom', ['p_lesson']], ['start_classroom', ['p_lesson']]);
for (const [name, args] of used) check(paramsOf(name).some(have => args.every(a => have.includes(a))), `the database has ${name}(${args.join(', ')})`);

const spec = read('docs/restructure/openapi.yaml');
const documented = [];
let path = null;
for (const line of spec.split(/\r?\n/)) {
  const p = /^ {2}(\/\S+):$/.exec(line); if (p) path = p[1].replace(/\{\w+\}/, '{id}');
  const m = /^ {4}(get|post|put|patch|delete):$/.exec(line); if (m && path && !path.startsWith('/rpc/') && path !== '/ai/tutor') documented.push(`${m[1].toUpperCase()} ${path}`);
}
const served = ROUTES.map(([m, p]) => `${m} ${p}`);
check(documented.filter(d => !served.includes(d)).length === 0, 'every documented address is served: missing ' + documented.filter(d => !served.includes(d)).join(', '));
check(served.filter(d => !documented.includes(d)).length === 0, 'every served address is documented: extra ' + served.filter(d => !documented.includes(d)).join(', '));
const contract = JSON.parse(read('packages/contracts/errors.json'));
check(JSON.stringify(contract.codes) === JSON.stringify(CODES), 'the error codes are the ones in packages/contracts/errors.json');

console.log(failed ? `\n${failed} FAILED` : '\nAPI tests passed');
process.exit(failed ? 1 : 0);
