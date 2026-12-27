// The titles of YouTube videos, so a tutor who pastes links gets lessons that already have names (assets/js/space/course-maker.js).
//
// POST /api/video-info { videos: ["<id>", …], list: "<playlist id>" }   with the login of a tutor, teacher or admin
//   → { videos: [{ id, title, ok, why }], list: null | { title, more } }
//
// It reads YouTube's public title service and playlist feed (no key; a feed holds the first 15 videos). It only ever asks www.youtube.com,
// and only about ids of the right shape. Needs: SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY (to read who is asking).
import { logError } from '../lib/report.mjs';

const normUrl = u => { const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(String(u || '')); return m ? `https://${m[1].toLowerCase()}.supabase.co` : String(u || '').trim().replace(/\/+$/, ''); };
const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
const VIDEO = /^[A-Za-z0-9_-]{11}$/, LIST = /^(PL|UU|FL|OL)[A-Za-z0-9_-]{10,60}$/, MOST = 40, FEED = 15;
const get = u => fetch(u, { signal: AbortSignal.timeout(8000), redirect: 'error' });
const plain = s => String(s || '').replace(/&(lt|gt|quot|#39|apos|amp);/g, (_, k) => ({ lt: '<', gt: '>', quot: '"', '#39': "'", apos: "'", amp: '&' })[k]).trim().slice(0, 160);

async function role(req, base, key) {
  const token = (req.headers.get('x-brana-auth') || req.headers.get('authorization') || '').replace(/^Bearer\s+/i, '').trim(); if (!token) return '';
  const who = await fetch(base + '/auth/v1/user', { headers: { apikey: key, Authorization: `Bearer ${token}` } }); if (!who.ok) return '';
  const r = await fetch(`${base}/rest/v1/profiles?id=eq.${encodeURIComponent((await who.json()).id)}&select=role`, { headers: { apikey: key, Authorization: `Bearer ${key}` } });
  const row = r.ok ? (await r.json())[0] : null; return row ? row.role : '';
}

export async function one(id) {
  try {
    const r = await get('https://www.youtube.com/oembed?format=json&url=' + encodeURIComponent('https://www.youtube.com/watch?v=' + id));
    if (r.ok) return { id, title: plain((await r.json()).title), ok: true };
    if (r.status === 401 || r.status === 403) return { id, title: '', ok: false, why: 'Its owner does not let other sites show it, or it is private' };
    if (r.status === 400 || r.status === 404) return { id, title: '', ok: false, why: 'YouTube does not have this video' };
  } catch { /* no answer: the lesson is made without a name */ }
  return { id, title: '', ok: true };
}
export async function playlist(id) {
  let r; try { r = await get('https://www.youtube.com/feeds/videos.xml?playlist_id=' + id); } catch { return null; }
  if (!r.ok) return null;
  const xml = await r.text(), [head, ...rows] = xml.split('<entry>'), t = s => plain((/<title>([^<]*)<\/title>/.exec(s) || [])[1]);
  const videos = rows.map(e => ({ id: (/<yt:videoId>([^<]+)</.exec(e) || [])[1], title: t(e), ok: true })).filter(v => VIDEO.test(v.id || ''));
  return { title: t(head), videos, more: videos.length >= FEED };
}

export default async req => {
  try {
    if (req.method !== 'POST') return json({ error: 'Use POST' }, 405);
    const base = normUrl(process.env.SUPABASE_URL), key = (process.env.SUPABASE_SERVICE_ROLE_KEY || '').trim();
    if (!base || !key) return json({ error: 'The site is not connected to its database yet.' }, 503);
    if (!['tutor', 'teacher', 'educator', 'admin'].includes(await role(req, base, key))) return json({ error: 'Log in as a tutor or a teacher.' }, 403);
    const body = await req.json().catch(() => null) || {}, list = String(body.list || '');
    const ids = [...new Set((Array.isArray(body.videos) ? body.videos : []).map(String).filter(v => VIDEO.test(v)))].slice(0, MOST);
    if (list && !LIST.test(list)) return json({ error: 'That playlist link does not work. Open the playlist on YouTube and copy its address.' }, 400);
    const pl = list ? await playlist(list) : null;
    if (list && (!pl || !pl.videos.length)) return json({ error: 'YouTube did not show this playlist. It must be Public or Unlisted.' }, 404);
    const videos = pl ? pl.videos : [];
    for (let i = 0; i < ids.length; i += 8) videos.push(...await Promise.all(ids.slice(i, i + 8).map(one)));
    return json({ videos, list: pl && { title: pl.title, more: pl.more } });
  } catch (e) { logError('video-info', e); return json({ error: 'The titles could not be read. Try again in a minute.' }, 502); }
};

export const config = { path: '/api/video-info', rateLimit: { windowLimit: 60, windowSize: 60, aggregateBy: ['ip', 'domain'] } };
