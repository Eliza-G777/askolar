// Tests for the two Netlify functions of v3.1 (netlify/functions/pay.mjs and classroom.mjs), with a pretend database and a pretend Chapa.
//   node tests/tools/pay_classroom_test.mjs
import { createHmac, createVerify, generateKeyPairSync } from 'node:crypto';
import { handle as pay, sameSignature } from '../../netlify/functions/pay.mjs';
import { handle as room, sign } from '../../netlify/functions/classroom.mjs';

let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const ENV = { SUPABASE_URL: 'https://abc.supabase.co', SUPABASE_SERVICE_ROLE_KEY: 'service', CHAPA_SECRET_KEY: 'CHASECK-test', CHAPA_WEBHOOK_SECRET: 'hook-secret' };
const REF = 'ask-' + 'a'.repeat(32), PID = '11111111-1111-4111-8111-111111111111', LID = '22222222-2222-4222-8222-222222222222';
const J = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'Content-Type': 'application/json' } });

// a pretend world: who is logged in, what the payment row says, what Chapa answers; and a log of what was called
const world = ({ chapaOn = true, payer = 'user-1', status = 'pending', verify = { status: 'success', data: { status: 'success', tx_ref: REF, amount: '250.00', currency: 'ETB', reference: 'CH1' } }, rpcRoom = null, course = '33333333-3333-4333-8333-333333333333' } = {}) => {
  const calls = [];
  const f = async (url, opt = {}) => {
    url = String(url); calls.push({ url, opt });
    if (url.endsWith('/auth/v1/user')) return /Bearer good/.test(opt.headers.Authorization) ? J({ id: 'user-1' }) : J({}, 401);
    if (url.includes('/rest/v1/app_settings')) return J([{ value: { chapa: chapaOn } }]);
    if (url.includes('/rest/v1/payments')) return J([{ id: PID, payer_id: payer, provider: 'chapa', status, amount_minor: 25000, currency: 'ETB', tx_ref: REF, course_id: course }]);
    if (url.includes('/rest/v1/rpc/record_payment_result')) return J('paid');
    if (url.includes('/rest/v1/rpc/')) return rpcRoom ? J(rpcRoom) : J({ message: 'This class is not live.' }, 400);
    if (url.includes('/transaction/initialize')) return J({ status: 'success', data: { checkout_url: 'https://checkout.chapa.co/x' } });
    if (url.includes('/transaction/verify/')) return J(verify);
    return J({}, 404);
  };
  return { f, calls, recorded: () => calls.filter(c => c.url.includes('record_payment_result')).map(c => JSON.parse(c.opt.body)) };
};
const post = (body, headers = {}) => new Request('https://askolar.test/api/pay', { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers }, body: typeof body === 'string' ? body : JSON.stringify(body) });
const hook = (body, secret = ENV.CHAPA_WEBHOOK_SECRET, name = 'x-chapa-signature') => { const raw = JSON.stringify(body); return post(raw, { [name]: createHmac('sha256', secret).update(raw).digest('hex') }); };

