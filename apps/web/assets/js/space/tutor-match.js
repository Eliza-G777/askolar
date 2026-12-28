/* Ask every matching tutor at once (the first to accept gets it), "available now", and courses that open at once.
   Families: a button on Find a tutor, and what became of it on #my/tutors/mine
   Tutors:   requests anyone may take, on #my/tutors and #my/tutors/requests; a switch "available now" on #my/tutors
   LIVE: the database checks every rule (backend/supabase/migrations/*_askolar_tutor_match.sql). Before that update the lists are null and
   the pages leave this part out. DEMO: this browser copies the same rules. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const missing = e => /PGRST202|could not find|does not exist|schema cache/i.test(String((e && (e.message || e.code)) || ''));

/* ---------- LIVE ---------- */
const live = s => {
  const { rpc } = s._space, orNull = async p => { try { return (await p) || []; } catch (e) { if (missing(e)) return null; throw e; } };
  const old = { t: s.countNewTutorRequests.bind(s), p: s.countChildRequestsWaiting.bind(s) };
  return {
    callTutors: d => rpc('call_tutors', { p_subject_id: d.subject_id, p_subject: d.subject, p_mode: d.mode, p_area: d.area || '', p_times: d.times || '', p_message: d.message || '', p_learner_name: d.learner_name || '',
      p_learner_grade: d.learner_grade || '', p_budget: d.budget === '' || d.budget == null ? null : Math.round(+d.budget), p_agree: !!d.agree }),
    myTutorCalls: () => orNull(rpc('my_tutor_calls')),
    openTutorCalls: () => orNull(rpc('open_tutor_calls')),
    answerChildCall: (id, ok) => rpc('answer_child_tutor_call', { p_id: id, p_ok: !!ok }),
    takeTutorCall: id => rpc('take_tutor_call', { p_id: id }),
    cancelTutorCall: id => rpc('cancel_tutor_call', { p_id: id }),
    setTutorAvailable: hours => rpc('set_tutor_available', { p_hours: hours }),
    setCourseInstant: (id, on) => rpc('set_course_instant', { p_course: id, p_on: !!on }),
    // the numbers on the phone bar count these too
    async countNewTutorRequests() { const [n, l] = await Promise.all([old.t(), this.openTutorCalls().catch(() => [])]); return n + (l || []).length; },
    async countChildRequestsWaiting() { const [n, l] = await Promise.all([old.p(), this.myTutorCalls().catch(() => [])]); return n + (l || []).filter(c => !c.mine && c.status === 'waiting_parent').length; }
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const { db, save, uid, nowISO } = s._space, me = () => s._space.me(), H = 36e5;
  const run = f => { try { const v = f(); save(); return Promise.resolve(v === undefined ? undefined : JSON.parse(JSON.stringify(v))); } catch (e) { return Promise.reject(e); } };
  const C = () => { const d = db(); d.tutor_calls = d.tutor_calls || []; return d.tutor_calls; }, U = id => db().users.find(u => u.id === id) || {}, prof = id => (db().tutor_profiles || []).find(t => t.user_id === id) || {};
  const need = () => { if (!me()) throw new Error('Please log in'); return me(); }, notify = (...a) => STEM.demoNotify && STEM.demoNotify(...a);
  const isChild = u => u.age_band ? u.age_band !== 'adult' : ['student', 'pending'].includes(u.role), alive = c => new Date(c.expires_at) > new Date();
  const guards = (kid, id = (me() || {}).id) => (db().guardianships || []).some(g => g.student_id === kid && g.guardian_id === id && g.status === 'active');
  const parents = kid => (db().guardianships || []).filter(g => g.student_id === kid && g.status === 'active').map(g => g.guardian_id);
  const fits = (id, c) => { const t = prof(id); return t.status === 'approved' && t.listed && U(id).role === 'tutor' && id !== c.requester_id && (t.subjects || []).includes(c.subject_id) && !!(c.mode === 'online' ? t.online : t.in_person)
    && !(db().person_blocks || []).some(b => b.blocked_id === id && [c.requester_id, c.parent_id].includes(b.user_id)); };
  const announce = c => (db().tutor_profiles || []).filter(t => fits(t.user_id, c)).forEach(t => notify(t.user_id, 'tutor.call', 'A family needs a tutor: ' + c.subject, `${c.learner_grade} The first tutor to accept gets it.`, '#my/tutors/requests'));
  const listed = () => { const u = need(); if (u.role !== 'tutor' || prof(u.id).status !== 'approved') throw new Error('You can take requests once the Askolar team lists your tutor profile'); return prof(u.id); };
  const old = { t: s.countNewTutorRequests.bind(s), p: s.countChildRequestsWaiting.bind(s), ask: s.askTutorCourse.bind(s), page: s.tutorCoursePage.bind(s), all: s.tutorCourses.bind(s), mine: s.myTutorCourses.bind(s) };
  const instant = c => c && ({ ...c, instant: !!(db().courses.find(x => x.id === c.id) || {}).instant });
  return {
    callTutors: d => run(() => { const u = need();
      if (!['student', 'parent'].includes(u.role)) throw new Error('Only students and parents can ask a tutor for sessions');
      if (!d.agree) throw new Error('Read and accept the safety rules first');
      if (!['online', 'in_person'].includes(d.mode)) throw new Error('Choose online or in person');
      if (d.mode === 'in_person' && u.role !== 'parent') throw new Error('In-person sessions are asked for by a parent. Ask a parent to make an Askolar account, or choose online.');
      if (!d.subject_id || !d.subject) throw new Error('Choose a subject');
      const budget = d.budget === '' || d.budget == null ? null : Math.round(+d.budget); if (budget !== null && !(budget >= 0 && budget <= 100000)) throw new Error('Check the price');
      if (C().filter(c => c.requester_id === u.id && ['waiting_parent', 'open'].includes(c.status) && alive(c)).length >= 2) throw new Error('You already have 2 open requests. Cancel one, or wait for a tutor.');
      const waits = u.role === 'student' && isChild(u), t = (v, n) => String(v || '').trim().slice(0, n);
      const c = { id: uid(), requester_id: u.id, subject_id: d.subject_id, subject: t(d.subject, 60), mode: d.mode, area: d.mode === 'in_person' ? t(d.area, 120) : '', learner_name: t(d.learner_name, 40), learner_grade: t(d.learner_grade, 20), times: t(d.times, 300), message: t(d.message, 1000),
        budget, status: waits ? 'waiting_parent' : 'open', needs_parent: waits, parent_ok: null, parent_id: null, tutor_id: null, request_id: null, agreed_at: nowISO(), created_at: nowISO(), expires_at: new Date(Date.now() + 72 * H).toISOString() };
      C().push(c); if (waits) parents(u.id).forEach(p => notify(p, 'tutor.approval', u.full_name + ' asks for a tutor', c.subject + '. Tutors see nothing until you say yes.', '#my/tutors/mine')); else announce(c); return c.id; }),
    myTutorCalls: () => run(() => { const u = need(); return C().filter(c => c.requester_id === u.id || guards(c.requester_id)).sort((a, b) => b.created_at.localeCompare(a.created_at)).map(c => { const r = (db().tutor_requests || []).find(x => x.id === c.request_id);
      return { ...c, status: ['open', 'waiting_parent'].includes(c.status) && !alive(c) ? 'expired' : c.status, mine: c.requester_id === u.id, child: c.requester_id === u.id ? null : U(c.requester_id).full_name, tutor: c.status === 'taken' ? { name: U(c.tutor_id).full_name, username: U(c.tutor_id).username } : null, request_status: r ? r.status : null }; }); }),
    openTutorCalls: () => run(() => { const u = need(); return C().filter(c => c.status === 'open' && alive(c) && fits(u.id, c)).sort((a, b) => b.created_at.localeCompare(a.created_at))
      .map(c => ({ id: c.id, subject_id: c.subject_id, subject: c.subject, mode: c.mode, area: c.area, learner_grade: c.learner_grade, times: c.times, message: c.message, budget: c.budget, from: c.needs_parent ? 'student' : U(c.requester_id).role, created_at: c.created_at, expires_at: c.expires_at })); }),
    answerChildCall: (id, ok) => run(() => { const u = need(), c = C().find(x => x.id === id);
      if (!c || !c.needs_parent || c.requester_id === u.id || isChild(u) || !guards(c.requester_id)) throw new Error('Request not found');
      if (c.status !== 'waiting_parent') throw new Error('That request was already answered');
      Object.assign(c, { status: ok ? 'open' : 'parent_declined', parent_ok: !!ok, parent_id: u.id, expires_at: ok ? new Date(Date.now() + 72 * H).toISOString() : c.expires_at });
      notify(c.requester_id, ok ? 'tutor.approval.yes' : 'tutor.approval.no', ok ? 'Your parent said yes' : 'Your parent said no', ok ? `Tutors of ${c.subject} can see your request now.` : `Your request for ${c.subject} was not sent.`, '#my/tutors/mine'); if (ok) announce(c); }),
    takeTutorCall: id => run(() => { const u = need(), c = C().find(x => x.id === id); if (u.role !== 'tutor') throw new Error('Only tutors can do this');
      if (!c || !fits(u.id, c)) throw new Error('Request not found'); if (c.status === 'taken') throw new Error('Another tutor was faster');
      if (c.status !== 'open' || !alive(c)) throw new Error('This request is no longer open');
      const R = db().tutor_requests = db().tutor_requests || []; if (R.some(r => r.tutor_id === u.id && r.requester_id === c.requester_id && ['waiting_parent', 'requested', 'accepted'].includes(r.status))) throw new Error('You already have an open request from this family');
      const r = { id: uid(), tutor_id: u.id, requester_id: c.requester_id, learner_name: c.learner_name, learner_grade: c.learner_grade, subject: c.subject, mode: c.mode, area: c.area, times: c.times, message: c.message, status: 'accepted', tutor_note: '', agreed_at: c.agreed_at, responded_at: nowISO(), created_at: nowISO(), updated_at: nowISO(), needs_parent: c.needs_parent, parent_ok: c.parent_ok, parent_id: c.parent_id };
      R.push(r); Object.assign(c, { status: 'taken', tutor_id: u.id, request_id: r.id });
      [c.requester_id].concat(c.needs_parent ? parents(c.requester_id) : []).forEach(p => notify(p, 'tutor.request.accepted', u.full_name + ' accepted', c.subject + '. You can now write to each other and agree on the first session.', '#my/tutors/mine')); return r.id; }),
    cancelTutorCall: id => run(() => { const u = need(), c = C().find(x => x.id === id); if (!c || !(c.requester_id === u.id || guards(c.requester_id))) throw new Error('Request not found');
      const r = c.status === 'taken' && (db().tutor_requests || []).find(x => x.id === c.request_id); if (!['waiting_parent', 'open'].includes(c.status) && !(r && r.status === 'accepted')) throw new Error('That change is not possible now');
      c.status = 'cancelled'; if (r) { r.status = 'cancelled'; r.updated_at = nowISO(); notify(r.tutor_id, 'tutor.request.cancelled', 'A tutor request was cancelled', r.subject, '#my/tutors/requests'); } }),
    setTutorAvailable: hours => run(() => { const t = listed(); t.available_until = hours > 0 ? new Date(Date.now() + Math.min(hours, 12) * H).toISOString() : null; return t.available_until; }),
    setCourseInstant: (id, on) => run(() => { const c = db().courses.find(x => x.id === id); if (!c || c.tutor_id !== need().id) throw new Error('Course not found'); c.instant = !!on; }),
    tutorCoursePage: async id => instant(await old.page(id)), tutorCourses: async u => (await old.all(u)).map(instant), myTutorCourses: async () => (await old.mine()).map(instant),
    async askTutorCourse(id, o = {}) { const c = db().courses.find(x => x.id === id) || {}, sid = o.student || need().id, was = (db().course_members || []).find(m => m.course_id === id && m.user_id === sid);
      if (was && was.status === 'requested' && c.instant) was.status = 'left'; const no = was && was.status === 'declined' && was.changed_by === c.tutor_id, st = await old.ask(id, o); if (st === 'active' || !c.instant || no) return st;
      return run(() => { db().course_members.find(m => m.course_id === id && m.user_id === sid).status = 'active'; return 'active'; }); },
    async countNewTutorRequests() { return (await old.t()) + (await this.openTutorCalls()).length; },
    async countChildRequestsWaiting() { return (await old.p()) + (await this.myTutorCalls()).filter(c => !c.mine && c.status === 'waiting_parent').length; }
  };
};
/* @end-demo-only */
const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };

