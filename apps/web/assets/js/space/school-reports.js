/* Marks on their way up the school, on one page: a teacher hands in a class, the homeroom teacher sees what is missing in the section, the head
   of the department checks, and the director reads the department's report. Each person sees only the parts that are theirs, with one button on
   each line. Also here: "Waiting for you" on the school's first page, and setting up a term's tests in one go (used by the gradebook).
   Loaded by staff-pages.js. The database decides every rule: *_supademy_school_reports.sql. */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, ico = STEM.ico, K = () => STEM.schoolKit, store = () => STEM.officeStore();
const css = document.createElement('style'); css.textContent = `
.rplist{list-style:none;margin:0;padding:0}.rplist>li{display:grid;grid-template-columns:minmax(170px,1.3fr) minmax(170px,1fr) minmax(130px,auto) minmax(118px,auto);gap:6px 18px;align-items:center;padding:12px 10px}
.rplist>li+li{border-top:1px solid var(--line)}.rplist>li>*{min-width:0}.rplist .act{justify-self:end}.rplist small{color:var(--mut);display:block}
.rplist .nm{border:0;background:none;padding:0;min-height:32px;font:inherit;font-weight:600;color:var(--link,var(--brand));text-align:start;cursor:pointer;text-decoration:underline;text-underline-offset:3px}
.rpnote{grid-column:1/-1;margin:0;padding-inline-start:12px;border-inline-start:3px solid var(--line);overflow-wrap:anywhere}
.rpfoot{display:flex;flex-wrap:wrap;gap:10px 16px;align-items:center;justify-content:space-between;padding:12px 10px 6px;border-top:1px solid var(--line)}.rpfoot p{margin:0}
.rpset{width:100%;border-collapse:collapse}.rpset th{font-size:13px;font-weight:600;color:var(--mut);text-align:start;padding:4px 6px}.rpset td{padding:5px 6px}.rpset td:first-child{width:36%}.rpset input{width:100%;min-width:0}
.rpcls{border:0;padding:0;margin:0;display:grid;gap:4px}.rpcls legend{font-weight:600;padding:0}
@media(max-width:720px){.rplist>li{grid-template-columns:1fr auto;padding:14px 8px}.rplist .pg{grid-column:1/-1;grid-row:2}.rplist .rpst{justify-self:end}.rplist .act{grid-column:1/-1;justify-self:stretch}.rplist .act .btn{width:100%;justify-content:center;min-height:44px}.rplist .act:empty{display:none}}`;
document.head.appendChild(css);

const KINDS = { assignment: 'Assignments', quiz: 'Quizzes', test: 'Tests', exam: 'Exams', project: 'Projects', lab: 'Lab work', other: 'Other' };
const STATUS = { open: ['Not handed in', ''], submitted: ['Handed in', 'amber'], approved: ['Approved', 'green'], returned: ['Sent back', 'red'] };
const missing = c => Math.max(0, c.expected - c.entered), again = () => STEM.route({ keepScroll: true });
const kindsLine = c => Object.keys(KINDS).filter(k => c.kinds[k]).map(k => `<span>${KINDS[k]}</span> ${c.kinds[k].tasks}`).join(', ');
const progress = c => c.expected ? `<span>${Math.min(c.entered, c.expected)} of ${c.expected}</span> ${D.bar(Math.min(100, Math.round(100 * c.entered / c.expected)))}` : '';
const chip = c => c.changed ? D.chip('Changed since', 'amber') : D.chip(...STATUS[c.status]);
const run = async (b, f, said) => { b.disabled = true; try { await f(); ui.toast(said); again(); } catch (e) { ui.toast(ui.err(e), 'bad'); b.disabled = false; } };
// a window with its own buttons: [label, class, what it does, what it says after]
const ask = (title, body, buttons) => {
  const m = ui.modal(`<h3>${title}</h3><form class="stackform dlg">${body}<p class="formmsg" aria-live="polite"></p><div class="row end">${buttons.map((b, i) => `<button type="button" class="btn ${b[1]}" data-i="${i}">${b[0]}</button>`).join('')}</div></form>`);
  const f = m.el.querySelector('form'), msg = f.querySelector('.formmsg'); f.onsubmit = e => e.preventDefault();
  f.querySelectorAll('[data-i]').forEach(b => b.onclick = async () => { const x = buttons[b.dataset.i]; b.disabled = true; msg.textContent = '';
    try { await x[2](f); m.close(); ui.toast(x[3]); again(); } catch (e) { msg.textContent = ui.err(e); b.disabled = false; } });
  return m;
};
const summary = c => `<dl class="kv">${Object.keys(KINDS).filter(k => c.kinds[k]).map(k => `<dt><span>${KINDS[k]}</span> (${c.kinds[k].tasks})</dt><dd><span>${Math.min(c.kinds[k].entered, c.kinds[k].tasks * c.students)} of ${c.kinds[k].tasks * c.students}</span> <span>marks</span></dd>`).join('')}<dt>Class average</dt><dd>${c.average == null ? '—' : +c.average + '%'}</dd></dl>`;