// ---------- checkout ----------
let w = world();
check((await pay(post({ action: 'checkout', payment_id: PID }), ENV, w.f)).status === 401, 'checkout needs a login');
check((await pay(post({ action: 'checkout', payment_id: PID }, { 'x-brana-auth': 'bad' }), ENV, w.f)).status === 401, 'checkout refuses a bad login');
check((await pay(post({ action: 'checkout', payment_id: 'nope' }, { 'x-brana-auth': 'good' }), ENV, w.f)).status === 400, 'checkout refuses a payment id that is not an id');
let r = await pay(post({ action: 'checkout', payment_id: PID }, { 'x-brana-auth': 'good' }), ENV, w.f);
check(r.status === 200 && (await r.json()).checkout_url === 'https://checkout.chapa.co/x', 'checkout opens the provider page');
const init = w.calls.find(c => c.url.includes('/transaction/initialize')), sent = JSON.parse(init.opt.body);
check(sent.amount === '250.00' && sent.currency === 'ETB' && sent.tx_ref === REF, 'the amount, currency and reference come from the database');
check(!/email|first_name|last_name|phone/i.test(init.opt.body), 'no name, email or phone number of a family is sent to the provider');
check(init.opt.headers.Authorization === 'Bearer CHASECK-test' && !/CHASECK/.test(JSON.stringify(sent)), 'the secret key is only in the header');
check((await pay(post({ action: 'checkout', payment_id: PID }, { 'x-brana-auth': 'good' }), ENV, world({ payer: 'someone-else' }).f)).status === 404, 'checkout refuses someone else\'s payment');
check((await pay(post({ action: 'checkout', payment_id: PID }, { 'x-brana-auth': 'good' }), ENV, world({ status: 'paid' }).f)).status === 404, 'and a payment that is not waiting');
check((await pay(post({ action: 'checkout', payment_id: PID }, { 'x-brana-auth': 'good' }), ENV, world({ chapaOn: false }).f)).status === 503, 'checkout is refused while the Supademy team has it off');
check((await pay(post({ action: 'checkout', payment_id: PID }, { 'x-brana-auth': 'good' }), { ...ENV, CHAPA_SECRET_KEY: '' }, w.f)).status === 503, 'checkout is refused without a provider key');

// a tutoring session's fee has no course: the family comes back to their own sessions
const se = world({ course: null });
check((await pay(post({ action: 'checkout', payment_id: PID }, { 'x-brana-auth': 'good' }), ENV, se.f)).status === 200, 'checkout opens for a session fee');
check(JSON.parse(se.calls.find(c => c.url.includes('/transaction/initialize')).opt.body).return_url === 'https://askolar.test/#my/tutors/mine' && sent.return_url.includes('#tutor-course/3333'), 'the family is sent back to what they paid for');

// ---------- the provider's news ----------
check(sameSignature('s', 'body', createHmac('sha256', 's').update('body').digest('hex')) && !sameSignature('s', 'body', 'abc') && !sameSignature('', 'body', 'abc'), 'signatures are compared exactly');
w = world();
check((await pay(post({ tx_ref: REF }, { 'x-chapa-signature': 'deadbeef' }), ENV, w.f)).status === 401 && !w.recorded().length, 'a webhook with a wrong signature changes nothing');
check((await pay(hook({ tx_ref: REF }, 'wrong-secret'), ENV, w.f)).status === 401 && !w.recorded().length, 'a webhook signed with another secret changes nothing');
r = await pay(hook({ tx_ref: REF }), ENV, w.f);
check(r.status === 200 && w.recorded().length === 1 && w.recorded()[0].p_paid === true && w.recorded()[0].p_amount_minor === 25000 && w.recorded()[0].p_tx_ref === REF, 'a signed webhook is checked with Chapa and then recorded as paid');
w = world(); await pay(hook({ trx_ref: REF }, ENV.CHAPA_WEBHOOK_SECRET, 'chapa-signature'), ENV, w.f);
check(w.recorded().length === 1, 'the other signature header name works too');
w = world({ verify: { status: 'success', data: { status: 'failed', tx_ref: REF, amount: '250.00', currency: 'ETB' } } }); await pay(hook({ tx_ref: REF }), ENV, w.f);
check(w.recorded().length === 1 && w.recorded()[0].p_paid === false, 'when Chapa says it failed, it is recorded as failed even if the webhook said success');
w = world({ verify: { status: 'success', data: { status: 'pending', tx_ref: REF, amount: '250.00' } } }); r = await pay(hook({ tx_ref: REF }), ENV, w.f);
check(!w.recorded().length && (await r.json()).status === 'pending', 'a payment Chapa says is still pending is left alone');
w = world({ verify: { status: 'success', data: { status: 'success', tx_ref: 'ask-' + 'b'.repeat(32), amount: '250.00', currency: 'ETB' } } }); await pay(hook({ tx_ref: REF }), ENV, w.f);
check(w.recorded()[0].p_paid === false, 'an answer about another reference is not trusted');
w = world({ verify: { status: 'success', data: { status: 'success', tx_ref: REF, amount: '1.00', currency: 'ETB' } } }); await pay(hook({ tx_ref: REF }), ENV, w.f);
check(w.recorded()[0].p_amount_minor === 100, 'the amount Chapa reports is passed on, so the database can refuse a short payment');
w = world(); r = await pay(hook({ tx_ref: '../../rest/v1/profiles' }), ENV, w.f);
check(r.status === 400 && !w.calls.some(c => c.url.includes('verify')), 'a reference that is not one of ours is not looked up');
// the callback address needs no login or signature, so it must never believe its own query string
w = world({ verify: { status: 'success', data: { status: 'failed', tx_ref: REF, amount: '250.00', currency: 'ETB' } } });
await pay(new Request(`https://askolar.test/api/pay?trx_ref=${REF}&status=success`), ENV, w.f);
check(w.recorded().length === 1 && w.recorded()[0].p_paid === false, 'the callback address asks Chapa and ignores "status=success" in its own address');
check((await pay(new Request('https://askolar.test/api/pay', { method: 'PUT' }), ENV, w.f)).status === 405, 'other methods are refused');

