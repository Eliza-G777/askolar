// Payments, the live classroom, slow jobs and error reports. Payments and classroom are carried over from
// netlify/functions/{pay,classroom}.mjs with the same rules.
import { ApiError, UUID, json, readText, parseJson, hmacHex, sameText, scrub } from '../_shared/http.mjs';
import { signedIn, limit } from '../_shared/guards.mjs';

const CHAPA = 'https://api.chapa.co/v1';
const TXREF = /^ask-[0-9a-f]{32}$/;
const secretOf = env => String(env.CHAPA_SECRET_KEY || '').trim();
const payReady = ctx => { if (!ctx.db.ready || !secretOf(ctx.env)) throw new ApiError('not_enabled', 'Online payment is not set up on this site.'); };

// Ask Chapa what happened to a reference, then tell the database. Nothing is believed that Chapa did not say itself,
// and the database records a result once: the same news twice changes nothing.
const settle = async (ctx, ref) => {
  if (!TXREF.test(ref || '')) throw new ApiError('invalid', 'Unknown payment.');
  const v = await ctx.fetch(`${CHAPA}/transaction/verify/${encodeURIComponent(ref)}`, { headers: { Authorization: `Bearer ${secretOf(ctx.env)}` } });
  const d = (await v.json().catch(() => null))?.data;
  if (!v.ok || !d) {
    if (v.status === 404) return json({ status: 'unknown' });
    throw new ApiError('unavailable', 'The payment service did not answer. Please try again in a minute.');
  }
  const state = String(d.status || '').toLowerCase();
  if (state === 'pending') return json({ status: 'pending' });
  const paid = state === 'success' && (!d.tx_ref || d.tx_ref === ref);
  const status = await ctx.db.rpc('record_payment_result', { p_tx_ref: ref, p_paid: paid, p_provider_ref: String(d.reference || d.ref_id || '').slice(0, 200),
    p_amount_minor: Math.round(parseFloat(d.amount) * 100) || null, p_currency: String(d.currency || 'ETB') });
  return json({ status });
};

