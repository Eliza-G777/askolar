/* Dashboards, part 1: the #my/... router, My Supademy (notifications, account settings), Labs and Academy.
   Every number and list comes from the existing data functions (STEM.store): nothing here is made up. */
(() => {
const ui = STEM.ui, { E, subj } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico;
const P = STEM.appPages = STEM.appPages || {};
const add = (app, key, render) => { (P[app] = P[app] || {})[key] = render; };
const me = () => STEM.state.user, staff = () => ui.isStaff();
const safe = D.safe;
const hm = s => { s = Math.round(s || 0); const h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60); return h ? `${h} h ${m} min` : `${m} min`; };
const pct = (a, b) => b ? Math.round(100 * a / b) : 0;

/* ---------- #my/<product>/<section> ---------- */
STEM.pages.push({
  name: 'my', match: r => r === 'my' || r.startsWith('my/') ? { parts: r.split('/').slice(1) } : null, roles: ['student', 'teacher', 'admin', 'pending', 'educator', 'tutor', 'parent'],
  async render(el, { parts }) {
    // addresses use the product's path (#my/labs is the Labs app, kept as "studio" inside).
    // Studio was merged into Labs: old #my/studio links (and the projects pages) open the same page under #my/labs
    if (parts[0] === 'studio') { location.replace('#my/labs' + (parts[1] ? '/' + parts.slice(1).join('/') : (me() && ['student', 'teacher', 'admin', 'educator'].includes(me().role) ? '/projects' : ''))); return; }
    // parents' School is their family space
    if (parts[0] === 'school' && me() && me().role === 'parent') { location.replace('#my/family'); return; }
    const app = parts[0] === 'labs' ? 'studio' : parts[0], sec = parts[1] || 'overview';
    el.classList.add('dash');
    if (!app && me().role === 'parent') { location.replace('#my/family'); return; }
    if (!app) { location.replace('#my/' + STEM.productPath(STEM.shell.lastApp() || 'studio')); return; }
    // Projects live in Labs: old #my/projects addresses still work
    if (app === 'projects') { location.replace('#my/labs/' + ({ overview: 'projects', mine: 'allprojects', new: 'create' }[sec] || sec)); return; }
    if (app === 'academy' && sec === 'assignments' && ui.isStaff()) { location.replace('#my/academy/marking'); return; }   // "hand-ins to mark" and older notices point here
    const A = STEM.APPS[app], u = me();
    if (!A || !P[app]) { const to = STEM.notFound.means(parts[0]); if (to) location.replace('#' + to); else STEM.notFound.draw(el, parts.join(' ')); return; }
    // the Supademy team has no school of its own: choose one to manage
    if (app === 'school' && u.role === 'admin' && !STEM.state.mySchool) { ui.toast('The Supademy team belongs to no school. Choose a school to manage.'); location.replace('#my/admin/schools'); return; }
    if ((A.roles && !A.roles.includes(u.role)) || (A.when && !A.when())) { el.innerHTML = D.head('Not available', 'Your account does not use ' + E(A.name) + '.') + D.empty('', '<a class="btn" href="#dashboard">Go home</a>'); return; }
    if (STEM.PRODUCTS.some(p => p.id === app) && STEM.products.state(app) === 'off') { el.innerHTML = D.head(E(A.name)) + D.empty('This part of Supademy is switched off at the moment.', '<a class="btn" href="#dashboard">Go home</a>'); return; }
    const item = STEM.shell.groupsFor(A).flatMap(g => g.items).find(i => i.key === sec) || ((A.extra || []).includes(sec) ? { key: sec } : null);
    const f = P[app][sec];
    if (!f || (app !== 'admin' && !item && sec !== 'overview')) {
      if (item && item.href && item.href !== '#my/' + parts.join('/')) { location.replace(item.href); return; }   // in this menu, kept at another address: #my/school/attendance
      el.innerHTML = D.head('Not available', 'This page is not in ' + E(A.name) + ', or your account cannot open it.') + D.empty('', `<a class="btn" href="#my/${app}">Back to ${E(A.name)}</a>`); return; }
    await f(el, u, parts.slice(2));
  }
});

/* ---------- My Supademy ---------- */
const noteList = async (el, limit = 100) => {
  el.innerHTML = D.head('Notifications', 'Marked work, new class posts, approved accounts and answers to your reports.', '<a class="btn ghost sm" href="#my/home/settings">Settings</a><button class="btn ghost sm mall">Mark all as read</button>') + `<div class="nwrap">${ui.loading}</div>`;
  const box = el.querySelector('.nwrap');
  const draw = async () => {
    let list = []; try { list = await store().listNotifications(limit); } catch (e) { box.innerHTML = D.empty(E(ui.err(e))); return; }
    box.innerHTML = list.length ? D.panel('All notifications', D.rows(list.map(n => `<li class="${n.read_at ? '' : 'unread'}"><${n.link ? `a href="${E(n.link)}"` : 'div'} class="nrow"><span class="ricon">${ico('bell')}</span><span class="rtext"><b>${E(n.title)}</b>${n.body ? `<small>${E(n.body)}</small>` : ''}</span><span class="rside">${E(D.ago(n.created_at))}</span></${n.link ? 'a' : 'div'}><button class="x" data-id="${E(n.id)}" aria-label="Remove">×</button></li>`)))
      : D.empty(STEM.state.user && STEM.state.user.role === 'parent' ? 'Nothing here yet. News from your child’s school appears here.' : 'Nothing here yet. When a teacher marks your work or posts in your class, it appears here.');
    box.querySelectorAll('.x').forEach(x => x.onclick = async () => { try { await store().deleteNotification(x.dataset.id); draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  };
  el.querySelector('.mall').onclick = async () => { try { await store().markNotificationsRead(null); draw(); if (STEM.renderBell) STEM.renderBell(); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  await draw();
};
add('home', 'notifications', el => noteList(el));
add('community', 'notifications', el => noteList(el));
add('home', 'settings', async (el, u) => {
  const ms = await safe(() => store().myMemberships(), []);
  const roles = { platform_admin: 'Platform admin', school_admin: 'School admin', teacher: 'Teacher', student: 'Student', parent: 'Parent', tutor: 'Tutor' };
  el.innerHTML = D.head('Account settings', 'One account for every Supademy product.') + `<div class="dgrid2">
    ${D.panel('Your account', `<dl class="kv"><dt>Name</dt><dd>${E(u.full_name || '')}</dd><dt>Username</dt><dd>${E(u.username || '')}</dd><dt>Account</dt><dd>${E({ student: 'Student', teacher: 'Teacher', educator: 'Teacher', parent: 'Parent', tutor: 'Tutor', admin: 'Admin', pending: 'Waiting for approval' }[u.role] || u.role)}</dd>
      ${ms.length ? `<dt>Roles</dt><dd>${ms.map(m => D.chip(roles[m.role] || m.role)).join(' ')}</dd>` : ''}${u.grade ? `<dt>Grade</dt><dd>${E(u.grade)}</dd>` : ''}</dl>
      <p class="pwrow" hidden><button type="button" class="btn ghost sm chpw">Change my password</button></p>
      <p class="note">${['student', 'teacher'].includes(u.role) && u.school_id ? 'Your school can change your name, and give you a new password if you forget yours.' : 'The Supademy team can change your name.'}</p>`)}
    ${D.panel('Display', `<div class="setrow"><span><b>Theme</b><small>Light, dark, or follow your device.</small></span><div class="seg">${[['light', 'Light'], ['dark', 'Dark'], ['auto', 'Auto']].map(([k, t]) => `<button type="button" data-settheme="${k}" aria-pressed="${STEM.theme.mode === k}">${t}</button>`).join('')}</div></div>
      <div class="setrow"><span><b>Colours and text</b><small>Choose a look, a colour, the text size, corners and easier reading.</small></span><a class="btn y sm" href="#look">Choose my look</a></div>
      <div class="setrow"><span><b>Save data</b><small>Pictures and videos wait for a tap, and screens refresh less often. Automatic follows your phone.</small></span><div class="seg">${[['auto', 'Auto'], ['on', 'On'], ['off', 'Off']].map(([k, t]) => `<button type="button" data-setdata="${k}" aria-pressed="${STEM.lowData.setting() === k}">${t}</button>`).join('')}</div></div>
      <div class="setrow"><span><b>Language</b><small>For menus and pages. Text people write stays as written.</small></span><div class="seg" data-noi18n>${STEM.i18n.LANGS.map(([k, n]) => `<button type="button" data-setlang="${k}" lang="${k}" aria-pressed="${STEM.i18n.lang === k}">${n}</button>`).join('')}</div></div>`)}
    ${D.panel('Profile', `<p>Your profile, projects and CV, and who can see them.</p><a class="btn ghost sm" href="${me().role === 'tutor' ? '#my/tutors/profile' : '#profile'}">Open my profile</a>`)}
    ${D.panel('Sign out', `<p>Sign out on shared computers, such as in the school lab.</p><div class="row"><button class="btn ghost sm swapa">${ico('users')} Switch account</button><button class="btn ghost sm sout">${ico('out')} Sign out</button></div>`)}</div>`;
  el.querySelector('.swapa').onclick = () => STEM.switchAccount();
  el.querySelector('.sout').onclick = async () => { await store().signOut(); STEM.at.hash = 'home'; };
  safe(() => store().hasPassword(), false).then(y => { const row = el.querySelector('.pwrow'); if (!y || !row) return; row.hidden = false;
    row.querySelector('.chpw').onclick = async () => { await STEM.loadScript('assets/js/space/account-privacy.js'); STEM.privacy.password(); }; });
  if (STEM.notifySettings) STEM.notifySettings(el.querySelector('.dgrid2'));
  STEM.loadScript('assets/js/space/telegram.js').then(() => STEM.telegram(el.querySelector('.dgrid2'))).catch(() => {});
  STEM.loadScript('assets/js/space/account-privacy.js').then(() => STEM.privacy.panel(el.querySelector('.dgrid2'))).catch(() => {});
});

/* ---------- Labs ---------- */
const studioData = async () => {
  const [prog, certs] = await Promise.all([safe(() => store().myProgress(), []), safe(() => store().myCertificates(), [])]);
  const labs = STEM.state.labs.filter(l => l.published !== false), subs = STEM.state.subjects.filter(s => s.published !== false);
  return { prog, certs, labs, subs, byLab: Object.fromEntries(prog.map(p => [p.lab_id, p])) };
};
// Each subject: a ring with the share of labs completed, the counts, and the next lab to open
const subjectProgress = (subs, labs, byLab) => `<ul class="sprog2">${subs.map(s => {
  const all = labs.filter(l => l.subject_id === s.id), d = all.filter(l => byLab[l.id] && byLab[l.id].completed).length, st = all.filter(l => byLab[l.id] && !byLab[l.id].completed).length;
  const p = pct(d, all.length), next = all.find(l => byLab[l.id] && !byLab[l.id].completed) || all.find(l => !byLab[l.id]);
  return `<li style="--c:${E(s.color)}"><a class="spring" href="#${E(s.id)}" style="--p:${p}" aria-label="${E(s.name)}: ${p}% completed"><span>${p}%</span></a>
    <div class="sptext"><a href="#${E(s.id)}"><b>${E(s.name)}</b></a><small>${d} of ${all.length} completed${st ? ` · ${st} in progress` : ''}</small>${D.bar(p, s.name)}</div>
    ${next ? `<a class="spnext" href="#${E(next.id)}" title="${E(next.title)}">${byLab[next.id] ? 'Continue' : d === all.length ? 'Review' : 'Next lab'} ${ico('arrow')}</a>` : ''}</li>`; }).join('')}</ul>`;
const status = p => !p ? ['Not started', ''] : p.completed ? ['Completed', 'green'] : ['In progress', 'amber'];
const labCard = (l, p) => { const s = subj(l.subject_id), [st, tone] = status(p); return `<a class="lcard" href="#${E(l.id)}" style="--c:${E(s.color)}"><span class="lsub">${E(s.name)}</span><b>${E(l.title)}</b><small>${E(l.blurb || l.level || '')}</small><span class="lfoot">${D.chip(st, tone)}${l.kind === 'code' ? D.chip('Coding') : l.kind === 'embed' ? D.chip('Outside simulation') : l.kind === 'guide' ? D.chip('Hands-on') : ''}</span></a>`; };
add('studio', 'overview', async (el, u) => {
  el.innerHTML = D.head(`Hello, ${E((u.full_name || u.username || '').split(' ')[0])}`, 'Your labs, progress and achievements in Labs.', '<a class="btn y sm" href="#my/labs/labs">' + ico('compass') + ' Explore labs</a>') + ui.loading;
  const { prog, certs, labs, subs, byLab } = await studioData();
  const done = prog.filter(p => p.completed).length, recent = prog.filter(p => byLab[p.lab_id] && labs.some(l => l.id === p.lab_id)).sort((a, b) => String(b.last_at || '').localeCompare(String(a.last_at || ''))).slice(0, 5);
  el.innerHTML = D.head(`Hello, ${E((u.full_name || u.username || '').split(' ')[0])}`, 'Your labs, progress and achievements in Labs.', '<a class="btn y sm" href="#my/labs/labs">' + ico('compass') + ' Explore labs</a>') +
    D.stats([{ label: 'Labs opened', value: prog.length, icon: 'flask', sub: `of ${labs.length} labs`, href: '#my/labs/mylabs' }, { label: 'Labs completed', value: done, icon: 'check', tone: 'var(--ok)', sub: `${pct(done, labs.length)}% of all labs` },
      { label: 'Time in the labs', value: hm(prog.reduce((a, p) => a + (+p.seconds || 0), 0)), icon: 'clock', tone: 'var(--warn)' }, { label: 'Certificates', value: certs.length, icon: 'award', tone: 'var(--brand)', href: '#certificates' }]) +
    `<div class="dgrid">
      ${D.panel('Continue where you left off', recent.length ? D.rows(recent.map(p => { const l = labs.find(x => x.id === p.lab_id), s = subj(l.subject_id); return D.row({ href: '#' + l.id, icon: 'flask', tone: s.color, title: l.title, sub: `${s.name} · ${D.ago(p.last_at)}`, side: D.chip(...status(p)) }); })) : D.empty('You have not opened a lab yet.', '<a class="btn sm" href="#my/labs/labs">Find a lab</a>'), '<a href="#my/labs/mylabs">All →</a>')}
      ${D.panel('Progress by subject', subjectProgress(subs, labs, byLab), '<a href="#my/labs/subjects">All →</a>', 'sprogpanel')}
    </div><div class="dgrid">
      ${D.panel('Achievements', certs.length ? D.rows(certs.sort((a, b) => b.issued_at.localeCompare(a.issued_at)).slice(0, 5).map(c => D.row({ href: '#certificates', icon: 'award', tone: 'var(--brand)', title: `${ui.levelName(c.subject_id, c.level)} · ${c.title || subj(c.subject_id).name}`, sub: 'Code ' + c.code, side: E(D.date(c.issued_at)) }))) : D.empty('Open every lab in a subject to earn your first certificate: Explorer.'), '<a href="#certificates">All →</a>')}
      ${D.panel('Make something', `<div class="minis">${STEM.STUDIOS.map(s => { const l = STEM.state.labs.find(x => x.id === s.id); return l ? `<a href="#${E(l.id)}" class="mini">${ico('cube')}<span><b>${E(l.title)}</b><small>${E(s.tag)}</small></span></a>` : ''; }).join('')}</div>`, '<a href="#my/studio/studios">Studios →</a>')}
    </div>`;
});
add('studio', 'labs', async el => {
  const { labs, subs, byLab } = await studioData();
  let f = { q: '', s: '', st: '' };
  el.innerHTML = D.head('Explore labs', `${labs.length} labs. Each one counts towards your certificates.`) + `<div class="filters"><div class="fsearch">${ico('search')}<input type="search" class="lq" placeholder="Search labs" aria-label="Search labs"></div>
    <div class="chips2 lsubs" role="group" aria-label="Subject"><button class="on" data-s="">All</button>${subs.map(s => `<button data-s="${E(s.id)}" style="--c:${E(s.color)}">${E(s.name)}</button>`).join('')}</div>
    <select class="lst" aria-label="Status"><option value="">Any status</option><option value="new">Not started</option><option value="doing">In progress</option><option value="done">Completed</option></select></div><div class="lgrid"></div>`;
  const grid = el.querySelector('.lgrid');
  const draw = () => { const m = labs.filter(l => (!f.s || l.subject_id === f.s) && (!f.q || (l.title + ' ' + (l.blurb || '')).toLowerCase().includes(f.q)) && (!f.st || (f.st === 'new' ? !byLab[l.id] : f.st === 'done' ? byLab[l.id] && byLab[l.id].completed : byLab[l.id] && !byLab[l.id].completed)));
    grid.innerHTML = m.length ? m.map(l => labCard(l, byLab[l.id])).join('') : D.empty('No lab matches. Try another word or subject.'); };
  el.querySelector('.lq').oninput = e => { f.q = e.target.value.toLowerCase().trim(); draw(); };
  el.querySelector('.lst').onchange = e => { f.st = e.target.value; draw(); };
  el.querySelectorAll('.lsubs button').forEach(b => b.onclick = () => { f.s = b.dataset.s; el.querySelectorAll('.lsubs button').forEach(x => x.classList.toggle('on', x === b)); draw(); });
  draw();
});
add('studio', 'subjects', async el => {
  const { labs, subs, byLab } = await studioData();
  el.innerHTML = D.head('Subjects', 'Pick a subject to open its lab benches.') + `<div class="subgrid">${subs.map(s => { const all = labs.filter(l => l.subject_id === s.id), d = all.filter(l => byLab[l.id] && byLab[l.id].completed).length, o = all.filter(l => byLab[l.id]).length;
    return `<a class="subcard" href="#${E(s.id)}" style="--c:${E(s.color)}"><span class="subtop"><b>${E(s.name)}</b>${s.name_am ? `<small lang="am">${E(s.name_am)}</small>` : ''}</span><p>${E(s.description || s.blurb || '')}</p>${D.bar(pct(d, all.length), s.name)}<span class="subfoot"><span>${all.length} labs</span><span>${o} opened · ${d} completed</span></span></a>`; }).join('')}</div>`;
});
add('studio', 'mylabs', async el => {
  const { labs, prog } = await studioData();
  const rows = prog.map(p => ({ p, l: labs.find(x => x.id === p.lab_id) })).filter(x => x.l).sort((a, b) => String(b.p.last_at || '').localeCompare(String(a.p.last_at || '')));
  el.innerHTML = D.head('My labs', 'Every lab you have opened. A lab counts as completed after 2 minutes of active use.') + (rows.length ? `<div class="panel"><div class="scroll">${ui.table([
    { h: 'Lab', v: x => `<a href="#${E(x.l.id)}"><b>${E(x.l.title)}</b></a>` }, { h: 'Subject', v: x => E(subj(x.l.subject_id).name) }, { h: 'Status', v: x => D.chip(...status(x.p)) },
    { h: 'Time', v: x => E(hm(x.p.seconds)) }, { h: 'Last opened', v: x => E(D.ago(x.p.last_at)) }], rows)}</div></div>` : D.empty('You have not opened a lab yet.', '<a class="btn sm" href="#my/labs/labs">Explore labs</a>'));
});
add('studio', 'studios', async el => {
  el.innerHTML = D.head('Project studios', 'Open-ended spaces to design, build and save your own work. Saved work becomes a project on your profile.') + `<div class="subgrid">${STEM.STUDIOS.map(s => { const l = STEM.state.labs.find(x => x.id === s.id); if (!l) return ''; const sb = subj(l.subject_id);
    return `<a class="subcard" href="#${E(l.id)}" style="--c:${E(sb.color)}"><span class="subtop">${ico('cube')}<b>${E(l.title)}</b></span><p>${E(l.blurb || '')}</p><span class="subfoot"><span>${E(s.tag)}</span><span>Open →</span></span></a>`; }).join('')}</div>`;
});

/* ---------- Academy ---------- */
// Everything due from my classes and courses, for students: { title, kind, due, done, text, href, cls }
const studentWork = async () => {
  const w = STEM.schoolWork ? await STEM.schoolWork() : null;
  const out = [], classes = w ? w.classes : await safe(() => store().listClasses(), []);
  const work = STEM.classWork ? await safe(() => STEM.classWork(), []) : [];
  work.forEach(({ p, c, s, link }) => out.push({ title: p.title, kind: p.kind, due: p.due_date || null, done: !!s.done, text: s.text, href: link, cls: c.name }));
  const subs = await safe(() => store().mySubmissions(), []);
  const courses = w ? w.courses : (await safe(() => store().listCourses(), [])).filter(c => c.published);
  for (const c of courses) {
    const d = w ? { assignments: w.assignments.filter(a => a.course_id === c.id) } : await safe(() => store().getCourse(c.id), null); if (!d) continue;
    (d.assignments || []).filter(a => a.published !== false && !out.some(o => o.href === '#assignment-' + a.id)).forEach(a => { const s = subs.find(x => x.assignment_id === a.id);
      out.push({ title: a.title, kind: 'assignment', due: a.due_date || null, done: !!s, text: s ? (s.grade != null ? `Marked: ${s.grade}${a.points ? ' / ' + a.points : ''}` : 'Submitted') : 'Not submitted', href: '#assignment-' + a.id, cls: c.title }); });
  }
  return { out, classes, assignments: w ? w.assignments : [] };
};
STEM.studentWork = () => studentWork();
const KIND = { assignment: ['file', 'Assignment'], exam: ['edit', 'Exam'], lab: ['flask', 'Lab'], course: ['book', 'Course'], challenge: ['trophy', 'Challenge'] };
const dueText = d => { if (!d) return 'No due date'; const days = Math.round((Date.parse(d) - Date.now()) / 864e5); return days < 0 ? `Overdue by ${-days} d` : days === 0 ? 'Due today' : days === 1 ? 'Due tomorrow' : `Due in ${days} d`; };
const workRow = w => D.row({ href: w.href, icon: (KIND[w.kind] || KIND.assignment)[0], title: w.title, sub: `${(KIND[w.kind] || KIND.assignment)[1]} · ${w.cls || ''}${w.due ? ' · ' + D.date(w.due) : ''}`, side: w.done ? D.chip(w.text || 'Done', 'green') : D.chip(dueText(w.due), w.due && Date.parse(w.due) < Date.now() ? 'red' : 'amber') });

add('academy', 'overview', async (el, u) => {
  if (staff()) return teacherOverview(el, u);
  el.innerHTML = D.head('My school work', 'Classes, assignments, exams and marks from your school.') + ui.loading;
  const [{ out, classes, assignments }, att, subs] = await Promise.all([studentWork(), safe(() => store().myAttempts(), []), safe(() => store().mySubmissions(), [])]);
  const todo = out.filter(w => !w.done).sort((a, b) => String(a.due || '9999').localeCompare(String(b.due || '9999')));
  const best = Object.values(att.reduce((m, a) => { if (!m[a.exam_id] || +a.percent > +m[a.exam_id].percent) m[a.exam_id] = a; return m; }, {}));
  const marked = subs.filter(s => s.grade != null).sort((a, b) => String(b.graded_at || '').localeCompare(String(a.graded_at || ''))).slice(0, 5);
  const titles = await assignmentTitles(marked.map(s => s.assignment_id), assignments);
  el.innerHTML = D.head('My school work', 'Classes, assignments, exams and marks from your school.', '<a class="btn ghost sm" href="#classes">Join a class</a>') +
    D.stats([{ label: 'Classes', value: classes.length, icon: 'users', href: '#classes' }, { label: 'To do', value: todo.length, icon: 'file', tone: 'var(--warn)', href: '#my/academy/assignments' },
      { label: 'Exams passed', value: best.filter(a => a.passed).length, icon: 'check', tone: 'var(--ok)', href: '#my/academy/grades' }, { label: 'Average exam score', value: best.length ? Math.round(best.reduce((s, a) => s + +a.percent, 0) / best.length) + '%' : '—', icon: 'chart', tone: 'var(--brand)', href: '#my/academy/grades' }]) +
    `<div class="dgrid">${D.panel('To do', todo.length ? D.rows(todo.slice(0, 7).map(workRow)) : D.empty('Nothing waiting. Well done!'), '<a href="#my/academy/assignments">All →</a>')}
      ${D.panel('Recently marked', marked.length ? D.rows(marked.map(s => D.row({ href: '#assignment-' + s.assignment_id, icon: 'check', tone: 'var(--ok)', title: titles[s.assignment_id] || 'Assignment', sub: s.feedback ? '“' + String(s.feedback).slice(0, 80) + '”' : 'No comment', side: D.chip('Mark ' + s.grade, 'green') }))) : D.empty('No marked work yet.'), '<a href="#my/academy/grades">Grades →</a>')}</div>
    ${D.panel('My classes', classes.length ? `<div class="minis">${classes.map(c => `<a class="mini" href="#class-${E(c.id)}">${ico('users')}<span><b>${E(c.name)}</b><small>${E(c.subject || c.section || '')}</small></span></a>`).join('')}</div>` : D.empty('You are not in a class yet. Ask your teacher for the class code.', '<a class="btn sm" href="#classes">Join a class</a>'))}`;
});
const assignmentTitles = async (ids, known = []) => { const t = Object.fromEntries(known.map(a => [a.id, a.title])); for (const id of [...new Set(ids)]) { if (t[id]) continue; const a = await safe(() => store().getAssignment(id), null); if (a) t[id] = a.assignment.title; } return t; };
const teacherOverview = async (el, u) => {
  const head = D.head(`Welcome, ${E((u.full_name || '').split(' ')[0] || u.username)}`, 'Your classes, marking and exams at a glance.', '<a class="btn y sm" href="#classes">' + ico('plus') + ' New class</a><a class="btn ghost sm" href="#exams">Exam builder</a>');
  el.innerHTML = head + ui.loading;
  const [classes, subs, exams, att] = await Promise.all([safe(() => store().listClasses(), []), safe(() => store().allSubmissions(), []), safe(() => store().listExams(), []), safe(() => store().allAttempts(), [])]);
  const toMark = subs.filter(s => s.grade == null), titles = await assignmentTitles(toMark.slice(0, 6).map(s => s.assignment_id));
  const students = classes.reduce((a, c) => a + (+c.member_count || 0), 0);
  const recent = att.slice().sort((a, b) => String(b.submitted_at || '').localeCompare(String(a.submitted_at || ''))).slice(0, 6);
  el.innerHTML = head + D.stats([{ label: 'Classes', value: classes.length, icon: 'users', href: '#classes' }, { label: 'Students in my classes', value: students, icon: 'user', tone: 'var(--brand)', href: '#students' },
    { label: 'Waiting to be marked', value: toMark.length, icon: 'check', tone: toMark.length ? 'var(--bad)' : 'var(--ok)', sub: toMark.length ? 'Needs attention' : 'All marked', href: '#my/academy/marking' },
    { label: 'Published exams', value: exams.filter(e => e.published).length, icon: 'edit', tone: 'var(--brand)', sub: `${att.length} attempts`, href: '#my/academy/reports' }]) +
    '<div class="gslot2"></div>' +
    `<div class="dgrid">${D.panel('Waiting to be marked', toMark.length ? D.rows(toMark.slice(0, 6).map(s => D.row({ href: '#assignment-' + s.assignment_id, icon: 'file', title: titles[s.assignment_id] || 'Assignment', sub: 'Submitted ' + D.ago(s.submitted_at), side: D.chip('Mark', 'amber') }))) : D.empty('Nothing to mark. New submissions appear here.'), '<a href="#my/academy/marking">All →</a>')}
      ${D.panel('Recent exam attempts', recent.length ? D.rows(recent.map(a => { const x = exams.find(e => e.id === a.exam_id) || {}; return D.row({ href: '#results-' + a.exam_id, icon: 'edit', title: x.title || 'Exam', sub: D.ago(a.submitted_at), side: D.chip(Math.round(+a.percent) + '%', a.passed ? 'green' : 'red') }); })) : D.empty('No attempts yet.'), '<a href="#my/academy/reports">Reports →</a>')}</div>
    ${D.panel('My classes', classes.length ? `<div class="minis">${classes.map(c => `<a class="mini" href="#class-${E(c.id)}">${ico('users')}<span><b>${E(c.name)}</b><small>${+c.member_count || 0} students · code ${E(c.code || '')}</small></span></a>`).join('')}</div>` : D.empty('Create your first class and share its code with students.', '<a class="btn sm" href="#classes">Create a class</a>'))}`;
  STEM.graphs('teacher', el.querySelector('.gslot2'), exams, att);
};
STEM.workRow = workRow;
add('academy', 'assignments', async el => {
  if (staff()) { location.replace('#my/academy/marking'); return; }   // the "to mark" reminders lead here: staff have the marking list, not a student's to-do list
  el.innerHTML = D.head('Assignments', 'Everything your teachers have set, from classes and courses.') + ui.loading;
  const { out } = await studentWork();
  const todo = out.filter(w => !w.done).sort((a, b) => String(a.due || '9999').localeCompare(String(b.due || '9999'))), done = out.filter(w => w.done);
  el.innerHTML = D.head('Assignments', 'Everything your teachers have set, from classes and courses.') + `<div class="dgrid">${D.panel(`To do (${todo.length})`, todo.length ? D.rows(todo.map(workRow)) : D.empty('Nothing waiting.'))}${D.panel(`Done (${done.length})`, done.length ? D.rows(done.map(workRow)) : D.empty('Finished work appears here.'))}</div>`;
});
add('academy', 'grades', async el => {
  el.innerHTML = D.head('Marks', 'Your best exam results and your marked assignments.') + ui.loading;
  const [att, exams, subs] = await Promise.all([safe(() => store().myAttempts(), []), safe(() => store().listExams(), []), safe(() => store().mySubmissions(), [])]);
  const best = Object.values(att.reduce((m, a) => { if (!m[a.exam_id] || +a.percent > +m[a.exam_id].percent) m[a.exam_id] = a; return m; }, {}));
  const graded = subs.filter(s => s.grade != null), titles = await assignmentTitles(graded.map(s => s.assignment_id));
  el.innerHTML = D.head('Marks', 'Your best exam results and your marked assignments.') + '<div class="gslot1"></div>' +
    D.panel('Exams', best.length ? `<div class="scroll">${ui.table([{ h: 'Exam', v: a => `<a href="#exam-${E(a.exam_id)}"><b>${E((exams.find(e => e.id === a.exam_id) || {}).title || 'Exam')}</b></a>` }, { h: 'Best score', v: a => `${Math.round(+a.percent)}% ${D.bar(+a.percent)}` }, { h: 'Result', v: a => a.passed ? D.chip('Passed', 'green') : D.chip('Not passed yet', 'amber') }, { h: 'Attempts', v: a => String(att.filter(x => x.exam_id === a.exam_id).length) }], best)}</div>` : D.empty('No exams taken yet.', '<a class="btn sm" href="#exams">See exams</a>')) +
    D.panel('Assignments', graded.length ? `<div class="scroll">${ui.table([{ h: 'Assignment', v: s => `<a href="#assignment-${E(s.assignment_id)}"><b>${E(titles[s.assignment_id] || 'Assignment')}</b></a>` }, { h: 'Mark', v: s => D.chip(String(s.grade), 'green') }, { h: 'Teacher’s comment', v: s => E(s.feedback || '—') }, { h: 'Marked', v: s => E(D.date(s.graded_at)) }], graded)}</div>` : D.empty('No marked assignments yet.'));
  STEM.graphs('student', el.querySelector('.gslot1'));
});
add('academy', 'feedback', async el => {
  el.innerHTML = D.head('Feedback', 'What your teachers wrote about your work.') + ui.loading;
  const subs = (await safe(() => store().mySubmissions(), [])).filter(s => s.feedback), titles = await assignmentTitles(subs.map(s => s.assignment_id));
  el.innerHTML = D.head('Feedback', 'What your teachers wrote about your work.') + (subs.length ? `<div class="fbacks">${subs.sort((a, b) => String(b.graded_at || '').localeCompare(String(a.graded_at || ''))).map(s => `<article class="panel fback"><header><h3><a href="#assignment-${E(s.assignment_id)}">${E(titles[s.assignment_id] || 'Assignment')}</a></h3>${s.grade != null ? D.chip('Mark ' + s.grade, 'green') : ''}</header><div class="pbody"><blockquote>${E(s.feedback)}</blockquote><small class="muted">${E(D.date(s.graded_at))}</small></div></article>`).join('')}</div>` : D.empty('No comments yet. When a teacher marks your work with a comment, it appears here.'));
});
add('academy', 'calendar', async el => {
  el.innerHTML = D.head('Calendar', 'Due dates from your classes, courses and challenges.') + ui.loading;
  let items = [];
  if (staff()) { const classes = await safe(() => store().listClasses(), []); for (const c of classes) { const d = await safe(() => store().getClass(c.id), null); (d ? d.posts : []).filter(p => p.due_date).forEach(p => items.push({ title: p.title, kind: p.kind, due: p.due_date, cls: c.name, href: '#class-' + c.id })); } }
  else items = (await studentWork()).out.filter(w => w.due);
  const chs = await challengeRows(); chs.filter(x => x.ch.due_date).forEach(x => items.push({ title: x.ch.title, kind: 'challenge', due: x.ch.due_date, cls: x.c.name, href: '#class-' + x.c.id, done: x.passed }));
  items.sort((a, b) => String(a.due).localeCompare(String(b.due)));
  const days = {}; items.forEach(w => { const k = String(w.due).slice(0, 10); (days[k] = days[k] || []).push(w); });
  const today = new Date().toISOString().slice(0, 10);
  el.innerHTML = D.head('Calendar', 'Due dates from your classes, courses and challenges.') + (items.length ? `<div class="agenda">${Object.entries(days).map(([d, list]) => { const dt = new Date(d + 'T12:00:00');
    return `<section class="aday${d === today ? ' today' : ''}${d < today ? ' past' : ''}"><div class="adate"><b>${dt.getDate()}</b><span>${dt.toLocaleDateString(STEM.fmt.loc(), { month: 'short' })}</span><small>${dt.toLocaleDateString(STEM.fmt.loc(), { weekday: 'short' })}</small></div><ul class="drows">${list.map(w => D.row({ href: w.href, icon: (KIND[w.kind] || KIND.assignment)[0], title: w.title, sub: `${(KIND[w.kind] || KIND.assignment)[1]} · ${w.cls || ''}`, side: w.done ? D.chip('Done', 'green') : '' })).join('')}</ul></section>`; }).join('')}</div>` : D.empty('Nothing with a due date yet.'));
});
add('academy', 'questions', async el => {
  el.innerHTML = D.head('Question bank', 'Every question from your exams, in one place. Search, then open the exam to edit or reuse it.') + ui.loading;
  const exams = await safe(() => store().listExams(), []), rows = [];
  for (const x of exams) { const d = await safe(() => store().getExamForEdit(x.id), null); (d ? d.questions : []).forEach(q => rows.push({ q, x })); }
  el.innerHTML = D.head('Question bank', 'Every question from your exams, in one place. Search, then open the exam to edit or reuse it.', '<a class="btn y sm" href="#exams">' + ico('plus') + ' New exam</a>') + `<div class="filters"><div class="fsearch">${ico('search')}<input type="search" class="qq" placeholder="Search questions" aria-label="Search questions"></div><span class="muted qn"></span></div><div class="panel"><div class="qwrap scroll"></div></div>`;
  const draw = v => { const m = rows.filter(r => !v || String(r.q.question || '').toLowerCase().includes(v) || (r.x.title || '').toLowerCase().includes(v));
    el.querySelector('.qn').textContent = `${m.length} of ${rows.length} questions`;
    el.querySelector('.qwrap').innerHTML = m.length ? ui.table([{ h: 'Question', v: r => E(String(r.q.question || '').slice(0, 160)) }, { h: 'Answer', v: r => E(Array.isArray(r.q.options) ? String(r.q.options[+r.q.answer] ?? '') : '') }, { h: 'Points', v: r => String(r.q.points ?? 1) }, { h: 'Exam', v: r => `<a href="#edit-${E(r.x.id)}">${E(r.x.title)}</a>` }, { h: 'Subject', v: r => E(subj(r.x.subject_id).name || '') }], m) : D.empty(rows.length ? 'No question matches.' : 'No questions yet. Build an exam to start your bank.'); };
  el.querySelector('.qq').oninput = e => draw(e.target.value.toLowerCase().trim()); draw('');
});
add('academy', 'marking', async el => {
  el.innerHTML = D.head('Marking', 'Submitted assignments waiting for a mark, oldest first.') + ui.loading;
  const subs = (await safe(() => store().allSubmissions(), [])).filter(s => s.grade == null).sort((a, b) => String(a.submitted_at).localeCompare(String(b.submitted_at)));
  const titles = await assignmentTitles(subs.map(s => s.assignment_id)), people = await safe(() => store().listProfiles(), []);
  const who = id => (people.find(p => p.id === id) || {}).full_name || 'A student';
  el.innerHTML = D.head('Marking', 'Submitted assignments waiting for a mark, oldest first.') + (subs.length ? D.panel(`${subs.length} to mark`, D.rows(subs.map(s => D.row({ href: '#assignment-' + s.assignment_id, icon: 'file', title: titles[s.assignment_id] || 'Assignment', sub: `${who(s.user_id)} · submitted ${D.ago(s.submitted_at)}`, side: D.chip('Open to mark', 'amber') })))) : D.empty('Everything is marked.', '<a class="btn ghost sm" href="#my/challenges/review">Challenge reports to review →</a>'));
});
add('academy', 'reports', async el => {
  el.innerHTML = D.head('Reports', 'How each exam went, and each class at a glance.') + ui.loading;
  const [exams, att, classes] = await Promise.all([safe(() => store().listExams(), []), safe(() => store().allAttempts(), []), safe(() => store().listClasses(), [])]);
  el.innerHTML = D.head('Reports', 'How each exam went, and each class at a glance.', '<a class="btn ghost sm" href="#students">Student reports</a>') +
    D.panel('Exams', exams.length ? `<div class="scroll">${ui.table([{ h: 'Exam', v: x => `<b>${E(x.title)}</b>${x.published ? '' : ' ' + D.chip('Draft')}` }, { h: 'Attempts', v: x => String(att.filter(a => a.exam_id === x.id).length) },
      { h: 'Average', v: x => { const a = att.filter(y => y.exam_id === x.id); return a.length ? Math.round(a.reduce((s, y) => s + +y.percent, 0) / a.length) + '%' : '—'; } },
      { h: 'Pass rate', v: x => { const a = att.filter(y => y.exam_id === x.id); return a.length ? `${pct(a.filter(y => y.passed).length, a.length)}% ${D.bar(pct(a.filter(y => y.passed).length, a.length))}` : '—'; } },
      { h: '', v: x => `<a class="btn ghost sm" href="#results-${E(x.id)}">Question analysis</a>` }], exams)}</div>` : D.empty('No exams yet.')) +
    D.panel('Classes', classes.length ? `<div class="scroll">${ui.table([{ h: 'Class', v: c => `<a href="#class-${E(c.id)}"><b>${E(c.name)}</b></a>` }, { h: 'Students', v: c => String(+c.member_count || 0) }, { h: 'Code', v: c => `<code>${E(c.code || '')}</code>` }], classes)}</div>` : D.empty('No classes yet.'));
});
add('academy', 'school', async el => {
  el.innerHTML = D.head('School overview', 'Your school on Supademy.') + ui.loading;
  const [people, classes, courses, exams, school] = await Promise.all([safe(() => store().listProfiles(), []), safe(() => store().listClasses(), []), safe(() => store().listCourses(), []), safe(() => store().listExams(), []), safe(() => store().getSchool((STEM.state.mySchool || {}).slug), null)]);
  const n = r => people.filter(p => p.role === r).length, s = school || STEM.state.mySchool || { name: 'My school', slug: '' };
  el.innerHTML = D.head(E(s.name), E([s.city, s.region, 'Ethiopia'].filter(Boolean).join(', ')), '<a class="btn ghost sm" href="#my/academy/settings">School settings</a><a class="btn ghost sm" href="#academy/' + E(s.slug) + '">Public page</a>') +
    D.stats([{ label: 'Students', value: n('student'), icon: 'user', href: '#students' }, { label: 'Teachers', value: n('teacher') + n('admin'), icon: 'users', tone: 'var(--brand)', href: '#my/academy/teachers' },
      { label: 'Classes', value: classes.length, icon: 'school', tone: 'var(--brand)', href: '#classes' }, { label: 'Waiting for approval', value: n('pending'), icon: 'clock', tone: n('pending') ? 'var(--warn)' : 'var(--ok)', href: '#my/admin/users' }]) +
    `<div class="dgrid">${D.panel('Courses and exams', `<dl class="kv"><dt>Courses</dt><dd>${courses.length} (${courses.filter(c => c.published).length} published)</dd><dt>Exams</dt><dd>${exams.length} (${exams.filter(e => e.published).length} published)</dd></dl><p><a href="#my/academy/reports">Reports →</a></p>`)}
      ${D.panel('People', `<p>Add teachers and students, reset passwords, set age groups and approve teacher sign-ups in Users.</p><a class="btn sm" href="#my/admin/users">Manage users</a>`)}</div>`;
});
add('academy', 'teachers', async el => {
  const people = (await safe(() => store().listProfiles(), [])).filter(p => ['teacher', 'admin', 'pending'].includes(p.role));
  el.innerHTML = D.head('Teachers', 'Teachers and admins of the school, and sign-ups waiting for approval.', '<a class="btn y sm" href="#my/admin/users">' + ico('plus') + ' Add teachers</a>') + D.panel(`${people.length} people`, `<div class="scroll">${ui.table([{ h: 'Name', v: p => `<b>${E(p.full_name)}</b>` }, { h: 'Username', v: p => `<code>${E(p.username)}</code>` }, { h: 'Role', v: p => D.chip({ teacher: 'Teacher', admin: 'Admin', pending: 'Waiting for approval' }[p.role], p.role === 'pending' ? 'amber' : '') }, { h: 'Joined', v: p => E(D.date(p.created_at)) }], people)}</div>`);
});
add('academy', 'settings', async el => {
  const s = (await safe(() => store().getSchool((STEM.state.mySchool || {}).slug), null)) || STEM.state.mySchool || { name: '', slug: '' };
  el.innerHTML = D.head('School settings', 'How the school appears on Supademy. Saved changes show on the public school page.') + D.panel('School details', `<form class="stackform sset">
    <label>Name<input name="sname" required maxlength="120" value="${E(s.name)}"></label><label>Name in Amharic<input name="name_am" maxlength="120" lang="am" value="${E(s.name_am || '')}"></label>
    <div class="row"><label>City<input name="city" maxlength="80" value="${E(s.city || '')}"></label><label>Region<input name="region" maxlength="80" value="${E(s.region || '')}"></label></div>
    <label>About the school<textarea name="about" rows="5" maxlength="4000">${E(s.about || '')}</textarea></label><div class="row end"><a class="btn ghost" href="#academy/${E(s.slug)}">See the public page</a><button class="btn y">Save</button></div><p class="formmsg" aria-live="polite"></p></form>`);
  const f = el.querySelector('.sset');
  f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); m.textContent = 'Saving…'; try { await store().saveSchool(s.id, { name: f.sname.value, name_am: f.name_am.value, city: f.city.value, region: f.region.value, about: f.about.value }); m.textContent = ''; ui.toast('Saved'); } catch (er) { m.textContent = ui.err(er); } };
});

// Challenges in all my classes, with my status (shared with the Challenges dashboard)
const challengeRows = STEM.challengeRows = async () => {
  const classes = await safe(() => store().listClasses(), []), out = [], uid = (me() || {}).id;
  for (const c of classes) {
    const [chs, subs] = await Promise.all([safe(() => store().listChallenges(c.id), []), safe(() => store().listChallengeSubmissions(c.id), [])]);
    chs.forEach(ch => { const mine = subs.filter(s => s.challenge_id === ch.id && s.user_id === uid), all = subs.filter(s => s.challenge_id === ch.id);
      out.push({ ch, c, mine, all, passed: mine.some(s => s.passed), waiting: mine.some(s => s.passed == null) }); });
  }
  return out;
};
})();