/* ---------- Words in Amharic and Afaan Oromoo come with the course maker's ---------- */
const words = async () => { if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/maker-words.js').catch(() => {}); };
const safe = (f, d) => STEM.ds.safe(f, d), ico = n => STEM.ico(n), chip = (t, c) => STEM.ds.chip(t, c);
const act = async (f, msg, then) => { try { await f(); if (STEM.refreshTabBadges) STEM.refreshTabBadges(true); ui.toast(msg); if (then) location.hash = then; else STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); STEM.route({ keepScroll: true }); } };
const card = (small, b, text, button) => `<section class="nexta"><div><small>${small}</small><b>${b}</b><span>${text}</span></div>${button}</section>`;
const facts = c => `<dl class="kv">${c.child ? `<dt>Child</dt><dd>${E(c.child)}</dd>` : ''}${c.learner_grade ? `<dt>Grade</dt><dd>${E(c.learner_grade)}</dd>` : ''}${c.area ? `<dt>Area</dt><dd>${E(c.area)}</dd>` : ''}${c.times ? `<dt>Times</dt><dd>${E(c.times)}</dd>` : ''}${c.budget != null ? `<dt>Price in mind</dt><dd>${(+c.budget).toLocaleString()} birr <span>per hour</span></dd>` : ''}</dl>${c.message ? `<blockquote>${E(c.message)}</blockquote>` : ''}`;
const box = (c, state, acts) => `<article class="treq tcall" data-call="${E(c.id)}"><header><div><b>${E(c.subject)}</b> ${chip(c.mode === 'online' ? 'Online' : 'In person', '')} ${state}</div><small>${E(STEM.ds.ago(c.created_at))}</small></header>${facts(c)}<div class="row tacts">${acts}</div></article>`;
const now = t => !!t && !!t.available_until && new Date(t.available_until) > new Date();

