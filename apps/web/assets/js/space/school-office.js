/* The school office: Staff and offices, the whole school for its leaders (and one department for its head), each section's own page,
   and the public page where a code from a printed slip opens one student's results. Loaded when one of them is opened (staff-pages.js).
   An office gives a view; what a person may write is decided by the database as before. */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, ico = STEM.ico, safe = D.safe, K = () => STEM.schoolKit;
const store = () => STEM.officeStore(), OFFICES = STEM.OFFICES, LEADERS = ['director', 'principal', 'vice_principal'];
const me = () => STEM.state.user, add = (key, f) => { STEM.schoolPages['school/' + key] = f; };
const css = document.createElement('style'); css.textContent = `
.offlead{display:grid;grid-template-columns:repeat(auto-fill,minmax(210px,1fr));gap:12px}
.offlead div{border-inline-start:3px solid var(--brand);padding:4px 14px;display:grid;gap:2px}.offlead small{color:var(--mut)}.offlead b{font-size:17px}
.secmarks{border-collapse:separate;border-spacing:0;font-size:14.5px;min-width:100%}
.secmarks th,.secmarks td{padding:10px 12px;border-bottom:1px solid var(--line);text-align:end;white-space:nowrap;font-variant-numeric:tabular-nums}
.secmarks th{font-size:13px;font-weight:600;color:var(--mut);vertical-align:bottom}.secmarks thead button{display:block;max-width:150px;min-height:44px;margin-inline-start:auto;padding:0;border:0;background:none;color:var(--link,var(--brand));font:inherit;text-align:end;white-space:normal;cursor:pointer;text-decoration:underline;text-underline-offset:3px}
.secmarks th:first-child,.secmarks td:first-child{position:sticky;inset-inline-start:0;background:var(--panel);text-align:start;z-index:1;max-width:46vw;white-space:normal}
.secmarks thead th,.secmarks thead th:first-child{background:var(--soft)}.secmarks td.none{color:var(--mut)}.secmarks tbody tr:last-child td{border-bottom:0}
.rescode{display:grid;gap:12px}.rescode input{font-size:22px;letter-spacing:.08em;text-transform:uppercase;font-variant-numeric:tabular-nums}.rescode .formmsg{margin:0;min-height:0}.resout{display:grid;gap:14px;margin-top:20px}
a.seccard{text-decoration:none;color:inherit}a.seccard b{color:var(--link,var(--brand))}a.seccard:hover{border-color:var(--brand)}
.rcodes{display:grid;gap:14px}.rcodes>*{margin:0}.secnote{margin:0;padding:8px 10px 4px}
.codelist{columns:2 240px;column-gap:28px;margin:12px 0;padding:0;list-style:none}.codelist li{display:flex;justify-content:space-between;gap:12px;padding:7px 0;border-bottom:1px solid var(--line);break-inside:avoid}.codelist code{font-weight:600;white-space:nowrap}
.printsheet .slips{grid-template-columns:1fr 1fr}.printsheet .slip{color:#000;border-color:#888}.printsheet .slip code{font-size:19px;letter-spacing:.06em}`;
document.head.appendChild(css);
// somebody who changes the language while one of these pages is open gets its words too
new MutationObserver(async () => { const l = STEM.i18n.lang; if (l === 'en') return; await STEM.i18n.load(l); await STEM.loadScript('assets/js/lang/school-words.js').catch(() => {}); if (STEM.i18n.lang === l) STEM.i18n.refresh(); }).observe(document.documentElement, { attributes: true, attributeFilter: ['lang'] });

const pct = p => p == null ? '—' : (Math.round(+p * 10) / 10) + '%';
const avg = l => { const v = l.filter(x => x != null).map(Number); return v.length ? v.reduce((a, b) => a + b, 0) / v.length : null; };
const share = (a, b) => b > 0 ? Math.round(100 * a / b) : null;
const failed = (el, head, e) => { el.innerHTML = head + D.empty(E(ui.err(e)), '<a class="btn" href="#my/school">Back to my school</a>'); };
const officeOf = x => x.title || OFFICES[x.office] || 'Teacher';
const again = () => STEM.route({ keepScroll: true });
const act = async (f, said) => { try { await f(); ui.toast(said); again(); } catch (e) { ui.toast(ui.err(e), 'bad'); } };

