// Sign-up, account management and first-time setup. Carried over from netlify/functions/{signup,users,setup}.mjs:
// the same rules and the same answers, with the shared error shape, limits and repeat protection.
import { ApiError, UUID, json, addressOf, readText, parseJson, sameText } from '../_shared/http.mjs';
import { signedIn, profileOf, limit, once } from '../_shared/guards.mjs';

const loginDomain = env => String(env.LOGIN_DOMAIN || 'dangila-stem.netlify.app').trim().toLowerCase();
const slug = (s, n = 24) => String(s || '').toLowerCase().trim().replace(/[^a-z0-9._-]+/g, '').slice(0, n);
const cleanCode = s => String(s || '').trim().toUpperCase().replace(/[^A-Z0-9]/g, '');
const clip = (v, n) => String(v || '').trim().slice(0, n);
const ready = ctx => { if (!ctx.db.ready) throw new ApiError('not_enabled', 'Accounts are not set up on this server yet.'); };

// ---------- POST /signup ----------
const create = async (ctx, b) => {
  const { db, env } = ctx;
  const kind = ['student', 'teacher', 'educator', 'school', 'tutor', 'parent'].includes(b.as) ? b.as : 'student';
  const adult = kind !== 'student';
  const independent = ['educator', 'tutor', 'parent'].includes(kind) || (kind === 'student' && !!b.independent && !cleanCode(b.code));
  const code = cleanCode(b.code);
  const full_name = clip(b.full_name, 80);
  const grade = adult ? clip(b.subject || b.grade, 40) : clip(b.grade, 20);
  const username = slug(b.username);
  const password = String(b.password || '');
  const closed = async (key, message) => { const s = await db.settingOf(key); if (s && s.enabled === false) throw new ApiError('not_enabled', message); };

  let role = 'student', cls = null, ind = independent, school = null, school_id = null;
  if (kind === 'tutor' || kind === 'parent') {
    await closed(kind + '_signup', kind === 'tutor' ? 'Sign-up for tutors is closed at the moment.' : 'Sign-up for parents is closed at the moment.');
    role = kind;
  } else if (kind === 'educator') {
    await closed('educator_signup', 'Sign-up for independent teachers is closed at the moment.');
    role = 'educator';
  } else if (kind === 'school') {
    await closed('school_signup', 'School sign-up is closed at the moment. Please write to us instead.');
    const s = b.school && typeof b.school === 'object' ? b.school : {};
    school = { school_name: clip(s.name, 120), city: clip(s.city, 80), region: clip(s.region, 80), country: clip(s.country, 60),
      students: Math.max(0, Math.min(100000, parseInt(s.students, 10) || 0)) || null, contact_role: clip(s.role, 80), phone: clip(s.phone, 40), email: clip(s.email, 120), message: clip(s.message, 2000) };
    if (school.school_name.length < 2) throw new ApiError('invalid', 'Type the school\'s name.');
    if (!school.phone && !school.email) throw new ApiError('invalid', 'Give a phone number or an email address so we can reach you.');
    role = 'pending';
  } else if (kind === 'teacher') {
    await closed('teacher_code', 'Teacher sign-up is closed. Ask your school admin to create your account.');
    const address = String(typeof b.school === 'string' ? b.school : '').toLowerCase().trim();
    if (!/^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/.test(address)) throw new ApiError('invalid', 'Choose your school.');
    const sc = await db.one(`/rest/v1/schools?slug=eq.${encodeURIComponent(address)}&status=eq.active&select=id,name,teacher_requests`);
    if (!sc) throw new ApiError('not_found', 'That school is not on Askolar.');
    school_id = sc.id;
    const secret = await db.one(`/rest/v1/school_secrets?school_id=eq.${sc.id}&select=teacher_code`);
    const ok = !!(code && secret && sameText(code, cleanCode(secret.teacher_code)));
    if (code && !ok) throw new ApiError('invalid', 'That teacher code is not right. Check it with your school admin, or leave it empty to ask to join.');
    if (!ok && sc.teacher_requests === false) throw new ApiError('forbidden', `${sc.name} adds teachers with its teacher code only. Ask your school admin for it.`);
    role = ok ? 'teacher' : 'pending';
  } else {
    await closed('signup', 'Sign-up is closed. Ask your teacher to create your login.');
    if (!code && !independent) throw new ApiError('invalid', 'Type the class code your teacher gave you, or choose to learn on your own.');
  }
  if (full_name.length < 2) throw new ApiError('invalid', 'Type your full name.');
  if (username.length < 3) throw new ApiError('invalid', 'Choose a username with at least 3 letters or numbers.');
  if (password.length < (adult ? 8 : 6)) throw new ApiError('invalid', `Choose a password with at least ${adult ? 8 : 6} characters.`);

  if (kind === 'student' && code) {
    cls = await db.one(`/rest/v1/classes?code=eq.${encodeURIComponent(code)}&archived=eq.false&select=id,name,school_id`);
    if (!cls) throw new ApiError('not_found', 'No class has that code. Check it with your teacher.');
    ind = !cls.school_id;
    school_id = cls.school_id || null;
  }
  const taken = await db.one(`/rest/v1/profiles?username=eq.${encodeURIComponent(username)}&select=id`);
  if (taken) throw new ApiError('conflict', `The username “${username}” is already taken. Try adding a number to it.`);

  const r = await db.svc('/auth/v1/admin/users', { method: 'POST', body: JSON.stringify({ email: `${username}@${loginDomain(env)}`, password, email_confirm: true,
    app_metadata: { brana: true }, user_metadata: { username, full_name, grade } }) });
  const u = await r.json().catch(() => ({}));
  if (!r.ok) throw /already/i.test(u.msg || u.message || '') ? new ApiError('conflict', 'That username is already taken.') : new ApiError('unavailable', 'Could not create the account. Please try again.');
  // from here on, a failure removes the half-made account
  const undo = async message => { await db.svc(`/auth/v1/admin/users/${u.id}`, { method: 'DELETE' }).catch(() => {}); throw new ApiError('unavailable', message); };
  const p = await db.svc(`/rest/v1/profiles?id=eq.${u.id}`, { method: 'PATCH', headers: { Prefer: 'return=minimal' }, body: JSON.stringify({ role, full_name, grade, independent: ind, school_id }) });
  if (!p.ok) await undo('Could not create the account. Please try again.');
  if (school) {
    const q = await db.svc('/rest/v1/school_requests', { method: 'POST', headers: { Prefer: 'return=minimal' }, body: JSON.stringify({ ...school, user_id: u.id, contact_name: full_name }) });
    if (!q.ok) await undo('Could not send the school request. Please try again.');
  }
  if (cls) await db.svc('/rest/v1/class_members', { method: 'POST', headers: { Prefer: 'resolution=ignore-duplicates,return=minimal' }, body: JSON.stringify({ class_id: cls.id, user_id: u.id, role: 'student' }) });
  return json({ ok: true, username, role, independent: ind, class_name: cls ? cls.name : undefined, request: school ? true : undefined });
};