// ---------- the classroom ----------
const LIVE = { room: 'askolar-' + 'c'.repeat(32), started_at: new Date().toISOString(), role: 'student', name: 'Abebe K.' };
const rq = (body, headers = { 'x-brana-auth': 'tok' }) => new Request('https://askolar.test/api/classroom', { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers }, body: JSON.stringify(body) });
w = world({ rpcRoom: LIVE });
r = await room(rq({ action: 'join', lesson_id: LID }), { SUPABASE_URL: ENV.SUPABASE_URL, SUPABASE_ANON_KEY: 'anon' }, w.f);
let o = await r.json();
check(r.status === 200 && o.url === `https://meet.jit.si/${LIVE.room}` && o.public_server === true && !o.url.includes('jwt'), 'a public video server gets a plain address');
check(o.own_window === true, 'and its call opens in its own window, because it may not stand inside our page');
const call = w.calls[0];
check(call.url.endsWith('/rest/v1/rpc/join_classroom') && call.opt.headers.Authorization === 'Bearer tok' && call.opt.headers.apikey === 'anon', 'the database is asked as the person who asked, with the public key');
check(w.calls.length === 1, 'nothing else is called');
w = world({ rpcRoom: LIVE }); await room(rq({ action: 'start', lesson_id: LID }), ENV, w.f);
check(w.calls[0].url.endsWith('/rpc/start_classroom'), 'starting calls start_classroom');
r = await room(rq({ action: 'join', lesson_id: LID }), ENV, world().f);
check(r.status === 403 && /not live/.test((await r.json()).error), 'when the database says no, the person is told why and gets no address');
check((await room(rq({ action: 'join', lesson_id: LID }, {}), ENV, w.f)).status === 401, 'joining needs a login');
check((await room(rq({ action: 'join', lesson_id: 'x' }), ENV, w.f)).status === 400 && (await room(rq({ action: 'delete', lesson_id: LID }), ENV, w.f)).status === 400, 'bad requests are refused');
check((await room(rq({ action: 'join', lesson_id: LID }), { ...ENV, JITSI_DOMAIN: 'evil.com/../x' }, world({ rpcRoom: LIVE }).f)).status === 503, 'a video server address that is not a host name is refused');
const SEC = { ...ENV, JITSI_DOMAIN: 'video.askolar.example', JITSI_APP_ID: 'askolar', JITSI_APP_SECRET: 'jitsi-secret' };
r = await room(rq({ action: 'join', lesson_id: LID }), SEC, world({ rpcRoom: LIVE }).f); o = await r.json();
const jwt = new URL(o.url).searchParams.get('jwt'), [h, p, sg] = (jwt || '..').split('.'), claims = jwt ? JSON.parse(Buffer.from(p, 'base64url')) : {};
check(o.url.startsWith('https://video.askolar.example/') && !!jwt && o.public_server === false && o.own_window === false, 'a self-hosted server gets a signed token, and stands inside the page');
check((await (await room(rq({ action: 'join', lesson_id: LID }), { ...ENV, JITSI_DOMAIN: 'video.askolar.example' }, world({ rpcRoom: LIVE }).f)).json()).own_window === false, 'an own server without tokens stands inside the page too');
check(sg === createHmac('sha256', 'jitsi-secret').update(`${h}.${p}`).digest('base64url'), 'the token is signed with the secret');
check(claims.room === LIVE.room && claims.iss === 'askolar' && claims.sub === 'video.askolar.example' && claims.context.user.name === 'Abebe K.' && claims.moderator === false && claims.context.user.moderator === false, 'a student is not a moderator, and the token names one room');
check(claims.exp - claims.nbf <= 4 * 3600 + 20 && claims.exp > claims.nbf, 'the token ends with the class (4 hours at most)');
r = await room(rq({ action: 'start', lesson_id: LID }), SEC, world({ rpcRoom: { ...LIVE, role: 'host', name: 'Mekdes T.' } }).f); o = await r.json();
check(JSON.parse(Buffer.from(new URL(o.url).searchParams.get('jwt').split('.')[1], 'base64url')).moderator === true, 'the host is the moderator');
check(!JSON.stringify(claims).includes('@') && !('email' in (claims.context.user)), 'the token carries no email address');
check(sign({ appId: 'a', secret: 's', domain: 'd', room: 'r', name: 'n', host: false, endsAt: 1, now: 1000 }).split('.').length === 3, 'sign makes a three-part token');

