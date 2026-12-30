// Tests the link of a book's PDF before a Supademy admin saves it (the library desk, assets/js/space/library-desk.js). It asks from the same
// place as the book reader's relay (book.mjs), so a link that passes here opens there.
//
// POST /api/book-check { url }   with the admin's login   → { ok: true, size, whole } or { ok: false, error }
//
// Only for Supademy admins: anyone else could use it to knock on other websites' doors.
// Needs: SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY (to read who is asking).
import { logError } from '../lib/report.mjs';
import { Refused, look } from '../lib/pdf-source.mjs';

const normUrl = u => { const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(String(u || '')); return m ? `https://${m[1].toLowerCase()}.supabase.co` : String(u || '').trim().replace(/\/+$/, ''); };
const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });

async function role(req, base, key) {
  const token = (req.headers.get('x-brana-auth') || req.headers.get('authorization') || '').replace(/^Bearer\s+/i, '').trim(); if (!token) return '';
  const who = await fetch(base + '/auth/v1/user', { headers: { apikey: key, Authorization: `Bearer ${token}` } }); if (!who.ok) return '';
  const r = await fetch(`${base}/rest/v1/profiles?id=eq.${encodeURIComponent((await who.json()).id)}&select=role`, { headers: { apikey: key, Authorization: `Bearer ${key}` } });
  const row = r.ok ? (await r.json())[0] : null; return row ? row.role : '';
}

export default async req => {
  try {
    if (req.method !== 'POST') return json({ error: 'Use POST' }, 405);
    const base = normUrl(process.env.SUPABASE_URL), key = (process.env.SUPABASE_SERVICE_ROLE_KEY || '').trim();
    if (!base || !key) return json({ error: 'The library is not connected yet.' }, 503);
    if (await role(req, base, key) !== 'admin') return json({ error: 'Only the Supademy team can test links. Log in as an admin.' }, 403);
    const body = await req.json().catch(() => null), url = String((body && body.url) || '').trim();
    if (!/^https:\/\/\S+$/.test(url) || url.length > 500 || !URL.canParse(url)) return json({ ok: false, error: 'The link must start with https://' });
    try { return json({ ok: true, ...await look(url) }); }
    catch (e) { if (e instanceof Refused) return json({ ok: false, error: e.message }); throw e; }
  } catch (e) { logError('book-check', e); return json({ error: 'The link could not be tested. Try again in a minute.' }, 502); }
};

export const config = { path: '/api/book-check', rateLimit: { windowLimit: 120, windowSize: 60, aggregateBy: ['ip', 'domain'] } };
