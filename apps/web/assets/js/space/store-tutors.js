/* Tutors in the data layer, for both versions of STEM.store: LIVE (Supabase, where the database checks
   every rule) and DEMO (this browser, which copies the same rules). See backend/supabase/migrations/*_askolar_tutors.sql. */
(() => {
const FIELDS = ['headline', 'bio', 'photo', 'subjects', 'grades', 'languages', 'online', 'in_person', 'areas', 'rate_note', 'hour_rate', 'availability', 'color', 'listed', 'channel_url', 'videos', 'trial_offer'];
// YouTube links as people copy them: the id of a video, of a playlist, and the address of a channel
STEM.youtube = {
  video: u => (/^https?:\/\/(?:www\.|m\.|music\.)?(?:youtube(?:-nocookie)?\.com\/(?:watch\?(?:[^#\s]*&)?v=|embed\/|shorts\/|live\/)|youtu\.be\/)([\w-]{11})(?![\w-])/i.exec(String(u || '').trim()) || [])[1] || '',
  list: u => (/^https?:\/\/(?:www\.|m\.)?(?:youtube\.com|youtu\.be)\/\S*[?&]list=((?:PL|UU|FL|OL)[\w-]{10,60})/i.exec(String(u || '').trim()) || [])[1] || '',
  channel: u => { const m = /^(?:https?:\/\/)?(?:www\.|m\.)?youtube\.com\/(@[\w.-]{3,60}|(?:channel|c|user)\/[\w.-]{2,80})(?:[/?#]\S*)?$/i.exec(String(u || '').trim()); return m ? 'https://www.youtube.com/' + m[1] : ''; }
};
const HIDDEN = ['id_checked', 'reference_checked', 'review_note', 'reviewed_by', 'reviewed_at', 'agreed_at', 'agreement_version', 'submitted_at'];
const pick = o => Object.fromEntries(FIELDS.filter(k => o[k] !== undefined).map(k => [k, typeof o[k] === 'string' ? o[k].trim() : o[k]]));
const profileOk = f => {
  if (f.hour_rate !== undefined) { const n = f.hour_rate === '' || f.hour_rate === null ? null : Math.round(+f.hour_rate); if (n !== null && !(n >= 0 && n <= 100000)) throw new Error('Give the price per hour in birr (0 to 100,000), or leave it empty.'); f.hour_rate = n; }
  if (f.headline !== undefined && f.headline.length > 120) throw new Error('The headline is too long (120 letters at most).');
  if (f.trial_offer !== undefined && f.trial_offer.length > 160) throw new Error('The first-lesson offer is too long (160 letters at most).');
  if (f.bio !== undefined && f.bio.length > 4000) throw new Error('The text about you is too long.');
  if (f.photo && !/^https:\/\//.test(f.photo) && !/^data:image\/(png|jpeg|webp);base64,/.test(f.photo)) throw new Error('Choose a photo from your device.');
  if ((f.photo || '').length > 300000) throw new Error('That photo is too big.');
  if (f.subjects && f.subjects.length > 12) throw new Error('Choose at most 12 subjects.');
  if (f.channel_url) { const c = STEM.youtube.channel(f.channel_url); if (!c) throw new Error('That is not the address of a YouTube channel. It looks like youtube.com/@yourname'); f.channel_url = c; }
  if (f.videos) f.videos = f.videos.filter(v => /^[\w-]{11}$/.test(v.id)).slice(0, 6).map(v => ({ id: v.id, title: String(v.title || '').trim().slice(0, 160) }));
  if (f.color !== undefined && !/^#[0-9a-fA-F]{6}$/.test(f.color)) throw new Error('Choose a colour.');
  if (f.areas && /\b(house|home) ?(no|number)\b/i.test(f.areas)) throw new Error('Write only towns or sub-cities, never a house address.');
  return f;
};
const DEFAULT_RULES = STEM.TUTOR_RULES_DEFAULT = { version: 1, starter: true,
  tutor_agreement: '1. I am the person in this profile, and I show my official ID to the Supademy team.\n2. I meet a child in person only when a parent has asked for the session, and a parent or another adult is at home or we meet in a public place.\n3. I never ask a student for their home address, photos or private phone number. Parents arrange in-person details.\n4. My messages are about learning. I am polite, patient and on time.\n5. I tell the Supademy team at once about anything that worries me.\n6. I understand that the Supademy team can read messages to keep children safe, and can pause my profile.',
  family_rules: '1. Students can ask for online sessions. In-person sessions are asked for by a parent.\n2. Write only your area (town or sub-city) here, never your home address. Agree on in-person details with the tutor by phone.\n3. For a session with a child, a parent or another adult is at home, or you meet in a public place.\n4. Tell the Supademy team at once about anything that worries you (use Report).\n5. The Supademy team can read messages to keep children safe.' };

/* ---------- LIVE ---------- */
const noTube = e => /channel_url|'videos'|tutor_profiles\.videos|"videos"/.test(String(e && e.message));
const live = s => {
  const { sb, q, rpc } = s._space, me = () => s._space.me();
  const names = async ids => { ids = [...new Set(ids.filter(Boolean))]; if (!ids.length) return {}; try { const rows = await rpc('tutor_request_people', { p_ids: ids }); return Object.fromEntries((rows || []).map(r => [r.id, r])); } catch (e) { return {}; } };
  const withNames = async rows => { const n = await names(rows.flatMap(r => [r.tutor_id, r.requester_id])); return rows.map(r => ({ ...r, tutor: n[r.tutor_id] || null, requester: n[r.requester_id] || null })); };
  return {
    async tutorDirectory() { return (await rpc('tutor_directory')) || []; },
    // the YouTube part is read from the profile itself; before migration 20270125120000 a page has none
    async tutorPage(username) { const t = await rpc('tutor_page', { p_username: username }); if (!t) return t;
      let y = []; try { y = await q(sb().from('tutor_profiles').select('channel_url,videos').eq('user_id', t.user_id)); } catch (e) { if (!noTube(e)) throw e; } return { ...t, ...(y[0] || {}) }; },
    // titles for pasted links, from the site's own server (netlify/functions/video-info.mjs)
    async videoInfo(videos, list = null) { if (!videos.length && !list) return { videos: [], list: null };
      const { data } = await sb().auth.getSession(), r = await fetch('/api/video-info', { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-brana-auth': 'Bearer ' + ((data.session || {}).access_token || '') }, body: JSON.stringify({ videos, list }) }).catch(() => null), j = r && await r.json().catch(() => null);
      if (!j || !r.ok) throw new Error((j && j.error) || 'The titles could not be read. Type them yourself, or try again in a minute.'); return j; },
    async myTutorProfile() { const u = me(); if (!u) return null; const rows = await q(sb().from('tutor_profiles').select('*').eq('user_id', u.id)); return rows[0] || null; },
    async saveTutorProfile(f) { const u = me(); f = profileOk(pick(f)); const has = await this.myTutorProfile();
      const put = f => has ? q(sb().from('tutor_profiles').update(f).eq('user_id', u.id)) : q(sb().from('tutor_profiles').insert({ ...f, user_id: u.id }));
      try { await put(f); } catch (e) { if (!noTube(e)) throw e; const { channel_url, videos, ...rest } = f; await put(rest); if (channel_url || (videos || []).length) throw new Error('Saved, but YouTube on your page opens after the next Supademy update'); } },
    async acceptTutorAgreement() { return rpc('accept_tutor_agreement'); },
    async submitTutorProfile() { await rpc('submit_tutor_profile'); },
    async withdrawTutorProfile() { await q(sb().from('tutor_profiles').update({ status: 'draft' }).eq('user_id', me().id)); },
    async tutorRules() { try { const rows = await q(sb().from('app_settings').select('value').eq('key', 'tutors')); return { ...DEFAULT_RULES, ...((rows[0] || {}).value || {}) }; } catch (e) { return DEFAULT_RULES; } },
    async saveTutorRules(v) { const cur = await this.tutorRules(); await q(sb().from('app_settings').upsert({ key: 'tutors', value: { tutor_agreement: v.tutor_agreement, family_rules: v.family_rules, starter: false, version: (cur.version || 1) + (v.tutor_agreement !== cur.tutor_agreement ? 1 : 0) } })); },
    async requestTutor(d) { return rpc('request_tutor', { p_tutor: d.tutor_id, p_subject: d.subject, p_mode: d.mode, p_area: d.area || '', p_times: d.times || '', p_message: d.message || '', p_learner_name: d.learner_name || '', p_learner_grade: d.learner_grade || '', p_agree: !!d.agree }); },
    async setTutorRequest(id, status, note = '') { await rpc('set_tutor_request', { p_id: id, p_status: status, p_note: note }); },
    async myTutorRequests() { return withNames(await q(sb().from('tutor_requests').select('*').eq('requester_id', me().id).order('created_at', { ascending: false }))); },
    // a parent: their children's requests that needed a yes from a parent
    async childTutorRequests() {
      const fam = await rpc('my_family'), kids = (fam && fam.children) || [];
      if (!kids.length) return [];
      const rows = await withNames(await q(sb().from('tutor_requests').select('*').in('requester_id', kids.map(c => c.id)).eq('needs_parent', true).order('created_at', { ascending: false })));
      return rows.map(r => ({ ...r, child: (kids.find(c => c.id === r.requester_id) || {}).full_name || '' }));
    },
    async answerChildRequest(id, ok, share = false) { await rpc('answer_child_tutor_request', { p_id: id, p_ok: !!ok, p_share: !!share }); },
    async setTutorRequestProgress(id, on) { await rpc('set_tutor_request_progress', { p_id: id, p_on: !!on }); },
    // the brief before a lesson: null when a family has not shared, or the database does not have it yet
    async tutorLessonBrief(id) { try { return await rpc('tutor_lesson_brief', { p_request: id }); } catch (e) { if (/PGRST202|could not find the function|schema cache/i.test(String(e && e.message))) return null; throw e; } },
    // after the lesson, a report in two minutes: the tutor's own four short notes, once sent
    async lessonReports(requestId) { return q(sb().from('lesson_reports').select('*').eq('request_id', requestId).order('created_at', { ascending: false })); },
    async writeLessonReport(requestId, f) { f = f || {}; const clean = v => String(v || '').trim().slice(0, 1000);
      await q(sb().from('lesson_reports').insert({ request_id: requestId, tutor_id: me().id, did: clean(f.did), went: clean(f.went), practice: clean(f.practice), next: clean(f.next) })); },
    draftLessonReport: (f, lang) => s.ai({ mode: 'report', did: (f || {}).did || '', went: (f || {}).went || '', practice: (f || {}).practice || '', next: (f || {}).next || '', lang }),
    // first lesson: once it is done, the family says whether to go on with this tutor
    async setContinueChoice(id, choice) { await rpc('set_continue_choice', { p_id: id, p_choice: choice }); },
    // tutoring sessions and their fees: null while the database does not have them yet
    async mySessions() { try { return (await rpc('my_sessions')) || []; } catch (e) { if (/PGRST202|could not find the function|schema cache/i.test(String(e && e.message))) return null; throw e; } },
    async scheduleSession(d) { return rpc('schedule_session', { p_request: d.request_id, p_starts: d.starts_at, p_minutes: d.minutes, p_fee_minor: d.fee_minor || 0, p_note: d.note || '' }); },
    async setSession(id, status) { await rpc('set_session', { p_id: id, p_status: status }); },
    async paySession(id, provider = 'manual') { return rpc('pay_session', { p_session: id, p_provider: provider }); },
    // the number on a parent's Tutors tab: counted without downloading the requests
    async countChildRequestsWaiting() {
      const fam = await s.myFamily(), ids = ((fam && fam.children) || []).map(c => c.id);
      if (!ids.length) return 0;
      const { count, error } = await sb().from('tutor_requests').select('id', { count: 'exact', head: true }).in('requester_id', ids).eq('status', 'waiting_parent'); if (error) throw new Error(error.message); return count || 0; },
    async incomingTutorRequests() { return withNames(await q(sb().from('tutor_requests').select('*').eq('tutor_id', me().id).order('created_at', { ascending: false }))); },
    async countNewTutorRequests() { const { count, error } = await sb().from('tutor_requests').select('id', { count: 'exact', head: true }).eq('tutor_id', me().id).eq('status', 'requested'); if (error) throw new Error(error.message); return count || 0; },
    async tutorMessages(requestId) { return q(sb().from('tutor_messages').select('*').eq('request_id', requestId).order('created_at')); },
    async sendTutorMessage(requestId, body) { body = String(body || '').trim(); if (!body) throw new Error('Write a message first'); await q(sb().from('tutor_messages').insert({ request_id: requestId, body: body.slice(0, 2000) })); },
    async reviewTutor(requestId, tutorId, stars, comment = '') { await q(sb().from('tutor_reviews').insert({ request_id: requestId, tutor_id: tutorId, stars, comment: String(comment).trim().slice(0, 1000) })); },
    async myTutorReviews() { return q(sb().from('tutor_reviews').select('request_id,stars').eq('author_id', me().id)); },
    async listTutorProfiles() { const rows = await q(sb().from('tutor_profiles').select('*').order('updated_at', { ascending: false }));
      const ids = rows.map(r => r.user_id); const ps = ids.length ? await q(sb().from('profiles').select('id,username,full_name').in('id', ids)) : [];
      const by = Object.fromEntries(ps.map(p => [p.id, p])); return rows.map(r => ({ ...r, full_name: (by[r.user_id] || {}).full_name, username: (by[r.user_id] || {}).username })); },
    async adminSetTutor(userId, f) { const ok = {}; ['status', 'id_checked', 'reference_checked', 'review_note', 'listed'].forEach(k => { if (f[k] !== undefined) ok[k] = f[k]; }); await q(sb().from('tutor_profiles').update(ok).eq('user_id', userId)); },
    // favourites: null where the database has none yet, so the heart just stays off
    async myFavouriteTutors() { if (!me()) return []; try { return (await rpc('my_favourite_tutors')) || []; } catch (e) { if (/PGRST20[25]|could not find|schema cache/i.test(String(e && e.message))) return null; throw e; } },
    async setFavouriteTutor(tutorId, on) { await rpc('set_favourite_tutor', { p_tutor: tutorId, p_on: !!on }); }
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const { db, save, uid, nowISO } = s._space, me = () => s._space.me();
  const copy = v => JSON.parse(JSON.stringify(v));
  const run = f => { try { const v = f(); save(); return Promise.resolve(v === undefined ? undefined : copy(v)); } catch (e) { return Promise.reject(e); } };
  const T = () => { const d = db(); ['tutor_profiles', 'tutor_requests', 'tutor_messages', 'tutor_reviews', 'tutor_favourites', 'lesson_reports'].forEach(k => { d[k] = d[k] || []; }); d.settings = d.settings || {};
    // two checked example tutors, so the demo has someone to find
    if (!d.tutor_seeded) { d.tutor_seeded = true; const add = (username, full_name, p) => { if (d.users.some(u => u.username === username)) return; const id = uid(); d.users.push({ id, username, password: 'tutor123', full_name, role: 'tutor', independent: true, school_id: null, grade: '', created_at: nowISO() });
        d.tutor_profiles.push({ user_id: id, photo: '', languages: ['Amharic', 'English'], availability: {}, color: '#059669', listed: true, status: 'approved', id_checked: true, reference_checked: true, review_note: '', agreed_at: nowISO(), agreement_version: 1, created_at: nowISO(), updated_at: nowISO(), reviewed_at: nowISO(), ...p }); };
      add('mekdes', 'Mekdes Alemu', { hour_rate: 250, headline: 'Maths and physics for grades 9 to 12', bio: 'I studied physics at Bahir Dar University and have helped students prepare for the national exam for five years. I explain step by step and give short practice after each session.', subjects: ['math', 'physics'], grades: ['Grade 9', 'Grade 10', 'Grade 11', 'Grade 12'], online: true, in_person: true, areas: 'Bahir Dar', rate_note: 'Agreed with each family', availability: { sat: ['morning', 'afternoon'], sun: ['afternoon'], wed: ['evening'] } });
      add('dawit.t', 'Dawit Tesfaye', { hour_rate: 200, headline: 'Chemistry and biology, online', bio: 'Chemistry teacher for eight years. I like using Supademy labs in sessions so students can see the reactions, not just read about them.', subjects: ['chemistry', 'biology'], grades: ['Grade 11', 'Grade 12'], online: true, in_person: false, areas: '', color: '#4f46e5', availability: { mon: ['evening'], thu: ['evening'] } }); }
    return d; };
  try { T(); save(); } catch (e) {}   // the example tutors exist from the start, so their demo logins work
  const U = id => db().users.find(u => u.id === id) || {};
  const shortName = u => { const parts = String(u.full_name || '').trim().split(/\s+/); return (u.role === 'student' || u.role === 'pending') && u.age_band !== 'adult' ? parts[0] + (parts[1] ? ' ' + parts[1][0] + '.' : '') : u.full_name; };
  const card = t => { const u = U(t.user_id), rv = T().tutor_reviews.filter(r => r.tutor_id === t.user_id); const out = { ...t, full_name: u.full_name, username: u.username, verified: t.id_checked && t.reference_checked,
      stars: rv.length ? Math.round(10 * rv.reduce((a, r) => a + r.stars, 0) / rv.length) / 10 : null, reviews: rv.length, sessions: T().tutor_requests.filter(r => r.tutor_id === t.user_id && ['accepted', 'completed'].includes(r.status)).length };
    HIDDEN.forEach(k => delete out[k]); return out; };
  const listed = t => t.status === 'approved' && t.listed && U(t.user_id).role === 'tutor';
  // decision D2 (the database is the guard): a child's request waits for a parent; until a yes, the tutor sees nothing
  const isChild = u => u.age_band ? u.age_band !== 'adult' : ['student', 'pending'].includes(u.role);
  const hidden = r => !!r.needs_parent && r.parent_ok !== true;
  const kidsOf = id => (db().guardianships || []).filter(g => g.guardian_id === id && g.status === 'active').map(g => g.student_id);
  const parentsOf = id => (db().guardianships || []).filter(g => g.student_id === id && g.status === 'active').map(g => g.guardian_id).filter(p => !isChild(U(p)));
  const need = () => { const u = me(); if (!u) throw new Error('Please log in'); return u; };
  const isPA = () => !!me() && me().role === 'admin';
  const notify = (...a) => STEM.demoNotify && STEM.demoNotify(...a);
  const rules = () => ({ ...DEFAULT_RULES, ...(T().settings.tutors || {}) });
  const named = r => ({ ...r, tutor: { id: r.tutor_id, name: shortName(U(r.tutor_id)), role: 'tutor' }, requester: { id: r.requester_id, name: shortName(U(r.requester_id)), role: U(r.requester_id).role } });
  const mine = () => T().tutor_profiles.find(t => t.user_id === (me() || {}).id) || null;
  // sessions, as backend/supabase/migrations/*_tutor_sessions.sql and *_session_payments.sql keep them
  const S = () => { const d = T(); d.tutor_sessions = d.tutor_sessions || []; d.payments = d.payments || []; return d; };
  const family = (r, id) => r.requester_id === id || (!!r.needs_parent && !isChild(U(id)) && kidsOf(id).includes(r.requester_id));
  const sessionOf = id => { const x = S().tutor_sessions.find(y => y.id === id), r = x && S().tutor_requests.find(y => y.id === x.request_id); return r ? { x, r } : {}; };
  const feeOf = id => S().payments.filter(p => p.session_id === id).sort((a, b) => (b.status === 'paid') - (a.status === 'paid') || (b.status === 'pending') - (a.status === 'pending') || String(b.created_at).localeCompare(String(a.created_at)))[0];
  const tellFamily = (r, kind, title, body) => [r.requester_id].concat(r.needs_parent ? parentsOf(r.requester_id) : []).forEach(to => notify(to, kind, title, body, '#my/tutors/mine'));
  const paymentTitle = (r, x) => 'Tutoring: ' + r.subject + ' · ' + new Date(x.starts_at).toLocaleDateString('en-GB', { day: '2-digit', month: 'short' });
  const closeFee = x => {
    const rows = S().payments.filter(p => p.session_id === x.id);
    rows.filter(p => p.status === 'pending' && !(p.provider === 'manual' && p.claimed_at)).forEach(p => { p.status = 'cancelled'; p.updated_at = nowISO(); });
    const p = rows.find(y => y.status === 'paid') || rows.find(y => y.status === 'pending');
    if (p) { notify(p.tutor_id, 'payment.return', 'Give the fee back', p.course_title, '#lectures'); notify(p.payer_id, 'payment.return', 'Ask for your fee back', p.course_title, '#my/tutors/mine'); }
  };
  const closeSessions = requestId => S().tutor_sessions.filter(x => x.request_id === requestId && x.status === 'scheduled' && new Date(x.starts_at) > new Date()).forEach(x => { x.status = 'cancelled'; x.updated_at = nowISO(); closeFee(x); });
  return {
    tutorDirectory: () => run(() => T().tutor_profiles.filter(listed).map(card)),
    tutorPage: username => run(() => { const u = T().users.find(x => x.username === String(username).toLowerCase() && x.role === 'tutor'); if (!u) return null; const t = T().tutor_profiles.find(x => x.user_id === u.id);
      if (!t || !(listed(t) || (me() && me().id === u.id) || isPA())) return null;
      return { ...card(t), channel_url: t.channel_url || '', videos: t.videos || [], review_list: T().tutor_reviews.filter(r => r.tutor_id === u.id).sort((a, b) => b.created_at.localeCompare(a.created_at)).map(r => ({ stars: r.stars, comment: r.comment, created_at: r.created_at, author: shortName(U(r.author_id)) })) }; }),
    myTutorProfile: () => run(() => { need(); return mine(); }),
    videoInfo: async (videos, list = null) => { if (list) throw new Error('A playlist can be read on the live site only. Here, paste the links of its videos.'); return { videos: videos.map(id => ({ id, title: '', ok: true })), list: null }; },
    saveTutorProfile: f => run(() => { const u = need(); if (u.role !== 'tutor') throw new Error('Only tutors have a tutor profile'); f = profileOk(pick(f)); let t = mine();
      if (!t) { t = { user_id: u.id, headline: '', bio: '', photo: '', subjects: [], grades: [], languages: [], online: true, in_person: false, areas: '', rate_note: '', availability: {}, color: '#059669', listed: true, status: 'draft', id_checked: false, reference_checked: false, review_note: '', agreed_at: null, created_at: nowISO() }; T().tutor_profiles.push(t); }
      Object.assign(t, f, { updated_at: nowISO() }); }),
    acceptTutorAgreement: () => run(() => { const u = need(); if (u.role !== 'tutor') throw new Error('Only tutors accept the tutor agreement'); if (!mine()) T().tutor_profiles.push({ user_id: u.id, headline: '', bio: '', photo: '', subjects: [], grades: [], languages: [], online: true, in_person: false, areas: '', rate_note: '', availability: {}, color: '#059669', listed: true, status: 'draft', id_checked: false, reference_checked: false, review_note: '', created_at: nowISO() });
      Object.assign(mine(), { agreed_at: nowISO(), agreement_version: rules().version || 1 }); return nowISO(); }),
    submitTutorProfile: () => run(() => { const u = need(); const t = mine(); if (u.role !== 'tutor') throw new Error('Only tutors can do this'); if (!t) throw new Error('Write your profile first');
      if (!['draft', 'rejected'].includes(t.status)) throw new Error('Your profile is already sent'); if (!t.agreed_at) throw new Error('Accept the tutor agreement first');
      if ((t.headline || '').trim().length < 5 || !(t.subjects || []).length || (t.bio || '').trim().length < 40 || !(t.online || t.in_person)) throw new Error('Add a headline, at least one subject, how you teach, and a few sentences about yourself (40 letters or more)');
      t.status = 'submitted'; t.submitted_at = nowISO(); db().users.filter(x => x.role === 'admin').forEach(a => notify(a.id, 'tutor.submitted', 'A tutor profile is waiting for checking', u.full_name, '#my/admin/tutors')); }),
    withdrawTutorProfile: () => run(() => { const t = mine(); if (t && t.status === 'submitted') t.status = 'draft'; }),
    tutorRules: () => run(() => rules()),
    saveTutorRules: v => run(() => { if (!isPA()) throw new Error('Admins only'); const cur = rules(); T().settings.tutors = { tutor_agreement: v.tutor_agreement, family_rules: v.family_rules, starter: false, version: (cur.version || 1) + (v.tutor_agreement !== cur.tutor_agreement ? 1 : 0) }; }),
    requestTutor: d => run(() => { const u = need(); if (!['student', 'parent'].includes(u.role)) throw new Error('Only students and parents can ask a tutor for sessions'); if (!d.agree) throw new Error('Read and accept the safety rules first');
      const t = T().tutor_profiles.find(x => x.user_id === d.tutor_id); if (!t || !listed(t)) throw new Error('This tutor is not available');
      if (!['online', 'in_person'].includes(d.mode)) throw new Error('Choose online or in person');
      if (d.mode === 'in_person' && u.role !== 'parent') throw new Error('In-person sessions are asked for by a parent. Ask a parent to make a Supademy account, or choose online.');
      if ((d.mode === 'online' && !t.online) || (d.mode === 'in_person' && !t.in_person)) throw new Error('This tutor does not teach that way');
      if (String(d.subject || '').trim().length < 2) throw new Error('Choose a subject');
      const R = T().tutor_requests; if (R.some(r => r.tutor_id === d.tutor_id && r.requester_id === u.id && ['waiting_parent', 'requested', 'accepted'].includes(r.status))) throw new Error('You already have an open request with this tutor');
      if (R.filter(r => r.requester_id === u.id && ['waiting_parent', 'requested'].includes(r.status)).length >= 5) throw new Error('You have 5 requests waiting for an answer. Wait for a tutor to reply first.');
      const firstLesson = !R.some(r => r.tutor_id === d.tutor_id && r.requester_id === u.id);
      const id = uid(); R.push({ id, tutor_id: d.tutor_id, requester_id: u.id, learner_name: String(d.learner_name || '').trim().slice(0, 40), learner_grade: String(d.learner_grade || '').slice(0, 20), subject: String(d.subject).trim().slice(0, 60), mode: d.mode,
        area: d.mode === 'in_person' ? String(d.area || '').trim().slice(0, 120) : '', times: String(d.times || '').trim().slice(0, 300), message: String(d.message || '').trim().slice(0, 1000), status: 'requested', tutor_note: '', share_progress: false, first_lesson: firstLesson, continue_choice: null, agreed_at: nowISO(), responded_at: null, created_at: nowISO(), updated_at: nowISO() });
      const waits = u.role === 'student' && isChild(u), row = R[R.length - 1];
      row.needs_parent = waits; row.parent_ok = null; if (waits) row.status = 'waiting_parent';
      if (waits) parentsOf(u.id).forEach(p => notify(p, 'tutor.approval', u.full_name + ' asks for a tutor', (U(d.tutor_id).full_name || '') + ' · ' + row.subject + '. The tutor sees nothing until you say yes.', '#my/tutors/mine'));
      else notify(d.tutor_id, 'tutor.request', 'New session request: ' + d.subject, shortName(u) + (d.mode === 'online' ? ' · online' : ' · in person'), '#my/tutors/requests');
      return id; }),
    childTutorRequests: () => run(() => { const u = need(), kids = kidsOf(u.id);
      return T().tutor_requests.filter(r => r.needs_parent && kids.includes(r.requester_id)).sort((a, b) => b.created_at.localeCompare(a.created_at))
        .map(r => ({ ...named(r), child: U(r.requester_id).full_name || '' })); }),
    answerChildRequest: (id, ok, share = false) => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === id);
      if (!r || !r.needs_parent || r.requester_id === u.id || isChild(u) || !kidsOf(u.id).includes(r.requester_id)) throw new Error('Request not found');
      if (r.status !== 'waiting_parent') throw new Error('That request was already answered');
      const t = T().tutor_profiles.find(x => x.user_id === r.tutor_id);
      if (ok && (!t || !listed(t))) throw new Error('This tutor is not taking new students now');
      r.status = ok ? 'requested' : 'parent_declined'; r.parent_ok = !!ok; r.parent_id = u.id; r.parent_answered_at = r.updated_at = nowISO();
      if (ok) r.share_progress = !!share;
      const tn = U(r.tutor_id).full_name || '';
      if (ok) { notify(r.tutor_id, 'tutor.request', 'New session request: ' + r.subject, shortName(U(r.requester_id)) + (r.mode === 'online' ? ' · online' : ' · in person'), '#my/tutors/requests');
        notify(r.requester_id, 'tutor.approval.yes', 'Your parent said yes', 'Your request to ' + tn + ' was sent.', '#my/tutors/mine'); }
      else notify(r.requester_id, 'tutor.approval.no', 'Your parent said no', 'Your request to ' + tn + ' was not sent.', '#my/tutors/mine'); }),
    setTutorRequestProgress: (id, on) => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === id); if (!r) throw new Error('Request not found');
      if (!(r.requester_id === u.id || (!isChild(u) && kidsOf(u.id).includes(r.requester_id)))) throw new Error('Request not found');
      r.share_progress = !!on; }),
    // first lesson: once it is done, the family says whether to go on with this tutor
    setContinueChoice: (id, choice) => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === id);
      if (!['yes', 'no'].includes(choice)) throw new Error('Choose yes or no');
      if (!r || !(r.requester_id === u.id || (!isChild(u) && kidsOf(u.id).includes(r.requester_id)))) throw new Error('Request not found');
      if (!r.first_lesson || r.status !== 'completed') throw new Error('Not available for this request');
      if (r.continue_choice != null) throw new Error('You already answered this');
      r.continue_choice = choice; }),
    tutorLessonBrief: id => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === id);
      if (!r || r.tutor_id !== u.id) throw new Error('Request not found');
      if (!['accepted', 'completed'].includes(r.status) || !r.share_progress) throw new Error('Not shared for this request');
      const learner = r.requester_id, since = Date.now() - 21 * 864e5;
      const bySub = {};
      db().attempts.filter(a => a.user_id === learner && new Date(a.submitted_at).getTime() > since).forEach(a => {
        const subj = ((db().exams || []).find(e => e.id === a.exam_id) || {}).subject_id; if (subj) (bySub[subj] = bySub[subj] || []).push(a.percent); });
      const weak = Object.entries(bySub).map(([subject, arr]) => ({ subject, percent: Math.round(arr.reduce((x, y) => x + y, 0) / arr.length), marks: arr.length }))
        .filter(w => w.percent < 70).sort((a, b) => a.percent - b.percent);
      const labsOpen = (db().progress || []).filter(p => p.user_id === learner && !p.completed && new Date(p.last_at).getTime() > since)
        .sort((a, b) => b.last_at.localeCompare(a.last_at))
        .map(p => ({ lab_id: p.lab_id, subject: p.subject_id, title: ((db().labs || []).find(l => l.id === p.lab_id) || {}).title || p.lab_id }));
      const plan = weak.length ? `Start with ${weak[0].subject}: the last three weeks averaged ${weak[0].percent}%.`
        : labsOpen.length ? `Finish the lab they already started: ${labsOpen[0].title}.`
        : 'No clear weak spot from the last three weeks -- ask what they want to go over.';
      return { learner: U(learner).full_name || '', weak_subjects: weak, labs_to_finish: labsOpen, plan, lab_to_open: labsOpen[0] || null }; }),
    lessonReports: requestId => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === requestId);
      if (!r || ![r.tutor_id, r.requester_id, r.parent_id].includes(u.id)) return [];
      return T().lesson_reports.filter(x => x.request_id === requestId).sort((a, b) => b.created_at.localeCompare(a.created_at)); }),
    writeLessonReport: (requestId, f) => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === requestId);
      if (!r || r.tutor_id !== u.id) throw new Error('Request not found');
      if (!['accepted', 'completed'].includes(r.status)) throw new Error('Request not found');
      f = f || {}; const clean = v => String(v || '').trim().slice(0, 1000);
      const did = clean(f.did), went = clean(f.went), practice = clean(f.practice), next = clean(f.next);
      if (!did && !went && !practice && !next) throw new Error('Write at least one short note first.');
      T().lesson_reports.push({ id: uid(), request_id: requestId, tutor_id: u.id, did, went, practice, next, created_at: nowISO() });
      const tn = U(u.id).full_name || 'your tutor';
      notify(r.requester_id, 'tutor.report', 'A report from ' + tn, did || went, '#my/tutors/mine');
      if (r.parent_id && r.parent_id !== r.requester_id) notify(r.parent_id, 'tutor.report', tn + "'s report for " + (U(r.requester_id).full_name || 'your child'), did || went, '#my/tutors/mine'); }),
    // demo mode does not call the real AI; it only shows the notes are read, unchanged
    draftLessonReport: f => run(() => ({ ...f, model: 'Sample' })),
    setTutorRequest: (id, status, note = '') => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === id); if (!r || ![r.tutor_id, r.requester_id].includes(u.id) || (u.id === r.tutor_id && hidden(r))) throw new Error('Request not found');
      const isT = u.id === r.tutor_id, ok = isT ? (r.status === 'requested' && ['accepted', 'declined'].includes(status)) || (r.status === 'accepted' && ['completed', 'cancelled'].includes(status)) : ['waiting_parent', 'requested', 'accepted'].includes(r.status) && status === 'cancelled';
      if (!ok) throw new Error('That change is not possible now');
      r.status = status; r.responded_at = r.responded_at || nowISO(); r.updated_at = nowISO(); if (isT && note) r.tutor_note = String(note).trim().slice(0, 500);
      if (status !== 'accepted') closeSessions(r.id);
      const other = isT ? r.requester_id : r.tutor_id;
      if (other === r.tutor_id && hidden(r)) return;   // the tutor never heard of it
      notify(other, 'tutor.request.' + status, { accepted: 'Your tutor request was accepted', declined: 'Your tutor request was declined', completed: 'Sessions marked as finished: you can write a review' }[status] || 'A tutor request was cancelled', r.subject, other === r.tutor_id ? '#my/tutors/requests' : '#my/tutors/mine'); }),
    mySessions: () => run(() => { const u = need(), from = Date.now() - 60 * 864e5, online = !!S().payments_chapa;
      return S().tutor_sessions.map(x => ({ x, r: S().tutor_requests.find(y => y.id === x.request_id) }))
        .filter(({ x, r }) => r && new Date(x.starts_at) > from && (family(r, u.id) || (r.tutor_id === u.id && !hidden(r))))
        .sort((a, b) => String(a.x.starts_at).localeCompare(String(b.x.starts_at)))
        .map(({ x, r }) => { const asTutor = r.tutor_id === u.id, p = feeOf(x.id);
          return { id: x.id, request_id: r.id, subject: r.subject, mode: r.mode, starts_at: x.starts_at, minutes: x.minutes, fee_minor: x.fee_minor, currency: 'ETB', status: x.status, note: x.note, as_tutor: asTutor,
            with: shortName(U(asTutor ? r.requester_id : r.tutor_id)), child: r.needs_parent && !asTutor && r.requester_id !== u.id ? shortName(U(r.requester_id)) : null,
            payment: p ? { id: p.id, status: p.status, provider: p.provider, claimed_at: p.claimed_at || null } : null, online }; }); }),
    scheduleSession: d => run(() => { const u = need(), r = S().tutor_requests.find(x => x.id === d.request_id);
      if (!r || r.tutor_id !== u.id || hidden(r)) throw new Error('Request not found');
      if (r.status !== 'accepted') throw new Error('Accept the request first');
      const at = new Date(d.starts_at), now = Date.now(), minutes = +d.minutes, fee = +d.fee_minor || 0, note = String(d.note || '').trim().slice(0, 300);
      if (!(at > now && at <= now + 180 * 864e5)) throw new Error('Choose a time in the next six months');
      if (!(minutes >= 15 && minutes <= 240)) throw new Error('A session lasts from 15 minutes to 4 hours');
      if (!(fee >= 0 && fee <= 10000000)) throw new Error('Check the fee');
      const mineIds = new Set(S().tutor_requests.filter(x => x.tutor_id === u.id).map(x => x.id));
      if (S().tutor_sessions.some(x => mineIds.has(x.request_id) && x.status === 'scheduled' && new Date(x.starts_at) < +at + minutes * 6e4 && +new Date(x.starts_at) + x.minutes * 6e4 > +at)) throw new Error('You already have a session at that time');
      const x = { id: uid(), request_id: r.id, starts_at: at.toISOString(), minutes, fee_minor: fee, status: 'scheduled', note, created_at: nowISO(), updated_at: nowISO() };
      S().tutor_sessions.push(x); tellFamily(r, 'session.scheduled', 'A tutoring session was set', r.subject); return x.id; }),
    setSession: (id, status) => run(() => { const u = need(), { x, r } = sessionOf(id), tutor = !!r && r.tutor_id === u.id;
      if (!x || !(tutor || family(r, u.id))) throw new Error('Session not found');
      if (x.status !== 'scheduled' || !['done', 'cancelled'].includes(status) || (status === 'done' && !tutor)) throw new Error('That change is not possible now');
      if (status === 'done' && new Date(x.starts_at) > new Date()) throw new Error('The session has not started yet');
      x.status = status; x.updated_at = nowISO();
      if (status === 'cancelled') { if (tutor) tellFamily(r, 'session.cancelled', 'A tutoring session was cancelled', r.subject); else notify(r.tutor_id, 'session.cancelled', 'A tutoring session was cancelled', r.subject, '#my/tutors/requests'); closeFee(x); } }),
    paySession: (id, provider = 'manual') => run(() => { const u = need(), { x, r } = sessionOf(id);
      if (!x || !family(r, u.id)) throw new Error('Session not found');
      if (x.status === 'cancelled') throw new Error('That session was cancelled');
      if (!(x.fee_minor > 0)) throw new Error('This session has no fee');
      if (!['manual'].concat(S().payments_chapa ? ['chapa'] : []).includes(provider)) throw new Error('That way of paying is not switched on');
      const rows = S().payments.filter(p => p.session_id === x.id);
      if (rows.some(p => p.status === 'paid')) throw new Error('The fee is already paid');
      const open = rows.find(p => p.status === 'pending');
      if (open && open.provider === 'manual' && open.claimed_at) { if (provider !== 'manual') throw new Error('You already told the tutor you paid. Wait for their answer.'); return { id: open.id, tx_ref: open.tx_ref, amount_minor: open.amount_minor, currency: open.currency, provider: open.provider }; }
      rows.filter(p => p.status === 'pending').forEach(p => { p.status = 'cancelled'; p.updated_at = nowISO(); });
      const p = { id: uid(), session_id: x.id, course_id: null, course_title: paymentTitle(r, x), tutor_id: r.tutor_id, user_id: r.requester_id, payer_id: u.id, amount_minor: x.fee_minor, currency: 'ETB', provider, status: 'pending', tx_ref: 'ask-' + uid(), claimed_at: provider === 'manual' ? nowISO() : null, created_at: nowISO(), updated_at: nowISO() };
      S().payments.push(p); if (provider === 'manual') notify(r.tutor_id, 'payment.claimed', 'A family says they paid you', p.course_title, '#lectures');
      return { id: p.id, tx_ref: p.tx_ref, amount_minor: p.amount_minor, currency: p.currency, provider }; }),
    myTutorRequests: () => run(() => { const u = need(); return T().tutor_requests.filter(r => r.requester_id === u.id).sort((a, b) => b.created_at.localeCompare(a.created_at)).map(named); }),
    incomingTutorRequests: () => run(() => { const u = need(); return T().tutor_requests.filter(r => r.tutor_id === u.id && !hidden(r)).sort((a, b) => b.created_at.localeCompare(a.created_at)).map(named); }),
    countNewTutorRequests: () => run(() => { const u = need(); return T().tutor_requests.filter(r => r.tutor_id === u.id && r.status === 'requested').length; }),
    countChildRequestsWaiting: () => run(() => { const u = need(), kids = kidsOf(u.id); return T().tutor_requests.filter(r => r.status === 'waiting_parent' && kids.includes(r.requester_id)).length; }),
    tutorMessages: requestId => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === requestId); if (!r || !([r.tutor_id, r.requester_id].includes(u.id) || isPA()) || (u.id === r.tutor_id && hidden(r))) return []; return T().tutor_messages.filter(m => m.request_id === requestId).sort((a, b) => a.created_at.localeCompare(b.created_at)); }),
    sendTutorMessage: (requestId, body) => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === requestId); body = String(body || '').trim(); if (!body) throw new Error('Write a message first');
      if (!r || ![r.tutor_id, r.requester_id].includes(u.id) || !['accepted', 'completed'].includes(r.status)) throw new Error('You can write once the tutor accepts the request');
      T().tutor_messages.push({ id: uid(), request_id: requestId, sender_id: u.id, body: body.slice(0, 2000), created_at: nowISO() });
      const other = u.id === r.tutor_id ? r.requester_id : r.tutor_id; notify(other, 'tutor.message', 'New message: ' + r.subject, body.slice(0, 140), other === r.tutor_id ? '#my/tutors/requests' : '#my/tutors/mine'); }),
    reviewTutor: (requestId, tutorId, stars, comment = '') => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === requestId);
      if (!r || r.requester_id !== u.id || r.tutor_id !== tutorId || r.status !== 'completed') throw new Error('You can review once the sessions are finished');
      if (T().tutor_reviews.some(x => x.request_id === requestId)) throw new Error('You already reviewed these sessions'); if (!(stars >= 1 && stars <= 5)) throw new Error('Choose 1 to 5 stars');
      T().tutor_reviews.push({ request_id: requestId, tutor_id: tutorId, author_id: u.id, stars, comment: String(comment).trim().slice(0, 1000), created_at: nowISO() }); }),
    myTutorReviews: () => run(() => { const u = need(); return T().tutor_reviews.filter(r => r.author_id === u.id).map(r => ({ request_id: r.request_id, stars: r.stars })); }),
    listTutorProfiles: () => run(() => { if (!isPA()) throw new Error('Admins only'); return T().tutor_profiles.map(t => ({ ...t, full_name: U(t.user_id).full_name, username: U(t.user_id).username })).sort((a, b) => String(b.updated_at).localeCompare(String(a.updated_at))); }),
    adminSetTutor: (userId, f) => run(() => { if (!isPA()) throw new Error('Admins only'); const t = T().tutor_profiles.find(x => x.user_id === userId); if (!t) throw new Error('Profile not found');
      const next = { ...t, ...Object.fromEntries(['status', 'id_checked', 'reference_checked', 'review_note', 'listed'].filter(k => f[k] !== undefined).map(k => [k, f[k]])) };
      if (next.status === 'approved' && t.status !== 'approved' && !(next.id_checked && next.reference_checked)) throw new Error('Check the tutor\'s ID and a reference before approving');
      const changed = next.status !== t.status; Object.assign(t, next, { reviewed_at: nowISO(), reviewed_by: me().id, updated_at: nowISO() });
      if (changed && ['approved', 'rejected', 'suspended'].includes(t.status)) { notify(userId, 'tutor.' + t.status, { approved: 'Your tutor profile is listed', rejected: 'Your tutor profile needs changes', suspended: 'Your tutor profile is paused' }[t.status], t.review_note || (t.status === 'approved' ? 'Families can now find you and ask for sessions.' : 'Open My tutoring to see what the Supademy team wrote.'), '#my/tutors');
        if (STEM.demoAudit) STEM.demoAudit('tutor.' + t.status, 'tutor', userId, { username: U(userId).username }, null); } }),
    myFavouriteTutors: () => run(() => T().tutor_favourites.filter(f => f.user_id === (me() || {}).id).sort((a, b) => b.created_at.localeCompare(a.created_at)).map(f => f.tutor_id)),
    setFavouriteTutor: (tutorId, on) => run(() => { const u = need(); if (!T().tutor_profiles.some(t => t.user_id === tutorId)) throw new Error('Tutor not found');
      const F = T().tutor_favourites, has = F.find(f => f.user_id === u.id && f.tutor_id === tutorId);
      if (on) { if (!has) F.push({ user_id: u.id, tutor_id: tutorId, created_at: nowISO() }); } else T().tutor_favourites = F.filter(f => !(f.user_id === u.id && f.tutor_id === tutorId)); })
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => {
  const s = make();
  if (s.mode === 'live') Object.assign(s, live(s));
  else if (s.mode === 'demo') Object.assign(s, demo(s));
  return s;
};
})();