// Jitsi's paid service
const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 }), KEYTEXT = privateKey.export({ type: 'pkcs8', format: 'pem' });
const JAAS = { ...SEC, JAAS_APP_ID: 'vpaas-magic-cookie-abc', JAAS_KEY_ID: 'k1', JAAS_PRIVATE_KEY: KEYTEXT.replace(/\n/g, '\\n') };   // Netlify keeps a key on one line
r = await room(rq({ action: 'join', lesson_id: LID }), JAAS, world({ rpcRoom: LIVE }).f); o = await r.json();
const jt = new URL(o.url).searchParams.get('jwt'), [jh, jp, js] = jt.split('.'), jc = JSON.parse(Buffer.from(jp, 'base64url'));
check(o.url.startsWith(`https://8x8.vc/vpaas-magic-cookie-abc/${LIVE.room}?jwt=`) && o.own_window === false && o.public_server === false, 'the paid service comes before the other server, and stands inside the page');
check(JSON.parse(Buffer.from(jh, 'base64url')).kid === 'vpaas-magic-cookie-abc/k1' && createVerify('RSA-SHA256').update(`${jh}.${jp}`).verify(publicKey, Buffer.from(js, 'base64url')), 'its token is signed with the private key and names it');
check(jc.iss === 'chat' && jc.aud === 'jitsi' && jc.sub === 'vpaas-magic-cookie-abc' && jc.room === LIVE.room && jc.context.user.moderator === 'false' && Object.values(jc.context.features).every(x => x === 'false'), 'a student cannot moderate, and nobody can record or stream');
check(jc.exp - jc.nbf <= 4 * 3600 + 20 && !JSON.stringify(jc).includes('@'), 'it ends with the class and carries no email address');
r = await room(rq({ action: 'start', lesson_id: LID }), { ...JAAS, JAAS_PRIVATE_KEY: 'nonsense' }, world({ rpcRoom: LIVE }).f);
const why = await r.text(); check(r.status === 503 && !why.includes('nonsense'), 'a key that cannot be read is said to be so, without showing it');
r = await room(rq({ action: 'join', lesson_id: LID }), { ...JAAS, JAAS_PRIVATE_KEY: '' }, world({ rpcRoom: LIVE }).f); check((await r.json()).url.startsWith('https://video.askolar.example/'), 'without all three settings the other server is used');

console.log(failed ? `\n${failed} failed` : '\nall checks passed');
process.exit(failed ? 1 : 0);