export const signup = async (ctx, req) => {
  ready(ctx);
  // A whole class signs up from the school's one address, so the limit is per class-sized group, not per person.
  await limit(ctx, req, 'signup', [[3600, 60], [86400, 200]]);
  await limit(ctx, req, 'signup-all', [[3600, 2000]], 'all');   // a ceiling a faked address cannot get round
  const raw = await readText(req);
  const b = parseJson(raw);
  return once(ctx, req, `ip:${addressOf(req)}`, raw, () => create(ctx, b));
};

// ---------- /users ----------
const WORDS = ['lion', 'river', 'tana', 'atom', 'cell', 'volt', 'prism', 'orbit', 'coffee', 'eagle', 'cloud', 'magnet', 'comet', 'delta', 'zebra', 'lemon'];
const random = n => crypto.getRandomValues(new Uint32Array(1))[0] % n;
const makePassword = () => `${WORDS[random(WORDS.length)]}-${WORDS[random(WORDS.length)]}-${1000 + random(9000)}`;
const nameSlug = s => String(s || '').toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, '.').replace(/^\.+|\.+$/g, '').slice(0, 24);

// The platform admin may manage everyone; school staff only people of their own school.
const manager = async (ctx, req) => {
  ready(ctx);
  const who = await signedIn(ctx, req);
  const me = await profileOf(ctx, who.id);
  if (!me || !['teacher', 'admin'].includes(me.role)) throw new ApiError('forbidden', 'Only teachers and admins can manage accounts.');
  const isAdmin = me.role === 'admin';
  if (!isAdmin && !me.school_id) throw new ApiError('forbidden', 'Only teachers of a school can manage accounts here.');
  const isSchoolAdmin = isAdmin || (await ctx.db.rows(`/rest/v1/memberships?user_id=eq.${me.id}&school_id=eq.${me.school_id}&role=eq.school_admin&status=eq.active&select=id`)).length > 0;
  await limit(ctx, req, 'users', [[3600, 300]], me.id);
  const target = async id => {
    if (!UUID.test(id)) throw new ApiError('not_found', 'User not found.');
    const p = await profileOf(ctx, id);
    if (!p) throw new ApiError('not_found', 'User not found.');
    if (isAdmin) return p;
    if (!p.school_id || p.school_id !== me.school_id) throw new ApiError('forbidden', 'You can only manage accounts of your own school.');
    if (p.role === 'admin') throw new ApiError('forbidden', 'This account is managed by the Askolar team.');
    if (p.role !== 'student' && !isSchoolAdmin) throw new ApiError('forbidden', 'Teachers can only manage student accounts.');
    return p;
  };
  const audit = (action, target_id, details = {}) => ctx.db.svc('/rest/v1/audit_log', { method: 'POST', headers: { Prefer: 'return=minimal' }, body: JSON.stringify({
    actor_id: me.id, actor_name: me.username || '', action, target_type: 'profile', target_id: String(target_id || ''), school_id: me.school_id || null, details }) }).catch(() => null);
  return { me, isAdmin, isSchoolAdmin, target, audit };
};