/* =================================================================== Staff and offices */
add('staff', async el => {
  const sc = K().needSchool(el); if (!sc) return;
  const SA = !!sc.admin, head = (acts = '') => D.head('Staff and offices', 'Who leads the school, who runs each department, and whose account is open.', acts);
  el.innerHTML = head() + ui.loading;
  let S, people; try { [S, people] = await Promise.all([store().schoolStaff(sc.id), store().schoolPeople(sc.id)]); } catch (e) { return failed(el, head(), e); }
  if (!el.isConnected) return;
  const row = id => S.staff.find(x => x.user_id === id) || { office: 'teacher', title: '', department_id: null, status: 'active' };
  const staff = people.filter(p => ['teacher', 'admin'].includes(p.role) || (p.role === 'pending' && row(p.id).status === 'paused')).map(p => ({ ...p, ...row(p.id) }));
  const name = id => (staff.find(p => p.id === id) || {}).full_name, mine = row(me().id), heads = S.departments.filter(d => d.head_id === me().id), leads = SA || LEADERS.includes(mine.office);
  const lead = Object.keys(OFFICES).filter(k => LEADERS.includes(k)).flatMap(k => staff.filter(p => p.office === k && p.status !== 'paused'));
  const line = p => { const d = S.departments.find(x => x.id === p.department_id), paused = p.status === 'paused';
    return `<li data-q="${E(p.full_name.toLowerCase())}"><div><span class="rtext"><b>${E(p.full_name)}</b><small><span>${E(officeOf(p))}</span>${d ? `, <span>${E(d.name)}</span>` : ''}</small></span><span class="rside">${p.school_admin ? D.chip('School admin', 'green') : ''}${paused ? D.chip('Paused', 'red') : p.status === 'leave' ? D.chip('On leave', 'amber') : ''}
      ${!SA || p.role === 'admin' ? '' : paused ? `<button class="btn y sm res" data-id="${E(p.id)}">Restore</button>` : `<button class="btn ghost sm off" data-id="${E(p.id)}">Change</button>${p.id === me().id ? '' : `<button class="btn ghost sm pau" data-id="${E(p.id)}">Pause</button>`}`}</span></div></li>`; };
  el.innerHTML = head(`${leads ? `<a class="btn y sm" href="#my/school/office">${ico('chart')} Whole school</a>` : heads.map(d => `<a class="btn y sm" href="#my/school/office/${E(d.id)}">${ico('chart')} ${E(d.name)}</a>`).join('')}${SA ? `<button class="btn ghost sm addt">${ico('plus')} Add teachers</button>` : ''}`) +
    D.panel('Who leads the school', lead.length ? `<div class="offlead">${lead.map(p => `<div><small>${E(officeOf(p))}</small><b>${E(p.full_name)}</b></div>`).join('')}</div>` : D.empty(SA ? 'Nobody has an office yet. Press Change next to a person to make them the director or the principal.' : 'The school’s admins have not set this yet.')) +
    D.panel('Departments', S.departments.length ? `<div class="secgrid">${S.departments.map(d => { const n = staff.filter(p => p.department_id === d.id).length; return `<div class="seccard"><b>${E(d.name)}</b><small class="muted">${ico('user')} <span><span>Head:</span> ${d.head_id && name(d.head_id) ? E(name(d.head_id)) : '<span>not set</span>'}</span></small><small class="muted">${ico('users')} ${n} ${n === 1 ? 'teacher' : 'teachers'}</small>
        <div class="row tight">${leads || d.head_id === me().id ? `<a class="btn ghost sm" href="#my/school/office/${E(d.id)}">Open</a>` : ''}${SA ? `<button class="btn ghost sm dep" data-id="${E(d.id)}">Edit</button>` : ''}</div></div>`; }).join('')}</div>` : D.empty(SA ? 'Group teachers by department, for example Science or Languages, and choose a head for each.' : 'No departments yet.'), SA ? `<button class="btn ghost sm addd">${ico('plus')} Add a department</button>` : '') +
    D.panel('Everyone on the staff', `${staff.length > 8 ? '<input type="search" class="stq" placeholder="Search names" aria-label="Search names">' : ''}<ul class="drows stl">${staff.map(line).join('')}</ul>`) +
    (SA ? '<p class="note">A paused person can still sign in, but sees only a waiting page. Their classes and marks stay as they are, and Restore opens the account again.</p>' : '');
  const find = b => staff.find(p => p.id === b.dataset.id), on = (c, f) => el.querySelectorAll(c).forEach(b => b.onclick = () => f(b));
  on('.off', b => { const p = find(b);
    K().dialog(E(p.full_name), `<label>Office<select name="office">${Object.entries(OFFICES).map(([k, t]) => `<option value="${k}" ${p.office === k ? 'selected' : ''}>${t}</option>`).join('')}</select></label>
      <label>Title shown <small class="muted">(optional)</small><input name="title" maxlength="80" placeholder="e.g. Physics teacher" value="${E(p.title)}"></label>
      <label>Department<select name="department_id"><option value="">None</option>${S.departments.map(d => `<option value="${E(d.id)}" ${p.department_id === d.id ? 'selected' : ''}>${E(d.name)}</option>`).join('')}</select></label>
      <label class="check"><input type="checkbox" name="on_leave" ${p.status === 'leave' ? 'checked' : ''}> On leave</label>
      <p class="note">A director, principal or vice principal sees the whole school. To let someone change settings and people too, make them a school admin in People.</p>`, 'Save',
      { submit: f => store().saveSchoolStaff({ ...K().form(f, ['office', 'title', 'department_id', 'on_leave']), user_id: p.id }) }); });
  on('.pau', async b => { const p = find(b); if (await ui.confirm(`Pause ${p.full_name}? They can no longer open classes, marks or students until you restore the account.`, 'Pause', true)) act(() => store().pauseSchoolStaff(p.id, true), 'Paused'); });
  on('.res', b => act(() => store().pauseSchoolStaff(b.dataset.id, false), 'Restored'));
  const dep = d => K().dialog(d ? 'Edit the department' : 'Add a department', `<label>Name<input name="name" required maxlength="60" placeholder="e.g. Science" value="${E(d ? d.name : '')}"></label>
      <label>Head of department<select name="head_id"><option value="">Not set</option>${staff.filter(p => p.status !== 'paused').map(p => `<option value="${E(p.id)}" ${d && d.head_id === p.id ? 'selected' : ''}>${E(p.full_name)}</option>`).join('')}</select></label>
      <p class="note">The head sees the marks and progress of the teachers in the department.</p>${d ? '<button type="button" class="btn ghost sm danger del">Delete this department</button>' : ''}`, 'Save',
      { onOpen: (f, m) => { const x = f.querySelector('.del'); if (x) x.onclick = async () => { if (await ui.confirm(`Delete “${d.name}”? Its teachers stay in the school.`, 'Delete', true)) { m.close(); act(() => store().deleteDepartment(d.id), 'Deleted'); } }; },
        submit: f => store().saveDepartment({ ...K().form(f, ['name', 'head_id']), id: d && d.id, school_id: sc.id }) });
  on('.addd', () => dep(null)); on('.dep', b => dep(S.departments.find(d => d.id === b.dataset.id))); on('.addt', () => STEM.addUsersDialog('teacher'));
  const q = el.querySelector('.stq'); if (q) q.oninput = () => el.querySelectorAll('.stl li').forEach(x => { x.hidden = !x.dataset.q.includes(q.value.toLowerCase().trim()); });
});

