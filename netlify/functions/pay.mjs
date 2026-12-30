// Online checkout for tutor-course fees (phase 14), through Chapa's hosted payment page. Off until the Supademy team switches it on
// (Administration → Payments) and these are set in Netlify: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, CHAPA_SECRET_KEY, CHAPA_WEBHOOK_SECRET.
// Optional: SITE_URL (the site's address; otherwise the address of the request).
//
// POST /api/pay  X-Brana-Auth: <Supabase access token>   { action: "checkout", payment_id }   → { checkout_url }
// POST /api/pay  header chapa-signature or x-chapa-signature (Chapa's webhook)                  → the payment is checked with Chapa itself
// GET  /api/pay?trx_ref=ask-…  (Chapa's callback)                                              → the same check
//
// A payment becomes "paid" only here, only after Chapa itself says "success" for that reference with the same amount and currency;
// the database refuses the news from anyone but this function (record_payment_result is for the service role only).
// Supademy sends Chapa no name, email or phone number of a family. NOT yet tried against Chapa's live service.
import { logError } from '../lib/report.mjs';
import { createHmac, timingSafeEqual } from 'node:crypto';

const normUrl = u => { u = String(u || '').trim(); const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(u); if (m) return `https://${m[1].toLowerCase()}.supabase.co`; const d = /supabase\.com\/dashboard\/project\/([a-z0-9]+)/i.exec(u); if (d) return `https://${d[1].toLowerCase()}.supabase.co`; return u.replace(/\/+$/, ''); };
const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i, TXREF = /^ask-[0-9a-f]{32}$/;
const CHAPA = 'https://api.chapa.co/v1';

export const sameSignature = (secret, raw, given) => {
  if (!secret || !given) return false;
  const want = createHmac('sha256', secret).update(raw).digest('hex'), a = Buffer.from(want), b = Buffer.from(String(given).trim().toLowerCase());
  return a.length === b.length && timingSafeEqual(a, b);
};

export const handle = async (req, env = process.env, fetchFn = fetch) => {
  const SB = normUrl(env.SUPABASE_URL), KEY = String(env.SUPABASE_SERVICE_ROLE_KEY || '').trim(), SECRET = String(env.CHAPA_SECRET_KEY || '').trim(), HOOK = String(env.CHAPA_WEBHOOK_SECRET || '').trim();
  const sb = (path, opt = {}) => fetchFn(SB + path, { ...opt, headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, 'Content-Type': 'application/json', ...(opt.headers || {}) } });
  if (!SB || !KEY) return json({ error: 'Online payment is not set up on this site.' }, 503);
  const url = new URL(req.url), origin = String(env.SITE_URL || '').replace(/\/+$/, '') || url.origin;
  const on = async () => { const r = await sb('/rest/v1/app_settings?key=eq.payments&select=value'); const rows = r.ok ? await r.json() : []; return !!(rows[0] && rows[0].value && rows[0].value.chapa); };

  // Ask Chapa what happened to a reference, then tell the database. Nothing is believed that Chapa did not say itself.
  const settle = async ref => {
    if (!TXREF.test(ref || '')) return json({ error: 'Unknown payment' }, 400);
    if (!SECRET) return json({ error: 'Online payment is not set up on this site.' }, 503);
    const v = await fetchFn(`${CHAPA}/transaction/verify/${encodeURIComponent(ref)}`, { headers: { Authorization: `Bearer ${SECRET}` } });
    const body = await v.json().catch(() => null), d = body && body.data;
    if (!v.ok || !d) return json({ status: 'unknown' }, v.status === 404 ? 200 : 502);
    const state = String(d.status || '').toLowerCase();
    if (state === 'pending') return json({ status: 'pending' });
    const paid = state === 'success' && (!d.tx_ref || d.tx_ref === ref);
    const r = await sb('/rest/v1/rpc/record_payment_result', { method: 'POST', body: JSON.stringify({ p_tx_ref: ref, p_paid: paid, p_provider_ref: String(d.reference || d.ref_id || '').slice(0, 200), p_amount_minor: Math.round(parseFloat(d.amount) * 100), p_currency: String(d.currency || 'ETB').toUpperCase() }) });
    if (!r.ok) return json({ error: 'Could not record the payment' }, 500);
    return json({ status: await r.json() });
  };

  if (req.method === 'GET') return settle(url.searchParams.get('trx_ref') || url.searchParams.get('tx_ref'));
  if (req.method !== 'POST') return json({ error: 'Use POST' }, 405);

  const sig = req.headers.get('chapa-signature') || req.headers.get('x-chapa-signature');
  if (sig) {     // Chapa's webhook: the body is signed with our webhook secret
    const raw = await req.text();
    if (!sameSignature(HOOK, raw, sig)) return json({ error: 'Bad signature' }, 401);
    let b = null; try { b = JSON.parse(raw); } catch (e) { return json({ error: 'Bad body' }, 400); }
    return settle(b && (b.tx_ref || b.trx_ref));
  }

  // A family starts checkout for a payment of theirs
  const token = (req.headers.get('x-brana-auth') || '').trim();
  let b = null; try { b = await req.json(); } catch (e) { return json({ error: 'Bad request' }, 400); }
  if (!b || b.action !== 'checkout' || !UUID.test(b.payment_id || '')) return json({ error: 'Bad request' }, 400);
  if (!token) return json({ error: 'Please log in' }, 401);
  const who = await fetchFn(SB + '/auth/v1/user', { headers: { apikey: KEY, Authorization: `Bearer ${token}` } });
  if (!who.ok) return json({ error: 'Please log in again' }, 401);
  const user = await who.json();
  if (!(await on())) return json({ error: 'Online checkout is switched off. Ask the Supademy team.' }, 503);
  if (!SECRET) return json({ error: 'Online payment is not set up on this site.' }, 503);
  const r = await sb(`/rest/v1/payments?id=eq.${b.payment_id}&select=id,payer_id,provider,status,amount_minor,currency,tx_ref,course_id`);
  const p = (r.ok ? await r.json() : [])[0];
  if (!p || p.payer_id !== user.id || p.provider !== 'chapa' || p.status !== 'pending') return json({ error: 'Payment not found' }, 404);
  const init = await fetchFn(`${CHAPA}/transaction/initialize`, { method: 'POST', headers: { Authorization: `Bearer ${SECRET}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ amount: (p.amount_minor / 100).toFixed(2), currency: p.currency, tx_ref: p.tx_ref, callback_url: `${origin}/api/pay`, return_url: `${origin}/${p.course_id ? '#tutor-course/' + p.course_id : '#my/tutors/mine'}`, customization: { title: 'Supademy' } }) });
  const out = await init.json().catch(() => null);
  const link = out && out.data && out.data.checkout_url;
  if (!init.ok || !link || !/^https:\/\//.test(link)) return json({ error: 'The payment page could not be opened. Try again in a minute.' }, 502);
  return json({ checkout_url: link });
};

export default async req => {
  try { return await handle(req); }
  catch (e) { logError('pay', e); return json({ error: 'Server error: ' + (e && e.message ? e.message : String(e)) }, 500); }
};
export const config = { path: '/api/pay' };