export const createUsers = async (ctx, req) => {
  const m = await manager(ctx, req), { db, env } = ctx;
  const raw = await readText(req), b = parseJson(raw);
  const list = Array.isArray(b.users) ? b.users.slice(0, 200) : [];
  if (!list.length) throw new ApiError('invalid', 'No users given.');
  const takenName = async u => !!(await db.one(`/rest/v1/profiles?username=eq.${encodeURIComponent(u)}&select=id`));
  const unique = async base => {
    const u = nameSlug(base) || 'student';
    if (!(await takenName(u))) return u;
    for (let i = 2; i < 500; i++) if (!(await takenName(`${u}${i}`))) return `${u}${i}`;
    return `${u}${1000 + random(9000)}`;
  };
  const work = async () => {
    const created = [], failed = [];
    for (const u of list) {
      const role = m.isAdmin && ['student', 'teacher', 'admin'].includes(u.role) ? u.role : m.isSchoolAdmin && u.role === 'teacher' ? 'teacher' : 'student';
      const full_name = clip(u.full_name, 80);
      if (!full_name) { failed.push({ full_name, error: 'Missing name' }); continue; }
      const username = u.username ? nameSlug(u.username) : await unique(full_name);
      if (u.username && await takenName(username)) { failed.push({ full_name, error: `Username ${username} is taken` }); continue; }
      const password = u.password && String(u.password).length >= 6 ? String(u.password) : makePassword();
      const r = await db.svc('/auth/v1/admin/users', { method: 'POST', body: JSON.stringify({ email: `${username}@${loginDomain(env)}`, password, email_confirm: true,
        app_metadata: { brana: true }, user_metadata: { username, full_name, grade: String(u.grade || '').slice(0, 20) } }) });
      const data = await r.json().catch(() => ({}));
      if (!r.ok) { failed.push({ full_name, error: data.msg || data.message || data.error_description || 'Could not create' }); continue; }
      const school_id = m.isAdmin && UUID.test(String(b.school_id || '')) ? b.school_id : m.me.school_id;
      await db.svc(`/rest/v1/profiles?id=eq.${data.id}`, { method: 'PATCH', body: JSON.stringify({ role, school_id, independent: false }) });
      created.push({ id: data.id, username, password, full_name, grade: u.grade || '', role });
    }
    if (created.length) await m.audit('user.create', created.length === 1 ? created[0].id : '', { count: created.length, usernames: created.slice(0, 50).map(c => c.username) });
    return json({ created, failed });
  };
  // passwords are shown once: the stored copy of the answer has none (a replay says who was made; reset a password if it was lost)
  return once(ctx, req, m.me.id, raw, work, out => ({ ...out, created: out.created.map(({ password, ...c }) => c) }));
};