/* ---------- the windows ---------- */
const handIn = (c, term) => ask(E(c.name), `<p class="muted">${E(term.name)}</p>${summary(c)}${missing(c) ? `<p class="note">${missing(c)} marks are missing. You can hand in now and again later.</p>` : ''}
    <label><span>Note</span> <small class="muted">(optional)</small><textarea name="note" rows="2" maxlength="500">${E(c.note)}</textarea></label><p class="note">The head of your department checks the marks, and the homeroom teachers see that they are in.</p>`,
  [['Hand in', 'y', f => store().handInMarks(c.id, term.id, f.note.value), 'Handed in']]);
const check = (c, term) => ask(E(c.name), `<p class="muted">${E(c.teacher)}, ${E(term.name)}</p>${summary(c)}${missing(c) ? `<p class="note">${missing(c)} marks are missing.</p>` : ''}${c.note ? `<p class="rpnote">${E(c.note)}</p>` : ''}
    <label><span>What needs to change</span> <small class="muted">(to send it back)</small><textarea name="note" rows="2" maxlength="500"></textarea></label>`,
  [['Send back', 'ghost', f => store().reviewMarks(c.id, term.id, false, f.note.value), 'Sent back'], ['Approve', 'y', f => store().reviewMarks(c.id, term.id, true, ''), 'Approved']]);
const sendReport = (d, term) => ask(E(d.name), `<p class="muted">${E(term.name)}</p><label>What should the director know?<textarea name="note" rows="4" maxlength="1000">${E((d.report || {}).note || '')}</textarea></label><p class="note">The numbers of every class go with the report.</p>`,
  [['Send the report', 'y', f => store().sendDepartmentReport(d.id, term.id, f.note.value), 'Report sent']]);
STEM.handInClass = async (schoolId, classId, termId) => { const r = await store().schoolReports(schoolId, termId), c = (r.mine || []).find(x => x.id === classId); if (!c) throw new Error('Only the teacher of the class can hand in its marks'); handIn(c, r.term); };

