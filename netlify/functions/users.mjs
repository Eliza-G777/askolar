// Account management for teachers and the admin.
// Creating logins needs Supabase's secret service key, so it runs here on the server, never in the browser.
// Netlify environment variables needed: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, (optional) LOGIN_DOMAIN
//
// POST /api/users  with header  Authorization: Bearer <the user's Supabase access token>
//   { action: "create", users: [{ full_name, grade, username?, password?, role? }] }
//   { action: "reset",  user_id, password? }
//   { action: "update", user_id, full_name?, grade? }
//   { action: "role",   user_id, role }        (admin only)
//   { action: "delete", user_id }              (admin only)

import { logError } from '../lib/report.mjs';
const normUrl = u => { u = String(u || '').trim(); const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(u); if (m) return `https://${m[1].toLowerCase()}.supabase.co`; const d = /supabase\.com\/dashboard\/project\/([a-z0-9]+)/i.exec(u); if (d) return `https://${d[1].toLowerCase()}.supabase.co`; return u.replace(/\/+$/, ''); };
const SB_URL = normUrl(process.env.SUPABASE_URL);
const KEY = (process.env.SUPABASE_SERVICE_ROLE_KEY || '').trim();
const DOMAIN = process.env.LOGIN_DOMAIN || 'dangila-stem.netlify.app';

const json = (body, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

const sb = (path, opt = {}) =>
  fetch(SB_URL + path, {
    ...opt,
    headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, 'Content-Type': 'application/json', ...(opt.headers || {}) }
  });

// Every change is written to the audit log (Supademy foundation). If the database is older and has no log yet,
// the change still happens: the log is a record, not a gate.
const audit = (actor, action, target_id, details = {}) =>
  sb('/rest/v1/audit_log', { method: 'POST', headers: { Prefer: 'return=minimal' }, body: JSON.stringify({
    actor_id: actor.id, actor_name: actor.username || '', action, target_type: 'profile', target_id: String(target_id || ''),
    school_id: actor.school_id || null, details }) }).catch(() => null);

const WORDS = ['lion', 'river', 'tana', 'atom', 'cell', 'volt', 'prism', 'orbit', 'coffee', 'eagle', 'cloud', 'magnet', 'comet', 'delta', 'zebra', 'lemon'];
const makePassword = () => WORDS[Math.floor(Math.random() * WORDS.length)] + (1000 + Math.floor(Math.random() * 9000));
const slug = s => String(s || '').toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, '.').replace(/^\.+|\.+$/g, '').slice(0, 24);

async function getProfile(id) {
  const r = await sb(`/rest/v1/profiles?id=eq.${encodeURIComponent(id)}&select=id,username,role,school_id`);
  const rows = r.ok ? await r.json() : [];
  return rows[0] || null;
}

async function usernameTaken(u) {
  const r = await sb(`/rest/v1/profiles?username=eq.${encodeURIComponent(u)}&select=id`);
  return r.ok && (await r.json()).length > 0;
}

async function uniqueUsername(base) {
  let u = slug(base) || 'student';
  if (!(await usernameTaken(u))) return u;
  for (let i = 2; i < 500; i++) if (!(await usernameTaken(`${u}${i}`))) return `${u}${i}`;
  return `${u}${Date.now() % 100000}`;
}

