// Setup checks and admin account creation. ADMINISTRATORS ONLY once the site has an admin.
// GET  /api/setup   (header x-brana-auth: <admin's Supabase access token>)
//      → a checklist (only yes/no and counts; never names, emails or keys).
//        Before the first admin exists, anyone may see it so the site can be set up; after that, admins only.
// POST /api/setup { code, username, full_name, password }
//      → creates the first admin account. Once an admin exists, it also needs an admin session
//        (so a leaked SETUP_CODE alone cannot take over the site). Needs SETUP_CODE in Netlify.
import { logError } from '../lib/report.mjs';
import { timingSafeEqual } from 'node:crypto';
const normUrl = u => { u = String(u || '').trim(); const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(u); if (m) return `https://${m[1].toLowerCase()}.supabase.co`; const d = /supabase\.com\/dashboard\/project\/([a-z0-9]+)/i.exec(u); if (d) return `https://${d[1].toLowerCase()}.supabase.co`; return u.replace(/\/+$/, ''); };
const URL_ = normUrl(process.env.SUPABASE_URL);
const ANON = (process.env.SUPABASE_ANON_KEY || '').trim();
const KEY = (process.env.SUPABASE_SERVICE_ROLE_KEY || '').trim();
const DOMAIN = (process.env.LOGIN_DOMAIN || 'dangila-stem.netlify.app').trim().toLowerCase();
const CODE = (process.env.SETUP_CODE || '').trim();

const json = (b, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
const svc = (path, opt = {}) => fetch(URL_ + path, { ...opt, headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, 'Content-Type': 'application/json', ...(opt.headers || {}) } });
const sameText = (a, b) => { const x = Buffer.from(String(a)), y = Buffer.from(String(b)); return x.length === y.length && timingSafeEqual(x, y); };
// Who is asking: an admin (verified with Supabase), or nobody
async function callerRole(req) {
  const token = (req.headers.get('x-brana-auth') || req.headers.get('authorization') || '').replace(/^Bearer\s+/i, '').trim();
  if (!token || !URL_ || !KEY) return null;
  const r = await fetch(URL_ + '/auth/v1/user', { headers: { apikey: KEY, Authorization: `Bearer ${token}` } }).catch(() => null);
  if (!r || !r.ok) return null;
  const u = await r.json();
  const p = await svc(`/rest/v1/profiles?id=eq.${encodeURIComponent(u.id)}&select=role`).then(x => x.ok ? x.json() : []).catch(() => []);
  return p[0] ? p[0].role : null;
}
// -1 = cannot tell (database not ready), otherwise the number of admins
const adminCount = async () => { if (!URL_ || !KEY) return -1; const r = await svc('/rest/v1/profiles?role=eq.admin&select=id').catch(() => null); if (!r || !r.ok) return -1; return (await r.json()).length; };
const safe = async f => { try { return await f(); } catch (e) { return { error: String(e.message || e) }; } };
const slug = s => String(s || '').toLowerCase().trim().replace(/[^a-z0-9._-]+/g, '').slice(0, 30);

async function listAuthUsers() {
  const out = [];
  for (let page = 1; page < 20; page++) {
    const r = await svc(`/auth/v1/admin/users?page=${page}&per_page=200`);
    if (!r.ok) throw new Error('service key rejected (' + r.status + ')');
    const d = await r.json(); const users = d.users || d || [];
    out.push(...users); if (users.length < 200) break;
  }
  return out;
}
const tableOk = async t => { const r = await svc(`/rest/v1/${t}?select=*&limit=1`); return r.ok; };
const tableWhy = async t => { const r = await svc(`/rest/v1/${t}?select=*&limit=1`); if (r.ok) return ''; let m = ''; try { const j = await r.json(); m = j.message || j.hint || j.code || ''; } catch (e) {} return `HTTP ${r.status}${m ? ': ' + String(m).slice(0, 140) : ''}`; };

async function health() {
  const h = {
    env: { SUPABASE_URL: !!URL_, SUPABASE_ANON_KEY: !!ANON, SUPABASE_SERVICE_ROLE_KEY: !!KEY, LOGIN_DOMAIN: DOMAIN, SETUP_CODE: !!CODE },
    urlLooksRight: /^https:\/\/[a-z0-9-]+\.supabase\.co$/.test(URL_), urlWasFixed: URL_ !== String(process.env.SUPABASE_URL || '').trim(),
    anonOk: null, serviceOk: null, schema: null, phase2: null, phase3: null, phase4: null, phase5: null, phase6: null, phase7: null, foundation: null, admins: null, users: null, usersWithoutProfile: null, usersOtherDomain: null, ai: !!(process.env.ANTHROPIC_BASE_URL || process.env.ANTHROPIC_API_KEY)
  };
  if (!URL_) return h;
  if (ANON) h.anonOk = await safe(async () => (await fetch(URL_ + '/auth/v1/settings', { headers: { apikey: ANON } })).ok);
  if (!KEY) return h;
  const users = await safe(listAuthUsers);
  h.serviceOk = !users.error;
  if (users.error) return h;
  h.users = users.length;
  h.usersOtherDomain = users.filter(u => !String(u.email || '').toLowerCase().endsWith('@' + DOMAIN)).length;
  h.project = (/^https:\/\/([a-z0-9-]+)\.supabase\.co$/.exec(URL_) || [])[1] || '';
  h.schema = await safe(() => tableOk('profiles'));
  if (h.schema !== true) h.schemaWhy = await safe(() => tableWhy('profiles'));
  h.phase2 = await safe(() => tableOk('app_settings'));
  h.phase3 = await safe(() => tableOk('courses'));
  h.phase4 = await safe(() => tableOk('classes'));
  h.phase5 = await safe(() => tableOk('ratings'));
  h.phase6 = await safe(() => tableOk('projects'));
  h.phase7 = await safe(() => tableOk('blog_posts'));
  h.foundation = await safe(() => tableOk('schools'));
  if (h.schema === true) {
    const r = await svc('/rest/v1/profiles?select=id,role');
    const profiles = r.ok ? await r.json() : [];
    h.admins = profiles.filter(p => p.role === 'admin').length;
    const ids = new Set(profiles.map(p => p.id));
    h.usersWithoutProfile = users.filter(u => !ids.has(u.id)).length;
  }
  return h;
}