/* =================================================================== The whole school, or one department */
const marksCell = x => x.expected ? `${x.entered} of ${x.expected} ${D.bar(Math.min(100, share(x.entered, x.expected)))}` : '<span class="muted">No tests yet</span>';
add('office', async (el, u, rest = []) => {
  const sc = K().needSchool(el); if (!sc) return;
  let dep = rest[0] || null, S = { staff: [], departments: [] };
  const head = (t = 'Whole school', sub = 'Attendance, marks and results across every section and teacher.') => D.head(E(t), sub, `<a class="btn ghost sm" href="#my/school/staff">${ico('users')} Staff and offices</a>`);
  el.innerHTML = head() + ui.loading;
  let O; try {
    S = await store().schoolStaff(sc.id); const mine = S.staff.find(x => x.user_id === me().id) || {};
    if (!dep && !sc.admin && !LEADERS.includes(mine.office)) { const d = S.departments.find(x => x.head_id === me().id); if (d) dep = d.id; }   // a head of department lands on their own
    O = await store().schoolOffice(sc.id, dep);
  } catch (e) { return failed(el, head(), e); }
  if (!el.isConnected) return;
  const teacher = id => (O.staff.find(x => x.id === id) || {}).full_name || '', sum = k => O.staff.reduce((n, x) => n + x[k], 0), D0 = dep && O.departments[0];
  const table = (cols, rows, none) => `<div class="scroll">${ui.table(cols, rows, none)}</div>`;
  const marked = (O.sections || []).reduce((n, x) => n + x.marked, 0), here = (O.sections || []).reduce((n, x) => n + x.here, 0), m = share(sum('entered'), sum('expected'));
  const late = O.staff.filter(x => x.classes && x.expected && x.entered < x.expected / 2), untaken = (O.sections || []).filter(x => x.students && !x.marked);
  el.innerHTML = head(D0 ? D0.name : undefined, D0 ? 'The teachers of this department, their classes and the marks they have entered.' : undefined) +
    `<p class="muted">${O.term ? `<span>Term:</span> <b>${E(O.term.name)}</b> <span>until ${E(ui.fmtDate(O.term.ends_on))}</span>` : `<span>No term is set, so all marks are counted.</span> ${sc.admin ? '<a href="#my/school/year">Add the terms</a>' : ''}`}</p>` +
    D.stats(D0 ? [{ label: 'Teachers', value: O.staff.length, icon: 'users' }, { label: 'Classes', value: O.classes.length, icon: 'school' }, { label: 'Marks entered', value: m == null ? '—' : m + '%', icon: 'check' }]
      : [{ label: 'Students', value: O.students, icon: 'user', href: '#my/school/people' }, { label: 'Teachers', value: O.staff.length, icon: 'users', href: '#my/school/staff' }, { label: 'In class today', value: marked ? share(here, marked) + '%' : '—', icon: 'clock' }, { label: 'Marks entered', value: m == null ? '—' : m + '%', icon: 'check' }, ...(O.waiting && sc.admin ? [{ label: 'Waiting to join', value: O.waiting, icon: 'inbox', tone: 'var(--warn)', href: '#my/school/people' }] : [])]) +
    (untaken.length || late.length ? D.panel('Needs attention', `<ul class="drows">${untaken.length ? `<li><div><span class="rtext"><b>Attendance not taken today</b><small>${untaken.map(x => E(x.name)).join(', ')}</small></span></div></li>` : ''}${late.length ? `<li><div><span class="rtext"><b>Less than half of the marks entered</b><small>${late.map(x => E(x.full_name)).join(', ')}</small></span></div></li>` : ''}</ul>`) : '') +
    (D0 ? '' : D.panel('Sections', table([{ h: 'Section', v: x => `<a href="#my/school/section/${E(x.id)}"><b>${E(x.name)}</b></a>` }, { h: 'Homeroom teacher', v: x => E(x.homeroom || '—') }, { h: 'Students', v: x => x.students },
      { h: 'Today', v: x => x.marked ? `${x.here} of ${x.marked} here` : '<span class="muted">Not taken</span>' }, { h: 'Results published', v: x => x.students ? `${x.published} of ${x.students}` : '—' }], O.sections, 'No sections yet.'))) +
    (!D0 && O.departments.length ? D.panel('Departments', `<div class="secgrid">${O.departments.map(d => `<a class="seccard" href="#my/school/office/${E(d.id)}"><b>${E(d.name)}</b><small class="muted">${ico('user')} <span><span>Head:</span> ${d.head_id ? E(teacher(d.head_id)) : '<span>not set</span>'}</span></small><small class="muted">${ico('users')} ${d.staff} ${d.staff === 1 ? 'teacher' : 'teachers'}</small></a>`).join('')}</div>`) : '') +
    D.panel('Teachers', table([{ h: 'Name', v: x => `<b>${E(x.full_name)}</b>${x.status === 'leave' ? ' ' + D.chip('On leave', 'amber') : ''}<br><small class="muted">${E(officeOf(x))}</small>` }, { h: 'Classes', v: x => x.classes }, { h: 'Marks entered', v: marksCell }, { h: 'Last mark', v: x => x.last_mark ? E(ui.fmtDate(x.last_mark)) : '—' }], O.staff, 'No teachers in this department yet.')) +
    D.panel('Classes', table([{ h: 'Class', v: x => `<b>${E(x.name)}</b><br><small class="muted">${E(teacher(x.teacher_id))}</small>` }, { h: 'Students', v: x => x.students }, { h: 'Marks entered', v: marksCell }, { h: 'Average', v: x => `<b>${pct(x.average)}</b>` }], O.classes, 'No classes yet.'), O.classes.length ? '<button class="btn ghost sm csv">Download as CSV</button>' : '');
  const c = el.querySelector('.csv'); if (c) c.onclick = () => ui.download('school-classes.csv', ui.csv([['Class', 'Teacher', 'Students', 'Tests and tasks', 'Marks entered', 'Marks expected', 'Average %'], ...O.classes.map(x => [x.name, teacher(x.teacher_id), x.students, x.tasks, x.entered, x.expected, x.average ?? ''])]));
});

