// Self sign-up for students (with a class code) and teachers (with the school teacher code, or wait for admin approval).
// POST /api/signup { as: 'student'|'teacher', code, full_name, grade, username, password }
//   → { ok, username, role, class_name? }
// Needs SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, LOGIN_DOMAIN. The admin can switch each kind of sign-up off in Admin → Users.
import { timingSafeEqual } from 'node:crypto';
const normUrl = u => { u = String(u || '').trim(); const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(u); if (m) return `https://${m[1].toLowerCase()}.supabase.co`; const d = /supabase\.com\/dashboard\/project\/([a-z0-9]+)/i.exec(u); if (d) return `https://${d[1].toLowerCase()}.supabase.co`; return u.replace(/\/+$/, ''); };
const URL_ = normUrl(process.env.SUPABASE_URL);
const KEY = (process.env.SUPABASE_SERVICE_ROLE_KEY || '').trim();
const DOMAIN = (process.env.LOGIN_DOMAIN || 'dangila-stem.netlify.app').trim().toLowerCase();
const json = (b, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
const svc = (path, opt = {}) => fetch(URL_ + path, { ...opt, headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, 'Content-Type': 'application/json', ...(opt.headers || {}) } });
const slug = s => String(s || '').toLowerCase().trim().replace(/[^a-z0-9._-]+/g, '').slice(0, 24);
const cleanCode = s => String(s || '').trim().toUpperCase().replace(/[^A-Z0-9]/g, '');
const same = (a, b) => { const x = Buffer.from(a), y = Buffer.from(b); return x.length === y.length && timingSafeEqual(x, y); };
const setting = async key => { const r = await svc(`/rest/v1/app_settings?key=eq.${key}&select=value`).then(r => r.ok ? r.json() : []).catch(() => []); return (r[0] && r[0].value) || null; };

const handler = async (req) => {
  if (req.method !== 'POST') return json({ error: 'Use POST' }, 405);
  if (!URL_ || !KEY) return json({ error: 'Sign-up is not set up yet. Ask your teacher for a login.' }, 503);
  let b; try { b = await req.json(); } catch { return json({ error: 'Bad request' }, 400); }
  const asTeacher = b.as === 'teacher';

  const code = cleanCode(b.code);
  const full_name = String(b.full_name || '').trim().slice(0, 80);
  const grade = asTeacher ? String(b.subject || b.grade || '').trim().slice(0, 40) : String(b.grade || '').trim().slice(0, 20);
  const username = slug(b.username);
  const password = String(b.password || '');

  let role = 'student', cls = null;
  if (asTeacher) {
    const t = await setting('teacher_code');
    if (t && t.enabled === false) return json({ error: 'Teacher sign-up is closed. Ask the club admin to create your account.' }, 403);
    role = t && t.code && code && same(code, cleanCode(t.code)) ? 'teacher' : 'pending';
  } else {
    const s = await setting('signup');
    if (s && s.enabled === false) return json({ error: 'Sign-up is closed. Ask your teacher to create your login.' }, 403);
    if (!code) return json({ error: 'Type the class code your teacher gave you.' }, 400);
  }
  if (full_name.length < 2) return json({ error: 'Type your full name.' }, 400);
  if (username.length < 3) return json({ error: 'Choose a username with at least 3 letters or numbers.' }, 400);
  if (password.length < (asTeacher ? 8 : 6)) return json({ error: `Choose a password with at least ${asTeacher ? 8 : 6} characters.` }, 400);

  if (!asTeacher) {
    const found = await svc(`/rest/v1/classes?code=eq.${encodeURIComponent(code)}&archived=eq.false&select=id,name`).then(r => r.ok ? r.json() : []);
    if (!found.length) return json({ error: 'No class has that code. Check it with your teacher.' }, 404);
    cls = found[0];
  }
  const taken = await svc(`/rest/v1/profiles?username=eq.${encodeURIComponent(username)}&select=id`).then(r => r.ok ? r.json() : []);
  if (taken.length) return json({ error: `The username “${username}” is already taken. Try adding a number, e.g. ${username}${Math.floor(Math.random() * 90 + 10)}.` }, 409);

  const r = await svc('/auth/v1/admin/users', { method: 'POST', body: JSON.stringify({ email: `${username}@${DOMAIN}`, password, email_confirm: true, app_metadata: { brana: true }, user_metadata: { username, full_name, grade } }) });
  const u = await r.json().catch(() => ({}));
  if (!r.ok) return json({ error: /already/i.test(u.msg || u.message || '') ? 'That username is already taken.' : 'Could not create the account. Please try again.' }, 400);
  // Set the role on the new profile (never admin), then add a student to the class
  const p = await svc(`/rest/v1/profiles?id=eq.${u.id}`, { method: 'PATCH', headers: { Prefer: 'return=minimal' }, body: JSON.stringify({ role, full_name, grade }) });
  if (!p.ok) {
    // e.g. the database has not been fully set up yet (no 'pending' role): do not leave a half-made account behind
    await svc(`/auth/v1/admin/users/${u.id}`, { method: 'DELETE' }).catch(() => {});
    return json({ error: asTeacher ? 'Teacher sign-up is not ready yet. Ask the admin to run the Phase 5 database update.' : 'Could not create the account. Please try again.' }, 500);
  }
  if (cls) await svc('/rest/v1/class_members', { method: 'POST', headers: { Prefer: 'resolution=ignore-duplicates,return=minimal' }, body: JSON.stringify({ class_id: cls.id, user_id: u.id, role: 'student' }) });
  return json({ ok: true, username, role, class_name: cls ? cls.name : undefined });
};

// Always answer with JSON, even when something unexpected breaks
export default async (req) => {
  try { return await handler(req); }
  catch (e) { return new Response(JSON.stringify({ error: 'Server error: ' + (e && e.message ? e.message : String(e)) }), { status: 500, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } }); }
};

export const config = { path: '/api/signup' };
