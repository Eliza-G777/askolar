// Self sign-up for every kind of Supademy account:
//   student   with a class code (a school class, or an independent teacher's class), or on their own (independent: true)
//   educator  an independent teacher: their own classes, courses and exams, and only the students who join them
//   teacher   a teacher at a school on Supademy (school: its address): the school's teacher code, or wait for the school admin's approval
//   school    a school that wants Supademy: the account waits, and a school request goes to the platform admin
//   tutor     a private tutor: writes a profile, which the Supademy team checks (official ID and a reference) before listing it
//   parent    a parent who looks for a tutor (parents ask for in-person sessions; students only online)
// POST /api/signup { as, code, independent, full_name, grade, subject, username, password, school: {...} | 'school-address' }
//   → { ok, username, role, class_name?, request? }
// Needs SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, LOGIN_DOMAIN. The admin can switch each kind of sign-up off in Admin → Users.
import { logError } from '../lib/report.mjs';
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
  const kind = ['student', 'teacher', 'educator', 'school', 'tutor', 'parent'].includes(b.as) ? b.as : 'student';
  const asTeacher = kind !== 'student';   // adults: a longer password
  const independent = ['educator', 'tutor', 'parent'].includes(kind) || (kind === 'student' && !!b.independent && !cleanCode(b.code));

  const code = cleanCode(b.code);
  const full_name = String(b.full_name || '').trim().slice(0, 80);
  const grade = asTeacher ? String(b.subject || b.grade || '').trim().slice(0, 40) : String(b.grade || '').trim().slice(0, 20);
  const username = slug(b.username);
  const password = String(b.password || '');

  let role = 'student', cls = null, ind = independent, school = null, school_id = null;
  if (kind === 'tutor' || kind === 'parent') {
    const t = await setting(kind + '_signup');
    if (t && t.enabled === false) return json({ error: kind === 'tutor' ? 'Sign-up for tutors is closed at the moment.' : 'Sign-up for parents is closed at the moment.' }, 403);
    role = kind;
  } else if (kind === 'educator') {
    const t = await setting('educator_signup');
    if (t && t.enabled === false) return json({ error: 'Sign-up for independent teachers is closed at the moment.' }, 403);
    role = 'educator';
  } else if (kind === 'school') {
    const t = await setting('school_signup');
    if (t && t.enabled === false) return json({ error: 'School sign-up is closed at the moment. Please write to us instead.' }, 403);
    const sc = b.school || {};
    school = { school_name: String(sc.name || '').trim().slice(0, 120), city: String(sc.city || '').trim().slice(0, 80), region: String(sc.region || '').trim().slice(0, 80),
      country: String(sc.country || '').trim().slice(0, 60), students: Math.max(0, Math.min(100000, parseInt(sc.students, 10) || 0)) || null,
      contact_role: String(sc.role || '').trim().slice(0, 80), phone: String(sc.phone || '').trim().slice(0, 40), email: String(sc.email || '').trim().slice(0, 120), message: String(sc.message || '').trim().slice(0, 2000) };
    if (school.school_name.length < 2) return json({ error: 'Type the school\'s name.' }, 400);
    if (!school.phone && !school.email) return json({ error: 'Give a phone number or an email address so we can reach you.' }, 400);
    role = 'pending';
  } else if (kind === 'teacher') {
    const t = await setting('teacher_code');
    if (t && t.enabled === false) return json({ error: 'Teacher sign-up is closed. Ask your school admin to create your account.' }, 403);
    const addr = String(typeof b.school === 'string' ? b.school : '').toLowerCase().trim();
    if (!/^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/.test(addr)) return json({ error: 'Choose your school.' }, 400);
    const found = await svc(`/rest/v1/schools?slug=eq.${encodeURIComponent(addr)}&status=eq.active&select=id,name,teacher_requests`).then(r => r.ok ? r.json() : []);
    if (!found.length) return json({ error: 'That school is not on Supademy.' }, 404);
    const sc = found[0]; school_id = sc.id;
    const sec = await svc(`/rest/v1/school_secrets?school_id=eq.${sc.id}&select=teacher_code`).then(r => r.ok ? r.json() : []);
    // every school has its own teacher code (My school → How people join); no school is special
    const ok = !!(code && sec[0] && same(code, cleanCode(sec[0].teacher_code)));
    if (code && !ok) return json({ error: 'That teacher code is not right. Check it with your school admin, or leave it empty to ask to join.' }, 400);
    if (!ok && sc.teacher_requests === false) return json({ error: `${sc.name} adds teachers with its teacher code only. Ask your school admin for it.` }, 403);
    role = ok ? 'teacher' : 'pending';
  } else {
    const s = await setting('signup');
    if (s && s.enabled === false) return json({ error: 'Sign-up is closed. Ask your teacher to create your login.' }, 403);
    if (!code && !independent) return json({ error: 'Type the class code your teacher gave you, or choose to learn on your own.' }, 400);
  }
  if (full_name.length < 2) return json({ error: 'Type your full name.' }, 400);
  if (username.length < 3) return json({ error: 'Choose a username with at least 3 letters or numbers.' }, 400);
  if (password.length < (asTeacher ? 8 : 6)) return json({ error: `Choose a password with at least ${asTeacher ? 8 : 6} characters.` }, 400);

  if (kind === 'student' && code) {
    const found = await svc(`/rest/v1/classes?code=eq.${encodeURIComponent(code)}&archived=eq.false&select=id,name,school_id`).then(r => r.ok ? r.json() : []);
    if (!found.length) return json({ error: 'No class has that code. Check it with your teacher.' }, 404);
    cls = found[0];
    ind = !cls.school_id;   // a class with no school is an independent teacher's class
    school_id = cls.school_id || null;
  }
  const taken = await svc(`/rest/v1/profiles?username=eq.${encodeURIComponent(username)}&select=id`).then(r => r.ok ? r.json() : []);
  if (taken.length) return json({ error: `The username “${username}” is already taken. Try adding a number, e.g. ${username}${Math.floor(Math.random() * 90 + 10)}.` }, 409);

  const r = await svc('/auth/v1/admin/users', { method: 'POST', body: JSON.stringify({ email: `${username}@${DOMAIN}`, password, email_confirm: true, app_metadata: { brana: true }, user_metadata: { username, full_name, grade } }) });
  const u = await r.json().catch(() => ({}));
  if (!r.ok) return json({ error: /already/i.test(u.msg || u.message || '') ? 'That username is already taken.' : 'Could not create the account. Please try again.' }, 400);
  // Set the role on the new profile (never admin), then add a student to the class
  const p = await svc(`/rest/v1/profiles?id=eq.${u.id}`, { method: 'PATCH', headers: { Prefer: 'return=minimal' }, body: JSON.stringify({ role, full_name, grade, independent: ind, school_id }) });
  if (!p.ok) {
    // e.g. the database has not been fully set up yet (no 'pending' role): do not leave a half-made account behind
    await svc(`/auth/v1/admin/users/${u.id}`, { method: 'DELETE' }).catch(() => {});
    return json({ error: asTeacher ? 'Teacher sign-up is not ready yet. Ask the admin to run the Phase 5 database update.' : 'Could not create the account. Please try again.' }, 500);
  }
  if (school) {
    const q = await svc('/rest/v1/school_requests', { method: 'POST', headers: { Prefer: 'return=minimal' }, body: JSON.stringify({ ...school, user_id: u.id, contact_name: full_name }) });
    if (!q.ok) { await svc(`/auth/v1/admin/users/${u.id}`, { method: 'DELETE' }).catch(() => {}); return json({ error: 'Could not send the school request. Please try again.' }, 500); }
  }
  if (cls) await svc('/rest/v1/class_members', { method: 'POST', headers: { Prefer: 'resolution=ignore-duplicates,return=minimal' }, body: JSON.stringify({ class_id: cls.id, user_id: u.id, role: 'student' }) });
  return json({ ok: true, username, role, independent: ind, class_name: cls ? cls.name : undefined, request: school ? true : undefined });
};

// Always answer with JSON, even when something unexpected breaks
export default async (req) => {
  try { return await handler(req); }
  catch (e) { logError('signup', e); return new Response(JSON.stringify({ error: 'Server error: ' + (e && e.message ? e.message : String(e)) }), { status: 500, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } }); }
};

export const config = { path: '/api/signup' };