/* =================================================================== One section's page */
const ST = { present: ['Present', 'green'], late: ['Late', 'amber'], absent: ['Absent', 'red'], excused: ['Excused', ''] };
const pupilSection = async el => {
  const head = (t = 'My section') => D.head(E(t), 'Your results this term and today’s attendance.'); el.innerHTML = head() + ui.loading;
  let x; try { x = await store().mySection(); } catch (e) { return failed(el, head(), e); }
  if (!x) { el.innerHTML = head() + D.empty('You are not in a section yet. Your school puts students in sections such as 9A.'); return; }
  el.innerHTML = head(x.name) + D.panel('This section', `<dl class="kv"><dt>Homeroom teacher</dt><dd>${E(x.homeroom || '—')}</dd><dt>Students</dt><dd>${x.students}</dd><dt>Today</dt><dd>${x.today ? D.chip(...ST[x.today]) : '<span class="muted">Not taken yet</span>'}</dd>${x.term ? `<dt>Term</dt><dd>${E(x.term)}</dd>` : ''}</dl>`) +
    D.panel('My results so far', `<div class="scroll">${ui.table([{ h: 'Class', v: c => `<b>${E(c.name)}</b><br><small class="muted">${E(c.teacher || '')}</small>` }, { h: 'Marks entered', v: c => `${c.marked} of ${c.total}` }, { h: 'Result', v: c => `<b>${pct(c.percent)}</b>` }], x.classes, 'You are not in a class yet.')}</div>`, '<a href="#my/academy/reportcards">Report cards</a>');
};
let pickT = '';
add('section', async (el, u, rest = []) => {
  if (me() && me().role === 'student') return pupilSection(el);
  const sc = K().needSchool(el); if (!sc) return;
  const head = (acts = '') => D.head('Section portal', 'One section’s students, their results in every class, and codes that open the results.', acts);
  el.innerHTML = head() + ui.loading;
  const [secs, terms] = await Promise.all([safe(() => store().listSections(sc.id), []), safe(() => store().listTerms(sc.id), [])]);
  if (!secs.length || !terms.length) { el.innerHTML = head() + D.empty(!secs.length ? 'There are no sections yet.' : 'The school’s terms are not set yet.', sc.admin ? `<a class="btn y sm" href="#my/school/${!secs.length ? 'sections' : 'year'}">${!secs.length ? 'Set up sections' : 'Add the terms'}</a>` : ''); return; }
  const sec = secs.find(s => s.id === rest[0]) || secs.find(s => s.homeroom_teacher === me().id) || secs.find(s => !s.archived) || secs[0], term = terms.find(t => t.id === pickT) || K().pickTerm(terms);
  const gives = sc.admin || sec.homeroom_teacher === me().id;
  let cards = await safe(() => store().reportCardsFor(term.id, sec.id), null);
  if (!cards) { cards = {}; for (let i = 0; i < sec.members.length; i += 6) await Promise.all(sec.members.slice(i, i + 6).map(async id => { cards[id] = await safe(() => store().reportCard(id, term.id), null); })); }
  const [classes, state] = await Promise.all([safe(() => store().listClasses(), []), gives ? store().resultCodeState(term.id, sec.id).catch(e => e) : null]);
  if (!el.isConnected) return;
  const rows = sec.members.map(id => ({ id, rc: cards[id] })).filter(x => x.rc).sort((a, b) => a.rc.student.full_name.localeCompare(b.rc.student.full_name)), cols = [...new Set(rows.flatMap(x => x.rc.subjects.map(s => s.class)))].sort();
  const done = rows.filter(x => x.rc.published).length, codes = state && !(state instanceof Error) ? Object.values(state) : [], opened = codes.filter(c => c.opened).length;
  const cell = (x, c) => { const s = x.rc.subjects.find(y => y.class === c); return s ? `<td class="${s.percent == null ? 'none' : ''}">${pct(s.percent)}</td>` : '<td class="none"></td>'; };
  el.innerHTML = head(`<a class="btn ghost sm att" href="#my/academy/attendance">${ico('clock')} Attendance</a><a class="btn ghost sm" href="#my/school/reportcards">${ico('award')} Report cards</a>`) +
    `<div class="filters"><label class="fpick">Section <select class="ps">${secs.map(s => `<option value="${E(s.id)}" ${s === sec ? 'selected' : ''}>${E(s.name)}</option>`).join('')}</select></label><label class="fpick">Term <select class="pt">${K().termOpts(terms, term)}</select></label></div>` +
    D.panel('Results in every class', rows.length ? `<p class="note secnote">${cols.length ? 'Press a class name to enter its marks.' : 'These students are not in a class yet.'}</p><div class="scroll" tabindex="0" role="region" aria-label="Results in every class"><table class="secmarks"><thead><tr><th scope="col">Student</th>${cols.map(c => { const k = classes.find(x => x.name === c); return `<th scope="col">${k ? `<button class="gb" data-id="${E(k.id)}">${E(c)}</button>` : E(c)}</th>`; }).join('')}<th scope="col">Overall</th><th scope="col">Attendance</th></tr></thead><tbody>${rows.map(x => { const a = STEM.attendancePercent(x.rc.attendance);
      return `<tr><td><b>${E(x.rc.student.full_name)}</b></td>${cols.map(c => cell(x, c)).join('')}<td><b>${pct(avg(x.rc.subjects.map(s => s.percent)))}</b></td><td>${a == null ? '—' : a + '%'}</td></tr>`; }).join('')}</tbody></table></div>` : D.empty('No students in this section yet.', sc.admin ? '<a class="btn sm" href="#my/school/sections">Add students</a>' : '')) +
    (!gives || !rows.length ? '' : D.panel('Results with a code', state instanceof Error ? `<p class="muted">${E(ui.err(state))}</p>` : `<div class="rcodes"><p>Print a slip for each student. The code on it opens that student’s results for this term, without an account.</p>
      <dl class="kv"><dt>Codes given</dt><dd>${codes.length} of ${rows.length}</dd><dt>Opened</dt><dd>${opened}</dd><dt>Report cards published</dt><dd>${done} of ${rows.length}</dd></dl>
      ${done < rows.length ? '<p class="note">A code shows the results only after the school publishes the report card.</p>' : ''}
      <div class="row tight"><button class="btn y sm mk">${ico('file')} ${codes.length ? 'Make new codes' : 'Make codes and print'}</button>${codes.length ? '<button class="btn ghost sm cx">Cancel all codes</button>' : ''}</div></div>`));
  const go = id => { STEM.at.hash = '#my/school/section/' + id; };
  el.querySelector('.ps').onchange = e => go(e.target.value); el.querySelector('.pt').onchange = e => { pickT = e.target.value; again(); };
  el.querySelector('.att').onclick = () => { try { sessionStorage.setItem('branaSection', sec.id); } catch (e) {} };
  el.querySelectorAll('.gb').forEach(b => b.onclick = () => K().openGradebook(b.dataset.id, term.id));
  const mk = el.querySelector('.mk'), cx = el.querySelector('.cx');
  if (mk) mk.onclick = async () => { if (codes.length && !await ui.confirm('Make new codes for this section? The old slips stop working.', 'Make new codes')) return;
    mk.disabled = true; try { const list = await store().makeResultCodes(term.id, sec.id); again(); setTimeout(() => showCodes(sc, sec, term, list), 60); } catch (e) { ui.toast(ui.err(e), 'bad'); mk.disabled = false; } };
  if (cx) cx.onclick = async () => { if (await ui.confirm('Cancel all codes of this section? The slips stop working.', 'Cancel all codes', true)) act(() => store().cancelResultCodes(term.id, sec.id), 'Cancelled'); };
});
const showCodes = (sc, sec, term, list) => {
  const site = (location.protocol.startsWith('http') && !/^(localhost|127\.)/.test(location.host) ? location.host : 'supademy.com') + STEM.at.path('results');
  const m = ui.modal(`<h3>${E(sec.name)}: ${E(term.name)}</h3><p class="note">Print these now. The codes are not shown again, but you can always make new ones.</p><ul class="codelist">${list.map(x => `<li><span>${E(x.full_name)}</span><code>${E(x.code)}</code></li>`).join('')}</ul><div class="row end"><button class="btn ghost sm cl">Close</button><button class="btn y sm pr">${ico('file')} Print slips</button></div>`, { wide: true });
  m.el.querySelector('.cl').onclick = m.close;
  m.el.querySelector('.pr').onclick = () => K().printSheet(`<div class="slips">${list.map(x => `<div class="slip"><b>${E(sc.name)}</b><span>${E(x.full_name)}, ${E(sec.name)}</span><span>${E(term.name)}</span><code>${E(x.code)}</code><span>Open ${E(site)} and type this code. Keep it private.</span></div>`).join('')}</div>`);
};

