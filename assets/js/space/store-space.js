/* Askolar shared services in the data layer: product switches, schools, communities, notifications,
   reports (moderation), the audit log and age bands. Adds the same functions to both versions of STEM.store:
   LIVE (Supabase, where row-level security decides what each person may see or change) and DEMO (this browser only). */
(() => {
const SCHOOL = STEM.DEFAULT_SCHOOL = {
  id: 'a0000000-0000-4000-8000-000000000001', slug: 'dangila-gss', name: 'Dangila General Secondary School',
  name_am: 'ዳንግላ አጠቃላይ ሁለተኛ ደረጃ ትምህርት ቤት', city: 'Dangila', region: 'Amhara',
  about: 'The first school on Askolar and home of the Brana STEM Club.', logo: '', status: 'active'
};
const CLUB = STEM.DEFAULT_CLUB = {
  id: 'b0000000-0000-4000-8000-000000000001', slug: 'brana-stem-club', name: 'Brana STEM Club', name_am: 'ብራና STEM ክበብ',
  kind: 'club', school_id: SCHOOL.id, visibility: 'public', status: 'active',
  description: 'The STEM Club of Dangila General Secondary School. We learn science, technology, engineering and mathematics by doing.'
};
const REASONS = STEM.REPORT_REASONS = [['unsafe', 'Unsafe or harmful'], ['bullying', 'Bullying or unkind'], ['inappropriate', 'Not suitable for school'], ['spam', 'Spam or advertising'], ['privacy', 'Shares private information'], ['other', 'Something else']];
const TYPES = ['blog_post', 'blog_comment', 'class_post', 'post_comment', 'profile', 'lab_report', 'project', 'other'];
const SCHOOL_FIELDS = ['name', 'name_am', 'city', 'region', 'about', 'logo'];
const pick = (o, keys) => Object.fromEntries(keys.filter(k => o[k] !== undefined).map(k => [k, typeof o[k] === 'string' ? o[k].trim() : o[k]]));
const cleanReport = r => {
  if (!TYPES.includes(r.target_type)) throw new Error('Unknown kind of report');
  if (!REASONS.some(([k]) => k === r.reason)) throw new Error('Choose a reason');
  return { target_type: r.target_type, target_id: String(r.target_id || '').slice(0, 80), target_label: String(r.target_label || '').slice(0, 200),
    target_link: /^#[A-Za-z0-9/_.-]{1,200}$/.test(r.target_link || '') ? r.target_link : '', reason: r.reason, details: String(r.details || '').trim().slice(0, 2000) };
};
const productsOk = v => { if (!v || typeof v !== 'object') throw new Error('Bad product switches'); Object.entries(v).forEach(([k, x]) => { if (!STEM.PRODUCTS.some(p => p.id === k)) throw new Error('Unknown product: ' + k); if (!['on', 'preview', 'off'].includes(x)) throw new Error('A product can only be on, preview or off'); }); return v; };

/* ---------- LIVE (Supabase) ---------- */
const live = s => {
  const { sb, q, rpc } = s._space, me = () => s._space.me();
  const names = async ids => { ids = [...new Set(ids.filter(Boolean))]; if (!ids.length) return {}; try { const rows = await q(sb().from('profiles').select('id,username,full_name').in('id', ids)); return Object.fromEntries(rows.map(r => [r.id, r])); } catch (e) { return {}; } };
  return {
    async getProducts() { const rows = await q(sb().from('app_settings').select('value').eq('key', 'products')); return (rows[0] || {}).value || null; },
    async saveProducts(v) { await q(sb().from('app_settings').upsert({ key: 'products', value: productsOk(v) })); },
    async listSchools() { try { return await q(sb().from('schools').select('id,slug,name,name_am,city,region,about,logo,status').order('name')); } catch (e) { return [SCHOOL]; } },
    async getSchool(slug) { try { const rows = await q(sb().from('schools').select('*').eq('slug', slug)); return rows[0] || null; } catch (e) { return slug === SCHOOL.slug ? SCHOOL : null; } },
    async saveSchool(id, f) { await q(sb().from('schools').update(pick(f, SCHOOL_FIELDS)).eq('id', id)); },
    async listCommunities(schoolId) { try { let x = sb().from('communities').select('*').eq('status', 'active').order('name'); if (schoolId) x = x.eq('school_id', schoolId); return await q(x); } catch (e) { return [CLUB]; } },
    async getCommunity(slug) { try { const rows = await q(sb().from('communities').select('*').eq('slug', slug)); return rows[0] || null; } catch (e) { return slug === CLUB.slug ? CLUB : null; } },
    async myMemberships() { if (!me()) return []; try { return await q(sb().from('memberships').select('role,school_id,status').eq('user_id', me().id)); } catch (e) { return []; } },
    async listNotifications(limit = 30) { if (!me()) return []; return q(sb().from('notifications').select('*').order('created_at', { ascending: false }).limit(limit)); },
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
    async setAgeBand(userId, band) { await rpc('set_age_band', { p_user: userId, p_band: band || null }); }
  };
};

/* ---------- DEMO (this browser) ---------- */
const demo = s => {
  const { db, save, uid, nowISO } = s._space, me = () => s._space.me();
  const D = () => { const d = db(); d.schools = d.schools || [{ ...SCHOOL }]; d.communities = d.communities || [{ ...CLUB }]; d.notifications = d.notifications || []; d.reports = d.reports || []; d.audit = d.audit || []; return d; };
  const copy = v => JSON.parse(JSON.stringify(v));
  const need = r => { const u = me(); if (!u) throw new Error('Please log in'); if (r === 'staff' && !['teacher', 'admin'].includes(u.role)) throw new Error('Teachers only'); if (r === 'admin' && u.role !== 'admin') throw new Error('Admins only'); return u; };
  const notify = (user_id, kind, title, body = '', link = '') => { if (user_id) D().notifications.unshift({ id: uid(), user_id, kind, title: String(title).slice(0, 200), body: String(body || '').slice(0, 1000), link, read_at: null, created_at: nowISO() }); };
  const audit = (action, target_type = '', target_id = '', details = {}) => { const u = me(); D().audit.unshift({ id: (D().audit[0] || { id: 0 }).id + 1, at: nowISO(), actor_id: u ? u.id : null, actor_name: u ? u.username : 'server', action, target_type, target_id: String(target_id), school_id: SCHOOL.id, details }); };
  const run = f => { try { const v = f(); save(); return Promise.resolve(v === undefined ? undefined : copy(v)); } catch (e) { return Promise.reject(e); } };
  STEM.demoNotify = notify; STEM.demoAudit = audit;   // used below to copy what the live database does on its own
  return {
    getProducts: () => Promise.resolve(copy((db().settings || {}).products || STEM.DEFAULT_PRODUCT_SWITCHES)),
    saveProducts: v => run(() => { need('admin'); db().settings = { ...(db().settings || {}), products: productsOk(v) }; audit('settings.update', 'setting', 'products', { value: v }); }),
    listSchools: () => run(() => D().schools.filter(x => x.status === 'active' || (me() && me().role === 'admin'))),
    getSchool: slug => run(() => D().schools.find(x => x.slug === slug) || null),
    saveSchool: (id, f) => run(() => { need('admin'); const x = D().schools.find(y => y.id === id); if (!x) throw new Error('School not found'); Object.assign(x, pick(f, SCHOOL_FIELDS)); audit('schools.update', 'schools', id, { name: x.name }); }),
    listCommunities: schoolId => run(() => D().communities.filter(c => c.status === 'active' && (!schoolId || c.school_id === schoolId))),
    getCommunity: slug => run(() => D().communities.find(c => c.slug === slug) || null),
    myMemberships: () => run(() => { const u = me(); if (!u) return []; return ({ admin: [{ role: 'platform_admin', school_id: null }, { role: 'school_admin', school_id: SCHOOL.id }], teacher: [{ role: 'teacher', school_id: SCHOOL.id }], student: [{ role: 'student', school_id: SCHOOL.id }] }[u.role] || []).map(m => ({ ...m, status: 'active' })); }),
    listNotifications: (limit = 30) => run(() => { const u = me(); return u ? D().notifications.filter(n => n.user_id === u.id).slice(0, limit) : []; }),
    unreadCount: () => run(() => { const u = me(); return u ? D().notifications.filter(n => n.user_id === u.id && !n.read_at).length : 0; }),
    markNotificationsRead: ids => run(() => { const u = need(); let n = 0; D().notifications.forEach(x => { if (x.user_id === u.id && !x.read_at && (!ids || !ids.length || ids.includes(x.id))) { x.read_at = nowISO(); n++; } }); return n; }),
    deleteNotification: id => run(() => { const u = need(); D().notifications = D().notifications.filter(x => !(x.id === id && x.user_id === u.id)); }),
    sendReport: r => run(() => { const u = need(); const recent = D().reports.filter(x => x.reporter_id === u.id && Date.now() - Date.parse(x.created_at) < 36e5).length; if (recent >= 10) throw new Error('You have sent many reports in the last hour. Please wait a little, or tell a teacher in person.'); D().reports.unshift({ id: uid(), reporter_id: u.id, school_id: SCHOOL.id, status: 'open', resolution: '', handled_by: null, handled_at: null, created_at: nowISO(), ...cleanReport(r) }); }),
    listModeration: status => run(() => { need('staff'); const who = id => { const x = db().users.find(u => u.id === id); return x ? { id: x.id, username: x.username, full_name: x.full_name } : null; }; return D().reports.filter(r => !status || r.status === status).map(r => ({ ...r, reporter: who(r.reporter_id), handler: who(r.handled_by) })); }),
    resolveReport: (id, status, resolution) => run(() => { const u = need('staff'); if (!['reviewing', 'resolved', 'dismissed'].includes(status)) throw new Error('Unknown status'); const r = D().reports.find(x => x.id === id); if (!r) throw new Error('Report not found'); Object.assign(r, { status, resolution: String(resolution || '').slice(0, 2000), handled_by: u.id, handled_at: nowISO() }); audit('report.' + status, 'report', id, { target_type: r.target_type, target_id: r.target_id, reason: r.reason }); if (status !== 'reviewing') notify(r.reporter_id, 'report.closed', 'Thank you for your report', status === 'resolved' ? 'A teacher looked at it and took action.' : 'A teacher looked at it and decided no action was needed.'); }),
    listAudit: (limit = 100, beforeId) => run(() => { need('admin'); return D().audit.filter(a => !beforeId || a.id < beforeId).slice(0, limit); }),
    setAgeBand: (userId, band) => run(() => { const u = need('staff'); const t = db().users.find(x => x.id === userId); if (!t) throw new Error('User not found'); if (band && !['under13', '13to17', 'adult'].includes(band)) throw new Error('Unknown age band'); if (u.role !== 'admin' && !['student', 'pending'].includes(t.role)) throw new Error('Only teachers and admins can set a student’s age band'); const from = t.age_band || null; t.age_band = band || null; audit('user.age_band', 'profile', userId, { username: t.username, from, to: t.age_band }); })
  };
};

// The demo copies what the live database does by itself: notifications and audit entries after certain actions
const demoTriggers = s => {
  const { db } = s._space, me = () => s._space.me(), wrap = (name, after) => { const f = s[name]; if (typeof f !== 'function') return; s[name] = async (...a) => { const before = JSON.parse(JSON.stringify(db())); const r = await f.apply(s, a); try { after(a, r, before); s._space.save(); } catch (e) { console.warn(e); } return r; }; };
  wrap('gradeSubmission', ([id]) => { const x = (db().submissions || []).find(y => y.id === id); if (!x) return; const asg = (db().assignments || []).find(y => y.id === x.assignment_id); STEM.demoNotify(x.user_id, 'assignment.marked', 'Your assignment was marked', asg ? asg.title : '', '#assignment-' + x.assignment_id); });
  wrap('savePost', ([p], id, before) => { if (p.id) return; const c = (db().classes || []).find(x => x.id === p.class_id); (db().class_members || []).filter(m => m.class_id === p.class_id && m.role === 'student' && m.user_id !== (me() || {}).id).forEach(m => STEM.demoNotify(m.user_id, 'class.post', 'New in ' + (c ? c.name : 'your class'), p.title || String(p.body || '').slice(0, 200), '#class-' + p.class_id)); });
  wrap('markSubmission', ([id, score, passed]) => { const x = (db().challenge_submissions || []).find(y => y.id === id); if (!x) return; const ch = (db().challenges || []).find(c => c.id === x.challenge_id); STEM.demoNotify(x.user_id, 'challenge.marked', passed ? 'Challenge passed' : 'Challenge marked', ch ? ch.title : '', ch ? '#class-' + ch.class_id : ''); });
  wrap('manageUsers', ([body], r, before) => {
    if (!body || body.action !== 'role') return; const old = (before.users || []).find(u => u.id === body.user_id), now = db().users.find(u => u.id === body.user_id); if (!old || !now || old.role === now.role) return;
    STEM.demoAudit('user.role', 'profile', now.id, { username: now.username, from: old.role, to: now.role });
    if (old.role === 'pending' && now.role === 'teacher') STEM.demoNotify(now.id, 'account.approved', 'Your teacher account is ready', 'You can now create classes, courses and exams.', '#dashboard');
  });
  wrap('saveSettings', ([key]) => { STEM.demoAudit('settings.update', 'setting', key, {}); });
};

const make = STEM.makeStore;
STEM.makeStore = () => {
  const s = make();
  if (s.mode === 'live') Object.assign(s, live(s));
  else if (s.mode === 'demo') { Object.assign(s, demo(s)); demoTriggers(s); }
  return s;   // 'unavailable': these functions are missing, so pages fall back to the built-in defaults
};
})();
