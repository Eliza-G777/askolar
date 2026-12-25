/* Tutors in the data layer, for both versions of STEM.store: LIVE (Supabase, where the database checks
   every rule) and DEMO (this browser, which copies the same rules). See backend/supabase/migrations/*_askolar_tutors.sql. */
(() => {
const FIELDS = ['headline', 'bio', 'photo', 'subjects', 'grades', 'languages', 'online', 'in_person', 'areas', 'rate_note', 'hour_rate', 'availability', 'color', 'listed'];
const HIDDEN = ['id_checked', 'reference_checked', 'review_note', 'reviewed_by', 'reviewed_at', 'agreed_at', 'agreement_version', 'submitted_at'];
const pick = o => Object.fromEntries(FIELDS.filter(k => o[k] !== undefined).map(k => [k, typeof o[k] === 'string' ? o[k].trim() : o[k]]));
const profileOk = f => {
  if (f.hour_rate !== undefined) { const n = f.hour_rate === '' || f.hour_rate === null ? null : Math.round(+f.hour_rate); if (n !== null && !(n >= 0 && n <= 100000)) throw new Error('Give the price per hour in birr (0 to 100,000), or leave it empty.'); f.hour_rate = n; }
  if (f.headline !== undefined && f.headline.length > 120) throw new Error('The headline is too long (120 letters at most).');
  if (f.bio !== undefined && f.bio.length > 4000) throw new Error('The text about you is too long.');
  if (f.photo && !/^https:\/\//.test(f.photo) && !/^data:image\/(png|jpeg|webp);base64,/.test(f.photo)) throw new Error('Choose a photo from your device.');
  if ((f.photo || '').length > 300000) throw new Error('That photo is too big.');
  if (f.subjects && f.subjects.length > 12) throw new Error('Choose at most 12 subjects.');
  if (f.color !== undefined && !/^#[0-9a-fA-F]{6}$/.test(f.color)) throw new Error('Choose a colour.');
  if (f.areas && /\b(house|home) ?(no|number)\b/i.test(f.areas)) throw new Error('Write only towns or sub-cities, never a house address.');
  return f;
};
const DEFAULT_RULES = STEM.TUTOR_RULES_DEFAULT = { version: 1, starter: true,
  tutor_agreement: '1. I am the person in this profile, and I show my Fayda ID to the Askolar team.\n2. I meet a child in person only when a parent has asked for the session, and a parent or another adult is at home or we meet in a public place.\n3. I never ask a student for their home address, photos or private phone number. Parents arrange in-person details.\n4. My messages are about learning. I am polite, patient and on time.\n5. I tell the Askolar team at once about anything that worries me.\n6. I understand that the Askolar team can read messages to keep children safe, and can pause my profile.',
  family_rules: '1. Students can ask for online sessions. In-person sessions are asked for by a parent.\n2. Write only your area (town or sub-city) here, never your home address. Agree on in-person details with the tutor by phone.\n3. For a session with a child, a parent or another adult is at home, or you meet in a public place.\n4. Tell the Askolar team at once about anything that worries you (use Report).\n5. The Askolar team can read messages to keep children safe.' };

/* ---------- LIVE ---------- */
const live = s => {
  const { sb, q, rpc } = s._space, me = () => s._space.me();
  const names = async ids => { ids = [...new Set(ids.filter(Boolean))]; if (!ids.length) return {}; try { const rows = await rpc('tutor_request_people', { p_ids: ids }); return Object.fromEntries((rows || []).map(r => [r.id, r])); } catch (e) { return {}; } };
  const withNames = async rows => { const n = await names(rows.flatMap(r => [r.tutor_id, r.requester_id])); return rows.map(r => ({ ...r, tutor: n[r.tutor_id] || null, requester: n[r.requester_id] || null })); };
  return {
    async tutorDirectory() { return (await rpc('tutor_directory')) || []; },
    async tutorPage(username) { return rpc('tutor_page', { p_username: username }); },
    async myTutorProfile() { const u = me(); if (!u) return null; const rows = await q(sb().from('tutor_profiles').select('*').eq('user_id', u.id)); return rows[0] || null; },
    async saveTutorProfile(f) { const u = me(); f = profileOk(pick(f)); const has = await this.myTutorProfile();
      if (has) await q(sb().from('tutor_profiles').update(f).eq('user_id', u.id)); else await q(sb().from('tutor_profiles').insert({ ...f, user_id: u.id })); },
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
    async answerChildRequest(id, ok) { await rpc('answer_child_tutor_request', { p_id: id, p_ok: !!ok }); },
    // the number on a parent's Tutors tab: counted without downloading the requests
    async countChildRequestsWaiting() {
      const fam = await rpc('my_family'), ids = ((fam && fam.children) || []).map(c => c.id);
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
    async adminSetTutor(userId, f) { const ok = {}; ['status', 'id_checked', 'reference_checked', 'review_note', 'listed'].forEach(k => { if (f[k] !== undefined) ok[k] = f[k]; }); await q(sb().from('tutor_profiles').update(ok).eq('user_id', userId)); }
  };
};

/* ---------- DEMO ---------- */
const demo = s => {
  const { db, save, uid, nowISO } = s._space, me = () => s._space.me();
  const copy = v => JSON.parse(JSON.stringify(v));
  const run = f => { try { const v = f(); save(); return Promise.resolve(v === undefined ? undefined : copy(v)); } catch (e) { return Promise.reject(e); } };
  const T = () => { const d = db(); ['tutor_profiles', 'tutor_requests', 'tutor_messages', 'tutor_reviews'].forEach(k => { d[k] = d[k] || []; }); d.settings = d.settings || {};
    // two checked example tutors, so the demo has someone to find
    if (!d.tutor_seeded) { d.tutor_seeded = true; const add = (username, full_name, p) => { if (d.users.some(u => u.username === username)) return; const id = uid(); d.users.push({ id, username, password: 'tutor123', full_name, role: 'tutor', independent: true, school_id: null, grade: '', created_at: nowISO() });
        d.tutor_profiles.push({ user_id: id, photo: '', languages: ['Amharic', 'English'], availability: {}, color: '#059669', listed: true, status: 'approved', id_checked: true, reference_checked: true, review_note: '', agreed_at: nowISO(), agreement_version: 1, created_at: nowISO(), updated_at: nowISO(), reviewed_at: nowISO(), ...p }); };
      add('mekdes', 'Mekdes Alemu', { hour_rate: 250, headline: 'Maths and physics for grades 9 to 12', bio: 'I studied physics at Bahir Dar University and have helped students prepare for the national exam for five years. I explain step by step and give short practice after each session.', subjects: ['math', 'physics'], grades: ['Grade 9', 'Grade 10', 'Grade 11', 'Grade 12'], online: true, in_person: true, areas: 'Bahir Dar', rate_note: 'Agreed with each family', availability: { sat: ['morning', 'afternoon'], sun: ['afternoon'], wed: ['evening'] } });
      add('dawit.t', 'Dawit Tesfaye', { hour_rate: 200, headline: 'Chemistry and biology, online', bio: 'Chemistry teacher for eight years. I like using Askolar labs in sessions so students can see the reactions, not just read about them.', subjects: ['chemistry', 'biology'], grades: ['Grade 11', 'Grade 12'], online: true, in_person: false, areas: '', color: '#7c3aed', availability: { mon: ['evening'], thu: ['evening'] } }); }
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
  return {
    tutorDirectory: () => run(() => T().tutor_profiles.filter(listed).map(card)),
    tutorPage: username => run(() => { const u = T().users.find(x => x.username === String(username).toLowerCase() && x.role === 'tutor'); if (!u) return null; const t = T().tutor_profiles.find(x => x.user_id === u.id);
      if (!t || !(listed(t) || (me() && me().id === u.id) || isPA())) return null;
      return { ...card(t), review_list: T().tutor_reviews.filter(r => r.tutor_id === u.id).sort((a, b) => b.created_at.localeCompare(a.created_at)).map(r => ({ stars: r.stars, comment: r.comment, created_at: r.created_at, author: shortName(U(r.author_id)) })) }; }),
    myTutorProfile: () => run(() => { need(); return mine(); }),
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
      if (d.mode === 'in_person' && u.role !== 'parent') throw new Error('In-person sessions are asked for by a parent. Ask a parent to make an Askolar account, or choose online.');
      if ((d.mode === 'online' && !t.online) || (d.mode === 'in_person' && !t.in_person)) throw new Error('This tutor does not teach that way');
      if (String(d.subject || '').trim().length < 2) throw new Error('Choose a subject');
      const R = T().tutor_requests; if (R.some(r => r.tutor_id === d.tutor_id && r.requester_id === u.id && ['waiting_parent', 'requested', 'accepted'].includes(r.status))) throw new Error('You already have an open request with this tutor');
      if (R.filter(r => r.requester_id === u.id && ['waiting_parent', 'requested'].includes(r.status)).length >= 5) throw new Error('You have 5 requests waiting for an answer. Wait for a tutor to reply first.');
      const id = uid(); R.push({ id, tutor_id: d.tutor_id, requester_id: u.id, learner_name: String(d.learner_name || '').trim().slice(0, 40), learner_grade: String(d.learner_grade || '').slice(0, 20), subject: String(d.subject).trim().slice(0, 60), mode: d.mode,
        area: d.mode === 'in_person' ? String(d.area || '').trim().slice(0, 120) : '', times: String(d.times || '').trim().slice(0, 300), message: String(d.message || '').trim().slice(0, 1000), status: 'requested', tutor_note: '', agreed_at: nowISO(), responded_at: null, created_at: nowISO(), updated_at: nowISO() });
      const waits = u.role === 'student' && isChild(u), row = R[R.length - 1];
      row.needs_parent = waits; row.parent_ok = null; if (waits) row.status = 'waiting_parent';
      if (waits) parentsOf(u.id).forEach(p => notify(p, 'tutor.approval', u.full_name + ' asks for a tutor', (U(d.tutor_id).full_name || '') + ' · ' + row.subject + '. The tutor sees nothing until you say yes.', '#my/tutors/mine'));
      else notify(d.tutor_id, 'tutor.request', 'New session request: ' + d.subject, shortName(u) + (d.mode === 'online' ? ' · online' : ' · in person'), '#my/tutors/requests');
      return id; }),
    childTutorRequests: () => run(() => { const u = need(), kids = kidsOf(u.id);
      return T().tutor_requests.filter(r => r.needs_parent && kids.includes(r.requester_id)).sort((a, b) => b.created_at.localeCompare(a.created_at))
        .map(r => ({ ...named(r), child: U(r.requester_id).full_name || '' })); }),
    answerChildRequest: (id, ok) => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === id);
      if (!r || !r.needs_parent || r.requester_id === u.id || isChild(u) || !kidsOf(u.id).includes(r.requester_id)) throw new Error('Request not found');
      if (r.status !== 'waiting_parent') throw new Error('That request was already answered');
      const t = T().tutor_profiles.find(x => x.user_id === r.tutor_id);
      if (ok && (!t || !listed(t))) throw new Error('This tutor is not taking new students now');
      r.status = ok ? 'requested' : 'parent_declined'; r.parent_ok = !!ok; r.parent_id = u.id; r.parent_answered_at = r.updated_at = nowISO();
      const tn = U(r.tutor_id).full_name || '';
      if (ok) { notify(r.tutor_id, 'tutor.request', 'New session request: ' + r.subject, shortName(U(r.requester_id)) + (r.mode === 'online' ? ' · online' : ' · in person'), '#my/tutors/requests');
        notify(r.requester_id, 'tutor.approval.yes', 'Your parent said yes', 'Your request to ' + tn + ' was sent.', '#my/tutors/mine'); }
      else notify(r.requester_id, 'tutor.approval.no', 'Your parent said no', 'Your request to ' + tn + ' was not sent.', '#my/tutors/mine'); }),
    setTutorRequest: (id, status, note = '') => run(() => { const u = need(); const r = T().tutor_requests.find(x => x.id === id); if (!r || ![r.tutor_id, r.requester_id].includes(u.id) || (u.id === r.tutor_id && hidden(r))) throw new Error('Request not found');
      const isT = u.id === r.tutor_id, ok = isT ? (r.status === 'requested' && ['accepted', 'declined'].includes(status)) || (r.status === 'accepted' && ['completed', 'cancelled'].includes(status)) : ['waiting_parent', 'requested', 'accepted'].includes(r.status) && status === 'cancelled';
      if (!ok) throw new Error('That change is not possible now');
      r.status = status; r.responded_at = r.responded_at || nowISO(); r.updated_at = nowISO(); if (isT && note) r.tutor_note = String(note).trim().slice(0, 500);
      const other = isT ? r.requester_id : r.tutor_id;
      if (other === r.tutor_id && hidden(r)) return;   // the tutor never heard of it
      notify(other, 'tutor.request.' + status, { accepted: 'Your tutor request was accepted', declined: 'Your tutor request was declined', completed: 'Sessions marked as finished: you can write a review' }[status] || 'A tutor request was cancelled', r.subject, other === r.tutor_id ? '#my/tutors/requests' : '#my/tutors/mine'); }),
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
      if (changed && ['approved', 'rejected', 'suspended'].includes(t.status)) { notify(userId, 'tutor.' + t.status, { approved: 'Your tutor profile is listed', rejected: 'Your tutor profile needs changes', suspended: 'Your tutor profile is paused' }[t.status], t.review_note || (t.status === 'approved' ? 'Families can now find you and ask for sessions.' : 'Open My tutoring to see what the Askolar team wrote.'), '#my/tutors');
        if (STEM.demoAudit) STEM.demoAudit('tutor.' + t.status, 'tutor', userId, { username: U(userId).username }, null); } })
  };
};

const make = STEM.makeStore;
STEM.makeStore = () => {
  const s = make();
  if (s.mode === 'live') Object.assign(s, live(s));
  else if (s.mode === 'demo') Object.assign(s, demo(s));
  return s;
};
})();
