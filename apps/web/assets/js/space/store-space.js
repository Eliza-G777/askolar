/* Supademy shared services in the data layer: product switches, schools, communities, notifications,
   reports (moderation), the audit log and age bands. Adds the same functions to both versions of STEM.store:
   LIVE (Supabase, where row-level security decides what each person may see or change) and DEMO (this browser only). */
(() => {
// The demo (this browser only) starts with one example school and one club. In the live version every school is equal.
const SCHOOL = STEM.DEMO_SCHOOL = {
  id: 'a0000000-0000-4000-8000-000000000001', slug: 'dangila-gss', name: 'Dangila General Secondary School',
  name_am: 'ዳንግላ አጠቃላይ ሁለተኛ ደረጃ ትምህርት ቤት', city: 'Dangila', region: 'Amhara',
  about: 'The first school on Supademy and home of the Brana STEM Club.', logo: '', status: 'active',
  tagline: 'Home of the Brana STEM Club', color: '#1d4ed8', accent: '#f59e0b', cover: '', country: 'Ethiopia', email: '', phone: '', address: '', website: '',
  listed: true, home: { stats: true, news: true, clubs: true, join: true }, teacher_requests: true
};
const CLUB = STEM.DEMO_CLUB = {
  id: 'b0000000-0000-4000-8000-000000000001', slug: 'brana-stem-club', name: 'Brana STEM Club', name_am: 'ብራና STEM ክበብ',
  kind: 'club', school_id: SCHOOL.id, visibility: 'public', status: 'active',
  description: 'The STEM Club of Dangila General Secondary School. We learn science, technology, engineering and mathematics by doing.'
};
const REASONS = STEM.REPORT_REASONS = [['unsafe', 'Unsafe or harmful'], ['bullying', 'Bullying or unkind'], ['inappropriate', 'Not suitable for school'], ['spam', 'Spam or advertising'], ['privacy', 'Shares private information'], ['other', 'Something else']];
const TYPES = ['blog_post', 'blog_comment', 'class_post', 'post_comment', 'profile', 'lab_report', 'project', 'community_post', 'community_comment', 'other'];
const SCHOOL_FIELDS = ['name', 'name_am', 'city', 'region', 'about', 'logo', 'tagline', 'color', 'accent', 'cover', 'country', 'email', 'phone', 'address', 'website', 'listed', 'home', 'teacher_requests'];
// Addresses kept for Supademy itself: the same list as packages/contracts/rules.json (the database refuses them).
STEM.reservedSchoolNames = ('www app api admin mail email smtp imap pop ftp cdn static assets img images media files content share docs help support blog news ' +
  'status staging test tests dev demo askolar login signin signup join account accounts auth root system secure pay payments billing team school schools mobile ' +
  'web ns1 ns2 home library tutors compete learn labs explore privacy terms about books contact parents how-it-works supademy').split(' ');
// <school>.<domain> is that school's address, once the owner sets a domain for it
STEM.schoolFromHost = (host, domain) => {
  const h = String(host || '').toLowerCase(), d = String(domain || '').toLowerCase().replace(/^\.+|\.+$/g, '');
  if (!d || !h.endsWith('.' + d)) return null;
  const s = h.slice(0, -(d.length + 1));
  return /^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/.test(s) && !STEM.reservedSchoolNames.includes(s) ? s : null;
};
const HEX = /^#[0-9a-fA-F]{6}$/, SLUG = /^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/, PAGE_SLUG = /^[a-z0-9][a-z0-9-]{0,38}[a-z0-9]$/;
// The same checks as the database, so a mistake shows at once with a clear message
const schoolOk = f => {
  if (f.name !== undefined && String(f.name).trim().length < 2) throw new Error('Type the school\'s name.');
  ['color', 'accent'].forEach(k => { if (f[k] !== undefined && !HEX.test(f[k])) throw new Error('Choose a colour.'); });
  ['logo', 'cover'].forEach(k => { if (f[k] && !/^https:\/\//.test(f[k]) && !/^data:image\/(png|jpeg|webp);base64,/.test(f[k])) throw new Error('A picture must be an https:// address or an uploaded image.'); });
  if (f.website && !/^https:\/\//.test(f.website)) throw new Error('The website must start with https://');
  if ((f.cover || '').length > 600000 || (f.logo || '').length > 300000) throw new Error('That picture is too big. Choose a smaller one.');
  return f;
};
const pageOk = p => {
  const slug = String(p.slug || '').toLowerCase().trim();
  if (!PAGE_SLUG.test(slug) || ['news', 'join', 'login'].includes(slug)) throw new Error('The page address may use small letters, numbers and dashes (not news, join or login).');
  if (!String(p.title || '').trim()) throw new Error('Give the page a title.');
  if (String(p.body || '').length > 20000) throw new Error('The page is too long.');
  return { slug, title: String(p.title).trim().slice(0, 80), body: String(p.body || ''), published: !!p.published, in_nav: p.in_nav !== false, position: +p.position || 0 };
};
STEM.schoolSlug = name => String(name || '').toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 50);
const pick = (o, keys) => Object.fromEntries(keys.filter(k => o[k] !== undefined).map(k => [k, typeof o[k] === 'string' ? o[k].trim() : o[k]]));
const cleanReport = r => {
  if (!TYPES.includes(r.target_type)) throw new Error('Unknown kind of report');
  if (!REASONS.some(([k]) => k === r.reason)) throw new Error('Choose a reason');
  return { target_type: r.target_type, target_id: String(r.target_id || '').slice(0, 80), target_label: String(r.target_label || '').slice(0, 200),
    target_link: STEM.APP_LINK.test(r.target_link || '') ? r.target_link : '', reason: r.reason, details: String(r.details || '').trim().slice(0, 2000) };
};
const productsOk = v => { if (!v || typeof v !== 'object') throw new Error('Bad product switches'); Object.entries(v).forEach(([k, x]) => { if (!STEM.PRODUCTS.some(p => p.id === k)) throw new Error('Unknown product: ' + k); if (!['on', 'preview', 'off'].includes(x)) throw new Error('A product can only be on, preview or off'); }); return v; };

/* ---------- LIVE (Supabase) ---------- */
const live = s => {
  const { sb, q, rpc } = s._space, me = () => s._space.me();
  const names = async ids => { ids = [...new Set(ids.filter(Boolean))]; if (!ids.length) return {}; try { const rows = await q(sb().from('profiles').select('id,username,full_name').in('id', ids)); return Object.fromEntries(rows.map(r => [r.id, r])); } catch (e) { return {}; } };
  return {
    async getProducts() { const rows = await q(sb().from('app_settings').select('value').eq('key', 'products')); return (rows[0] || {}).value || null; },
    async saveProducts(v) { await q(sb().from('app_settings').upsert({ key: 'products', value: productsOk(v) })); },
    // listSchools(): the schools listed on Supademy; listSchools(true): every school this person may see (platform admin: all)
    async listSchools(all = false) {
      const get = cols => { let x = sb().from('schools').select(cols).order('name'); if (!all) x = x.eq('status', 'active').eq('listed', true); return q(x); }, cols = 'id,slug,name,name_am,city,region,country,about,logo,color,tagline,status,listed,created_at';
      try { return await get(cols + ',is_demo'); } catch (e) { try { return await get(cols); } catch (er) { return []; } } },   // the second one: a database without the pilot update
    async getSchool(slug) { try { const rows = await q(sb().from('schools').select('*').eq('slug', slug)); return rows[0] || null; } catch (e) { return null; } },
    async getSchoolById(id) { const rows = await q(sb().from('schools').select('*').eq('id', id)); return rows[0] || null; },
    async saveSchool(id, f) { await q(sb().from('schools').update(schoolOk(pick(f, SCHOOL_FIELDS))).eq('id', id)); },
    async setSchoolStatus(id, status) { if (!['active', 'suspended'].includes(status)) throw new Error('Unknown status'); await q(sb().from('schools').update({ status }).eq('id', id)); },
    async mySchool() { const u = me(); if (!u || !u.school_id) return null; const sc = await this.getSchoolById(u.school_id).catch(() => null); if (!sc) return null;
      let admin = u.role === 'admin'; if (!admin) { try { admin = (await q(sb().from('memberships').select('id').eq('user_id', u.id).eq('school_id', u.school_id).eq('role', 'school_admin').eq('status', 'active'))).length > 0; } catch (e) {} }
      return { ...sc, admin }; },
    async schoolStats(id) { try { return await rpc('school_stats', { p_school: id }); } catch (e) { return null; } },
    async listSchoolPages(schoolId, all = false) { let x = sb().from('school_pages').select('*').eq('school_id', schoolId).order('position').order('created_at'); if (!all) x = x.eq('published', true); return q(x); },
    async saveSchoolPage(p) { const f = pageOk(p); if (p.id) { await q(sb().from('school_pages').update(f).eq('id', p.id)); return p.id; } const rows = await q(sb().from('school_pages').insert({ ...f, school_id: p.school_id }).select('id')); return rows[0].id; },
    async deleteSchoolPage(id) { await q(sb().from('school_pages').delete().eq('id', id)); },
    async schoolPeople(schoolId) {
      const [people, adm] = await Promise.all([q(sb().from('profiles').select('id,username,full_name,role,grade,created_at').eq('school_id', schoolId).order('full_name')),
        q(sb().from('memberships').select('user_id').eq('school_id', schoolId).eq('role', 'school_admin').eq('status', 'active')).catch(() => [])]);
      const a = new Set(adm.map(m => m.user_id)); return people.map(p => ({ ...p, school_admin: a.has(p.id) || p.role === 'admin' }));
    },
    async setSchoolMember(userId, action) { await rpc('set_school_member', { p_user: userId, p_action: action }); },
    async teacherCode(schoolId) { const rows = await q(sb().from('school_secrets').select('teacher_code').eq('school_id', schoolId)); return rows[0] ? rows[0].teacher_code : null; },
    async resetTeacherCode(schoolId) { return rpc('reset_teacher_code', { p_school: schoolId }); },
    async approveSchoolRequest(id, slug, name) { if (!SLUG.test(slug)) throw new Error('The address may use small letters, numbers and dashes (3 to 50).'); if (STEM.reservedSchoolNames.includes(slug)) throw new Error('That address is kept for Supademy itself. Choose another.'); return rpc('approve_school_request', { p_request: id, p_slug: slug, p_name: name || null }); },
    async schoolAudit(schoolId) { const rows = await q(sb().from('audit_log').select('*').eq('school_id', schoolId).order('id', { ascending: false }).limit(150)); return rows; },
    async listCommunities(schoolId) { try { let x = sb().from('communities').select('*').eq('status', 'active').order('name'); if (schoolId) x = x.eq('school_id', schoolId); return await q(x); } catch (e) { return []; } },
    async getCommunity(slug) { try { const rows = await q(sb().from('communities').select('*').eq('slug', slug)); return rows[0] || null; } catch (e) { return null; } },
    async myMemberships() { if (!me()) return []; try { return await q(sb().from('memberships').select('role,school_id,status').eq('user_id', me().id)); } catch (e) { return []; } },
    // Texts come in the reader's language (my_notifications); before the database is updated the plain table still works
    async listNotifications(limit = 30) { if (!me()) return [];
      try { return await rpc('my_notifications', { p_limit: limit }); }
      catch (e) { if (!/my_notifications|PGRST202|schema cache|could not find/i.test(String((e && e.message) || e))) throw e; return q(sb().from('notifications').select('*').order('created_at', { ascending: false }).limit(limit)); } },
    async getNotifyPrefs() { const base = defaultPrefs(); if (!me()) return base;
      try { (await q(sb().from('notification_prefs').select('grp,in_app,push').eq('user_id', me().id))).forEach(r => { if (base[r.grp]) base[r.grp] = { in_app: !!r.in_app, push: !!r.push }; }); } catch (e) { Object.defineProperty(base, '_missing', { value: true }); }
      return base; },
    async setNotifyPref(grp, v) { if (!NOTIFY_GROUPS.includes(grp)) throw new Error('Unknown kind of notification'); if (!me()) throw new Error('Please log in');
      await q(sb().from('notification_prefs').upsert({ user_id: me().id, grp, in_app: v.in_app !== false, push: v.push !== false }, { onConflict: 'user_id,grp' })); },
    async sendToMyComputer(link) { if (!STEM.APP_LINK.test(String(link || ''))) throw new Error('That is not a page of Supademy'); return rpc('send_to_my_computer', { p_link: link }); },
    async setMyLanguage(lang) { if (!me()) return; return rpc('set_my_language', { p_lang: lang }); },
    async telegramStatus() { return rpc('telegram_status'); },
    async telegramLinkCode() { return rpc('telegram_link_code'); },
    async unlinkTelegram() { return rpc('unlink_telegram'); },
    // The person changes their own password. The current one is checked by signing in with it again, so a phone left open on a
    // table is not enough to take an account over; afterwards every other device has to sign in with the new one.
    async hasPassword() { const { data } = await sb().auth.getSession(), a = ((data.session || {}).user || {}).app_metadata || {}; return !a.providers || a.providers.includes('email'); },   // not someone who only uses Google
    async changePassword(current, next) {
      const { data } = await sb().auth.getSession(), email = ((data.session || {}).user || {}).email; if (!email) throw new Error('Log in again first');
      const a = await sb().auth.signInWithPassword({ email, password: current }); if (a.error) throw new Error(/invalid/i.test(a.error.message) ? 'The current password is not right' : a.error.message);
      const { error } = await sb().auth.updateUser({ password: next }); if (error) throw new Error(/different from/i.test(error.message) ? 'Choose a password that is not the old one' : error.message);
      try { await sb().auth.signOut({ scope: 'others' }); } catch (e) {}
    },
    // asking for the account to be deleted (the screens are in account-privacy.js)
    async myDeletionRequest() { return me() ? rpc('my_deletion_request') : null; },
    async requestAccountDeletion(note) { return rpc('request_account_deletion', { p_note: String(note || '').slice(0, 500) }); },
    async cancelAccountDeletion() { return rpc('cancel_account_deletion'); },
    async deletionRequests() { return rpc('deletion_request_list'); },
    async closeDeletionRequest(id, done = true) { return rpc('close_deletion_request', { p_id: id, p_done: !!done }); },
    async myData() { return rpc('my_data'); },   // "Download my data" (account-privacy.js)
    // "Next up": the few things you should do next, from the database's own next_up() (it runs with your access rules). Before the database is updated, none.
    async nextUp(limit = 6) { if (!me()) return [];
      try { return await rpc('next_up', { p_limit: limit }); }
      catch (e) { if (!/PGRST202|could not find the function|schema cache/i.test(String((e && e.message) || e))) throw e; return []; } },
    async unreadCount() { if (!me()) return 0; const { count, error } = await sb().from('notifications').select('id', { count: 'exact', head: true }).is('read_at', null); if (error) throw new Error(error.message); return count || 0; },
    async markNotificationsRead(ids) { return rpc('mark_notifications_read', { p_ids: ids && ids.length ? ids : null }); },
    async deleteNotification(id) { await q(sb().from('notifications').delete().eq('id', id)); },
    async sendReport(r) { if (!me()) throw new Error('Please log in to report something'); await q(sb().from('reports').insert({ reporter_id: me().id, ...cleanReport(r) })); },
    async listModeration(status) {
      let x = sb().from('reports').select('*').order('created_at', { ascending: false }).limit(200); if (status) x = x.eq('status', status);
      const rows = await q(x), who = await names(rows.flatMap(r => [r.reporter_id, r.handled_by]));
      return rows.map(r => ({ ...r, reporter: who[r.reporter_id] || null, handler: who[r.handled_by] || null }));
    },
    async resolveReport(id, status, resolution) { await rpc('resolve_report', { p_id: id, p_status: status, p_resolution: resolution || '' }); },
    async listAudit(limit = 100, beforeId) { let x = sb().from('audit_log').select('*').order('id', { ascending: false }).limit(limit); if (beforeId) x = x.lt('id', beforeId); return q(x); },
    async setAgeBand(userId, band) { await rpc('set_age_band', { p_user: userId, p_band: band || null }); },
    async listSchoolRequests() { const rows = await q(sb().from('school_requests').select('*').order('created_at', { ascending: false }).limit(200)); const who = await names(rows.map(r => r.user_id)); return rows.map(r => ({ ...r, account: who[r.user_id] || null })); },
    async mySchoolRequest() { if (!me()) return null; try { const rows = await q(sb().from('school_requests').select('id,school_name,status,created_at').eq('user_id', me().id).order('created_at', { ascending: false }).limit(1)); return rows[0] || null; } catch (e) { return null; } },
    async setSchoolRequestStatus(id, status) { if (!['new', 'contacted', 'approved', 'declined'].includes(status)) throw new Error('Unknown status'); await q(sb().from('school_requests').update({ status }).eq('id', id)); }
  };
};

/* ---------- Notification settings (the same grouping as the database function notification_group) ---------- */
// Days there (present or late) out of every day marked; an excused day is a day not attended. null when nothing is marked.
// One rule for the website and the phone app: packages/contracts/rules.json.
STEM.attendancePercent = c => { const there = (c.present || 0) + (c.late || 0), all = there + (c.absent || 0) + (c.excused || 0); return all ? Math.round(100 * there / all) : null; };
// The same from a register's rows.
STEM.attendanceCounts = rows => rows.reduce((c, r) => { c[r.status] = (c[r.status] || 0) + 1; return c; }, {});

const NOTIFY_GROUPS = STEM.NOTIFY_GROUPS = ['school', 'tutors', 'compete', 'family'];
STEM.notifyGroup = kind => {
  const k = String(kind || '');
  if (/^tutor\.course\.guardian/.test(k)) return 'system';   // a parent's approval for a child's course: never switched off
  if (k === 'tutor.approval') return 'system';                  // a parent's approval for a child's tutor request: never switched off
  if (/^(tutor|session)/.test(k)) return 'tutors';
  if (/^(competition|team|challenge|round)/.test(k)) return 'compete';
  if (/^(family|guardian|child)/.test(k)) return 'family';
  if (/^(assignment|class|classroom|community|course|lecture|exam|attendance|news|notice|school\.news|report|marks)/.test(k)) return 'school';
  return 'system';   // account, school.ready, payment and the like
};
const defaultPrefs = () => Object.fromEntries(NOTIFY_GROUPS.map(g => [g, { in_app: true, push: true }]));
// A page address that is safe to send: the part before any "?" and only plain characters; the home page when nothing is left
STEM.handoffLink = (hash = location.hash) => { const h = String(hash || '').split('?')[0]; return STEM.APP_LINK.test(h) ? h : '#dashboard'; };

/* ---------- DEMO (this browser) ---------- */
/* @demo-only const demo = () => ({}), demoTriggers = () => {}; */
const demo = s => {
  const { db, save, uid, nowISO, schoolOf, staffIn } = s._space, me = () => s._space.me();
  const D = () => { const d = db(); d.schools = d.schools || [{ ...SCHOOL }]; d.schools.forEach(x => { Object.keys(SCHOOL).forEach(k => { if (x[k] === undefined) x[k] = JSON.parse(JSON.stringify(SCHOOL[k])); }); });
    d.school_pages = d.school_pages || []; d.school_secrets = d.school_secrets || { [SCHOOL.id]: 'TBRANA26' }; d.memberships = d.memberships || []; d.communities = d.communities || [{ ...CLUB }]; d.notifications = d.notifications || []; d.reports = d.reports || []; d.audit = d.audit || []; return d; };
  const copy = v => JSON.parse(JSON.stringify(v));
  const need = r => { const u = me(); if (!u) throw new Error('Please log in'); if (r === 'staff' && !['teacher', 'admin', 'educator'].includes(u.role)) throw new Error('Teachers only'); if (r === 'admin' && u.role !== 'admin') throw new Error('Admins only'); return u; };
  const prefOf = (user_id, grp) => ((D().notify_prefs || {})[user_id] || {})[grp] || { in_app: true, push: true };
  const notify = (user_id, kind, title, body = '', link = '') => { if (user_id && prefOf(user_id, STEM.notifyGroup(kind)).in_app !== false) D().notifications.unshift({ id: uid(), user_id, kind, title: String(title).slice(0, 200), body: String(body || '').slice(0, 1000), link, read_at: null, created_at: nowISO() }); };
  const audit = (action, target_type = '', target_id = '', details = {}, school_id = SCHOOL.id) => { const u = me(); D().audit.unshift({ id: (D().audit[0] || { id: 0 }).id + 1, at: nowISO(), actor_id: u ? u.id : null, actor_name: u ? u.username : 'server', action, target_type, target_id: String(target_id), school_id, details }); };
  const isAdminDemo = () => !!me() && me().role === 'admin';
  const schoolAdminOf = sid => isAdminDemo() || (!!me() && !!sid && schoolOf(me()) === sid && me().role === 'teacher' && D().memberships.some(m => m.user_id === me().id && m.school_id === sid && m.role === 'school_admin'));
  const gen = (n, pre = '') => pre + Array.from({ length: n }, () => 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[Math.floor(Math.random() * 31)]).join('');
  const run = f => { try { const v = f(); save(); return Promise.resolve(v === undefined ? undefined : copy(v)); } catch (e) { return Promise.reject(e); } };
  STEM.demoNotify = notify; STEM.demoAudit = audit;   // used below to copy what the live database does on its own
  const deletions = () => { const d = D(); d.deletion_requests = d.deletion_requests || []; return d.deletion_requests; };
  const openOf = id => deletions().find(x => x.user_id === id && x.status === 'open') || null;
  return {
    hasPassword: async () => true,
    changePassword: (current, next) => run(() => { const u = D().users.find(x => x.id === need().id); if (u.password !== current) throw new Error('The current password is not right');
      if (next === current) throw new Error('Choose a password that is not the old one'); u.password = next; }),
    myDeletionRequest: () => run(() => { const u = me(); return u ? openOf(u.id) : null; }),
    requestAccountDeletion: note => run(() => { const u = need(); let r = openOf(u.id); if (r) return r;
      if (String(note || '').length > 500) throw new Error('Keep the note under 500 characters');
      const told = deletions().some(x => x.user_id === u.id && Date.now() - new Date(x.created_at) < 86400000);   // once a day per person, as in the database
      r = { id: uid(), user_id: u.id, note: String(note || '').trim(), status: 'open', created_at: nowISO() }; deletions().push(r);
      if (!told) db().users.filter(a => a.role === 'admin' && a.id !== u.id).forEach(a => notify(a.id, 'account.deletion', 'Account deletion asked', (u.full_name || u.username) + ' asked for their account to be deleted.', '#admin'));
      return r; }),
    cancelAccountDeletion: () => run(() => { const u = need(); const r = openOf(u.id); if (r) { r.status = 'cancelled'; r.note = ''; } }),
    deletionRequests: () => run(() => { need('admin'); return deletions().filter(r => r.status === 'open').map(r => { const p = db().users.find(x => x.id === r.user_id) || {}; const sc = D().schools.find(s => s.id === (p.id && schoolOf(p)));
      return { id: r.id, created_at: r.created_at, note: r.note, user_id: r.user_id, username: p.username || '', full_name: p.full_name || '', role: p.role || '', school: (sc && sc.name) || '', child: p.age_band ? p.age_band !== 'adult' : ['student', 'pending'].includes(p.role) }; }); }),
    closeDeletionRequest: (id, done = true) => run(() => { need('admin'); const r = deletions().find(x => x.id === id && x.status === 'open'); if (!r) throw new Error('That request is not open any more'); r.status = done ? 'done' : 'cancelled'; r.note = ''; }),
    // the same sections, with the same limits, as my_data() in the database, from this browser's demo data
    myData: () => run(() => {
      const u = need(), id = u.id, d = D(), all = k => d[k] || [], mine = (k, f = 'user_id') => all(k).filter(r => r[f] === id), at = (k, i) => all(k).find(r => r.id === i) || {};
      const pick = (r, map) => Object.fromEntries(Object.entries(map).map(([out, from]) => [out, r[from] ?? null])), each = (rows, map, more) => rows.map(r => ({ ...(more ? more(r) : {}), ...pick(r, map) }));
      const school = sid => at('schools', sid).name ?? null, course = i => at('courses', i).title ?? null, lesson = i => at('lessons', i).title ?? null, lab = i => at('labs', i).title ?? i, club = i => at('communities', i).name ?? null, comp = i => at('competitions', i).title ?? null;
      const person = i => (at('users', i).full_name || '').split(' ').map((w, k) => k ? w[0] + '.' : w).slice(0, 2).join(' ');
      const link = (mineKey, other) => mine('guardianships', mineKey).map(g => ({ name: g.status === 'active' ? at('users', g[other]).full_name ?? null : null, ...pick(g, { relation: 'relation', status: 'status', since: 'created_at' }) }));
      const tutorSees = r => r.tutor_id === id && (!r.needs_parent || r.parent_ok === true), WORDS = ['assignment.marked', 'challenge.marked', 'account.approved', 'report.closed', 'school.ready', 'competition.judged', 'competition.certificate', 'competition.advanced',
        'lecture.answer', 'classroom.started', 'tutor.approved', 'tutor.rejected', 'tutor.suspended', 'community.joined', 'handoff.computer', 'payment.claimed', 'payment.paid', 'payment.failed', 'payment.refunded', 'payment.return'];
      const made = (rows, more = {}) => each(rows, { title: 'title', made: 'created_at', ...more });
      const profile = all('tutor_profiles').find(t => t.user_id === id);
      return {
        about_this_file: { made_at: nowISO(), what: "What Supademy keeps about your account. Other people's names, words and records are left out. Passwords, sign-in keys and codes are never in it." },
        profile: { ...pick(u, { username: 'username', full_name: 'full_name', role: 'role', grade: 'grade', age_band: 'age_band', language: 'lang', interests: 'interests', account_made: 'created_at', signed_up_with: 'via' }), independent: !!u.independent, school: school(schoolOf(u)) },
        school_and_classes: {
          memberships: each(mine('memberships'), { role: 'role', status: 'status', since: 'created_at' }, m => ({ school: school(m.school_id) })),
          sections: each(mine('section_members'), { since: 'added_at' }, m => ({ section: at('school_sections', m.section_id).name, grade: at('school_sections', m.section_id).grade })),
          classes: each(mine('class_members'), { your_role: 'role', joined: 'joined_at' }, m => ({ class: at('classes', m.class_id).name })),
          tutor_course_places: each(mine('course_members'), { status: 'status', note: 'note', since: 'created_at' }, m => ({ course: course(m.course_id) })),
          live_classes_you_joined: each(mine('classroom_visits'), { as: 'role', at: 'joined_at' }, v => ({ lesson: lesson(v.lesson_id) })) },
        family: { your_children: link('guardian_id', 'student_id'), your_parents: link('student_id', 'guardian_id') },
        hand_ins_and_marks: {
          assignments: each(mine('submissions'), { handed_in: 'submitted_at', answer: 'answer', photos: 'files', mark: 'grade', feedback: 'feedback', marked: 'graded_at', auto_score: 'auto_score', auto_out_of: 'auto_max', steps_done: 'steps_done' },
            r => { const a = at('assignments', r.assignment_id); return { assignment: a.title, course: course(a.course_id), out_of: a.points }; }),
          gradebook: mine('assessment_scores').filter(r => at('assessments', r.assessment_id).published !== false).map(r => { const a = at('assessments', r.assessment_id); return { title: a.title, class: at('classes', a.class_id).name, kind: a.kind, score: r.score, out_of: a.max_points, comment: r.comment, due_on: a.due_on, updated: r.updated_at }; }),
          challenges: each(mine('challenge_submissions'), { value: 'value', passed: 'passed', score: 'score', feedback: 'feedback', at: 'created_at' }, r => ({ challenge: at('challenges', r.challenge_id).title })),
          report_cards: each(mine('report_cards').filter(r => r.published), { homeroom_comment: 'homeroom_comment', principal_comment: 'principal_comment', published: 'published_at' }, r => ({ term: at('school_terms', r.term_id).name, school: school(r.school_id) })) },
        exam_results: each(mine('attempts'), { started: 'started_at', submitted: 'submitted_at', score: 'score', out_of: 'max_score', percent: 'percent', passed: 'passed', your_answers: 'answers', question_results: 'detail' }, r => ({ exam: at('exams', r.exam_id).title })),
        attendance: each(mine('attendance'), { day: 'day', status: 'status', note: 'note' }, r => ({ section: at('school_sections', r.section_id).name })),
        competitions: {
          entries: each(mine('competition_entries'), { status: 'status', score: 'score', out_of: 'max_score', feedback: 'feedback', answers: 'answers', link: 'link', note: 'note', started: 'started_at', sent: 'submitted_at' }, r => ({ competition: comp(r.competition_id), team: at('competition_teams', r.team_id).name ?? null })),
          teams_you_lead: all('competition_teams').filter(t => t.captain_id === id || t.coach_id === id).map(t => ({ team: t.name, competition: comp(t.competition_id), as: t.captain_id === id ? 'captain' : 'coach', made: t.created_at })),
          practice_and_tries: each(mine('competition_attempts'), { kind: 'kind', value: 'value', score: 'score', at: 'at' }, r => ({ competition: comp(r.competition_id) })),
          prizes: each(mine('competition_awards'), { prize: 'prize_title', place: 'place', status: 'status', handed: 'handed_at', at: 'created_at' }, r => ({ competition: comp(r.competition_id) })),
          judging: each(mine('competition_judges'), { since: 'added_at' }, r => ({ competition: comp(r.competition_id), marks_you_gave: mine('competition_marks', 'judge_id').filter(k => at('competition_entries', k.entry_id).competition_id === r.competition_id).length })) },
        certificates_and_badges: {
          certificates: each(mine('certificates'), { code: 'code', level: 'level', title: 'title', place: 'place', team: 'team', issued: 'issued_at' }, r => ({ subject: at('subjects', r.subject_id).name ?? null })),
          badges: each(mine('badges'), { name: 'name', place: 'place', awarded: 'awarded_at' }) },
        labs_and_lessons: {
          labs: each(mine('progress'), { seconds: 'seconds', actions: 'interactions', completed: 'completed', first: 'first_at', last: 'last_at' }, r => ({ lab: lab(r.lab_id) })),
          lessons_finished: each(mine('lesson_progress'), { at: 'completed_at' }, r => ({ course: course(r.course_id), lesson: lesson(r.lesson_id) })),
          lab_results: each(mine('lab_results'), { note: 'note', readings: 'readings', saved: 'saved_at' }, r => ({ lab: lab(r.lab_id), lesson: lesson(r.lesson_id) })),
          lab_reports: each(mine('reports'), { title: 'title', hypothesis: 'hypothesis', method: 'method', results: 'results', conclusion: 'conclusion', shared: 'shared', made: 'created_at', changed: 'updated_at' }, r => ({ lab: lab(r.lab_id) })),
          private_lecture_notes: each(mine('lecture_notes'), { note: 'body', changed: 'updated_at' }, r => ({ lesson: lesson(r.lesson_id) })),
          lecture_questions: each(mine('lecture_questions', 'author_id'), { question: 'body', answer: 'answer', answered: 'answered_at', hidden: 'hidden', asked: 'created_at' }, r => ({ lesson: lesson(r.lesson_id) })),
          questions_you_voted_for: mine('lecture_question_votes').length },
        projects_and_cv: {
          projects: each(mine('projects'), { kind: 'kind', title: 'title', notes: 'notes', content: 'data', public: 'is_public', made: 'created_at', changed: 'updated_at' }),
          cv: each(mine('cvs'), { headline: 'headline', bio: 'bio', photo: 'photo', profession: 'profession', linkedin: 'linkedin', skills: 'skills', interests: 'interests', links: 'links', public: 'is_public', changed: 'updated_at' })[0] || null },
        posts_and_messages: {
          class_posts: each(mine('class_posts', 'author_id'), { kind: 'kind', title: 'title', text: 'body', link: 'link', due: 'due_date', at: 'created_at' }, r => ({ class: at('classes', r.class_id).name })),
          class_comments: each(mine('post_comments', 'author_id'), { text: 'body', at: 'created_at' }), class_posts_you_liked: mine('post_likes').length,
          course_announcements: each(mine('course_announcements', 'author_id'), { title: 'title', text: 'body', at: 'created_at' }, r => ({ course: course(r.course_id) })),
          blog_posts: each(mine('blog'), { title: 'title', text: 'body', tags: 'tags', published: 'published', made: 'created_at', changed: 'updated_at' }),
          blog_comments: each(mine('blog_comments'), { text: 'body', at: 'created_at' }), blog_posts_you_liked: mine('blog_likes').length,
          clubs: each(mine('community_members'), { your_role: 'role', joined: 'joined_at' }, r => ({ club: club(r.community_id) })),
          club_requests: each(mine('community_requests'), { at: 'created_at' }, r => ({ club: club(r.community_id) })),
          club_posts: each(mine('community_posts', 'author_id'), { kind: 'kind', title: 'title', text: 'body', hidden: 'hidden', at: 'created_at' }, r => ({ club: club(r.community_id) })),
          club_replies: each(mine('community_comments', 'author_id'), { text: 'body', hidden: 'hidden', at: 'created_at' }, r => ({ club: club(at('community_posts', r.post_id).community_id) })),
          club_posts_you_liked: mine('community_likes').length,
          ratings: each(mine('ratings'), { of: 'target_type', stars: 'stars', comment: 'comment', at: 'created_at' }),
          reports_you_made: each(mine('reports', 'reporter_id'), { about: 'target_type', reason: 'reason', details: 'details', status: 'status', answer: 'resolution', at: 'created_at', closed: 'handled_at' }) },
        tutoring: {
          your_requests: each(mine('tutor_requests', 'requester_id'), { learner_name: 'learner_name', learner_grade: 'learner_grade', subject: 'subject', mode: 'mode', area: 'area', times: 'times', your_message: 'message', status: 'status', tutor_reply: 'tutor_note', parent_said_yes: 'parent_ok', asked: 'created_at', answered: 'responded_at' }, r => ({ tutor: person(r.tutor_id) })),
          requests_to_every_tutor: each(mine('tutor_calls', 'requester_id'), { subject: 'subject', mode: 'mode', area: 'area', learner_name: 'learner_name', learner_grade: 'learner_grade', times: 'times', your_message: 'message', budget_birr: 'budget', status: 'status', parent_said_yes: 'parent_ok', asked: 'created_at' }),
          requests_to_you: each(all('tutor_requests').filter(tutorSees), { subject: 'subject', mode: 'mode', status: 'status', your_reply: 'tutor_note', asked: 'created_at', answered: 'responded_at' }),
          your_answers_as_a_parent: each(mine('tutor_requests', 'parent_id').filter(r => r.parent_answered_at), { you_said_yes: 'parent_ok', at: 'parent_answered_at' }),
          your_messages: each(mine('tutor_messages', 'sender_id'), { text: 'body', at: 'created_at' }),
          sessions: all('tutor_sessions').map(x => [x, at('tutor_requests', x.request_id)]).filter(([, r]) => r.requester_id === id || tutorSees(r)).map(([x, r]) => ({ your_side: r.tutor_id === id ? 'tutor' : 'family', subject: r.subject, starts: x.starts_at, minutes: x.minutes, fee_birr: (x.fee_minor || 0) / 100, currency: x.currency || 'ETB', status: x.status, note: x.note })),
          reviews_you_wrote: each(mine('tutor_reviews', 'author_id'), { stars: 'stars', comment: 'comment', at: 'created_at' }, r => ({ tutor: person(r.tutor_id) })),
          your_tutor_profile: profile ? Object.fromEntries(Object.entries(profile).filter(([k]) => !['user_id', 'reviewed_by'].includes(k))) : null },
        payments: {
          for_you_or_by_you: all('payments').filter(p => p.payer_id === id || p.user_id === id).map(p => ({ for: p.course_title, amount_birr: (p.amount_minor || 0) / 100, currency: p.currency || 'ETB', paid_with: p.provider, status: p.status, you_paid: p.payer_id === id, ...pick(p, { note: 'note', said_paid: 'claimed_at', confirmed: 'paid_at', made: 'created_at' }) })),
          paid_to_you_as_a_tutor: all('payments').filter(p => p.tutor_id === id && p.payer_id !== id && p.user_id !== id).map(p => ({ for: p.course_title, amount_birr: (p.amount_minor || 0) / 100, currency: p.currency || 'ETB', ...pick(p, { status: 'status', confirmed: 'paid_at', made: 'created_at' }) })) },
        notifications: {
          settings: Object.entries((d.notify_prefs || {})[id] || {}).map(([group, v]) => ({ group, in_app: v.in_app, push: v.push })), phones_and_browsers_that_get_push: [], telegram: null,
          received: mine('notifications').map(n => ({ kind: n.kind, at: n.created_at, ...(n.read_at ? { read: n.read_at } : {}), ...(WORDS.includes(n.kind) || (n.kind === 'report.published' && u.role === 'student') ? { title: n.title, text: n.body } : {}) })) },
        account_deletion_requests: each(mine('deletion_requests'), { your_reason: 'note', status: 'status', asked: 'created_at', closed: 'closed_at' }),
        school_requests: each(mine('school_requests'), { school_name: 'school_name', city: 'city', region: 'region', country: 'country', students: 'students', contact_name: 'contact_name', contact_role: 'contact_role', phone: 'phone', email: 'email', message: 'message', status: 'status', asked: 'created_at' }),
        ai_tutor_use: each(mine('aiUsage'), { day: 'day', questions: 'count' }),
        things_you_made: {
          courses: made(all('courses').filter(c => c.created_by === id || c.tutor_id === id), { published: 'published' }),
          classes: each(mine('classes', 'owner_id'), { name: 'name', archived: 'archived', made: 'created_at' }),
          homeroom_sections: each(mine('school_sections', 'homeroom_teacher'), { section: 'name', grade: 'grade' }),
          gradebook_items: made(mine('assessments', 'created_by')), exams: made(mine('exams', 'created_by')), challenges: made(mine('challenges', 'created_by')), competitions: made(mine('competitions', 'created_by')),
          school_events: each(mine('school_events', 'created_by'), { title: 'title', on: 'starts_on' }), school_pages: made(mine('school_pages', 'created_by')), notices: each(mine('news', 'created_by'), { title: 'title', on: 'date' }),
          studio_files: each(mine('studio_files', 'owner_id'), { title: 'title', kind: 'kind', bytes: 'size_bytes', made: 'created_at' }),
          whiteboards_you_saved: each(mine('lesson_boards', 'saved_by'), { saved: 'saved_at' }, r => ({ lesson: lesson(r.lesson_id) })),
          library_books: each(mine('library_books', 'added_by'), { title: 'title', kind: 'kind', status: 'status', added: 'created_at' }), background_jobs_you_started: [] },
        activity_record: each(mine('audit', 'actor_id'), { at: 'at', action: 'action', on: 'target_type' }) };
    }),
    getProducts: () => Promise.resolve(copy((db().settings || {}).products || STEM.DEFAULT_PRODUCT_SWITCHES)),
    saveProducts: v => run(() => { need('admin'); db().settings = { ...(db().settings || {}), products: productsOk(v) }; audit('settings.update', 'setting', 'products', { value: v }); }),
    listSchools: (all = false) => run(() => D().schools.filter(x => all ? (x.status === 'active' || schoolAdminOf(x.id)) : x.status === 'active' && x.listed !== false).sort((a, b) => a.name.localeCompare(b.name))),
    getSchool: slug => run(() => D().schools.find(x => x.slug === slug && (x.status === 'active' || schoolAdminOf(x.id))) || null),
    getSchoolById: id => run(() => D().schools.find(x => x.id === id) || null),
    saveSchool: (id, f) => run(() => { const x = D().schools.find(y => y.id === id); if (!x) throw new Error('School not found'); if (!schoolAdminOf(id)) throw new Error('Only the school\'s admins can change it'); Object.assign(x, schoolOk(pick(f, SCHOOL_FIELDS))); audit('schools.update', 'schools', id, { name: x.name }, id); }),
    setSchoolStatus: (id, status) => run(() => { need('admin'); if (!['active', 'suspended'].includes(status)) throw new Error('Unknown status'); const x = D().schools.find(y => y.id === id); x.status = status; audit('schools.update', 'schools', id, { status }, id); }),
    mySchool: () => run(() => { const u = me(); const sid = u && schoolOf(u); const sc = sid && D().schools.find(x => x.id === sid); return sc ? { ...sc, admin: schoolAdminOf(sid) } : null; }),
    schoolStats: id => run(() => { const sc = D().schools.find(x => x.id === id); if (!sc) return null; const us = db().users.filter(u => schoolOf(u) === id);
      const sch = c => c.school_id === undefined || c.school_id === 'school-1' ? SCHOOL.id : c.school_id;
      return { students: us.filter(u => u.role === 'student').length, teachers: us.filter(u => ['teacher', 'admin'].includes(u.role)).length, classes: (db().classes || []).filter(c => sch(c) === id && !c.archived).length, courses: (db().courses || []).filter(c => sch(c) === id && c.published).length }; }),
    listSchoolPages: (schoolId, all = false) => run(() => D().school_pages.filter(p => p.school_id === schoolId && (p.published || (all && schoolAdminOf(schoolId)))).sort((a, b) => a.position - b.position || a.created_at.localeCompare(b.created_at))),
    saveSchoolPage: p => run(() => { const sid = p.id ? (D().school_pages.find(x => x.id === p.id) || {}).school_id : p.school_id; if (!schoolAdminOf(sid)) throw new Error('Only the school\'s admins can change its pages'); const f = pageOk(p);
      if (D().school_pages.some(x => x.school_id === sid && x.slug === f.slug && x.id !== p.id)) throw new Error('Another page already uses that address');
      if (p.id) { Object.assign(D().school_pages.find(x => x.id === p.id), f, { updated_at: nowISO() }); return p.id; }
      const id = uid(); D().school_pages.push({ ...f, id, school_id: sid, created_by: me().id, created_at: nowISO(), updated_at: nowISO() }); return id; }),
    deleteSchoolPage: id => run(() => { const x = D().school_pages.find(p => p.id === id); if (!x || !schoolAdminOf(x.school_id)) throw new Error('Not allowed'); D().school_pages = D().school_pages.filter(p => p.id !== id); }),
    schoolPeople: schoolId => run(() => { if (!staffIn(schoolId)) throw new Error('Not allowed'); const adm = new Set(D().memberships.filter(m => m.school_id === schoolId && m.role === 'school_admin').map(m => m.user_id));
      return db().users.filter(u => schoolOf(u) === schoolId).map(u => ({ id: u.id, username: u.username, full_name: u.full_name, role: u.role, grade: u.grade, created_at: u.created_at, school_admin: adm.has(u.id) || u.role === 'admin' })).sort((a, b) => a.full_name.localeCompare(b.full_name)); }),
    setSchoolMember: (userId, action) => run(() => { const t = db().users.find(u => u.id === userId); if (!t) throw new Error('User not found'); const sid = schoolOf(t);
      if (!sid || !schoolAdminOf(sid)) throw new Error('Only the school\'s admins can do this'); if (t.role === 'admin' && !isAdminDemo()) throw new Error('This account is managed by the Supademy team');
      const M = D().memberships;
      if (action === 'approve') { if (t.role !== 'pending') throw new Error('This person is not waiting for approval'); t.role = 'teacher'; t.independent = false; t.school_id = sid; notify(t.id, 'account.approved', 'Your teacher account is ready', 'You can now create classes, courses and exams.', '#dashboard'); }
      else if (action === 'decline') { if (t.role !== 'pending') throw new Error('This person is not waiting for approval'); t.school_id = null; }
      else if (action === 'admin') { if (t.role !== 'teacher') throw new Error('Only a teacher of the school can be a school admin'); if (!M.some(m => m.user_id === userId && m.school_id === sid && m.role === 'school_admin')) M.push({ user_id: userId, school_id: sid, role: 'school_admin' }); }
      else if (action === 'unadmin') { if (!M.some(m => m.school_id === sid && m.role === 'school_admin' && m.user_id !== userId && schoolOf(db().users.find(u => u.id === m.user_id)) === sid)) throw new Error('A school needs at least one admin. Make someone else an admin first.');
        D().memberships = M.filter(m => !(m.user_id === userId && m.school_id === sid && m.role === 'school_admin')); }
      else if (action === 'remove') { if (userId === me().id) throw new Error('You cannot remove yourself');
        const sch = c => c.school_id === undefined || c.school_id === 'school-1' ? SCHOOL.id : c.school_id;
        (db().classes || []).forEach(c => { if (c.owner_id === userId && sch(c) === sid) c.owner_id = me().id; });
        db().class_members = db().class_members.filter(m => !(m.user_id === userId && sch((db().classes || []).find(c => c.id === m.class_id) || {}) === sid));
        D().memberships = D().memberships.filter(m => !(m.user_id === userId && m.school_id === sid));
        t.independent = t.role === 'student'; t.role = t.role === 'student' ? 'student' : 'pending'; t.school_id = null; }
      else throw new Error('Unknown action');
      audit('school.member.' + action, 'profile', userId, { username: t.username }, sid); }),
    teacherCode: schoolId => run(() => schoolAdminOf(schoolId) ? D().school_secrets[schoolId] || null : null),
    resetTeacherCode: schoolId => run(() => { if (!schoolAdminOf(schoolId)) throw new Error('Only the school\'s admins can do this'); const c = gen(7, 'T'); D().school_secrets[schoolId] = c; audit('school.teacher_code', 'school', schoolId, {}, schoolId); return c; }),
    approveSchoolRequest: (id, slug, name) => run(() => { need('admin'); const r = (db().school_requests || []).find(x => x.id === id); if (!r) throw new Error('Request not found'); if (r.school_id) return r.school_id;
      slug = String(slug || '').toLowerCase().trim(); if (!SLUG.test(slug)) throw new Error('The address may use small letters, numbers and dashes (3 to 50).');
      if (STEM.reservedSchoolNames.includes(slug)) throw new Error('That address is kept for Supademy itself. Choose another.'); if (D().schools.some(x => x.slug === slug)) throw new Error('Another school already uses that address');
      const sc = { ...JSON.parse(JSON.stringify(SCHOOL)), id: uid(), slug, name: String(name || r.school_name).trim(), name_am: '', city: r.city || '', region: r.region || '', country: r.country || 'Ethiopia', about: '', tagline: '', color: '#4f46e5', email: r.email || '', phone: r.phone || '', status: 'active', created_at: nowISO() };
      D().schools.push(sc); D().school_secrets[sc.id] = gen(7, 'T');
      const u = db().users.find(x => x.id === r.user_id); if (u) { u.role = 'teacher'; u.school_id = sc.id; u.independent = false; D().memberships.push({ user_id: u.id, school_id: sc.id, role: 'school_admin' });
        notify(u.id, 'school.ready', 'Your school is ready on Supademy', 'Open My school to set up your school\'s site, pages and teachers.', '#my/school'); }
      r.status = 'approved'; r.school_id = sc.id; r.handled_by = me().id; r.handled_at = nowISO(); audit('school.create', 'school', sc.id, { name: sc.name, slug }, sc.id); return sc.id; }),
    schoolAudit: schoolId => run(() => { if (!schoolAdminOf(schoolId)) throw new Error('Not allowed'); return D().audit.filter(a => a.school_id === schoolId).slice(0, 150); }),
    listCommunities: schoolId => run(() => D().communities.filter(c => c.status === 'active' && (!schoolId || c.school_id === schoolId))),
    getCommunity: slug => run(() => D().communities.find(c => c.slug === slug) || null),
    myMemberships: () => run(() => { const u = me(); const sid = u && schoolOf(u); if (!u) return []; const out = u.role === 'admin' ? [{ role: 'platform_admin', school_id: null }] : [];
      if (sid) { if (['admin', 'teacher', 'student'].includes(u.role)) out.push({ role: u.role === 'admin' ? 'school_admin' : u.role, school_id: sid }); if (u.role === 'teacher' && schoolAdminOf(sid)) out.push({ role: 'school_admin', school_id: sid }); }
      return out.map(m => ({ ...m, status: 'active' })); }),
    listNotifications: (limit = 30) => run(() => { const u = me(); return u ? D().notifications.filter(n => n.user_id === u.id).slice(0, limit) : []; }),
    getNotifyPrefs: () => run(() => { const u = me(), base = defaultPrefs(); if (u) Object.assign(base, copy((D().notify_prefs || {})[u.id] || {})); return base; }),
    setNotifyPref: (grp, v) => run(() => { const u = need(); if (!NOTIFY_GROUPS.includes(grp)) throw new Error('Unknown kind of notification'); const d = D(); d.notify_prefs = d.notify_prefs || {}; d.notify_prefs[u.id] = d.notify_prefs[u.id] || {}; d.notify_prefs[u.id][grp] = { in_app: v.in_app !== false, push: v.push !== false }; }),
    sendToMyComputer: link => run(() => { const u = need(); if (!STEM.APP_LINK.test(String(link || ''))) throw new Error('That is not a page of Supademy');
      const hour = D().notifications.filter(n => n.user_id === u.id && n.kind === 'handoff.computer' && Date.parse(n.created_at) > Date.now() - 3600000).length;
      if (hour >= 20) throw new Error('You have sent many pages in the last hour. Try again later');
      notify(u.id, 'handoff.computer', 'Open this on your computer', 'You sent this page from your phone. Tap to open it.', link); }),
    setMyLanguage: () => Promise.resolve(),   // the demo keeps the language in this browser only
    telegramStatus: () => run(() => ({ on: true, linked: !!(D().telegram || {})[need().id], bot: '' })),
    telegramLinkCode: () => run(() => { const d = D(); d.telegram = d.telegram || {}; d.telegram[need().id] = true; return 'demo'; }),
    unlinkTelegram: () => run(() => { const d = D(); if (d.telegram) delete d.telegram[need().id]; }),
    // The same list the database's next_up() gives, worked out from the demo data (same kinds, same order, same links).
    nextUp: (limit = 6) => run(() => { const u = me(); if (!u) return []; const d = db(), now = Date.now(), today = new Date(); today.setHours(0, 0, 0, 0);
      const ymd = x => { const t = new Date(x); return isNaN(t) ? null : `${t.getFullYear()}-${String(t.getMonth() + 1).padStart(2, '0')}-${String(t.getDate()).padStart(2, '0')}`; };
      const out = [], mySch = schoolOf(u), course = id => (d.courses || []).find(c => c.id === id);
      const inSec = c => { const s = (d.course_sections || []).filter(x => x.course_id === c.id).map(x => x.section_id); return !s.length || (d.section_members || []).some(m => m.user_id === u.id && s.includes(m.section_id)); };
      const visible = c => !!c && c.published && (c.tutor_id ? (d.course_members || []).some(m => m.course_id === c.id && m.user_id === u.id && m.status === 'active') : (!c.school_id || c.school_id === mySch) && inSec(c));
      if (u.role === 'student') {
        (d.assignments || []).forEach(a => { const c = course(a.course_id); if (!visible(c) || !a.published || !a.due_date) return;
          const end = Date.parse(a.due_date + 'T23:59:59'); if (!(end >= +today - 14 * 864e5) || (d.submissions || []).some(x => x.assignment_id === a.id && x.user_id === u.id)) return;
          out.push({ kind: 'handin', ref: a.id, title: a.title, detail: c.title || '', due: new Date(end).toISOString(), n: 1, link: '#assignment-' + a.id, weight: end < +today ? 10 : 20 }); });
        (d.lessons || []).forEach(l => { const c = course(l.course_id); if (!visible(c) || !l.scheduled_at) return; const at = Date.parse(l.scheduled_at);
          if (!(at >= now - 2 * 36e5 && at <= now + 2 * 864e5) || (l.release_at && Date.parse(l.release_at) > now)) return;
          out.push({ kind: 'lecture', ref: l.id, title: l.title, detail: c.title || '', due: new Date(at).toISOString(), n: 1, link: '#lectures/' + ymd(at), weight: 30 }); });
      } else if (u.role === 'teacher' || u.role === 'educator') {
        const mine = new Set((d.courses || []).filter(c => c.created_by === u.id).map(c => c.id)), as = new Set((d.assignments || []).filter(a => mine.has(a.course_id)).map(a => a.id));
        const w = (d.submissions || []).filter(x => as.has(x.assignment_id) && x.grade == null);
        if (w.length) out.push({ kind: 'mark', ref: null, title: '', detail: '', due: w.map(x => x.submitted_at).filter(Boolean).sort()[0] || null, n: w.length, link: '#my/academy/assignments', weight: 15 });
      } else if (u.role === 'tutor') {
        const w = (d.tutor_requests || []).filter(r => r.tutor_id === u.id && r.status === 'requested');
        if (w.length) out.push({ kind: 'request', ref: null, title: '', detail: '', due: w.map(x => x.created_at).filter(Boolean).sort()[0] || null, n: w.length, link: '#my/tutors/requests', weight: 12 });
      } else if (u.role === 'parent') {
        const kids = new Set((d.guardianships || []).filter(g => g.guardian_id === u.id && g.status === 'active').map(g => g.student_id)), t0 = ymd(now);
        (d.attendance || []).filter(a => kids.has(a.user_id) && a.day === t0 && a.status === 'absent').forEach(a => { const k = db().users.find(x => x.id === a.user_id) || {};
          out.push({ kind: 'absent', ref: a.user_id, title: k.full_name || '', detail: '', due: today.toISOString(), n: 1, link: '#my/family', weight: 11 }); });
        const ask = (d.tutor_requests || []).filter(r => r.needs_parent && r.status === 'waiting_parent' && kids.has(r.requester_id));
        if (ask.length) out.push({ kind: 'approve', ref: null, title: '', detail: '', due: ask.map(x => x.created_at).filter(Boolean).sort()[0] || null, n: ask.length, link: '#my/tutors/mine', weight: 9 });
      }
      return out.sort((x, y) => x.weight - y.weight || String(x.due || '9').localeCompare(String(y.due || '9')) || String(x.title).localeCompare(String(y.title))).slice(0, Math.min(Math.max(+limit || 6, 1), 20)); }),
    unreadCount: () => run(() => { const u = me(); return u ? D().notifications.filter(n => n.user_id === u.id && !n.read_at).length : 0; }),
    markNotificationsRead: ids => run(() => { const u = need(); let n = 0; D().notifications.forEach(x => { if (x.user_id === u.id && !x.read_at && (!ids || !ids.length || ids.includes(x.id))) { x.read_at = nowISO(); n++; } }); return n; }),
    deleteNotification: id => run(() => { const u = need(); D().notifications = D().notifications.filter(x => !(x.id === id && x.user_id === u.id)); }),
    sendReport: r => run(() => { const u = need(); const recent = D().reports.filter(x => x.reporter_id === u.id && Date.now() - Date.parse(x.created_at) < 36e5).length; if (recent >= 10) throw new Error('You have sent many reports in the last hour. Please wait a little, or tell a teacher in person.'); D().reports.unshift({ id: uid(), reporter_id: u.id, school_id: SCHOOL.id, status: 'open', resolution: '', handled_by: null, handled_at: null, created_at: nowISO(), ...cleanReport(r) }); }),
    listModeration: status => run(() => { need('staff'); const who = id => { const x = db().users.find(u => u.id === id); return x ? { id: x.id, username: x.username, full_name: x.full_name } : null; }; return D().reports.filter(r => !status || r.status === status).map(r => ({ ...r, reporter: who(r.reporter_id), handler: who(r.handled_by) })); }),
    resolveReport: (id, status, resolution) => run(() => { const u = need('staff'); if (!['reviewing', 'resolved', 'dismissed'].includes(status)) throw new Error('Unknown status'); const r = D().reports.find(x => x.id === id); if (!r) throw new Error('Report not found'); Object.assign(r, { status, resolution: String(resolution || '').slice(0, 2000), handled_by: u.id, handled_at: nowISO() }); audit('report.' + status, 'report', id, { target_type: r.target_type, target_id: r.target_id, reason: r.reason }); if (status !== 'reviewing') notify(r.reporter_id, 'report.closed', 'Thank you for your report', status === 'resolved' ? 'A teacher looked at it and took action.' : 'A teacher looked at it and decided no action was needed.'); }),
    listAudit: (limit = 100, beforeId) => run(() => { need('admin'); return D().audit.filter(a => !beforeId || a.id < beforeId).slice(0, limit); }),
    listSchoolRequests: () => run(() => { need('admin'); const rs = db().school_requests || []; return rs.map(r => { const u = db().users.find(x => x.id === r.user_id); return { ...r, account: u ? { id: u.id, username: u.username, full_name: u.full_name } : null }; }); }),
    mySchoolRequest: () => run(() => { const u = me(); if (!u) return null; return (db().school_requests || []).find(r => r.user_id === u.id) || null; }),
    setSchoolRequestStatus: (id, status) => run(() => { const u = need('admin'); if (!['new', 'contacted', 'approved', 'declined'].includes(status)) throw new Error('Unknown status'); const r = (db().school_requests || []).find(x => x.id === id); if (!r) throw new Error('Request not found'); r.status = status; r.handled_by = u.id; r.handled_at = nowISO(); audit('school_request.' + status, 'school_request', id, { name: r.school_name }); }),
    setAgeBand: (userId, band) => run(() => { const u = need('staff'); const t = db().users.find(x => x.id === userId); if (!t) throw new Error('User not found'); if (band && !['under13', '13to17', 'adult'].includes(band)) throw new Error('Unknown age band'); if (u.role !== 'admin' && !['student', 'pending'].includes(t.role)) throw new Error('Only teachers and admins can set a student’s age band'); const from = t.age_band || null; t.age_band = band || null; audit('user.age_band', 'profile', userId, { username: t.username, from, to: t.age_band }); })
  };
};

// The demo copies what the live database does by itself: notifications and audit entries after certain actions
const demoTriggers = s => {
  const { db } = s._space, me = () => s._space.me(), wrap = (name, after) => { const f = s[name]; if (typeof f !== 'function') return; s[name] = async (...a) => { const before = JSON.parse(JSON.stringify(db())); const r = await f.apply(s, a); try { after(a, r, before); s._space.save(); } catch (e) { console.warn(e); } return r; }; };
  wrap('gradeSubmission', ([id], r, before) => { const x = (db().submissions || []).find(y => y.id === id); if (!x) return; const asg = (db().assignments || []).find(y => y.id === x.assignment_id); STEM.demoNotify(x.user_id, 'assignment.marked', 'Your assignment was marked', asg ? asg.title : '', '#assignment-' + x.assignment_id);
    // their linked parents, by first name only, and only when the mark changed
    const old = (before.submissions || []).find(y => y.id === id); if (old && old.grade === x.grade) return;
    const first = String((((db().users || []).find(u => u.id === x.user_id) || {}).full_name) || '').trim().split(/\s+/)[0];
    (db().guardianships || []).filter(g => g.student_id === x.user_id && g.status === 'active').forEach(g => STEM.demoNotify(g.guardian_id, 'family.mark', first + ': an assignment was marked', asg ? asg.title : '', '#my/family')); });
  wrap('savePost', ([p], id, before) => { if (p.id) return; const c = (db().classes || []).find(x => x.id === p.class_id); (db().class_members || []).filter(m => m.class_id === p.class_id && m.role === 'student' && m.user_id !== (me() || {}).id).forEach(m => STEM.demoNotify(m.user_id, 'class.post', 'New in ' + (c ? c.name : 'your class'), p.title || String(p.body || '').slice(0, 200), '#class-' + p.class_id)); });
  // a school's new notice reaches its students and their linked parents, once each and not the writer
  wrap('saveNews', ([n], r, before) => {
    if (n && n.id && (before.news || []).some(x => x.id === n.id)) return;
    const had = new Set((before.news || []).map(x => x.id));
    (db().news || []).filter(x => !had.has(x.id)).forEach(x => {
      const sid = x.school_id === 'school-1' ? (STEM.DEMO_SCHOOL || {}).id || 'school-1' : x.school_id;
      if (!sid) return;
      const school = (db().schools || []).find(y => y.id === sid) || (STEM.DEMO_SCHOOL || {});
      const students = (db().users || []).filter(u => u.role === 'student' && s._space.schoolOf(u) === sid).map(u => u.id);
      const to = new Map(students.map(id => [id, '#my/school/notices']));
      (db().guardianships || []).filter(g => g.status === 'active' && students.includes(g.student_id)).forEach(g => { if (!to.has(g.guardian_id)) to.set(g.guardian_id, '#my/family/school'); });
      to.delete((me() || {}).id);
      to.forEach((link, id) => STEM.demoNotify(id, 'school.news', 'New notice from ' + (school.name || 'your school'), x.title, link));
    });
  });
  wrap('markSubmission', ([id, score, passed]) => { const x = (db().challenge_submissions || []).find(y => y.id === id); if (!x) return; const ch = (db().challenges || []).find(c => c.id === x.challenge_id); STEM.demoNotify(x.user_id, 'challenge.marked', passed ? 'Challenge passed' : 'Challenge marked', ch ? ch.title : '', ch ? '#class-' + ch.class_id : ''); });
  wrap('manageUsers', ([body], r, before) => {
    if (!body || body.action !== 'role') return; const old = (before.users || []).find(u => u.id === body.user_id), now = db().users.find(u => u.id === body.user_id); if (!old || !now || old.role === now.role) return;
    STEM.demoAudit('user.role', 'profile', now.id, { username: now.username, from: old.role, to: now.role });
    if (old.role === 'pending' && now.role === 'teacher') STEM.demoNotify(now.id, 'account.approved', 'Your teacher account is ready', 'You can now create classes, courses and exams.', '#dashboard');
  });
  wrap('saveSettings', ([key]) => { STEM.demoAudit('settings.update', 'setting', key, {}); });
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => {
  const s = make();
  if (s.mode === 'live') Object.assign(s, live(s));
  else if (s.mode === 'demo') { Object.assign(s, demo(s)); demoTriggers(s); }
  return s;   // 'unavailable': these functions are missing, so pages fall back to the built-in defaults
};
})();