const handler = async (req) => {
  if (req.method !== 'POST') return json({ error: 'Use POST' }, 405);
  if (!SB_URL || !KEY) return json({ error: 'The server is not set up yet: add SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in Netlify environment variables.' }, 500);

  // Who is calling?
  const token = (req.headers.get('x-brana-auth') || req.headers.get('authorization') || '').replace(/^Bearer\s+/i, '').trim();
  if (!token) return json({ error: 'Please log in.' }, 401);
  const who = await fetch(SB_URL + '/auth/v1/user', { headers: { apikey: KEY, Authorization: `Bearer ${token}` } });
  if (!who.ok) return json({ error: 'Your session has expired. Please log in again.' }, 401);
  const caller = await who.json();
  const me = await getProfile(caller.id);
  if (!me || !['teacher', 'admin'].includes(me.role)) return json({ error: 'Only teachers and admins can manage accounts.' }, 403);
  const isAdmin = me.role === 'admin';
  // A school admin manages the teachers and students of their own school; a teacher, its students only
  const adm = isAdmin || !me.school_id ? [] : await sb(`/rest/v1/memberships?user_id=eq.${me.id}&school_id=eq.${me.school_id}&role=eq.school_admin&status=eq.active&select=id`).then(r => r.ok ? r.json() : []);
  const isSchoolAdmin = isAdmin || adm.length > 0;
  if (!isAdmin && !me.school_id) return json({ error: 'Only teachers of a school can manage accounts here.' }, 403);

  let body;
  try { body = await req.json(); } catch { return json({ error: 'Bad request' }, 400); }

  // The platform admin may manage everyone; school staff only people of their own school.
  const canManage = async (userId) => {
    const p = await getProfile(userId);
    if (!p) return [null, 'User not found'];
    if (isAdmin) return [p, null];
    if (!p.school_id || p.school_id !== me.school_id) return [null, 'You can only manage accounts of your own school'];
    if (p.role === 'admin') return [null, 'This account is managed by the Supademy team'];
    if (p.role !== 'student' && !isSchoolAdmin) return [null, 'Teachers can only manage student accounts'];
    return [p, null];
  };

  try {
    if (body.action === 'create') {
      const list = Array.isArray(body.users) ? body.users.slice(0, 200) : [];
      if (!list.length) return json({ error: 'No users given' }, 400);
      const created = [], failed = [];
      for (const u of list) {
        const role = isAdmin && ['student', 'teacher', 'admin'].includes(u.role) ? u.role : isSchoolAdmin && u.role === 'teacher' ? 'teacher' : 'student';
        const full_name = String(u.full_name || '').trim().slice(0, 80);
        if (!full_name) { failed.push({ full_name, error: 'Missing name' }); continue; }
        const username = u.username ? slug(u.username) : await uniqueUsername(full_name);
        if (u.username && await usernameTaken(username)) { failed.push({ full_name, error: `Username ${username} is taken` }); continue; }
        const password = u.password && String(u.password).length >= 6 ? String(u.password) : makePassword();
        const r = await sb('/auth/v1/admin/users', {
          method: 'POST',
          body: JSON.stringify({
            email: `${username}@${DOMAIN}`, password, email_confirm: true,
            app_metadata: { brana: true },
            user_metadata: { username, full_name, grade: String(u.grade || '').slice(0, 20) }
          })
        });
        const data = await r.json().catch(() => ({}));
        if (!r.ok) { failed.push({ full_name, error: data.msg || data.message || data.error_description || 'Could not create' }); continue; }
        // new accounts belong to the creator's school (the platform admin may pick the school)
        const school_id = isAdmin && /^[0-9a-f-]{36}$/i.test(String(body.school_id || '')) ? body.school_id : me.school_id;
        await sb(`/rest/v1/profiles?id=eq.${data.id}`, { method: 'PATCH', body: JSON.stringify({ role, school_id, independent: false }) });
        created.push({ id: data.id, username, password, full_name, grade: u.grade || '', role });
      }
      if (created.length) await audit(me, 'user.create', created.length === 1 ? created[0].id : '', { count: created.length, usernames: created.slice(0, 50).map(c => c.username) });
      return json({ created, failed });
    }

    if (body.action === 'reset') {
      const [p, err] = await canManage(body.user_id); if (err) return json({ error: err }, 403);
      const password = body.password && String(body.password).length >= 6 ? String(body.password) : makePassword();
      const r = await sb(`/auth/v1/admin/users/${p.id}`, { method: 'PUT', body: JSON.stringify({ password }) });
      if (!r.ok) return json({ error: 'Could not reset password' }, 500);
      await audit(me, 'user.reset', p.id, { username: p.username });
      return json({ username: p.username, password });
    }

    if (body.action === 'update') {
      const [p, err] = await canManage(body.user_id); if (err) return json({ error: err }, 403);
      const patch = {};
      if (typeof body.full_name === 'string') patch.full_name = body.full_name.trim().slice(0, 80);
      if (typeof body.grade === 'string') patch.grade = body.grade.trim().slice(0, 20);
      const r = await sb(`/rest/v1/profiles?id=eq.${p.id}`, { method: 'PATCH', body: JSON.stringify(patch) });
      if (r.ok) await audit(me, 'user.update', p.id, { username: p.username, ...patch });
      return r.ok ? json({ ok: true }) : json({ error: 'Could not update' }, 500);
    }

    if (body.action === 'role') {
      if (!isAdmin) return json({ error: 'Only the admin can change roles' }, 403);
      if (!['student', 'teacher', 'admin', 'pending', 'educator'].includes(body.role)) return json({ error: 'Unknown role' }, 400);
      if (body.user_id === me.id && body.role !== 'admin') return json({ error: 'You cannot remove your own admin role' }, 400);
      const before = await getProfile(body.user_id);
      const r = await sb(`/rest/v1/profiles?id=eq.${encodeURIComponent(body.user_id)}`, { method: 'PATCH', body: JSON.stringify({ role: body.role, ...(body.role === 'educator' ? { independent: true } : ['teacher', 'admin'].includes(body.role) ? { independent: false } : {}) }) });
      if (r.ok) await audit(me, 'user.role', body.user_id, { username: before && before.username, from: before && before.role, to: body.role });
      return r.ok ? json({ ok: true }) : json({ error: 'Could not change role' }, 500);
    }

    if (body.action === 'delete') {
      if (!isAdmin) return json({ error: 'Only the admin can delete accounts' }, 403);
      if (body.user_id === me.id) return json({ error: 'You cannot delete your own account' }, 400);
      const before = await getProfile(body.user_id);
      const r = await sb(`/auth/v1/admin/users/${encodeURIComponent(body.user_id)}`, { method: 'DELETE' });
      if (r.ok) await audit(me, 'user.delete', body.user_id, { username: before && before.username, role: before && before.role });
      return r.ok ? json({ ok: true }) : json({ error: 'Could not delete' }, 500);
    }

    return json({ error: 'Unknown action' }, 400);
  } catch (e) {
    return json({ error: 'Server error: ' + (e.message || e) }, 500);
  }
};

// Always answer with JSON, even when something unexpected breaks
export default async (req) => {
  try { return await handler(req); }
  catch (e) { logError('users', e); return new Response(JSON.stringify({ error: 'Server error: ' + (e && e.message ? e.message : String(e)) }), { status: 500, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } }); }
};

export const config = { path: '/api/users' };