/* =================================================================== Results with a code: for everybody, also without an account */
const resultHTML = r => { const s = r.school, a = r.attendance, n = a.present + a.late + a.absent + a.excused;
  return `<article class="rcard" style="--sc:${/^#[0-9a-f]{6}$/i.test(s.color || '') ? s.color : '#1d4ed8'}"><header class="rchead">${s.logo ? `<img src="${E(s.logo)}" alt="">` : `<span class="rclogo">${E((s.name || '?').charAt(0))}</span>`}<div><h2>${E(s.name)}</h2><p>${E(r.term.name)}</p></div></header>
    <dl class="rcinfo"><div><dt>Student</dt><dd>${E(r.student.name)}</dd></div><div><dt>Section</dt><dd>${E(r.student.section || r.student.grade || '—')}</dd></div><div><dt>Overall</dt><dd><b>${pct(avg(r.subjects.map(x => x.percent)))}</b></dd></div></dl>
    <table class="rctable"><thead><tr><th>Class</th><th>Result</th></tr></thead><tbody>${r.subjects.length ? r.subjects.map(x => `<tr><td><b>${E(x.class)}</b></td><td><b>${pct(x.percent)}</b></td></tr>`).join('') : '<tr><td colspan="2" class="muted">No marks for this term yet.</td></tr>'}</tbody></table>
    <div class="rcatt"><b>Attendance this term</b><span>${n ? `<span>${a.present} present</span>, <span>${a.late} late</span>, <span>${a.absent} absent</span>, <span>${a.excused} excused</span>` : '<span>Not recorded.</span>'}</span></div></article>`; };