const handler = async (req) => {
  if (req.method !== 'GET' && req.method !== 'POST') return json({ error: 'Use GET or POST' }, 405);
  const [role, admins] = await Promise.all([callerRole(req), adminCount()]);
  const isAdmin = role === 'admin', firstRun = admins <= 0; // no admin yet (or database not ready): setup must stay possible
  if (req.method === 'GET') {
    if (!isAdmin && !firstRun) return json({ error: 'Only administrators can open the setup check. Log in with an admin account.', adminOnly: true }, role ? 403 : 401);
    return json({ ...(await health()), firstRun });
  }
  if (!isAdmin && !firstRun) return json({ error: 'Only a logged-in administrator can use setup repairs.', adminOnly: true }, role ? 403 : 401);
  if (!URL_ || !KEY) return json({ error: 'SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY must be set in Netlify first, then redeploy.' }, 400);
  if (!CODE) return json({ error: 'Add a SETUP_CODE environment variable in Netlify (any secret word you choose), redeploy, then try again.' }, 400);
  let b; try { b = await req.json(); } catch { return json({ error: 'Bad request' }, 400); }
  if (!sameText(String(b.code || '').trim(), CODE)) return json({ error: 'The setup code is wrong.' }, 403);
  const username = slug(b.username), full_name = String(b.full_name || '').trim().slice(0, 80), password = String(b.password || '');
  if (!username) return json({ error: 'Choose a username (letters and numbers).' }, 400);
  if (password.length < 6) return json({ error: 'The password must have at least 6 characters.' }, 400);
  if (!(await tableOk('profiles'))) { const why = await tableWhy('profiles'); const ref = (/^https:\/\/([a-z0-9-]+)\.supabase\.co$/.exec(URL_) || [])[1] || '?'; return json({ error: `The database is not ready in Supabase project "${ref}" (${why}). Run backend/supabase/ALL_IN_ONE.sql in the SQL Editor of THAT project; the last result must say tables_found = 40.` }, 400); }

  const email = `${username}@${DOMAIN}`;
  let users; try { users = await listAuthUsers(); } catch (e) { return json({ error: 'Supabase rejected the service_role key. Copy it again from Supabase → Project Settings → API Keys (Legacy) and redeploy.' }, 400); }
  let user = users.find(u => String(u.email || '').toLowerCase() === email);
  // an older account may already use this username (e.g. created with another spelling): rename its profile so the name is free
  await svc(`/rest/v1/profiles?username=eq.${encodeURIComponent(username)}${user ? '&id=neq.' + user.id : ''}`, { method: 'PATCH', headers: { Prefer: 'return=minimal' },
    body: JSON.stringify({ username: `${username}-old-${Date.now().toString(36).slice(-4)}` }) });
  let action;
  if (user) {
    const r = await svc(`/auth/v1/admin/users/${user.id}`, { method: 'PUT', body: JSON.stringify({ password, email_confirm: true }) });
    if (!r.ok) return json({ error: 'Could not update the password: ' + (await r.text()).slice(0, 200) }, 500);
    action = 'updated';
  } else {
    const r = await svc('/auth/v1/admin/users', { method: 'POST', body: JSON.stringify({ email, password, email_confirm: true, app_metadata: { brana: true }, user_metadata: { username, full_name: full_name || username } }) });
    const d = await r.json().catch(() => ({}));
    if (!r.ok) return json({ error: 'Could not create the account: ' + (d.msg || d.message || r.status) }, 500);
    user = d; action = 'created';
  }
  // make sure the profile exists and is admin (fixes accounts created before the database was set up)
  const p = await svc('/rest/v1/profiles?on_conflict=id', { method: 'POST', headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
    body: JSON.stringify({ id: user.id, username, role: 'admin', ...(full_name ? { full_name } : {}) }) });
  if (!p.ok) return json({ error: 'The login works, but the profile could not be saved: ' + (await p.text()).slice(0, 200) }, 500);
  // record it in the audit log (skipped quietly on a database without the Supademy foundation)
  await svc('/rest/v1/audit_log', { method: 'POST', headers: { Prefer: 'return=minimal' }, body: JSON.stringify({ actor_id: null, actor_name: isAdmin ? 'admin (setup page)' : 'setup page (first run)',
    action: 'setup.admin', target_type: 'profile', target_id: user.id, details: { username, action } }) }).catch(() => null);
  return json({ ok: true, action, username });
};

// Always answer with JSON, even when something unexpected breaks
export default async (req) => {
  try { return await handler(req); }
  catch (e) { logError('setup', e); return new Response(JSON.stringify({ error: 'Server error: ' + (e && e.message ? e.message : String(e)) }), { status: 500, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } }); }
};

export const config = { path: '/api/setup' };
