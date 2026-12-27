// The titles of YouTube videos for a tutor's course, with a pretend YouTube and a pretend Supabase.
// node tests/tools/video_info_test.mjs
import handler, { one, playlist } from '../../netlify/functions/video-info.mjs';
let failed = 0; const asked = [];
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
process.env.SUPABASE_URL = 'https://pretend.supabase.co'; process.env.SUPABASE_SERVICE_ROLE_KEY = 'service-pretend';
const ROLE = { tutor: 'tutor', pupil: 'student', parent: 'parent' }, J = (b, status = 200) => new Response(JSON.stringify(b), { status });
const entry = n => `<entry><yt:videoId>LISTvideo${String(n).padStart(2, '0')}</yt:videoId><title>Part ${n} &amp; more</title></entry>`;
globalThis.fetch = async (url, o = {}) => { url = String(url); asked.push(url);
  if (url.endsWith('/auth/v1/user')) { const t = o.headers.Authorization.slice(7); return ROLE[t] ? J({ id: t }) : J({}, 401); }
  if (url.includes('/rest/v1/profiles')) return J([{ role: ROLE[/id=eq\.(\w+)/.exec(url)[1]] }]);
  if (url.includes('/oembed')) { const id = decodeURIComponent(url).slice(-11); return id === 'PRIVATE0001' ? new Response('', { status: 401 }) : id === 'MISSING0001' ? new Response('', { status: 400 }) : id === 'BROKEN00001' ? Promise.reject(new Error('down')) : J({ title: 'Limits &amp; graphs' }); }
  if (url.includes('playlist_id=PLfull')) return new Response('<feed><title>Calculus</title>' + Array.from({ length: 15 }, (_, i) => entry(i + 1)).join('') + '</feed>');
  if (url.includes('playlist_id=')) return new Response('', { status: 404 });
  throw new Error('asked an address it should not: ' + url); };
const call = async (body, who = 'tutor', method = 'POST') => { const r = await handler(new Request('https://askolar.test/api/video-info', { method, headers: who ? { Authorization: 'Bearer ' + who } : {}, body: method === 'POST' ? JSON.stringify(body) : undefined })); return { s: r.status, ...(await r.json()) }; };

check((await call({}, 'tutor', 'GET')).s === 405, 'only POST');
for (const w of ['', 'stranger', 'pupil', 'parent']) check((await call({ videos: ['WUvTyaaNkzM'] }, w)).s === 403, `${w || 'nobody'} is refused`);
check(!asked.some(u => u.includes('youtube.com')), 'and YouTube is not asked for them');
let r = await call({ videos: ['WUvTyaaNkzM', 'WUvTyaaNkzM', 'PRIVATE0001', 'MISSING0001', 'BROKEN00001', '../../evil', 'https://evil.example', 7] });
check(r.s === 200 && r.videos.length === 4, 'the same video is read once, and what is not a video id is dropped');
check(r.videos[0].title === 'Limits & graphs' && r.videos[0].ok, 'the title is read as plain words');
check(!r.videos[1].ok && /private/.test(r.videos[1].why) && !r.videos[2].ok, 'a private or missing video says so');
check(r.videos[3].ok && !r.videos[3].title, 'when YouTube does not answer the lesson is made without a name');
r = await call({ list: 'PLfull0000000000' });
check(r.s === 200 && r.list.title === 'Calculus' && r.list.more && r.videos.length === 15 && r.videos[1].title === 'Part 2 & more', 'a playlist gives its name and first 15 videos, and says there may be more');
check((await call({ list: 'PLgone0000000000' })).s === 404, 'a private playlist is explained');
check((await call({ list: 'PL&x=1/../..' })).s === 400, 'a strange playlist id goes nowhere');
r = await call({ videos: Array.from({ length: 90 }, (_, i) => 'v' + String(i).padStart(10, '0')) }); check(r.videos.length === 40, 'forty videos at most in one go');
check(asked.every(u => u.startsWith('https://www.youtube.com/') || u.startsWith('https://pretend.supabase.co/')), 'it asks YouTube and the database, nobody else');
check((await one('WUvTyaaNkzM')).ok && await playlist('PLgone0000000000') === null, 'the parts work alone');
console.log(failed ? `${failed} failed` : 'video info: all passed'); process.exit(failed ? 1 : 0);
