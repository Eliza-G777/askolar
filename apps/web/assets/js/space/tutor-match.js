/* Ask every matching tutor at once (the first to accept gets it), "available now", and courses that open at once.
   Families: a button on Find a tutor, and what became of it on #my/tutors/mine
   Tutors:   requests anyone may take, on #my/tutors and #my/tutors/requests; a switch "available now" on #my/tutors
   The data and its rules: store-tutor-match.js. Before the database has this part, its lists are null and the pages leave it out. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
/* ---------- Words in Amharic and Afaan Oromoo come with the course maker's ---------- */
const words = async () => { if (STEM.i18n.lang !== 'en') await Promise.all(['maker', 'teach'].map(w => STEM.loadScript(`assets/js/lang/${w}-words.js`).catch(() => {}))); };
const safe = (f, d) => STEM.ds.safe(f, d), ico = n => STEM.ico(n), chip = (t, c) => STEM.ds.chip(t, c);
const act = async (f, msg, then) => { try { await f(); if (STEM.refreshTabBadges) STEM.refreshTabBadges(true); ui.toast(msg); if (then) STEM.at.hash = then; else STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); STEM.route({ keepScroll: true }); } };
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
      if (STEM.at.hash === '#my/tutors/mine') STEM.route(); else STEM.at.hash = 'my/tutors/mine'; }
    catch (er) { msg.textContent = ui.err(er); b.disabled = false; } };
};
/* ---------- Why this tutor: up to three reasons, each read from what Supademy knows; fewer when fewer are true ---------- */
const SPOKEN = { am: 'Amharic', om: 'Afaan Oromoo', sw: 'Kiswahili' }, WEEKDAY = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'];
const DAYNAME = { mon: 'Monday', tue: 'Tuesday', wed: 'Wednesday', thu: 'Thursday', fri: 'Friday', sat: 'Saturday', sun: 'Sunday' };
const gradeFits = (grades, g) => { const n = +(/^Grade (\d+)$/.exec(g || '') || [])[1]; return (grades || []).some(x => { if (x === g) return true; const m = /^Grade (\d+)-(\d+)$/.exec(x); return !!m && n >= +m[1] && n <= +m[2]; }); };
// the signed-in family: what was hard lately (an average under 70%), the grades, and the tutors they finished lessons with
const learner = async () => {
  const u = STEM.state.user; if (!u || !['student', 'parent'].includes(u.role)) return null;
  const s = store(), hard = [], grades = [], reqs = await safe(() => s.myTutorRequests(), []);
  if (u.role === 'student') {
    const [att, exams] = await Promise.all([safe(() => s.myAttempts(), []), safe(() => s.listExams(), [])]), since = Date.now() - 42 * 864e5, by = {};
    att.forEach(a => { const e = exams.find(x => x.id === a.exam_id); if (e && e.subject_id && a.percent != null && new Date(a.submitted_at).getTime() > since) (by[e.subject_id] = by[e.subject_id] || []).push(+a.percent); });
    Object.entries(by).forEach(([subject, p]) => { const avg = p.reduce((x, y) => x + y, 0) / p.length; if (avg < 70) hard.push({ subject, avg, who: '' }); });
    if (u.grade) grades.push(u.grade);
  } else {
    const kids = ((await safe(() => s.myFamily(), null)) || {}).children || [];
    (await Promise.all(kids.slice(0, 4).map(k => safe(() => s.childOverview(k.id), null)))).forEach((o, i) => ((o && o.classes) || []).forEach(c => { if (c.subject_id && c.percent != null && +c.percent < 70) hard.push({ subject: c.subject_id, avg: +c.percent, who: String(kids[i].full_name || '').split(' ')[0] }); }));
    kids.forEach(k => { if (k.grade) grades.push(k.grade); });
  }
  return { hard: hard.sort((a, b) => a.avg - b.avg), grades, past: new Set(reqs.filter(r => r.status === 'completed').map(r => r.tutor_id)), speaks: SPOKEN[STEM.i18n.lang] || '' };
};
const why = (t, L, day = '') => { if (!L) return [];
  const h = L.hard.find(x => (t.subjects || []).includes(x.subject)), g = L.grades.find(x => gradeFits(t.grades, x)), today = WEEKDAY[new Date().getDay()], free = d => ((t.availability || {})[d] || []).length > 0;
  return [h && [8, `Teaches ${STEM.tutorLists.name(h.subject)}, which ${h.who || 'you'} found hard`], L.past.has(t.user_id) && [4, 'You finished lessons with this tutor'],
    L.speaks && (t.languages || []).includes(L.speaks) && [3, `Speaks ${L.speaks}`], day && free(day) && [2, `Usually free on ${DAYNAME[day]}`], g && [2, `Teaches ${g}`],
    !day && free(today) && [1, 'Usually free today'], +t.reviews >= 3 && +t.stars >= 4.5 && [1, `Rated ${t.stars} by ${t.reviews} families`]].filter(Boolean).slice(0, 3); };
const STATE = { waiting_parent: ['Waiting for a parent', 'amber'], parent_declined: ['Your parent said no', 'red'], open: ['Looking for a tutor', 'amber'], taken: ['Accepted', 'green'], expired: ['No tutor in 3 days', ''], cancelled: ['Cancelled', ''] };
STEM.match = {
  now, dialog, learner, why,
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
