// Askolar push sender: a Supabase Edge Function. It does nothing until you turn it on. See backend/supabase/functions/send-push/README.md.
//
// It reads the "push_outbox" (filled by a database trigger when a notification is written for someone who has a phone registered and has push on
// for that kind), writes each notification in the person's own language (render_notification), and sends it through Firebase Cloud Messaging.
// Nothing here is called by the website or the app. It is started on a timer by you (a Supabase cron job) or by a database webhook.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { buildMessage, classifyFcm, outcome, safeEqual, b64url, pemToDer, jwtClaims, parseServiceAccount } from './push.js';

const BATCH = 40;
const MAX_ATTEMPTS = 5;

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store' } });

let cached: { token: string; until: number } | null = null;
async function accessToken(sa: { client_email: string; private_key: string }): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cached && cached.until - 60 > now) return cached.token;
  const head = b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = b64url(JSON.stringify(jwtClaims(sa, now)));
  const key = await crypto.subtle.importKey('pkcs8', pemToDer(sa.private_key), { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(`${head}.${claims}`));
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: `${head}.${claims}.${b64url(sig)}` }),
  });
  if (!res.ok) throw new Error(`Google sign-in for push failed (${res.status})`);
  const j = await res.json();
  cached = { token: j.access_token, until: now + (j.expires_in ?? 3600) };
  return cached.token;
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);

  // The platform lets anyone with the public key call a function, so this function has its own secret.
  const secret = Deno.env.get('PUSH_SECRET') ?? '';
  if (!secret) return json({ configured: false, why: 'PUSH_SECRET is not set' }, 503);
  if (!safeEqual(req.headers.get('x-push-secret') ?? '', secret)) return json({ error: 'not allowed' }, 401);

  const projectId = Deno.env.get('FCM_PROJECT_ID') ?? '';
  const sa = parseServiceAccount(Deno.env.get('FCM_SERVICE_ACCOUNT') ?? '');
  if (!projectId || !sa) return json({ configured: false, why: 'FCM_PROJECT_ID or FCM_SERVICE_ACCOUNT is missing or not usable', sent: 0 });

  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false, autoRefreshToken: false } });

  // The switch in the database. Off means off: nothing is read, nothing is sent, and the rows stay where they are.
  const { data: sw } = await db.from('app_settings').select('value').eq('key', 'push_enabled').maybeSingle();
  if (sw?.value !== true) return json({ configured: true, enabled: false, sent: 0 });

  const { data: rows, error } = await db.from('push_outbox').select('id, notification_id, user_id, attempts').eq('status', 'pending').lt('attempts', MAX_ATTEMPTS).order('created_at').limit(BATCH);
  if (error) return json({ error: 'could not read the outbox' }, 500);

  let sent = 0, skipped = 0, failed = 0, retry = 0;
  let bearer: string;
  try { bearer = await accessToken(sa); } catch { return json({ configured: true, enabled: true, sent: 0, error: 'could not sign in to Firebase' }, 502); }

  for (const row of rows ?? []) {
    const { data: n } = await db.rpc('render_notification', { p_id: row.notification_id });
    const note = Array.isArray(n) ? n[0] : n;
    const { data: tokens } = await db.from('device_tokens').select('token').eq('user_id', row.user_id);
    const results: string[] = [];
    if (note) {
      for (const t of tokens ?? []) {
        let verdict = 'retry';
        try {
          const res = await fetch(`https://fcm.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/messages:send`, {
            method: 'POST',
            headers: { authorization: `Bearer ${bearer}`, 'content-type': 'application/json' },
            body: JSON.stringify(buildMessage(t.token, note)),
          });
          verdict = classifyFcm(res.status, res.ok ? null : await res.json().catch(() => null));
        } catch { verdict = 'retry'; }
        if (verdict === 'stop') return json({ configured: true, enabled: true, sent, error: 'Firebase refused our key or project; nothing else was tried' }, 502);
        if (verdict === 'dead') await db.from('device_tokens').delete().eq('token', t.token);
        results.push(verdict);
      }
    }
    const out = outcome(note ? results : [], row.attempts, MAX_ATTEMPTS);
    await db.from('push_outbox').update({ status: out.status, error: out.error, attempts: row.attempts + 1, sent_at: out.status === 'sent' ? new Date().toISOString() : null }).eq('id', row.id);
    if (out.status === 'sent') sent++; else if (out.status === 'skipped') skipped++; else if (out.status === 'failed') failed++; else retry++;
  }
  return json({ configured: true, enabled: true, sent, skipped, failed, retry });
});