export const resetPassword = async (ctx, req, { id }) => {
  const m = await manager(ctx, req);
  const b = parseJson(await readText(req));
  const p = await m.target(id);
  const password = b.password && String(b.password).length >= 6 ? String(b.password) : makePassword();
  const r = await ctx.db.svc(`/auth/v1/admin/users/${p.id}`, { method: 'PUT', body: JSON.stringify({ password }) });
  if (!r.ok) throw new ApiError('unavailable', 'Could not reset the password.');
  await m.audit('user.reset', p.id, { username: p.username });
  return json({ username: p.username, password });
};

export const updateUser = async (ctx, req, { id }) => {
  const m = await manager(ctx, req);
  const b = parseJson(await readText(req));
  const p = await m.target(id);
  const patch = {};
  if (typeof b.full_name === 'string') patch.full_name = b.full_name.trim().slice(0, 80);
  if (typeof b.grade === 'string') patch.grade = b.grade.trim().slice(0, 20);
  if (!Object.keys(patch).length) throw new ApiError('invalid', 'Nothing to change.');
  const r = await ctx.db.svc(`/rest/v1/profiles?id=eq.${p.id}`, { method: 'PATCH', body: JSON.stringify(patch) });
  if (!r.ok) throw new ApiError('unavailable', 'Could not update the account.');
  await m.audit('user.update', p.id, { username: p.username, ...patch });
  return json({ ok: true });
};

export const setRole = async (ctx, req, { id }) => {
  const m = await manager(ctx, req);
  const b = parseJson(await readText(req));
  if (!m.isAdmin) throw new ApiError('forbidden', 'Only the admin can change roles.');
  if (!['student', 'teacher', 'admin', 'pending', 'educator'].includes(b.role)) throw new ApiError('invalid', 'Unknown role.');
  if (id === m.me.id && b.role !== 'admin') throw new ApiError('invalid', 'You cannot remove your own admin role.');
  const before = await m.target(id);
  const extra = b.role === 'educator' ? { independent: true } : ['teacher', 'admin'].includes(b.role) ? { independent: false } : {};
  const r = await ctx.db.svc(`/rest/v1/profiles?id=eq.${before.id}`, { method: 'PATCH', body: JSON.stringify({ role: b.role, ...extra }) });
  if (!r.ok) throw new ApiError('unavailable', 'Could not change the role.');
  await m.audit('user.role', before.id, { username: before.username, from: before.role, to: b.role });
  return json({ ok: true });
};

export const deleteUser = async (ctx, req, { id }) => {
  const m = await manager(ctx, req);
  if (!m.isAdmin) throw new ApiError('forbidden', 'Only the admin can delete accounts.');
  if (id === m.me.id) throw new ApiError('invalid', 'You cannot delete your own account.');
  const before = await m.target(id);
  const r = await ctx.db.svc(`/auth/v1/admin/users/${before.id}`, { method: 'DELETE' });
  if (!r.ok) throw new ApiError('unavailable', 'Could not delete the account.');
  await m.audit('user.delete', before.id, { username: before.username, role: before.role });
  return json({ ok: true });
};

// ---------- /setup ----------
const listAuthUsers = async db => {
  const out = [];
  for (let page = 1; page < 20; page++) {
    const r = await db.svc(`/auth/v1/admin/users?page=${page}&per_page=200`);
    if (!r.ok) throw new Error('service key rejected (' + r.status + ')');
    const d = await r.json(), users = d.users || d || [];
    out.push(...users);
    if (users.length < 200) break;
  }
  return out;
};
const tableOk = async (db, t) => (await db.svc(`/rest/v1/${t}?select=*&limit=1`)).ok;
// -1 = cannot tell (database not ready)
const adminCount = async db => { const r = await db.svc('/rest/v1/profiles?role=eq.admin&select=id'); return r.ok ? (await r.json()).length : -1; };

// Before the first admin exists anyone may look (so the site can be set up); afterwards admins only.
const setupGate = async (ctx, req) => {
  ready(ctx);
  await limit(ctx, req, 'setup', [[3600, 30]]);
  let role = null;
  try { const who = await signedIn(ctx, req); role = (await profileOf(ctx, who.id))?.role || null; }
  catch (e) { if (e.code !== 'unauthenticated') throw e; }
  const firstRun = (await adminCount(ctx.db)) <= 0, isAdmin = role === 'admin';
  if (!isAdmin && !firstRun) throw new ApiError(role ? 'forbidden' : 'unauthenticated', 'Only a logged-in administrator can use setup.');
  return { isAdmin, firstRun };
};