/* ---------- one line for each class ---------- */
const line = (c, who) => {
  const own = who === 'mine', last = c.submitted_at && own ? `<small>${E(ui.fmtDate(c.submitted_at))}</small>` : '', b = (cls, t, k = 'ghost') => `<button class="btn ${k} sm ${cls}" data-id="${E(c.id)}">${t}</button>`;
  const act = own ? (!c.tasks ? b('setup', 'Set up the marks') : c.status === 'open' ? b('hand', 'Hand in', missing(c) ? 'ghost' : 'y') : c.status === 'returned' || c.changed ? b('hand', 'Hand in again', 'y') : '')
    : who === 'check' && c.status === 'submitted' ? b('chk', 'Check', 'y') : ['open', 'returned'].includes(c.status) && c.teacher_id !== STEM.state.user.id ? (c.reminded ? '<small>Reminded today</small>' : b('rem', 'Remind')) : '';
  return `<li><div><button class="nm" data-id="${E(c.id)}">${E(c.name)}</button>${own ? '' : `<small>${E(c.teacher || '—')}</small>`}</div><div class="pg">${c.tasks ? `${progress(c)}<small>${kindsLine(c)}</small>` : '<small>No tests yet</small>'}</div><div class="rpst">${chip(c)}${last}</div><div class="act">${act}</div>${own && c.status === 'returned' && c.review_note ? `<p class="rpnote">${E(c.review_note)}</p>` : ''}</li>`;
};
const list = (l, who, none) => l.length ? `<ul class="rplist">${l.map(c => line(c, who)).join('')}</ul>` : D.empty(none);
const toCheck = l => l.filter(c => c.status === 'submitted' && !c.changed && c.teacher_id !== STEM.state.user.id);
const allButton = (l, key) => toCheck(l).length > 1 ? `<button class="btn ghost sm all" data-key="${E(key)}">Approve all handed in</button>` : '';
const reportLine = r => !r ? '<span class="muted">Report not sent yet</span>' : `${r.read_at ? D.chip('Report read', 'green') : D.chip('Report sent', 'amber')} <span class="muted">${E(ui.fmtDate(r.sent_at))}</span>`;
let pick = '';
STEM.schoolPages['school/reports'] = async (el, u, rest = []) => {
  const sc = K().needSchool(el); if (!sc) return;
  const dep = rest[0] || null, head = (t = 'Marks and reports', acts = '') => D.head(E(t), 'Teachers hand in their marks, heads of department check them, and the director reads the reports.', acts), back = '<a class="btn ghost sm" href="#my/school/reports">All departments</a>';
  el.innerHTML = head() + ui.loading;
  let R, terms; try { [R, terms] = await Promise.all([store().schoolReports(sc.id, pick, dep), D.safe(() => store().listTerms(sc.id), [])]); } catch (e) { pick = ''; el.innerHTML = head() + D.empty(E(ui.err(e)), '<a class="btn" href="#my/school">Back to my school</a>'); return; }
  if (!el.isConnected) return;
  if (!R.term) { el.innerHTML = head() + D.empty('The school’s terms are not set yet.', sc.admin ? '<a class="btn y sm" href="#my/school/year">Add the terms</a>' : ''); return; }
  const term = R.term, checks = {}, all = [], keep = l => { all.push(...l); return l; };
  const department = (d, maySend) => { checks[d.id] = keep(d.classes); const ready = d.classes.filter(c => c.status === 'approved').length;
    return D.panel(`<span>${E(d.name)}</span>`, list(d.classes, 'check', 'No classes yet.') + (d.report && d.report.note ? `<p class="rpnote">${E(d.report.note)}</p>` : '') +
      `<div class="rpfoot"><p><span>${ready} of ${d.classes.length} approved</span></p><p>${reportLine(d.report)}</p>${maySend ? `<button class="btn ${ready === d.classes.length && !d.report ? 'y' : 'ghost'} sm send" data-id="${E(d.id)}">${d.report ? 'Send again' : 'Send the report'}</button>` : ''}</div>`, allButton(d.classes, d.id)); };
  const parts = [];
  if (dep) parts.push(department(R.department, R.department.head_id === u.id));
  else {
    if (R.leader) { checks.others = keep(R.others);
      parts.push(D.stats([{ label: 'Classes', value: R.total, icon: 'school' }, { label: 'Handed in', value: R.handed, icon: 'inbox' }, { label: 'Approved', value: R.approved, icon: 'check' }]));
      if (R.departments.length) parts.push(D.panel('Departments', `<ul class="rplist">${R.departments.map(d => `<li><div><a class="nm" href="#my/school/reports/${E(d.id)}">${E(d.name)}</a><small>${E(d.head)}</small></div><div class="pg"><span>${d.handed} of ${d.total} handed in</span> ${D.bar(d.total ? Math.round(100 * d.handed / d.total) : 0)}<small><span>${d.approved} of ${d.total} approved</span></small></div><div class="rpst">${reportLine(d.report)}</div><div class="act">${d.report ? `<button class="btn ${d.report.read_at ? 'ghost' : 'y'} sm read" data-id="${E(d.id)}">Read the report</button>` : ''}</div></li>`).join('')}</ul>`));
      if (R.others.length) parts.push(D.panel('Classes you check', `<p class="note secnote">Classes of teachers without a head of department, and the heads’ own classes.</p>` + list(R.others, 'check', ''), allButton(R.others, 'others')));
      if (R.sections.length) parts.push(D.panel('Sections', `<ul class="rplist">${R.sections.map(s => `<li><div><a class="nm" href="#my/school/section/${E(s.id)}">${E(s.name)}</a><small>${E(s.homeroom || '—')}</small></div><div class="pg">${s.total ? `<span>${s.handed} of ${s.total} handed in</span> ${D.bar(Math.round(100 * s.handed / s.total))}` : '<small>No classes yet.</small>'}</div><div class="rpst"></div><div class="act"></div></li>`).join('')}</ul>`)); }
    if (R.heads.length) parts.unshift(...R.heads.map(d => department(d, true)));
    parts.unshift(...R.homeroom.filter(s => s.classes.length).map(s => D.panel(`<span>Homeroom</span> ${E(s.name)}`, list(keep(s.classes), 'homeroom', 'These students are not in a class yet.'), `<a class="btn ghost sm" href="#my/school/section/${E(s.id)}">Results</a>`)));
    if (R.mine.length || !parts.length) parts.unshift(D.panel('Your classes', list(keep(R.mine), 'mine', 'You have no classes in this school yet.')));
  }
  el.innerHTML = head(dep ? R.department.name : undefined, dep ? (R.leader ? back : '') : '') + (terms.length > 1 ? `<div class="filters"><label class="fpick">Term <select class="pt">${K().termOpts(terms, term)}</select></label></div>` : `<p class="muted">${E(term.name)}</p>`) + parts.join('');
  const by = b => all.find(c => c.id === b.dataset.id), on = (s, f) => el.querySelectorAll(s).forEach(b => b.onclick = () => f(b)), mine = b => (R.mine || []).find(c => c.id === b.dataset.id) || by(b);
  const pt = el.querySelector('.pt'); if (pt) pt.onchange = () => { pick = pt.value; again(); };
  on('button.nm', b => K().openGradebook(b.dataset.id, term.id)); on('.hand', b => handIn(mine(b), term)); on('.setup', b => setup(mine(b), term, R.mine));
  on('.chk', b => check(by(b), term)); on('.rem', b => run(b, () => store().remindMarks(b.dataset.id, term.id), 'Reminder sent'));
  on('.send', b => sendReport(dep ? R.department : R.heads.find(d => d.id === b.dataset.id), term));
  on('.all', async b => { const l = toCheck(checks[b.dataset.key]), k = l.filter(missing).length; if (await ui.confirm(k ? `Approve the marks of ${l.length} classes? In ${k} of them, marks are missing.` : `Approve the marks of ${l.length} classes?`, 'Approve')) run(b, async () => { for (const c of l) await store().reviewMarks(c.id, term.id, true, ''); }, 'Approved'); });
  on('.read', async b => { const d = R.departments.find(x => x.id === b.dataset.id); ui.modal(`<h3>${E(d.name)}</h3><p class="muted">${E(d.report.by || '')}, ${E(ui.fmtDate(d.report.sent_at))}</p><p>${d.report.note ? E(d.report.note) : '<span class="muted">No note.</span>'}</p><p><span>${d.handed} of ${d.total} handed in</span>, <span>${d.approved} of ${d.total} approved</span></p><div class="row end"><a class="btn y sm" href="#my/school/reports/${E(d.id)}">Open the department</a></div>`);
    if (!d.report.read_at) try { await store().readDepartmentReport(d.id, term.id); d.report.read_at = 'now'; const s = b.closest('li').querySelector('.rpst'); s.innerHTML = reportLine({ ...d.report, read_at: d.report.sent_at }); b.classList.replace('y', 'ghost'); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
};

/* ---------- a term's tests in one go ---------- */
const PLAN = [['assignment', 'Assignment', 2, 10, 10], ['quiz', 'Quiz', 2, 10, 10], ['test', 'Test', 2, 20, 30], ['exam', 'Final exam', 1, 100, 50]];
const setup = STEM.setupTerm = (c, term, classes = []) => {
  const others = classes.filter(x => x.id !== c.id && !x.tasks), num = (k, f, v, max, l) => `<td><input type="number" name="${k}_${f}" min="${f === 'n' ? 0 : f === 'w' ? 0 : 1}" max="${max}" value="${v}" aria-label="${KINDS[k]}: ${l}"></td>`;
  return ask('Set up the term', `<p class="muted">${E(c.name)}, ${E(term.name)}</p><table class="rpset"><thead><tr><th></th><th>How many</th><th>Out of</th><th>Weight</th></tr></thead><tbody>${PLAN.map(([k, , n, m, w]) => `<tr><td>${KINDS[k]}</td>${num(k, 'n', n, 20, 'How many')}${num(k, 'm', m, 1000, 'Out of')}${num(k, 'w', w, 100, 'Weight')}</tr>`).join('')}</tbody></table>
      <p class="note">The weight is for all of one kind together. You can change every test later.</p>${others.length ? `<fieldset class="rpcls"><legend>Do the same for</legend>${others.map(x => `<label class="check"><input type="checkbox" name="also" value="${E(x.id)}"> ${E(x.name)}</label>`).join('')}</fieldset>` : ''}`,
    [['Create', 'y', async f => {
      const tasks = PLAN.flatMap(([k, t]) => { const v = x => +f[`${k}_${x}`].value || 0, n = Math.min(20, Math.round(v('n'))); return Array.from({ length: n }, (_, i) => ({ kind: k, title: n > 1 || k !== 'exam' ? `${t} ${i + 1}` : t, max_points: v('m'), weight: Math.round(100 * v('w') / n) / 100, term_id: term.id, due_on: '', published: true })); });
      if (!tasks.length) throw new Error('Choose at least one');
      for (const id of [c.id, ...[...f.querySelectorAll('[name=also]:checked')].map(x => x.value)]) { const have = await store().listAssessments(id); for (const t of tasks) if (!have.some(h => h.term_id === term.id && h.title === t.title)) await store().saveAssessment({ ...t, class_id: id }); }
    }, 'Created']]);
};

/* ---------- "Waiting for you" on the school's first page ---------- */
STEM.schoolWaiting = async (el, sc) => {
  const R = await store().schoolReports(sc.id); if (!el.isConnected || !R.term) return;
  const soon = new Date(R.term.ends_on) - Date.now() < 21 * 864e5, L = [], n = (l, ...s) => l.filter(c => s.includes(c.status)).length, add = (k, text, sub = '') => { if (k) L.push([text, sub]); }, late = s => n(s.classes, 'open', 'returned');
  const cls = (k, t) => `${k} ${k === 1 ? 'class' : 'classes'} ${t}`, back = n(R.mine, 'returned'), changed = R.mine.filter(c => c.changed).length, open = n(R.mine, 'open');
  add(back, cls(back, 'came back to you')); add(changed, cls(changed, 'changed after you handed in')); if (soon) add(open, cls(open, 'to hand in'), R.term.name);
  R.heads.forEach(d => { const k = d.classes.filter(c => c.status === 'submitted' && c.teacher_id !== STEM.state.user.id).length; add(k, cls(k, 'to check'), d.name); add(d.classes.length && !d.report && d.classes.every(c => c.status === 'approved'), 'Send the report of your department', d.name); });
  if (soon) R.homeroom.forEach(s => add(late(s), cls(late(s), 'not handed in'), s.name));
  if (R.leader) { const k = n(R.others, 'submitted'), r = R.departments.filter(d => d.report && !d.report.read_at); add(k, cls(k, 'to check')); add(r.length, `${r.length} ${r.length === 1 ? 'report' : 'reports'} to read`, r.map(d => d.name).join(', ')); }
  if (L.length) el.innerHTML = D.panel('Waiting for you', `<ul class="drows">${L.map(([t, s]) => `<li><a href="#my/school/reports"><span class="rtext"><b>${E(t)}</b>${s ? `<small>${E(s)}</small>` : ''}</span></a></li>`).join('')}</ul>`);
};
})();