export const checkout = async (ctx, req) => {
  payReady(ctx);
  const who = await signedIn(ctx, req);
  await limit(ctx, req, 'checkout', [[60, 6], [3600, 30]], who.id);
  const b = parseJson(await readText(req));
  if (!UUID.test(b.payment_id || '')) throw new ApiError('invalid', 'Which payment?');
  if (!(await ctx.db.settingOf('payments'))?.chapa) throw new ApiError('not_enabled', 'Online checkout is switched off. Ask the Askolar team.');
  const p = await ctx.db.one(`/rest/v1/payments?id=eq.${b.payment_id}&select=id,payer_id,provider,status,amount_minor,currency,tx_ref,course_id`);
  if (!p || p.payer_id !== who.id || p.provider !== 'chapa' || p.status !== 'pending') throw new ApiError('not_found', 'Payment not found.');
  const site = String(ctx.env.SITE_URL || '').replace(/\/+$/, '');
  if (!site) throw new ApiError('not_enabled', 'Set the SITE_URL secret for this server.');
  const api = String(ctx.env.PUBLIC_API_URL || `${ctx.db.url}/functions/v1/api/v1`).replace(/\/+$/, '');
  const init = await ctx.fetch(`${CHAPA}/transaction/initialize`, { method: 'POST', headers: { Authorization: `Bearer ${secretOf(ctx.env)}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ amount: (p.amount_minor / 100).toFixed(2), currency: p.currency, tx_ref: p.tx_ref, callback_url: `${api}/payments/return`, return_url: `${site}/${p.course_id ? '#tutor-course/' + p.course_id : '#my/tutors/mine'}`,
      customization: { title: 'Askolar', description: p.course_id ? 'Course fee' : 'Tutoring fee' } }) });
  const link = (await init.json().catch(() => null))?.data?.checkout_url;
  if (!init.ok || !link || !/^https:\/\//.test(link)) throw new ApiError('payment_failed', 'The payment page could not be opened. Try again in a minute.');
  return json({ checkout_url: link });
};

export const paymentReturn = async (ctx, req) => {
  payReady(ctx);
  await limit(ctx, req, 'payment-return', [[60, 120]]);
  const q = new URL(req.url).searchParams;
  return settle(ctx, q.get('trx_ref') || q.get('tx_ref'));
};

export const chapaWebhook = async (ctx, req) => {
  payReady(ctx);
  const raw = await readText(req);
  const given = String(req.headers.get('chapa-signature') || req.headers.get('x-chapa-signature') || '').trim().toLowerCase();
  const hook = String(ctx.env.CHAPA_WEBHOOK_SECRET || '').trim();
  if (!hook || !given || !sameText(await hmacHex(hook, raw), given)) throw new ApiError('unauthenticated', 'Bad signature.');
  const b = parseJson(raw);
  return settle(ctx, b.tx_ref || b.trx_ref);
};

// ---------- the live classroom ----------
const HOST = /^[a-z0-9]([a-z0-9.-]{0,251}[a-z0-9])?(:\d{2,5})?$/i;
const b64url = bytes => btoa(String.fromCharCode(...bytes)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const b64json = o => b64url(new TextEncoder().encode(JSON.stringify(o)));

// HS256 token for a self-hosted Jitsi. The host moderates; nobody else does.
export const jitsiToken = async ({ appId, secret, aud = 'jitsi', domain, room, name, host, endsAt, now = Math.floor(Date.now() / 1000) }) => {
  const head = b64json({ alg: 'HS256', typ: 'JWT' });
  const body = b64json({ iss: appId, aud, sub: domain, room, nbf: now - 10, exp: Math.min(endsAt, now + 4 * 3600), moderator: !!host, context: { user: { name, moderator: !!host } } });
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return `${head}.${body}.${b64url(new Uint8Array(await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(`${head}.${body}`))))}`;
};

const classroom = action => async (ctx, req, { id }) => {
  if (!ctx.db.url || !ctx.db.anon) throw new ApiError('not_enabled', 'The classroom is not set up on this site.');
  const who = await signedIn(ctx, req);
  if (!UUID.test(id)) throw new ApiError('not_found', 'Class not found.');
  // the database answers as the person who asked, so its own rules decide
  const r = await ctx.db.rpcAs(who.token, action === 'start' ? 'start_classroom' : 'join_classroom', { p_lesson: id });
  const out = await r.json().catch(() => null);
  if (!r.ok || !out || !out.room) throw new ApiError(r.status === 401 ? 'unauthenticated' : 'forbidden', (out && out.message) || 'You cannot join this class.');
  const domain = String(ctx.env.JITSI_DOMAIN || 'meet.jit.si').trim().toLowerCase();
  if (!HOST.test(domain)) throw new ApiError('not_enabled', 'The video server address is not valid.');
  const appId = String(ctx.env.JITSI_APP_ID || '').trim(), secret = String(ctx.env.JITSI_APP_SECRET || '').trim(), secure = !!(appId && secret);
  let url = `https://${domain}/${encodeURIComponent(out.room)}`;
  if (secure) url += '?jwt=' + await jitsiToken({ appId, secret, aud: ctx.env.JITSI_AUD || 'jitsi', domain: domain.replace(/:\d+$/, ''), room: out.room, name: out.name,
    host: out.role === 'host', endsAt: Math.floor(Date.parse(out.started_at) / 1000) + 4 * 3600 });
  return json({ url, room: out.room, role: out.role, name: out.name, started_at: out.started_at, public_server: !secure });
};
export const joinClassroom = classroom('join');
export const startClassroom = classroom('start');

// ---------- slow jobs: the database says who may queue them, and the worker does them ----------
const asCaller = async (ctx, who, name, args) => {
  const r = await ctx.db.rpcAs(who.token, name, args);
  const out = await r.json().catch(() => null);
  if (r.ok) return out;
  if (out && out.code === 'P0001') throw new ApiError('forbidden', out.message);
  throw new ApiError('unavailable', 'This is not ready on this site yet.');
};
const queued = async (ctx, req, rpc, args) => {
  const who = await signedIn(ctx, req);
  await limit(ctx, req, 'jobs', [[3600, 60]], who.id);
  const id = await asCaller(ctx, who, rpc, args);
  return json(await asCaller(ctx, who, 'job_status', { p_id: id }), 202);
};
export const publishReportCards = async (ctx, req) => {
  const b = parseJson(await readText(req));
  if (!UUID.test(b.term_id || '') || (b.section_id && !UUID.test(b.section_id))) throw new ApiError('invalid', 'Which term?');
  return queued(ctx, req, 'enqueue_report_cards', { p_term: b.term_id, p_section: b.section_id || null, p_publish: b.publish !== false });
};
export const issueCertificates = async (ctx, req, { id }) => {
  if (!UUID.test(id)) throw new ApiError('not_found', 'Competition not found.');
  return queued(ctx, req, 'enqueue_certificates', { p_comp: id });
};
export const getJob = async (ctx, req, { id }) => {
  const who = await signedIn(ctx, req);
  if (!UUID.test(id)) throw new ApiError('not_found', 'Job not found.');
  const job = await asCaller(ctx, who, 'job_status', { p_id: id });
  if (!job) throw new ApiError('not_found', 'Job not found.');
  return json(job);
};

// ---------- browser error reports ----------
const nothing = () => new Response(null, { status: 204, headers: { 'Cache-Control': 'no-store' } });
export const reports = async (ctx, req) => {
  if (String(ctx.env.ERROR_REPORTING || '').trim().toLowerCase() !== 'on') return nothing();
  await limit(ctx, req, 'reports', [[60, 30]]);
  const raw = await readText(req);
  if (raw.length > 2000) return nothing();
  const b = parseJson(raw);
  ctx.log('[askolar-error]', JSON.stringify({ side: 'browser', kind: scrub(b.kind, 20), message: scrub(b.message, 200), source: scrub(String(b.source || '').split('/').pop().split('?')[0], 60),
    line: Number(b.line) || 0, route: scrub(String(b.route || '').split('/').slice(0, 3).join('/'), 60), v: scrub(b.v, 20) }));
  return nothing();
};