export const setupCheck = async (ctx, req) => {
  const { firstRun } = await setupGate(ctx, req), { db, env } = ctx;
  const h = { env: { SUPABASE_URL: true, SUPABASE_SERVICE_ROLE_KEY: true, SUPABASE_ANON_KEY: !!db.anon, LOGIN_DOMAIN: loginDomain(env), SETUP_CODE: !!env.SETUP_CODE },
    urlLooksRight: true, anonOk: !!db.anon, serviceOk: null, users: null, admins: null, usersWithoutProfile: null, firstRun };
  let users = null;
  try { users = await listAuthUsers(db); h.serviceOk = true; } catch { h.serviceOk = false; return json(h); }
  h.users = users.length;
  h.usersOtherDomain = users.filter(u => !String(u.email || '').toLowerCase().endsWith('@' + loginDomain(env))).length;
  for (const [name, table] of [['schema', 'profiles'], ['phase2', 'app_settings'], ['phase3', 'courses'], ['phase4', 'classes'], ['phase5', 'ratings'], ['phase6', 'projects'], ['phase7', 'blog_posts'], ['foundation', 'schools']])
    h[name] = await tableOk(db, table);
  if (h.schema) {
    const profiles = await db.rows('/rest/v1/profiles?select=id,role');
    h.admins = profiles.filter(p => p.role === 'admin').length;
    const ids = new Set(profiles.map(p => p.id));
    h.usersWithoutProfile = users.filter(u => !ids.has(u.id)).length;
  }
  return json(h);
};

export const setupFirstAdmin = async (ctx, req) => {
  const { isAdmin } = await setupGate(ctx, req), { db, env } = ctx;
  await limit(ctx, req, 'setup-code', [[3600, 10]], 'all');   // counted for everyone together: a caller can fake an address
  const code = String(env.SETUP_CODE || '').trim();
  if (!code) throw new ApiError('not_enabled', 'Set the SETUP_CODE secret for this server, then try again.');
  const b = parseJson(await readText(req));
  if (!sameText(String(b.code || '').trim(), code)) throw new ApiError('forbidden', 'The setup code is wrong.');
  const username = slug(b.username, 30), full_name = clip(b.full_name, 80), password = String(b.password || '');
  if (!username) throw new ApiError('invalid', 'Choose a username (letters and numbers).');
  if (password.length < 6) throw new ApiError('invalid', 'The password must have at least 6 characters.');
  if (!(await tableOk(db, 'profiles'))) throw new ApiError('unavailable', 'The database is not ready: apply the migrations first.');

  const email = `${username}@${loginDomain(env)}`;
  let user = (await listAuthUsers(db)).find(u => String(u.email || '').toLowerCase() === email);
  // an older account may hold the username: rename its profile so the name is free
  await db.svc(`/rest/v1/profiles?username=eq.${encodeURIComponent(username)}${user ? '&id=neq.' + user.id : ''}`, { method: 'PATCH', headers: { Prefer: 'return=minimal' },
    body: JSON.stringify({ username: `${username}-old-${Date.now().toString(36).slice(-4)}` }) });
  let action = 'updated';
  if (user) {
    const r = await db.svc(`/auth/v1/admin/users/${user.id}`, { method: 'PUT', body: JSON.stringify({ password, email_confirm: true }) });
    if (!r.ok) throw new ApiError('unavailable', 'Could not update the password.');
  } else {
    const r = await db.svc('/auth/v1/admin/users', { method: 'POST', body: JSON.stringify({ email, password, email_confirm: true, app_metadata: { brana: true }, user_metadata: { username, full_name: full_name || username } }) });
    if (!r.ok) throw new ApiError('unavailable', 'Could not create the account.');
    user = await r.json();
    action = 'created';
  }
  const p = await db.svc('/rest/v1/profiles?on_conflict=id', { method: 'POST', headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
    body: JSON.stringify({ id: user.id, username, role: 'admin', ...(full_name ? { full_name } : {}) }) });
  if (!p.ok) throw new ApiError('unavailable', 'The login works, but the profile could not be saved.');
  await db.svc('/rest/v1/audit_log', { method: 'POST', headers: { Prefer: 'return=minimal' }, body: JSON.stringify({ actor_id: null, actor_name: isAdmin ? 'admin (setup page)' : 'setup page (first run)',
    action: 'setup.admin', target_type: 'profile', target_id: user.id, details: { username, action } }) }).catch(() => null);
  return json({ ok: true, action, username });
};
