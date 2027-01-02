/* Tutor courses (phase 13): a tutor's online course, built with the same editor and opened in the same lecture theatre
   as a school course (pages/lectures.js).
   Public:   #tutor-course/<id>            what the course covers, and asking for a place
   Tutors:   #my/tutors/courses[/<id>]     my courses; one course's requests and students, inviting
   Families: #my/tutors/places             a student's places; a parent sees their linked children's and can end them
   The database decides who may open a course (backend/supabase/migrations/*_askolar_tutor_courses.sql). Fees and payments: payments-ui.js. */
(() => {
const ui = STEM.ui, { E, subj } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const add = (k, f) => { const P = STEM.appPages; (P.tutors = P.tutors || {})[k] = f; };
const me = () => STEM.state.user, role = () => (me() || {}).role;
const hue = c => c.subject_id && (subj(c.subject_id) || {}).color ? subj(c.subject_id).color : /^#[0-9a-f]{6}$/i.test(c.color || '') ? c.color : '#059669';
const n = (x, one, many = one + 's') => `${+x || 0} ${+x === 1 ? one : many}`;
const PLACE = { requested: ['Waiting for the tutor', 'amber'], invited: ['You are invited', 'amber'], active: ['You have a place', 'green'], declined: ['No place', ''], left: ['Left', ''], removed: ['Ended by the tutor', ''], stopped: ['Ended by a parent', ''] };
const KID = { ...PLACE, invited: ['Invited', 'amber'], active: ['Has a place', 'green'] };
const act = async (f, msg) => { try { await f(); ui.toast(msg); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
const children = () => safe(async () => ((await store().myFamily()) || {}).children || [], []);

/* ---------- A course card, used on the tutors page, a tutor's page and in the app ---------- */
const card = (c, href = '#tutor-course/' + c.id, foot = '') => `<article class="tucard" style="--c:${E(hue(c))}"><a class="tumain" href="${E(href)}">${STEM.logos ? STEM.logos.html(c.logo, hue(c), c.subject_id, 'logo') : ''}<span><small>${E([c.subject_id && (subj(c.subject_id) || {}).name, c.grade].filter(Boolean).join(' · ') || 'Course')}${c.published ? '' : ' · <b>Draft</b>'}</small><b>${E(c.title)}</b></span></a>
  ${c.description ? `<p>${E(c.description)}</p>` : ''}<p class="tumeta">${ico('megaphone')} ${n(c.lectures, 'lecture')}${c.meets ? ` · ${ico('clock')} ${E(c.meets)}` : ''}${c.price && STEM.pay ? ` · ${ico('wallet')} ${STEM.pay.money(c.price)}` : ''}${c.instant ? ' · <span>Join at any time</span>' : ''}</p>${foot}</article>`;
// fills box with the open courses (of one tutor, when named); leaves it empty when there are none
const list = async (box, { username = null, title = '', wrap = h => h, limit = 12 } = {}) => {
  if (!box || !store().tutorCourses) return; const all = await safe(() => store().tutorCourses(username), []);
  box.innerHTML = all.length ? wrap(title + `<div class="tugrid">${all.slice(0, limit).map(c => card(c, undefined, username ? '' : `<p class="tuby">${ico('user')} <a href="#tutor/${E(c.tutor_username)}">${E(c.tutor_name)}</a></p>`)).join('')}</div>`) : '';
};
STEM.tutorCourses = { card, list };

/* ---------- Asking for a place (or saying yes to an invitation) ---------- */
const askDialog = async (c, { invited = false, kids = null } = {}) => {
  const R = (await safe(() => store().tutorRules(), STEM.TUTOR_RULES_DEFAULT)) || STEM.TUTOR_RULES_DEFAULT;
  const now = invited || c.instant, buy = now && c.price && STEM.pay;
  const m = ui.modal(`<h3>${now ? 'Join' : 'Ask for a place in'} “${E(c.title)}”</h3><form class="stackform tuask">
    ${kids ? `<label>Which child?<select name="student">${kids.map(k => `<option value="${E(k.id)}">${E(k.full_name)}</option>`).join('')}</select></label>` : ''}
    ${buy ? `<p>${ico('wallet')} <span>Fee</span> ${STEM.pay.money(c.price)}. <span>Next, you see how to pay the tutor. The course opens when the tutor confirms it.</span></p>` : ''}
    ${now ? '' : `<label>What would you like to learn? <small class="muted">(optional; the tutor reads this)</small><textarea name="note" rows="3" maxlength="500"></textarea></label>`}
    <p class="note">${ico('shield')} The course is online. The tutor sees ${kids ? 'your child\'s' : 'your'} first name, grade and progress in this course, nothing else. ${kids ? 'You can end the place at any time.' : 'A parent linked to your account is told, and can end the place.'}</p>
    <details class="trules"><summary>${ico('shield')} Safety rules</summary><div>${ui.richText(R.family_rules)}</div></details>
    <label class="check"><input type="checkbox" name="agree" required> I have read the safety rules</label>
    <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">${buy ? 'Continue' : now ? 'Join the course' : 'Ask for a place'}</button></div><p class="formmsg" aria-live="polite"></p></form>`);
  const f = m.el.querySelector('.tuask'); m.el.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => { e.preventDefault(); const msg = f.querySelector('.formmsg'); msg.textContent = 'Sending…';
    try { const st = await store().askTutorCourse(c.id, { agree: f.agree.checked, note: f.note ? f.note.value : '', student: f.student ? f.student.value : null }); m.close();
      ui.toast(st === 'active' && buy ? 'You have a place. Now pay the tutor.' : st === 'active' ? 'Welcome to the course!' : 'Asked. You will get a notification when the tutor answers.');
      if (st === 'active' && !kids && !buy) STEM.at.hash = 'course-' + c.id; else STEM.route({ keepScroll: true }); }
    catch (er) { msg.textContent = ui.err(er); } };
};
const stopDialog = async (c, userId, status, text, yes, msg) => { if (await ui.confirm(text, yes, true)) act(() => store().setCoursePlace(c.id, userId, status), msg); };

/* ---------- #tutor-course/<id>: what the course covers ---------- */
STEM.pages.push({
  name: 'tutor-course', match: r => { const m = /^tutor-course\/([0-9a-f-]{36})$/i.exec(r); return m ? { id: m[1] } : null; },
  title: () => (STEM.state.tutorCourse || {}).title || 'Tutor course',
  async render(el, { id }) {
    const u = me(), [c, kids] = await Promise.all([safe(() => store().tutorCoursePage(id), null), u && u.role === 'parent' ? children() : [], STEM.match && STEM.match.words()]);
    const fees = c && STEM.pay ? await STEM.pay.status(c, u, kids) : [], owes = STEM.pay && STEM.pay.owed(fees);
    if (!c) { el.innerHTML = ui.band('Course not found', 'This course is not open on Supademy.') + '<div class="band"><div class="wrap"><a class="btn" href="#tutors">Find a tutor</a></div></div>'; return; }
    STEM.state.tutorCourse = c;
    const mine = u && u.role === 'student' ? (c.places.find(p => p.user_id === u.id) || {}).status : null;
    const free = kids.filter(k => !c.places.some(p => p.user_id === k.id && ['active', 'removed'].concat(c.instant ? [] : 'requested').includes(p.status)));
    const button = !u ? `<a class="btn y" href="#login" data-next="tutor-course/${E(id)}">${c.instant ? 'Log in to join' : 'Log in to ask for a place'}</a><a class="btn ghost" href="#signup">Create a free account</a>`
      : c.mine ? `<a class="btn y" href="#course-${E(id)}">Open the course</a>${u.id === c.tutor_id ? `<a class="btn ghost" href="#my/tutors/courses/${E(id)}">Students</a>` : ''}`
      : mine === 'active' ? (owes ? `<a class="btn y" href="#tutor-course/${E(id)}" data-pay="1">Pay to open the course</a>` : `<a class="btn y" href="#course-${E(id)}">Open the course ${ico('arrow')}</a>`)
      : mine === 'requested' && !c.instant ? `<span class="chip2 amber">${E(PLACE.requested[0])}</span><button class="btn ghost tuleave">Take back my request</button>`
      : mine === 'invited' ? '<button class="btn y tujoin" data-inv="1">Accept the invitation</button><button class="btn ghost tuno">No, thank you</button>'
      : mine === 'removed' ? '<p class="note">The tutor ended your place. Write to the tutor if you would like to come back.</p>'
      : mine === 'stopped' ? '<p class="note">A parent ended your place, so a parent has to ask again.</p>'
      : u.role === 'student' ? `<button class="btn y tujoin">${!c.instant ? 'Ask for a place' : c.price ? 'Buy this course' : 'Join now'}</button>`
      : u.role === 'parent' ? (free.length ? `<button class="btn y tukid">${!c.instant ? 'Ask for a place for my child' : c.price ? 'Buy it for my child' : 'Join for my child'}</button>` : kids.length ? '' : '<a class="btn y" href="#my/family/link">Link your child first</a>')
      : '<p class="note">Students and parents can ask for a place.</p>';
    const kidRows = kids.map(k => [k, (c.places.find(p => p.user_id === k.id) || {}).status]).filter(x => x[1]);
    const syl = c.syllabus || {}, rest = c.lessons.filter(l => !c.units.some(x => x.id === l.unit_id)), weeks = c.units.map(x => [x, c.lessons.filter(l => l.unit_id === x.id)]).concat(rest.length ? [[{ title: c.units.length ? 'More' : 'Lectures' }, rest]] : []);
    el.innerHTML = `<div class="lhhero" style="--c:${E(hue(c))}"><div class="wrap"><a class="lhback" href="#tutor/${E(c.tutor_username)}">${ico('arrow', 'flip')} ${E(c.tutor_name)}</a>
        <div class="lhhead"><div>${STEM.logos ? STEM.logos.html(c.logo, hue(c), c.subject_id, 'logo') : ''}<p class="lhkick">${E(['Tutor course', c.subject_id && (subj(c.subject_id) || {}).name, c.grade].filter(Boolean).join(' · '))}${c.published ? '' : ' · <b>Draft</b>'}</p><h1>${E(c.title)}</h1>
          <p class="lhmeta">${ico('user')} <a href="#tutor/${E(c.tutor_username)}">${E(c.tutor_name)}</a>${c.meets ? ` <span>${ico('clock')} ${E(c.meets)}</span>` : ''} </p><p class="trustrow">${STEM.trust ? STEM.trust('checked', 'online', 'place') : ''}</p></div></div>
        <div class="row tuacts">${button}${c.published && c.open ? '<button class="btn ghost sharepage" type="button">Share</button>' : ''}</div></div></div>
      <div class="band lhbody" style="--c:${E(hue(c))}"><div class="wrap"><div class="lhgrid"><div class="lhcol">
          ${fees.length ? STEM.pay.html(c, fees) : ''}
          ${kidRows.length ? `<section class="lhcard"><h3>${ico('users')} My children in this course</h3><ul class="tukids">${kidRows.map(([k, st]) => `<li data-u="${E(k.id)}"><b>${E(k.full_name)}</b> ${D.chip(KID[st][0], KID[st][1])}${['active', 'requested', 'invited'].includes(st) ? '<button class="btn ghost sm tustop">End the place</button>' : ''}</li>`).join('')}</ul></section>` : ''}
          ${c.description ? `<section class="lhcard"><h3>About this course</h3>${ui.richText(c.description)}</section>` : ''}
          <section class="lhcard"><h3>${ico('list')} What you will study</h3>${weeks.length ? weeks.map(([w, ls]) => `<div class="tuweek"><h4>${E(w.title)}</h4>${w.summary ? `<p class="muted">${E(w.summary)}</p>` : ''}<ol>${ls.map(l => `<li>${E(l.title)} <small class="muted">${l.minutes || 45} min</small></li>`).join('')}</ol></div>`).join('') : '<p class="muted">The tutor has not added lectures yet.</p>'}</section>
        </div><aside class="lhcol"><section class="lhcard lhinfo"><h3>Course information</h3><dl><dt>Tutor</dt><dd><a href="#tutor/${E(c.tutor_username)}">${E(c.tutor_name)}</a></dd><dt>Lectures</dt><dd>${+c.lectures}</dd><dt>Weeks</dt><dd>${+c.weeks || 1}</dd><dt>Students</dt><dd>${+c.students}</dd><dt>How</dt><dd>Online</dd>${c.price && STEM.pay ? `<dt>Fee</dt><dd>${STEM.pay.money(c.price)}</dd>` : ''}</dl></section>
          ${STEM.SYLLABUS_FIELDS.filter(([k]) => syl[k]).map(([k, t]) => `<section class="lhcard"><h3>${E(t)}</h3>${ui.richText(syl[k])}</section>`).join('')}
          <p class="muted small"><button class="linkbtn turep">Report this course</button></p></aside></div></div></div>`;
    const on = (s, f) => { const b = el.querySelector(s); if (b) b.onclick = f; };
    on('.tuacts .sharepage', () => ui.share('tutor-course/' + c.id, c.title, c.tutor_name));
    if (fees.length) STEM.pay.wire(el, c, u, fees);
    const pb = el.querySelector('[data-pay]'); if (pb) pb.onclick = e => { e.preventDefault(); const t = el.querySelector('.paycard'); if (t) t.scrollIntoView({ behavior: 'smooth', block: 'center' }); };
    el.querySelectorAll('[data-next]').forEach(a => a.onclick = () => { try { sessionStorage.setItem('dscNext', a.dataset.next); } catch (e) {} });
    on('.tujoin', e => askDialog(c, { invited: !!e.currentTarget.dataset.inv })); on('.tukid', () => askDialog(c, { kids: free }));
    on('.tuno', () => act(() => store().setCoursePlace(id, u.id, 'declined'), 'The tutor has been told')); on('.tuleave', () => act(() => store().setCoursePlace(id, u.id, 'left'), 'Your request was taken back'));
    el.querySelectorAll('.tukids li').forEach(li => { const b = li.querySelector('.tustop'); if (b) b.onclick = () => stopDialog(c, li.dataset.u, 'stopped', 'End this place? Your child can no longer open the course, and only a parent can ask again.', 'End the place', 'The place was ended'); });
    on('.turep', () => STEM.reportDialog ? STEM.reportDialog({ target_type: 'tutor_profile', target_id: c.tutor_id, target_label: 'Course: ' + c.title, target_link: '#tutor-course/' + c.id }) : ui.toast('Write to the Supademy team about this course.'));
  }
});

/* ---------- Tutors: my courses, and the people of one course ---------- */
const coursesHome = async el => {
  el.innerHTML = D.head('My courses') + ui.loading;
  const [all, t] = await Promise.all([safe(() => store().myTutorCourses(), []), safe(() => store().myTutorProfile(), null)]), st = t ? t.status : 'draft';
  el.innerHTML = D.head('My courses', 'Online courses with weekly lectures. You decide who gets a place.', st === 'suspended' ? '' : `<a class="btn ghost sm" href="#my/tutors/studio">${ico('video')} Studio</a><a class="btn ghost sm" href="#course-edit-new">${ico('edit')} Write a course</a><a class="btn ghost sm" href="#ai-course">${ico('book')} Draft a course with AI</a><a class="btn y sm" href="#my/tutors/make">${ico('plus')} Course from videos</a>`) +
    (st === 'suspended' ? `<div class="badbox">${ico('clock')} Your tutor profile is paused, so your courses are closed. The Supademy team wrote to you in My tutoring.</div>` : st !== 'approved' ? `<p class="note">${ico('clock')} You can build courses now and save them as drafts. You can publish them once the Supademy team lists your profile. <a href="#my/tutors">See the steps</a></p>` : '') +
    (all.length ? `<div class="tugrid">${all.map(c => card(c, '#course-' + c.id, `<div class="row tufoot">${c.waiting ? `<a class="btn y sm" href="#my/tutors/courses/${E(c.id)}">${n(c.waiting, 'request')} to answer</a>` : ''}${c.to_confirm ? `<a class="btn y sm" href="#my/tutors/courses/${E(c.id)}">${n(c.to_confirm, 'payment')} to confirm</a>` : ''}<a class="btn ghost sm" href="#my/tutors/courses/${E(c.id)}">${ico('users')} ${n(c.students, 'student')}</a><a class="btn ghost sm" href="#my/tutors/make/${E(c.id)}">${ico('plus')} Lessons</a><a class="btn ghost sm" href="#course-edit-${E(c.id)}">${ico('edit')} Edit</a></div>`)).join('')}</div>`
      : st === 'suspended' ? '' : D.empty('No courses yet. Have videos on YouTube or on this computer? They can be a course in a few minutes.', '<a class="btn y sm" href="#my/tutors/make">Make my first course</a>'));
};
const courseHome = async (el, id) => {
  el.innerHTML = D.head('Students') + ui.loading;
  const [all, people, reqs, pays, provs] = await Promise.all([safe(() => store().myTutorCourses(), []), safe(() => store().tutorCoursePeople(id), []), safe(() => store().incomingTutorRequests(), []), safe(() => store().coursePayments(id), null), safe(() => store().paymentProviders(), ['manual'])]), c = all.find(x => x.id === id);
  if (!c) { el.innerHTML = D.head('Course not found') + D.empty('', '<a class="btn" href="#my/tutors/courses">My courses</a>'); return; }
  const by = s => people.filter(p => s.includes(p.status)), waiting = by(['requested']), active = by(['active']), invited = by(['invited']), past = by(['declined', 'left', 'removed', 'stopped']);
  // people whose request for sessions was accepted, once each, without a place, invitation or request in this course
  const seen = new Set(), can = reqs.filter(r => ['accepted', 'completed'].includes(r.status) && r.requester && !seen.has(r.requester_id) && seen.add(r.requester_id) && !people.some(p => p.user_id === r.requester_id && ['active', 'invited', 'requested', 'stopped'].includes(p.status)));
  const person = (p, btns) => `<li data-u="${E(p.user_id)}"><span><b>${E(p.name)}</b> <small class="muted">${E(p.grade || '')}</small>${p.note ? `<br><q>${E(p.note)}</q>` : ''}</span><span class="row tight">${btns(p)}</span></li>`;
  const people2 = (rows, btns, none) => rows.length ? `<ul class="tupeople">${rows.map(p => person(p, btns)).join('')}</ul>` : D.empty(none);
  el.innerHTML = D.head(E(c.title), `${c.published ? (c.open ? 'Published: families can find it.' : 'Closed until the Supademy team lists your profile.') : 'Draft: only you can see it.'}`, `<a class="btn ghost sm" href="#my/tutors/courses">My courses</a><a class="btn ghost sm" href="#course-report-${E(id)}">${ico('chart')} Progress</a><a class="btn sm" href="#course-${E(id)}">Open the course</a>`) +
    `<div class="dgrid2">${D.panel('Waiting for your answer', people2(waiting, () => '<button class="btn y sm tuok">Give a place</button><button class="btn ghost sm tudec">No</button>', 'Nobody is waiting.'))}
      ${D.panel(`Students (${active.length})`, people2(active, p => `${p.fee_met === false ? `${D.chip('Fee unpaid', 'amber')}<button class="btn ghost sm tuwaive">Waive the fee</button>` : ''}<small>${+p.done} of ${n(c.lectures, 'lecture')}</small><button class="btn ghost sm turm">End the place</button>`, c.published ? 'No students yet. Families find your course on your page and in Find a tutor.' : 'Publish the course so families can ask for a place.'))}
      ${D.panel('Invite', `<p class="muted">You can invite people whose request for sessions you accepted. They choose whether to join.</p>${can.length ? `<ul class="tupeople">${can.map(r => `<li data-r="${E(r.id)}"><span><b>${E(r.requester.name)}</b> <small class="muted">${r.requester.role === 'parent' ? 'parent' : 'student'} · ${E(r.subject)}</small></span><button class="btn ghost sm tuinv"${c.open ? '' : ' disabled'}>${r.requester.role === 'parent' ? 'Tell them' : 'Invite'}</button></li>`).join('')}</ul>` : D.empty('Nobody to invite now.')}
        ${invited.length ? `<h4>Invited</h4><ul class="tupeople">${invited.map(p => person(p, () => '<button class="btn ghost sm tudec">Take back</button>')).join('')}</ul>` : ''}`)}
      ${STEM.pay && store().coursePayments ? D.panel('Fee and payments', STEM.pay.tutorHtml(c, pays, (provs || []).includes('chapa'))) : ''}
      ${past.length ? D.panel('Before', `<ul class="tupeople">${past.map(p => person(p, x => D.chip({ declined: 'No place', left: 'Left', removed: 'Ended by you', stopped: 'Ended by a parent' }[x.status]))).join('')}</ul>`) : ''}</div>`;
  if (STEM.pay) STEM.pay.tutorWire(el, c);
  el.querySelectorAll('.tupeople:not(.payrows) li').forEach(li => { const b = s => li.querySelector(s), uId = li.dataset.u;
    if (b('.tuok')) b('.tuok').onclick = () => act(() => store().setCoursePlace(id, uId, 'active'), 'The student can now open the course');
    if (b('.tudec')) b('.tudec').onclick = () => act(() => store().setCoursePlace(id, uId, 'declined'), 'Done');
    if (b('.turm')) b('.turm').onclick = () => stopDialog(c, uId, 'removed', 'End this student\'s place? They can no longer open the course. Their work stays with you.', 'End the place', 'The place was ended');
    if (b('.tuinv')) b('.tuinv').onclick = () => act(() => store().inviteTutorCourse(id, li.dataset.r), 'Invitation sent'); });
};
add('courses', async (el, u, rest = []) => { if (role() !== 'tutor') { location.replace('#my/tutors'); return; } return rest[0] ? courseHome(el, rest[0]) : coursesHome(el); });

add('make', async (el, u, rest = []) => { if (role() !== 'tutor') { location.replace('#my/tutors'); return; } el.innerHTML = D.head('Make a course from videos') + ui.loading; if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/maker-words.js').catch(() => {}); await STEM.loadScript('assets/js/space/course-maker.js'); return STEM.courseMaker(el, rest[0]); });

/* ---------- Families: places in tutor courses ---------- */
add('places', async (el, u) => {
  if (!['student', 'parent'].includes(u.role)) { location.replace('#my/tutors'); return; }
  el.innerHTML = D.head('Tutor courses') + ui.loading;
  const parent = u.role === 'parent', places = await safe(() => store().myCoursePlaces(), []), now = places.filter(p => ['active', 'requested', 'invited'].includes(p.status)), past = places.filter(p => !now.includes(p)), L = parent ? KID : PLACE;
  const foot = p => `<p class="tuby">${ico('user')} <a href="#tutor/${E(p.tutor_username)}">${E(p.tutor_name)}</a></p><div class="row tufoot" data-c="${E(p.id)}" data-u="${E(p.user_id)}">${parent ? `<b>${E(p.student)}</b>` : ''}${p.published && !p.open ? D.chip('Closed for now', '') : D.chip(L[p.status][0], L[p.status][1])}
    ${p.status === 'active' ? `<small>${+p.done} of ${n(p.lectures, 'lecture')}</small>` : ''}${p.status === 'active' && p.price && p.fee_met === false ? `${D.chip('Fee unpaid', 'amber')}<a class="btn y sm" href="#tutor-course/${E(p.id)}">${parent ? 'See the fee' : 'Pay to open'}</a>` : !parent && p.status === 'active' && p.open ? `<a class="btn y sm" href="#course-${E(p.id)}">Open</a>` : ''}${!parent && p.status === 'invited' && p.open ? `<a class="btn y sm" href="#tutor-course/${E(p.id)}">Answer</a>` : ''}
    ${now.includes(p) ? `<button class="btn ghost sm tuend">${parent ? 'End the place' : p.status === 'active' ? 'Leave' : p.status === 'invited' ? 'No, thank you' : 'Take back'}</button>` : ''}</div>`;
  const cards = rows => `<div class="tugrid">${rows.map(p => card(p, !parent && p.status === 'active' && p.open && !(p.price && p.fee_met === false) ? '#course-' + p.id : '#tutor-course/' + p.id, foot(p))).join('')}</div>`;
  el.innerHTML = D.head('Tutor courses', parent ? 'Courses your linked children follow with a tutor. You can end a place at any time.' : 'Online courses you follow with a checked tutor.', `<a class="btn ghost sm" href="#my/tutors">${ico('search')} Find a tutor</a>`) +
    (now.length ? cards(now) : D.empty(parent ? 'Your children have no places in tutor courses.' : 'You have no places yet. Choose a course below and ask for one.')) + '<div class="tuopen"></div>' + (past.length ? `<details class="tupast"><summary>Before (${past.length})</summary>${cards(past)}</details>` : '');
  list(el.querySelector('.tuopen'), { title: '<h3 class="sec">Open courses</h3>' });
  el.querySelectorAll('.tuend').forEach(b => b.onclick = () => { const d = b.closest('[data-c]').dataset, p = places.find(x => x.id === d.c && x.user_id === d.u);
    const st = parent ? 'stopped' : p.status === 'invited' ? 'declined' : 'left';
    stopDialog(p, p.user_id, st, parent ? 'End this place? Your child can no longer open the course, and only a parent can ask again.' : p.status === 'active' ? 'Leave this course? You can ask for a place again later.' : 'Are you sure?', parent ? 'End the place' : p.status === 'active' ? 'Leave' : 'Yes', 'Done'); });
});
})();
