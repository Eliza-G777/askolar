/* Supademy 2.0b: a home page for each role, and the Journey.
   - Every home: shortcuts each person chooses (home-quick.js).
   - Student home: a hero that says where to pick up, one panel with three tabs (to do, continue, compete), and progress with
     the week's steps: a tap on a day lists them.
   - Teacher home: today's work (marking, attendance), classes, students who need help, and what is coming.
   - Journey (My Space): one timeline of what a student opened, finished, made, handed in and won, from what Supademy already records.
   Every number here comes from the person's own data; nothing is an example. */
(() => {
const ui = STEM.ui, { E, subj } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const me = () => STEM.state.user;
const P = STEM.appPages = STEM.appPages || {};
// Trust badges, one set for the whole site (they say who may see a thing; never personal data)
const TRUST = { demo: ['flask', 'Demo', 'Example data, not a real school'], school: ['school', 'School only', 'Only people of this school can see this'], public: ['globe', 'Public', 'Anyone can see this'],
  checked: ['check', 'Checked tutor', 'The Supademy team checked this tutor\'s ID and a reference'], online: ['globe', 'Online', 'Taught online'], place: ['key', 'Place needed', 'Only students with a place can open the lectures'] };
STEM.trust = (...kinds) => kinds.filter(k => TRUST[k]).map(k => `<span class="trustb ${k}" title="${E(TRUST[k][2])}">${ico(TRUST[k][0])} ${TRUST[k][1]}</span>`).join('');
const first = u => E(((u.full_name || u.username || '').split(' ')[0]) || '');
const hello = () => { const h = new Date().getHours(); return h < 12 ? 'Good morning' : h < 18 ? 'Good afternoon' : 'Good evening'; };
const pct = (a, b) => b ? Math.round(100 * a / b) : 0;
const day = iso => { const d = new Date(iso); return isNaN(d) ? null : d; };
const ago = iso => D.ago ? D.ago(iso) : ui.fmtDate(iso);
const due = d => { if (!d) return ['No due date', '']; const n = Math.round((Date.parse(d) - Date.now()) / 864e5); return n < 0 ? [`Overdue ${-n} d`, 'red'] : n === 0 ? ['Due today', 'amber'] : n === 1 ? ['Due tomorrow', 'amber'] : [`Due in ${n} days`, '']; };
const ring = (p, label, size = 96, color = 'var(--pc,#3f51a0)') => `<span class="hring" style="--p:${p};--rc:${color};width:${size}px;height:${size}px"><b>${label}</b></span>`;

/* ---------- Everything a learner has done, as dated events (the Journey) ---------- */
STEM.journeyData = async () => {
  const [prog, certs, projects, subs, attempts, comps] = await Promise.all([safe(() => store().myProgress(), []), safe(() => store().myCertificates(), []),
    safe(() => store().listProjects(), []), safe(() => store().mySubmissions(), []), safe(() => store().myAttempts(), []),
    store().listCompetitions ? safe(() => store().listCompetitions(), []) : []]);
  const labs = STEM.state.labs, lab = id => labs.find(l => l.id === id);
  const ev = [];
  prog.forEach(p => { const l = lab(p.lab_id); if (!l) return; const s = subj(l.subject_id);
    ev.push({ at: p.first_at || p.last_at, kind: 'lab', icon: 'flask', color: s.color, title: `Opened ${l.title}`, sub: s.name, href: '#' + l.id });
    if (p.completed) ev.push({ at: p.last_at, kind: 'done', icon: 'check', color: '#16a34a', title: `Finished ${l.title}`, sub: s.name, href: '#' + l.id, big: true }); });
  certs.forEach(c => ev.push({ at: c.issued_at, kind: 'cert', icon: 'award', color: '#3f51a0', title: `Certificate: ${ui.levelName(c.subject_id, c.level)} · ${c.title || subj(c.subject_id).name}`, sub: 'Code ' + c.code, href: '#certificates', big: true }));
  projects.forEach(p => ev.push({ at: p.created_at || p.updated_at, kind: 'project', icon: 'cube', color: '#c2701b', title: `Made ${p.title || 'a project'}`, sub: p.is_public ? 'Published' : 'Draft', href: '#project-' + p.id }));
  subs.forEach(s => ev.push({ at: s.submitted_at, kind: 'work', icon: 'file', color: '#3f51a0', title: s.grade != null ? 'Work marked' : 'Handed in work', sub: s.grade != null ? `Grade ${s.grade}` : 'Waiting for the teacher', href: '#assignment-' + s.assignment_id }));
  attempts.forEach(a => ev.push({ at: a.submitted_at || a.created_at, kind: 'exam', icon: 'edit', color: '#3f4e66', title: `Exam: ${Math.round(+a.percent || pct(a.score, a.max_score))}%`, sub: a.passed ? 'Passed' : 'Keep practising', href: '#exams', big: !!a.passed }));
  comps.filter(c => c.mine).forEach(c => ev.push({ at: c.starts_at, kind: 'comp', icon: 'trophy', color: '#b5452f', title: `Competed: ${c.title}`, sub: c.mine === 'joined' ? 'Joined' : 'Handed in', href: '#competition/' + c.id, big: c.mine !== 'joined' }));
  return { ev: ev.filter(e => day(e.at)).sort((a, b) => day(a.at) - day(b.at)), prog, certs, projects, subs, attempts, comps, labs };
};

/* ---------- A curved timeline (the last weeks, events as stops) ---------- */
const timeline = (ev, maxWeeks = 10) => {
  // the line covers the time since the first step (at least three weeks, at most ten), so the stops spread out
  const firstAt = ev.length ? +day(ev[0].at) : Date.now(), weeks = Math.max(3, Math.min(maxWeeks, Math.ceil((Date.now() - firstAt) / (7 * 864e5)) + 1));
  const W = 1000, H = 190, end = Date.now() + 864e5 * weeks * 0.06, start = Date.now() - weeks * 7 * 864e5;
  const pts = ev.filter(e => day(e.at) >= start);
  const x = t => 30 + (W - 60) * (t - start) / (end - start);
  // a gentle wave; stops sit on it, so the path reads as one journey
  const y = px => 105 - 38 * Math.sin(px / 140) - 14 * Math.sin(px / 53);
  let d = ''; for (let px = 30; px <= W - 30; px += 10) d += (d ? ' L' : 'M') + px + ' ' + y(px).toFixed(1);
  const nowX = x(Date.now());
  const dots = pts.map(e => { const px = x(+day(e.at)); return `<a href="${E(e.href)}" class="tdot${e.big ? ' big' : ''}" style="--c:${e.color}" transform="translate(${px.toFixed(1)} ${y(px).toFixed(1)})"><title>${E(e.title)} · ${E(ui.fmtDate(e.at))}</title><circle r="${e.big ? 9 : 6}"/></a>`; }).join('');
  const months = []; for (let t = start; t <= Date.now(); t += 7 * 864e5 * (weeks > 5 ? 2 : 1)) months.push(`<text x="${x(t).toFixed(1)}" y="180" class="tlab">${new Date(t).toLocaleDateString(STEM.fmt.loc(), { day: 'numeric', month: 'short' })}</text>`);
  return `<svg class="jline" viewBox="0 0 ${W} ${H}" role="img" aria-label="Your learning over the last ${weeks} weeks: ${pts.length} steps">
    <defs><linearGradient id="jg" x1="0" x2="1"><stop offset="0" stop-color="#a9bfe8"/><stop offset="1" stop-color="#1b2c66"/></linearGradient></defs>
    <path d="${d}" class="jpath"/>${months.join('')}${dots}
    <g transform="translate(${nowX.toFixed(1)} ${y(nowX).toFixed(1)})" class="jnow"><circle r="12"/><text y="-20" text-anchor="middle">Today</text></g></svg>`;
};

// the shortcuts a person chose (home-quick.js, loaded when a home opens)
const quick = (el, notes) => { const box = el.querySelector('.hqslot'); if (box) STEM.loadScript('assets/js/space/home-quick.js').then(() => STEM.homeQuick(box, notes)).catch(() => box.remove()); };

/* ---------- Student home ---------- */
const studentHome = async (el, u) => {
  el.innerHTML = `<div class="uhome">${ui.loading}</div>`;
  const [J, work, nu] = await Promise.all([STEM.journeyData(), STEM.studentWork ? safe(() => STEM.studentWork(), { out: [] }) : { out: [] }, store().nextUp ? safe(() => store().nextUp(4), []) : []]);
  const sc = STEM.state.mySchool, labs = J.labs.filter(l => l.published !== false && !l.open), done = J.prog.filter(p => p.completed && labs.some(l => l.id === p.lab_id)).length;
  const recent = J.prog.filter(p => labs.some(l => l.id === p.lab_id)).sort((a, b) => String(b.last_at).localeCompare(String(a.last_at)));
  const last = recent[0] && labs.find(l => l.id === recent[0].lab_id);
  const todo = (work.out || []).filter(w => !w.done).sort((a, b) => String(a.due || '9999').localeCompare(String(b.due || '9999')));
  const open = J.comps.filter(c => STEM.competitionPhase && STEM.competitionPhase(c) === 'open');
  // this week: things done per day, from the dated events
  const days = [...Array(7)].map((_, i) => { const d = new Date(); d.setHours(0, 0, 0, 0); d.setDate(d.getDate() - 6 + i); return d; });
  const per = days.map(d => J.ev.filter(e => { const t = day(e.at); return t >= d && t < new Date(+d + 864e5); }).length), top = Math.max(1, ...per);
  const hero = last
    ? { kick: 'Pick up where you left off', title: E(last.title), sub: `${E(subj(last.subject_id).name)} · ${recent[0].completed ? 'finished, open it again or try the next one' : 'in progress'}`, href: '#' + last.id, cta: 'Continue' }
    : todo[0] && !nu.length ? { kick: 'Next on your list', title: E(todo[0].title), sub: `${E(todo[0].cls || '')} · ${due(todo[0].due)[0]}`, href: todo[0].href, cta: 'Open it' }
    : { kick: 'Start here', title: 'Do your first experiment', sub: 'Pick a lab in any science. It takes five minutes.', href: '#my/labs/labs', cta: 'Explore labs' };
  const card = p => { const l = labs.find(x => x.id === p.lab_id), s = subj(l.subject_id), q = p.completed ? 100 : Math.min(90, 15 + Math.round((+p.interactions || 0) * 5));
    return `<a class="ccont" href="#${E(l.id)}" style="--pc:${s.color}"><span class="ccvis">${ico('flask')}</span><span class="cctag">${E(s.name)}</span><b>${E(l.title)}</b><span class="pbar"><i style="width:${q}%"></i></span><small>${p.completed ? 'Finished' : 'Opened ' + E(ago(p.last_at))}</small></a>`; };
  const early = new Set(nu.map(n => n.title)), later = todo.filter(w => !early.has(w.title));   // what "Next up" already shows is not said twice
  const row = w => { const [t, tone] = due(w.due); return `<a role="row" href="${E(w.href)}"><span class="htk">${ico(({ exam: 'edit', lab: 'flask', challenge: 'trophy' })[w.kind] || 'file')}</span><span><b>${E(w.title)}</b><small>${E(w.cls || '')}</small></span>${D.chip(t, tone)}<span class="hst">${E(w.text || 'To do')}</span></a>`; };
  const tabs = [['todo', 'To do', todo.length, later.length ? `<div class="htable" role="table">${later.slice(0, 6).map(row).join('')}</div>` : D.empty(todo.length ? 'Everything you have to do is in Next up.' : 'Nothing is due. Well done!', ''), '#my/academy/assignments', 'All my work'],
    ['go', 'Continue', recent.length, recent.length ? `<div class="hconts">${recent.slice(0, 3).map(card).join('')}</div>` : D.empty('Labs you open appear here, with your progress.', '<a class="btn sm" href="#my/labs/labs">Find a lab</a>'), '#my/labs/mylabs', 'All my labs'],
    ['win', 'Compete', open.length, open.length ? `<ul class="hmini">${open.slice(0, 5).map(c => `<li><span class="hmi" style="--pc:${E(c.color)}">${ico('trophy')}</span><span><b>${E(c.title)}</b><small>${E(c.subject || 'Any subject')}</small></span><a class="btn ghost sm" href="#competition/${E(c.id)}">${c.mine ? 'Open' : 'Join'}</a></li>`).join('')}</ul>` : D.empty('No competition is open right now.', ''), '#competitions', 'All competitions']];
  const at = later.length ? 'todo' : recent.length ? 'go' : 'win', steps = n => `${n} step${n === 1 ? '' : 's'}`;
  el.innerHTML = `<div class="uhome"><div class="hmain">
    <section class="hhero"><div><p class="hkick">${E(u.grade ? u.grade + ' · ' : '')}${sc ? E(sc.name) + STEM.demoTag(sc) : 'Your learning space'}</p><h2>${hello()}, ${first(u)}!</h2>
      <div class="hpick"><small>${hero.kick}</small><b>${hero.title}</b><span>${hero.sub}</span></div><a class="btn hbtn" href="${E(hero.href)}">${hero.cta} ${ico('arrow')}</a></div></section>
    <section class="hqslot"></section>
    <section class="hsec hdesk"><div class="htabs" role="tablist" aria-label="Your work">${tabs.map(([k, t, n]) => `<button type="button" role="tab" id="ht-${k}" aria-controls="hp-${k}" aria-selected="${k === at}" data-tab="${k}"><span>${t}</span>${n ? ` <small data-noi18n>${n}</small>` : ''}</button>`).join('')}</div>
      ${tabs.map(([k, , , html, href, all]) => `<div role="tabpanel" id="hp-${k}" aria-labelledby="ht-${k}"${k === at ? '' : ' hidden'}>${html}<a class="hall" href="${href}">${all} ${ico('arrow')}</a></div>`).join('')}</section></div>
    <aside class="hrail"><section class="hcard hmy"><a class="hmyt" href="#my/home/journey">${ring(pct(done, labs.length), pct(done, labs.length) + '%', 76)}<span><b>Your progress</b><small>${done} of ${labs.length} labs finished${J.certs.length ? ` · ${J.certs.length} certificate${J.certs.length === 1 ? '' : 's'}` : ''}</small></span></a>
        <div class="hsh"><h3>This week</h3><small>${steps(per.reduce((a, b) => a + b, 0))}</small></div>
        <div class="hbars" role="group" aria-label="Steps per day this week: ${per.join(', ')}">${per.map((n, i) => `<button type="button" data-day="${i}" aria-pressed="false" aria-label="${E(days[i].toLocaleDateString(STEM.fmt.loc(), { weekday: 'long' }))}: ${n}"><i style="height:${Math.max(6, 100 * n / top)}%" class="${i === 6 ? 'today' : ''}"></i><small>${days[i].toLocaleDateString(STEM.fmt.loc(), { weekday: 'narrow' })}</small></button>`).join('')}</div><div class="hday" aria-live="polite"></div>
        <a class="hall" href="#my/home/journey">See your Journey ${ico('arrow')}</a></section></aside></div>`;
  el.querySelector('.hdesk').onclick = e => { const b = e.target.closest('[data-tab]'); if (!b) return; el.querySelectorAll('.hdesk [data-tab]').forEach(x => x.setAttribute('aria-selected', String(x === b))); el.querySelectorAll('.hdesk [role=tabpanel]').forEach(p => { p.hidden = p.id !== 'hp-' + b.dataset.tab; }); };
  // a tap on a day lists what was done on it
  el.querySelector('.hbars').onclick = e => { const b = e.target.closest('[data-day]'); if (!b) return; const on = b.getAttribute('aria-pressed') !== 'true', d = days[+b.dataset.day], list = J.ev.filter(x => { const t = day(x.at); return t >= d && t < new Date(+d + 864e5); });
    el.querySelectorAll('.hbars button').forEach(x => x.setAttribute('aria-pressed', String(on && x === b)));
    el.querySelector('.hday').innerHTML = !on ? '' : list.length ? list.slice(-5).map(x => `<a href="${E(x.href)}" style="--c:${x.color}">${ico(x.icon)}<span>${E(x.title)}</span></a>`).join('') : '<p class="note">Nothing on this day.</p>'; };
  quick(el, { '#my/academy': `${todo.length} to do`, '#my/labs': `${done}/${labs.length}`, '#competitions': open.length ? `${open.length} open` : '' });
  await STEM.nextUpCard(el, u, nu);   // the list asked for above, so the hero and the card do not say the same thing
  STEM.loadScript('assets/js/space/weekly-goal.js').then(() => { const rail = el.querySelector('.hrail'); if (!rail) return; const h = document.createElement('div'); rail.prepend(h); return STEM.weekGoal.card(h, {}).then(w => { if (!w) h.remove(); }); }).catch(() => {});   // the weekly goal
  STEM.loadScript('assets/js/space/today.js').then(() => { const rail = el.querySelector('.hrail'); if (!rail) return; const h = document.createElement('div'); rail.prepend(h); return STEM.today.card(h).then(t => { if (!t) h.remove(); }); }).catch(() => {});   // Today
};

/* ---------- Teacher home ---------- */
const teacherHome = async (el, u) => {
  el.innerHTML = `<div class="uhome">${ui.loading}</div>`;
  const sc = STEM.state.mySchool;
  const [classes, subs, attempts, events] = await Promise.all([safe(() => store().listClasses(), []), safe(() => store().allSubmissions(), []), safe(() => store().allAttempts(), []),
    sc && store().listEvents ? safe(() => store().listEvents(sc.id, new Date().toISOString().slice(0, 10)), []) : []]);
  const tomark = subs.filter(s => s.grade == null), low = attempts.filter(a => (+a.percent || 0) < 50).sort((a, b) => String(b.submitted_at || b.created_at).localeCompare(String(a.submitted_at || a.created_at)));
  const people = low.length ? await safe(() => store().listProfiles(), []) : [], who = id => (people.find(p => p.id === id) || {}).full_name || 'A student';
  const mine = classes.filter(c => !c.archived), fresh = !mine.length;   // no class yet: what to do first, and no praise for marking nothing
  el.innerHTML = `<div class="uhome"><div class="hmain">
    <section class="hhero teach"><div><p class="hkick">${sc ? E(sc.name) + STEM.demoTag(sc) : 'Your classroom'}</p><h2>${hello()}, ${first(u)}!</h2>
      ${fresh ? `<div class="hpick"><small>Start here</small><b>Create your first class</b><span>It takes a minute. Your students join with its code.</span></div><div class="row"><a class="btn hbtn" href="#classes">New class ${ico('arrow')}</a></div></div></section>` : `<div class="hpick"><small>Today</small><b>${tomark.length ? `${tomark.length} piece${tomark.length === 1 ? '' : 's'} of work to mark` : 'All work is marked'}</b><span>${mine.length} class${mine.length === 1 ? '' : 'es'}${events.length ? ` · next: ${E(events[0].title)}` : ''}</span></div>
      <div class="row">${tomark.length ? `<a class="btn hbtn" href="#my/academy/marking">Mark work ${ico('arrow')}</a>` : ''}${sc ? `<a class="btn hbtn2" href="#my/academy/attendance">Take attendance</a>` : `<a class="btn hbtn2" href="#learn">Build an activity</a>`}</div></div></section>`}
    <section class="hqslot"></section>
    ${fresh ? `<section class="hsec"><div class="hsh"><h3>Getting started</h3></div><ol class="tstepper">${[['Create a class', '#classes', 'You get a code to share.'], ['Share the code with your students', '', 'They join with it, or you import a list.'], ['Give the first work', '#learn', 'A lab, a lesson, a quiz or an exam.']]
      .map(([t, h, s], i) => `<li class="${i ? '' : 'now'}"><span>${i + 1}</span><div>${h ? `<a href="${h}"><b>${t}</b></a>` : `<b>${t}</b>`}<small>${s}</small></div></li>`).join('')}</ol></section>` : `<section class="hsec"><div class="hsh"><h3>Your classes</h3><a href="#classes">All →</a></div>
      <div class="hconts">${mine.slice(0, 3).map((c, i) => `<a class="ccont" href="#class-${E(c.id)}" style="--pc:${['#3f51a0', '#3f4e66', '#c2701b'][i % 3]}"><span class="ccvis">${ico('users')}<i></i><i></i></span><span class="cctag">${E(c.subject || 'Class')}</span><b>${E(c.name)}</b><small>Code ${E(c.code || '')}</small></a>`).join('')}</div></section>`}
    <div class="ewslot"></div>
    ${fresh ? '' : `<section class="hsec"><div class="hsh"><h3>Students who may need help</h3><a href="#my/academy/reports">Reports →</a></div>
      ${low.length ? `<div class="htable">${low.slice(0, 5).map(a => `<a href="#results-${E(a.exam_id)}"><span class="htk">${ico('user')}</span><span><b>${E(who(a.user_id))}</b><small>Exam score</small></span>${D.chip(Math.round(+a.percent || 0) + '%', 'red')}<span class="hst">${E(ago(a.submitted_at || a.created_at))}</span></a>`).join('')}</div>` : D.empty('No low exam scores. Everyone is on track.', '')}</section>`}</div>
    <aside class="hrail">
      <section class="hcard"><div class="hsh"><h3>Coming up</h3>${sc ? '<a href="#my/school/calendar">Calendar →</a>' : ''}</div>
        ${events.length ? `<ul class="hmini">${events.slice(0, 4).map(e => `<li><span class="hmi" style="--pc:#0f766e">${ico('calendar')}</span><span><b>${E(e.title)}</b><small>${E(ui.fmtDate(e.starts_on))}</small></span></li>`).join('')}</ul>` : '<p class="note">Nothing on the calendar.</p>'}</section>
    </aside></div>`;
  quick(el, { '#classes': `${mine.length} active`, '#my/academy/marking': tomark.length ? `${tomark.length} waiting` : '' });
};

// The one next thing, at the top of the home of roles that had only menus (parents, tutors, the Supademy team)
const nextAction = async (el, u) => {
  if (!['parent', 'tutor', 'admin'].includes(u.role)) return;
  let a;
  if (u.role === 'tutor') { const [reqs, t, mine] = await Promise.all([safe(() => store().incomingTutorRequests(), []), safe(() => store().myTutorProfile(), null), safe(() => store().myTutorCourses(), [])]), w = reqs.filter(r => r.status === 'requested').length, pay = mine.reduce((s, c) => s + (+c.to_confirm || 0), 0), ask = mine.reduce((s, c) => s + (+c.waiting || 0), 0), draft = mine.find(c => !c.published);
    a = w ? [`${w} request${w === 1 ? '' : 's'} to answer`, 'Families are waiting for your reply.', '#my/tutors/requests', 'Answer them']
      : pay ? [`${pay} payment${pay === 1 ? '' : 's'} to confirm`, 'Families say they paid you. Confirm when it arrives, and the course opens.', '#my/tutors/courses', 'My courses']
      : ask ? [`${ask} place${ask === 1 ? '' : 's'} to give`, 'Someone asked to join your course. Say yes or no.', '#my/tutors/courses', 'My courses']
      : !t || t.status !== 'approved' ? ['Get listed', 'Finish your profile so the Supademy team can check it.', '#my/tutors/profile', 'Open my profile']
      : !mine.length ? ['Sell a course', 'Make it from your videos, set your price, and let students join at any time.', '#my/tutors/make', 'Make a course']
      : draft ? ['Finish your course', 'Families cannot see it until you publish it.', '#course-edit-' + draft.id, 'Open the course']
      : ['Tell families about your page', 'Send its link to parents and school groups you know.', '#tutor/' + u.username, 'My public page']; }
  else if (u.role === 'parent') { const f = await safe(() => store().myFamily(), { children: [] }), kids = (f && f.children) || [];
    a = kids.length ? ['See how your children are doing', `${kids.length} linked child${kids.length === 1 ? '' : 'ren'}`, '#my/family', 'My children'] : ['Link your child', 'Use the family code your child makes in My family.', '#my/family/link', 'Link a child']; }
  else { const st = await safe(() => store().platformStats(), {}), w = +st.tutors_waiting || 0, rep = +st.reports_open || 0, sc = +st.school_requests || 0, acc = +st.pending || 0;   // the same numbers as "Needs attention" in Administration
    a = rep ? [`${rep} open report${rep === 1 ? '' : 's'}`, 'Someone reported a post or a person. Look at it first.', '#my/admin/reports', 'Open the reports']
      : w ? [`${w} tutor profile${w === 1 ? '' : 's'} to check`, 'Check the ID and a reference, then list them.', '#my/admin/tutors', 'Check them']
      : sc ? [`${sc} school${sc === 1 ? '' : 's'} asked to join`, 'Contact the school, then create it.', '#my/admin/schools', 'See the schools']
      : acc ? [`${acc} account${acc === 1 ? '' : 's'} waiting for approval`, 'Check who they are, then approve them.', '#my/admin/users', 'Open the accounts']
      : ['Everything is checked', 'Nothing is waiting for the Supademy team.', '#my/admin', 'Open administration']; }
  const box = document.createElement('section'); box.className = 'nexta'; box.innerHTML = `<div><small>Next</small><b>${E(a[0])}</b><span>${E(a[1])}</span></div><a class="btn y" href="${E(a[2])}">${E(a[3])} ${ico('arrow')}</a>`;
  el.prepend(box); const note = a[2] === '#my/admin/users' && el.querySelector('.approvenote'); if (note) note.remove();   // the line on the page below says the same
};

STEM.nextAction = nextAction;

/* ---------- Next up: the same few lines the phone app's Home shows, from the one list the database keeps (next_up) ---------- */
// The database gives a kind and plain values; the sentence is written here. Each piece of text is its own element, so the site's own translator
// (which looks up whole text pieces) can put it in Amharic or Afaan Oromoo; a number or a name sits in a piece of its own.
const nuWhen = (it, now = new Date()) => {   // [text to translate, a date to show as is, is it late]
  if (!it.due) return null;
  const d = new Date(it.due); if (isNaN(d)) return null;
  const a = new Date(now.getFullYear(), now.getMonth(), now.getDate()), b = new Date(d.getFullYear(), d.getMonth(), d.getDate()), n = Math.round((b - a) / 864e5);
  if (it.kind === 'handin' && n < 0) return ['Overdue', '', true];
  if (n === 0) return ['Today', '', false];
  if (n === 1) return ['Tomorrow', '', false];
  return [it.kind === 'handin' ? 'Due' : '', ui.fmtDate(it.due), false];
};
const nuSub = it => {
  const w = nuWhen(it), parts = [];
  if (it.detail) parts.push(`<span>${E(it.detail)}</span>`);
  if (w) parts.push((w[0] ? `<span>${w[0]}</span>` : '') + (w[0] && w[1] ? ' ' : '') + (w[1] ? `<span>${E(w[1])}</span>` : ''));
  return { html: parts.join(' · '), late: !!(w && w[2]), today: !!(w && w[0] === 'Today') };
};
const nuText = it => {
  if (it.kind === 'handin' || it.kind === 'lecture') { const s = nuSub(it); return { icon: it.kind === 'handin' ? 'file' : 'book', title: `<span>${E(it.title)}</span>`, sub: s.html, late: s.late, today: s.today }; }
  if (it.kind === 'mark') return { icon: 'check', title: it.n === 1 ? '<span>1 hand-in to mark</span>' : `<span>${+it.n || 0}</span> <span>hand-ins to mark</span>`, sub: '<span>From the courses you teach</span>' };
  if (it.kind === 'request') return { icon: 'inbox', title: it.n === 1 ? '<span>1 new request</span>' : `<span>${+it.n || 0}</span> <span>new requests</span>`, sub: '' };
  if (it.kind === 'approve') return { icon: 'inbox', title: it.n === 1 ? '<span>1 request to approve</span>' : `<span>${+it.n || 0}</span> <span>requests to approve</span>`, sub: '' };
  if (it.kind === 'absent') return { icon: 'calendar', title: (it.title ? `<span>${E(it.title)}</span>` : '<span>Your child</span>') + ' <span>absent today</span>', sub: '' };
  return { icon: 'arrow', title: `<span>${E(it.title || '')}</span>`, sub: it.detail ? `<span>${E(it.detail)}</span>` : '' };
};
STEM.nextUpHtml = items => {
  const rows = (items || []).filter(it => it && it.kind).map(it => { const x = nuText(it), ok = STEM.APP_LINK.test(String(it.link || '')), tag = ok ? 'a' : 'div';
    const when = x.late || it.kind === 'absent' ? ' late' : x.today || ['mark', 'request', 'approve'].includes(it.kind) ? ' today' : '';
    return `<${tag} class="nuw${when}"${ok ? ` href="${E(it.link)}"` : ''}><span class="nui">${ico(x.icon)}</span><span class="nut"><b>${x.title}</b>${x.sub ? `<small>${x.sub}</small>` : ''}</span>${ok ? ico('arrow', 'nua') : ''}</${tag}>`; });
  return rows.length ? `<h3 id="nuh"><span>Next up</span>${STEM.store.mode === 'demo' ? ' <span class="nuS">Sample</span>' : ''}</h3><div class="nul">${rows.join('')}</div>` : '';
};
STEM.nextUpCard = async (el, u, preloaded) => {   // preloaded: a home that already asked for the list (so it is asked once)
  if (!u || !store().nextUp) return false;
  const all = preloaded || await safe(() => store().nextUp(u.role === 'student' ? 4 : 3), []);
  const items = el.querySelector('.hhero.teach') ? all.filter(it => it.kind !== 'mark') : all, html = STEM.nextUpHtml(items);   // a teacher's first lines already say how much there is to mark
  el.querySelectorAll(':scope > section.nextup, .hmain > section.nextup').forEach(x => x.remove());
  if (!html) return false;
  const box = document.createElement('section'); box.className = 'nextup'; box.setAttribute('aria-labelledby', 'nuh'); box.innerHTML = html;
  const host = el.querySelector('.hmain'); (host || el).prepend(box); return true;
};
// Where a role had only the older one-line "Next" box (tutors, parents, the Supademy team), the list comes first and the old box stays as the fallback
STEM.nextAction = async (el, u) => { if (!(await STEM.nextUpCard(el, u))) await nextAction(el, u); };


// homes made elsewhere (the Supademy team, tutors, parents): the shortcuts come right after the one next thing
const homeShortcuts = STEM.homeShortcuts = (el, notes) => { if (!me() || el.querySelector('.hqslot')) return; const box = document.createElement('section'); box.className = 'hqslot'; const n = [...el.querySelectorAll(':scope > .nexta, :scope > .nextup')].pop(); if (n) n.after(box); else el.prepend(box); quick(el, notes); };

// #dashboard is each role's home
const old = STEM.pages.findIndex(p => p.name === 'dashboard'); const prev = old >= 0 ? STEM.pages[old] : null;
if (old >= 0) STEM.pages.splice(old, 1);
STEM.pages.push({ name: 'dashboard', match: r => r === 'dashboard' ? {} : null, roles: ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'], title: () => 'Home',
  async render(el, params) { const u = me(); el.classList.add('dash');
    if (u.role === 'pending' && u.via) { location.replace('#welcome'); return; }
    const live = () => STEM.classroom && STEM.classroom.strip(el);       // a class that is live now comes first
    // the lessons of today, under what comes next; a school without a timetable shows nothing
    const lessons = () => { if (!STEM.state.mySchool || !STEM.schoolWeek) return; const box = document.createElement('div'), n = el.querySelector('section.nextup'), host = el.querySelector('.hmain') || el; box.className = 'ttslot'; if (n) n.after(box); else host.prepend(box); STEM.schoolWeek.today(box); };
    if (u.role === 'student') { await studentHome(el, u); lessons(); return live(); }
    if (u.role === 'teacher' || u.role === 'educator') { await teacherHome(el, u); const ew = el.querySelector('.ewslot'); if (ew) STEM.loadScript('assets/js/space/early-warnings.js').then(() => STEM.earlyWarnings(ew)).catch(() => {}); await STEM.nextUpCard(el, u); if (u.role === 'teacher') lessons(); return live(); }
    if (prev) await prev.render(el, params);
    await STEM.nextAction(el, u);
    homeShortcuts(el);
    return live(); } });

/* ---------- My Space → Journey ---------- */
P.home = P.home || {};
P.home.journey = async (el, u) => {
  el.innerHTML = D.head('My Journey', 'Everything you opened, finished, made and won, on one line.') + ui.loading;
  const [J, work] = await Promise.all([STEM.journeyData(), STEM.studentWork ? safe(() => STEM.studentWork(), { out: [] }) : { out: [] }]);
  const todo = (work.out || []).filter(w => !w.done && w.due).sort((a, b) => String(a.due).localeCompare(String(b.due))), next = todo[0];
  const subs = STEM.state.subjects.filter(s => s.published !== false), labs = J.labs.filter(l => l.published !== false && !l.open);
  const bySub = subs.map(s => { const ls = labs.filter(l => l.subject_id === s.id), d = ls.filter(l => J.prog.some(p => p.lab_id === l.id && p.completed)).length; return { s, n: ls.length, d }; }).filter(x => x.n);
  const counts = [['flask', J.prog.length, 'labs opened'], ['check', J.prog.filter(p => p.completed).length, 'finished'], ['cube', J.projects.length, 'projects'], ['award', J.certs.length, 'certificates'], ['trophy', J.comps.filter(c => c.mine).length, 'competitions']];
  const days = next ? Math.max(0, Math.round((Date.parse(next.due) - Date.now()) / 864e5)) : null;
  el.innerHTML = D.head('My Journey', 'Everything you opened, finished, made and won, on one line.') + `
    <section class="jcard"><div class="jtop"><div><p class="hkick">Your learning, step by step</p><h3>${J.ev.length ? `${J.ev.length} step${J.ev.length === 1 ? '' : 's'} on your journey` : 'Your journey starts with your first lab'}</h3></div>
      <div class="jcounts">${counts.map(([i, n, t]) => `<span>${ico(i)}<b>${n}</b><small>${t}</small></span>`).join('')}</div></div>${timeline(J.ev)}
      <div class="jlegend">${[['flask', 'Opened a lab'], ['check', 'Finished'], ['cube', 'Project'], ['file', 'Work'], ['edit', 'Exam'], ['award', 'Certificate'], ['trophy', 'Competition']].map(([i, t]) => `<span>${ico(i)}${t}</span>`).join('')}</div></section>
    <div class="gslot1"></div>
    <div class="jgrid">
      <section class="jbox"><h3>Next to do</h3>${todo.length ? `<ul class="jtodo">${todo.slice(0, 4).map(w => { const [t, tone] = due(w.due); return `<li><a href="${E(w.href)}"><b>${E(w.title)}</b><small>${E(w.cls || '')}</small></a>${D.chip(t, tone)}</li>`; }).join('')}</ul>` : '<p class="note">Nothing with a due date. Look in Explore for a competition.</p>'}</section>
      <section class="jbox"><h3>Skills by subject</h3><ul class="jskills">${bySub.map(x => `<li style="--pc:${x.s.color}">${ring(pct(x.d, x.n), pct(x.d, x.n) + '%', 52, x.s.color)}<span><b>${E(x.s.name)}</b><small>${x.d} of ${x.n} labs</small></span></li>`).join('')}</ul></section>
      ${next ? `<a class="jbox jcount" href="${E(next.href)}"><div><p class="hkick">${E(next.cls || 'Next')}</p><b>${E(next.title)}</b></div><span class="jdays"><b>${String(days).padStart(2, '0')}</b><small>${days === 1 ? 'day' : 'days'}</small></span></a>` : ''}
    </div>
    <section class="jbox"><h3>Latest steps</h3>${J.ev.length ? `<ol class="jlist">${J.ev.slice(-8).reverse().map(e => `<li style="--c:${e.color}"><a href="${E(e.href)}"><span class="jli">${ico(e.icon)}</span><span><b>${E(e.title)}</b><small>${E(e.sub || '')} · ${E(ui.fmtDate(e.at))}</small></span></a></li>`).join('')}</ol>` : D.empty('Open a lab to take your first step.', '<a class="btn sm" href="#my/labs/labs">Explore labs</a>')}</section>`;
  STEM.graphs('student', el.querySelector('.gslot1'));
};
// the Journey's place in My Space
const A = STEM.APPS && STEM.APPS.home; if (A && !A.groups[0].items.some(i => i.key === 'journey')) A.groups[0].items.splice(2, 0, { key: 'journey', label: 'My Journey', icon: 'chart', href: '#my/home/journey', roles: ['student', 'pending'] });
STEM.homeTimeline = timeline;
})();
