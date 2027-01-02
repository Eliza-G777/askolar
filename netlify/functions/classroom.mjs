// The video address of a live class (phase 15). The database decides who may be in the class and gives the room name only then;
// this function turns it into an address on the video server and, when the Supademy team runs its own Jitsi server, a signed token.
// Needs: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY (or SUPABASE_ANON_KEY).
// Optional: JITSI_DOMAIN (default meet.jit.si, a public server: anyone with the address can enter, so the address is given only while a class is live),
//           JITSI_APP_ID + JITSI_APP_SECRET (a self-hosted Jitsi with token login: only holders of a signed token can enter, and only the host moderates),
//           JITSI_AUD (default "jitsi"),
//           JAAS_APP_ID + JAAS_KEY_ID + JAAS_PRIVATE_KEY (Jitsi's own paid service, "Jitsi as a Service"): used in place of JITSI_DOMAIN when all three are set.
// The free public servers no longer allow their calls inside another site, and may stop such a call after five minutes: then own_window is true and the page
// opens the call as a normal link in its own window. The lab, the whiteboard and the chat stay on the lecture's page.
//
// POST /api/classroom  X-Brana-Auth: <Supabase access token>   { action: "join" | "start", lesson_id }  → { url, room, role, name, started_at, public_server, own_window }
import { logError } from '../lib/report.mjs';
import { createHmac, createPrivateKey, createSign } from 'node:crypto';

const normUrl = u => { u = String(u || '').trim(); const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(u); if (m) return `https://${m[1].toLowerCase()}.supabase.co`; const d = /supabase\.com\/dashboard\/project\/([a-z0-9]+)/i.exec(u); if (d) return `https://${d[1].toLowerCase()}.supabase.co`; return u.replace(/\/+$/, ''); };
const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i, HOST = /^[a-z0-9]([a-z0-9.-]{0,251}[a-z0-9])?(:\d{2,5})?$/i;
const b64 = o => Buffer.from(typeof o === 'string' ? o : JSON.stringify(o)).toString('base64url');

// HS256 token for a self-hosted Jitsi (prosody token authentication). The host moderates; nobody else does.
export const sign = ({ appId, secret, aud = 'jitsi', domain, room, name, host, endsAt, now = Math.floor(Date.now() / 1000) }) => {
  const head = b64({ alg: 'HS256', typ: 'JWT' });
  const body = b64({ iss: appId, aud, sub: domain, room, nbf: now - 10, exp: Math.min(endsAt, now + 4 * 3600), moderator: !!host, context: { user: { name, moderator: !!host } } });
  return `${head}.${body}.${createHmac('sha256', secret).update(`${head}.${body}`).digest('base64url')}`;
};

// RS256 token for Jitsi as a Service: one room, one person, until the class ends. Recording, streaming and phone calls are off for everybody.
const pem = k => String(k || '').trim().replace(/^"|"$/g, '').replace(/\\n/g, '\n');
export const signJaas = ({ appId, keyId, key, room, name, host, endsAt, now = Math.floor(Date.now() / 1000) }) => {
  const head = b64({ alg: 'RS256', typ: 'JWT', kid: keyId.includes('/') ? keyId : `${appId}/${keyId}` });
  const body = b64({ iss: 'chat', aud: 'jitsi', sub: appId, room, nbf: now - 10, exp: Math.min(endsAt, now + 4 * 3600),
    context: { user: { name, moderator: host ? 'true' : 'false' }, features: { recording: 'false', livestreaming: 'false', transcription: 'false', 'outbound-call': 'false', 'sip-outbound-call': 'false' } } });
  return `${head}.${body}.${createSign('RSA-SHA256').update(`${head}.${body}`).sign(createPrivateKey(key)).toString('base64url')}`;
};
// public servers whose calls may not stand inside another site
const PUBLIC = /(^|\.)(meet\.jit\.si|jitsi\.org)$/i;

export const handle = async (req, env = process.env, fetchFn = fetch) => {
  const SB = normUrl(env.SUPABASE_URL), KEY = String(env.SUPABASE_ANON_KEY || env.SUPABASE_SERVICE_ROLE_KEY || '').trim();
  if (!SB || !KEY) return json({ error: 'The classroom is not set up on this site.' }, 503);
  if (req.method !== 'POST') return json({ error: 'Use POST' }, 405);
  const token = (req.headers.get('x-brana-auth') || '').trim();
  let b = null; try { b = await req.json(); } catch (e) { return json({ error: 'Bad request' }, 400); }
  if (!b || !['join', 'start'].includes(b.action) || !UUID.test(b.lesson_id || '')) return json({ error: 'Bad request' }, 400);
  if (!token) return json({ error: 'Please log in' }, 401);
  // the database answers as the person who asked, so its own rules decide
  const r = await fetchFn(`${SB}/rest/v1/rpc/${b.action === 'start' ? 'start_classroom' : 'join_classroom'}`, { method: 'POST', headers: { apikey: KEY, Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ p_lesson: b.lesson_id }) });
  const out = await r.json().catch(() => null);
  if (!r.ok || !out || !out.room) return json({ error: (out && out.message) || 'You cannot join this class.' }, r.status === 401 ? 401 : 403);
  const ends = Math.floor(Date.parse(out.started_at) / 1000) + 4 * 3600, who = { room: out.room, role: out.role, name: out.name, started_at: out.started_at };
  const jaas = { appId: String(env.JAAS_APP_ID || '').trim(), keyId: String(env.JAAS_KEY_ID || '').trim(), key: pem(env.JAAS_PRIVATE_KEY) };
  if (jaas.appId && jaas.keyId && jaas.key) {
    if (!/^[\w-]{1,120}$/.test(jaas.appId)) return json({ error: 'The video server address is not valid.' }, 503);
    let jwt; try { jwt = signJaas({ ...jaas, room: out.room, name: out.name, host: out.role === 'host', endsAt: ends }); } catch (e) { logError('classroom', new Error('JAAS_PRIVATE_KEY cannot be read')); return json({ error: 'The video service is not set up correctly. The Supademy team has to check its key.' }, 503); }
    return json({ ...who, url: `https://8x8.vc/${jaas.appId}/${encodeURIComponent(out.room)}?jwt=${jwt}`, public_server: false, own_window: false });
  }
  const domain = String(env.JITSI_DOMAIN || 'meet.jit.si').trim().toLowerCase();
  if (!HOST.test(domain)) return json({ error: 'The video server address is not valid.' }, 503);
  const appId = String(env.JITSI_APP_ID || '').trim(), secret = String(env.JITSI_APP_SECRET || '').trim(), secure = !!(appId && secret);
  let url = `https://${domain}/${encodeURIComponent(out.room)}`;
  if (secure) url += '?jwt=' + sign({ appId, secret, aud: env.JITSI_AUD || 'jitsi', domain: domain.replace(/:\d+$/, ''), room: out.room, name: out.name, host: out.role === 'host', endsAt: ends });
  return json({ ...who, url, public_server: !secure, own_window: PUBLIC.test(domain.replace(/:\d+$/, '')) });
};

export default async req => {
  try { return await handle(req); }
  catch (e) { logError('classroom', e); return json({ error: 'Server error: ' + (e && e.message ? e.message : String(e)) }, 500); }
};
export const config = { path: '/api/classroom' };