STEM.resultsPage = el => {
  el.innerHTML = ui.band('Check results', 'Type the code from the slip your school gave you. You do not need an account.') + `<div class="band"><div class="wrap narrow"><form class="card rescode"><label>Results code<input name="c" required maxlength="20" placeholder="XXXX-XXXX-XXXX" autocomplete="off" autocapitalize="characters" spellcheck="false"></label><button class="btn y" type="submit">Show the results</button><p class="formmsg" aria-live="polite"></p></form><div class="resout" aria-live="polite"></div></div></div>`;
  const f = el.querySelector('form'), msg = f.querySelector('.formmsg'), out = el.querySelector('.resout'), ok = f.querySelector('button');
  f.onsubmit = async e => { e.preventDefault(); ok.disabled = true; msg.textContent = 'Looking…'; out.innerHTML = '';
    try { const r = await store().checkResult(f.c.value); msg.textContent = ''; out.innerHTML = `${resultHTML(r)}<div class="row end"><button class="btn ghost sm pr">${ico('file')} Print or save as PDF</button></div>`;
      out.querySelector('.pr').onclick = async () => { await STEM.loadScript('assets/js/space/school-admin.js'); K().printSheet(resultHTML(r)); }; }
    catch (er) { msg.textContent = ui.err(er); } finally { ok.disabled = false; } };
};
})();