/* ---------- Families ---------- */
const dialog = async (subject = '') => {
  await words(); const u = STEM.state.user, parent = u.role === 'parent', T = STEM.tutorLists, R = (await safe(() => store().tutorRules(), null)) || STEM.TUTOR_RULES_DEFAULT;
  const m = ui.modal(`<h3>Ask all tutors</h3><p class="muted">Every checked tutor of the subject sees it. The first to accept is yours.</p><form class="stackform callf">
    <label>Subject<select name="subject" required><option value="">Choose…</option>${T.subjects().map(([k, l]) => `<option value="${E(k)}"${k === subject ? ' selected' : ''}>${E(l)}</option>`).join('')}</select></label>
    <div class="row2"><label>Grade<select name="grade"><option value="">Choose…</option>${T.grades.concat(ui.grades.filter(g => !T.grades.includes(g))).map(g => `<option${!parent && u.grade === g ? ' selected' : ''}>${g}</option>`).join('')}</select></label>
      <label>How<select name="mode"><option value="online">Online</option>${parent ? '<option value="in_person">In person</option>' : ''}</select></label></div>
    <label class="areaf" hidden>Your area <small class="muted">(town or sub-city only, never your home address)</small><input name="area" maxlength="120" placeholder="e.g. Bahir Dar, Kebele 4"></label>
    ${parent ? '<label>Your child\'s first name<input name="name" maxlength="40" required></label>' : ''}
    <label>What do you need help with?<textarea name="message" rows="3" maxlength="1000" required></textarea></label>
    <div class="row2"><label>Good times<input name="times" maxlength="300"></label><label>Price in mind <small class="muted">(birr per hour, optional)</small><input name="budget" type="number" min="0" max="100000" inputmode="numeric"></label></div>
    <p class="note">${ico('shield')} Tutors see no name until one accepts. Do not write a name, phone number or address.${parent ? '' : ' Under 18, a parent says yes first.'}</p>
    <details class="trules"><summary>${ico('shield')} Safety rules</summary><div>${ui.richText(R.family_rules)}</div></details>
    <label class="check"><input type="checkbox" name="agree" required> I have read the safety rules</label>
    <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Ask now</button></div><p class="formmsg" aria-live="polite"></p></form>`);
  const f = m.el.querySelector('.callf'); m.el.querySelector('.c').onclick = () => m.close(); f.mode.onchange = () => { f.querySelector('.areaf').hidden = f.mode.value !== 'in_person'; };
  f.onsubmit = async e => { e.preventDefault(); const msg = f.querySelector('.formmsg'), b = f.querySelector('.btn.y'); msg.textContent = 'Sending…'; b.disabled = true;
    try { const id = await store().callTutors({ subject_id: f.subject.value, subject: T.name(f.subject.value), mode: f.mode.value, area: f.area.value, learner_name: parent ? f.name.value : String(u.full_name || '').split(' ')[0], learner_grade: f.grade.value, times: f.times.value, message: f.message.value, budget: f.budget.value, agree: f.agree.checked });
      const c = ((await safe(() => store().myTutorCalls(), [])) || []).find(x => x.id === id); m.close(); ui.toast(c && c.status === 'waiting_parent' ? 'Sent to your parent. Tutors see it after they say yes.' : 'Sent to every matching tutor. You will get a notification when one accepts.');
      if (location.hash === '#my/tutors/mine') STEM.route(); else location.hash = 'my/tutors/mine'; }
    catch (er) { msg.textContent = ui.err(er); b.disabled = false; } };
};
const STATE = { waiting_parent: ['Waiting for a parent', 'amber'], parent_declined: ['Your parent said no', 'red'], open: ['Looking for a tutor', 'amber'], taken: ['Accepted', 'green'], expired: ['No tutor in 3 days', ''], cancelled: ['Cancelled', ''] };
STEM.match = {
  now, dialog,
  // the button above the list of tutors
  async ask(el) { const calls = await safe(() => store().myTutorCalls(), null); if (!calls || !el.isConnected) return; await words(); const open = calls.filter(c => ['open', 'waiting_parent'].includes(c.status)).length;
    el.innerHTML = card('Fastest', 'Ask all tutors at once', 'Write it once. The first checked tutor to accept is yours.', `<button type="button" class="btn y callnow">Ask now ${ico('arrow')}</button>`) + (open ? `<p class="note"><a href="#my/tutors/mine">${open === 1 ? '1 request is open' : `${open} requests are open`}</a></p>` : '');
    el.querySelector('.callnow').onclick = () => dialog(); },
  // on My requests: what is still open, and what a parent has to answer
  family(el, calls) { if (!calls) return; const week = Date.now() - 7 * 864e5;
    const show = calls.filter(c => ['open', 'waiting_parent'].includes(c.status) || (c.status === 'taken' && !c.mine && c.request_status === 'accepted') || (['expired', 'parent_declined'].includes(c.status) && new Date(c.created_at) > week));
    el.innerHTML = show.map(c => { const kid = !c.mine, wait = c.status === 'waiting_parent', st = kid && c.status === 'parent_declined' ? ['You said no', 'red'] : STATE[c.status];
      return box(c, chip(...st), c.tutor ? `<a class="btn ghost sm" href="#tutor/${E(c.tutor.username)}">${E(c.tutor.name)}</a><button class="btn ghost sm cend">End it</button>` : kid && wait ? '<p class="note">Tutors see nothing until you say yes.</p><button class="btn y sm cyes">Yes, ask tutors</button><button class="btn ghost sm cno">Say no</button>'
        : ['open', 'waiting_parent'].includes(c.status) ? '<button class="btn ghost sm cend">Cancel</button>' : c.status === 'expired' && !kid ? '<button class="btn y sm cagain">Ask again</button>' : ''); }).join('');
    el.querySelectorAll('.tcall').forEach(a => { const id = a.dataset.call, on = (q, f) => { const b = a.querySelector(q); if (b) b.onclick = f; };
      on('.cyes', () => act(() => store().answerChildCall(id, true), 'Sent to every matching tutor')); on('.cno', () => act(() => store().answerChildCall(id, false), 'The request was not sent')); on('.cagain', () => dialog());
      on('.cend', async () => { if (await ui.confirm('End this request?', 'End it', true)) act(() => store().cancelTutorCall(id), 'Ended'); }); }); },
  /* ---------- Tutors ---------- */
  open: () => safe(() => store().openTutorCalls(), null),
  // requests anyone may take: the first to accept gets it
  calls(el, calls) { if (!calls || !calls.length) { el.innerHTML = ''; return; }
    el.innerHTML = `<p class="note">The first tutor to accept gets it. You see the name after that.</p>` + calls.map(c => box(c, chip('Open to all', 'amber'), '<button class="btn y sm ctake">Accept</button>')).join('');
    el.querySelectorAll('.tcall').forEach(a => { const b = a.querySelector('.ctake'); b.onclick = () => { b.disabled = true; act(() => store().takeTutorCall(a.dataset.call), 'It is yours. Write to the family now.', 'my/tutors/messages'); }; }); },
  // the switch at the top of a tutor's home
  switch(t) { const on = now(t); return `<section class="nexta tavail"><div><small>${on ? `Until ${E(new Date(t.available_until).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }))}` : 'Off'}</small><b>${on ? 'You are available now' : 'Free to teach now?'}</b><span>${on ? 'Families see it on your card. It ends by itself.' : 'Switch it on for 3 hours. Families see it on your card.'}</span></div><button type="button" class="btn ${on ? 'ghost' : 'y'} avb" role="switch" aria-checked="${on}">${on ? 'Switch off' : 'Go available'}</button></section>`; },
  wire(el, t) { const b = el.querySelector('.avb'); if (b) b.onclick = () => act(() => store().setTutorAvailable(now(t) ? 0 : 3), now(t) ? 'Switched off' : 'You are available for 3 hours'); },
  words
};
})();
