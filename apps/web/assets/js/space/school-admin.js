/* School administration pages:
   - My school: Academic year (terms), Sections (homerooms), School calendar, Report cards, Families
   - Academy: Gradebook and Attendance for teachers; Report cards and Attendance for students; school events in the Calendar
   - My Supademy: "My family" for students; the "My family" space for parents
   The pages only make the work easy: the database checks every rule again (see *_askolar_school_admin.sql). */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
// Loaded when one of these pages is opened: staff-pages.js keeps their places in the menus and holds what they replace
const add = (app, key, f) => { STEM.schoolPages[app + '/' + key] = f; }, before = STEM.schoolPages.before;
const me = () => STEM.state.user, school = () => STEM.state.mySchool;
const SA = () => !!school() && !!school().admin;
const today = () => new Date(Date.now() - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 10);
const dayOf = (d, n) => { const t = new Date(d + 'T12:00:00'); t.setDate(t.getDate() + n); return t.toISOString().slice(0, 10); };
const KIND = { test: 'Test', quiz: 'Quiz', assignment: 'Assignment', exam: 'Exam', project: 'Project', lab: 'Lab work', other: 'Other' };
const EVK = STEM.EVENT_KINDS, eventRow = STEM.eventRow;   // staff-pages.js
const ST = { present: ['Present', 'P', 'green'], late: ['Late', 'L', 'amber'], absent: ['Absent', 'A', 'red'], excused: ['Excused', 'E', ''] };
const gradeText = g => !g ? '' : /^\d+$/.test(String(g).trim()) ? 'grade ' + g : String(g);
const pctText = p => p == null ? '—' : (Math.round(+p * 10) / 10) + '%';
const avg = list => { const v = list.filter(x => x != null).map(Number); return v.length ? Math.round(10 * v.reduce((a, b) => a + b, 0) / v.length) / 10 : null; };
const attRate = a => STEM.attendancePercent(a);
const noSchool = el => { el.innerHTML = D.head('Not available') + D.empty('This page is for schools on Supademy. Your account is not part of a school.', '<a class="btn" href="#dashboard">Go home</a>'); };
const needSchool = (el, admin) => { const sc = school(); if (!sc) { noSchool(el); return null; }
  if (admin && !sc.admin) { el.innerHTML = D.head('Not available', 'Only the school\'s admins can change this.') + D.empty('', '<a class="btn" href="#my/school">Back to my school</a>'); return null; } return sc; };
const pickTerm = terms => terms.find(t => t.is_current) || terms.find(t => t.starts_on <= today() && t.ends_on >= today()) || terms[0] || null;
const termOpts = (terms, sel) => terms.map(t => `<option value="${E(t.id)}" ${sel && sel.id === t.id ? 'selected' : ''}>${E(t.name)}${t.is_current ? ' (current)' : ''}</option>`).join('');
const form = (f, names) => Object.fromEntries(names.map(n => [n, f.elements[n].type === 'checkbox' ? f.elements[n].checked : f.elements[n].value]));
const busy = async (btn, f) => { if (btn) btn.disabled = true; try { return await f(); } finally { if (btn) btn.disabled = false; } };
// a little in-page dialog with a form: `submit(form)` saves; on an error the dialog stays open and shows it
const dialog = (title, body, okText, { wide = false, onOpen, submit }) => {
  const m = ui.modal(`<h3>${title}</h3><form class="stackform dlg">${body}<p class="formmsg" aria-live="polite"></p><div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">${E(okText || 'Save')}</button></div></form>`, { wide });
  const f = m.el.querySelector('form'), msg = f.querySelector('.formmsg'), ok = f.querySelector('button.y');
  f.querySelector('.c').onclick = m.close;
  f.onsubmit = async e => { e.preventDefault(); ok.disabled = true; msg.textContent = 'Saving…';
    try { await submit(f); m.close(); ui.toast('Saved'); STEM.route({ keepScroll: true }); } catch (er) { msg.textContent = ui.err(er); } finally { ok.disabled = false; } };
  if (onOpen) onOpen(f, m);
};
// print one sheet (report cards, family code slips) with the page's print styles
const printSheet = html => {
  const sheet = document.createElement('div'); sheet.className = 'printsheet'; sheet.innerHTML = html;
  document.body.appendChild(sheet); document.body.classList.add('printing-report');
  const done = () => { document.body.classList.remove('printing-report'); sheet.remove(); window.removeEventListener('afterprint', done); };
  window.addEventListener('afterprint', done); setTimeout(() => { window.print(); setTimeout(done, 1500); }, 250);
};

/* =================================================================== Report card (shared) */
const cardHTML = STEM.reportCardHTML = rc => {
  const s = rc.school || {}, a = rc.attendance || {}, n = (a.present || 0) + (a.late || 0) + (a.absent || 0) + (a.excused || 0), overall = avg((rc.subjects || []).map(x => x.percent));
  return `<article class="rcard" style="--sc:${/^#[0-9a-f]{6}$/i.test(s.color || '') ? s.color : '#1d4ed8'}">
    <header class="rchead">${s.logo ? `<img src="${E(s.logo)}" alt="">` : `<span class="rclogo">${E((s.name || '?').charAt(0))}</span>`}<div><h2>${E(s.name || '')}</h2><p>Report card · ${E(rc.term.name)} <small>(${E(ui.fmtDate(rc.term.starts_on))} – ${E(ui.fmtDate(rc.term.ends_on))})</small></p></div>${rc.published ? '' : '<span class="chip2 amber rcdraft">Draft: not published</span>'}</header>
    <dl class="rcinfo"><div><dt>Student</dt><dd>${E(rc.student.full_name)}</dd></div><div><dt>Grade</dt><dd>${E(rc.student.grade || '—')}</dd></div><div><dt>Section</dt><dd>${E(rc.student.section || '—')}</dd></div><div><dt>Overall</dt><dd><b>${pctText(overall)}</b></dd></div></dl>
    <table class="rctable"><thead><tr><th>Class</th><th>Teacher</th><th>Marks entered</th><th>Result</th></tr></thead><tbody>
      ${(rc.subjects || []).length ? rc.subjects.map(x => `<tr><td><b>${E(x.class)}</b></td><td>${E(x.teacher || '')}</td><td>${x.marked} of ${x.total}</td><td><b>${pctText(x.percent)}</b></td></tr>`).join('') : '<tr><td colspan="4" class="muted">No marks for this term yet.</td></tr>'}</tbody></table>
    <div class="rcatt"><b>Attendance this term</b><span>${n ? `${a.present || 0} present · ${a.late || 0} late · ${a.absent || 0} absent · ${a.excused || 0} excused${attRate(a) != null ? ` · <b>${attRate(a)}%</b> attended` : ''}` : 'Not recorded.'}</span></div>
    ${rc.homeroom_comment ? `<div class="rccom"><b>Homeroom teacher</b><p>${E(rc.homeroom_comment)}</p></div>` : ''}
    ${rc.principal_comment ? `<div class="rccom"><b>Principal</b><p>${E(rc.principal_comment)}</p></div>` : ''}
    <footer class="rcfoot"><span>${rc.published_at ? 'Published ' + E(ui.fmtDate(rc.published_at)) : ''}</span><span>Results are the weighted average of each class's marks for the term.</span></footer></article>`;
};
const showCard = async (userId, termId) => {
  const rc = await safe(() => store().reportCard(userId, termId), null);
  if (!rc) { ui.toast('This report card is not available.', 'bad'); return; }
  const m = ui.modal(`${cardHTML(rc)}<div class="row end"><button class="btn ghost sm cl">Close</button><button class="btn y sm pr">${ico('file')} Print or save as PDF</button></div>`, { wide: true });
  m.el.querySelector('.cl').onclick = m.close; m.el.querySelector('.pr').onclick = () => printSheet(cardHTML(rc));
};
STEM.showReportCard = showCard;

/* =================================================================== My school: Academic year */
add('school', 'year', async el => {
  const sc = needSchool(el); if (!sc) return;
  const head = D.head('Academic year', 'The terms (semesters) of the school year. Marks, attendance and report cards are grouped by term.', SA() ? `<button class="btn y sm addt">${ico('plus')} Add a term</button>` : '');
  el.innerHTML = head + ui.loading;
  const terms = await safe(() => store().listTerms(sc.id), []);
  el.innerHTML = head + (terms.length ? D.panel(`${terms.length} term${terms.length === 1 ? '' : 's'}`, `<ul class="drows">${terms.map(t => `<li><div><span class="ricon" style="--tone:${t.is_current ? '#16a34a' : '#64748b'}">${ico('calendar')}</span><span class="rtext"><b>${E(t.name)}</b><small>${E(ui.fmtDate(t.starts_on))} – ${E(ui.fmtDate(t.ends_on))} · ${Math.round((Date.parse(t.ends_on) - Date.parse(t.starts_on)) / 6048e5)} weeks</small></span><span class="rside">${t.is_current ? D.chip('Current term', 'green') : ''}${SA() ? `<button class="btn ghost sm ed" data-id="${E(t.id)}">Edit</button>` : ''}</span></div></li>`).join('')}</ul>`)
    : D.empty(SA() ? 'No terms yet. Add the first term of this school year, for example “Semester 1”.' : 'The school\'s admins have not added the terms yet.', SA() ? `<button class="btn y sm addt">${ico('plus')} Add a term</button>` : '')) +
    D.panel('How terms are used', `<ul class="checks"><li>Teachers choose the term when they add a test or assignment to the <a href="#my/academy/gradebook">Gradebook</a>.</li><li><a href="#my/school/reportcards">Report cards</a> show each student's results and attendance for one term.</li><li>The <b>current</b> term is picked first everywhere.</li></ul>`);
  const edit = t => {
    dialog(t ? 'Edit the term' : 'Add a term', `<label>Name<input name="name" required maxlength="60" placeholder="e.g. Semester 1" value="${E(t ? t.name : '')}"></label>
      <div class="row2"><label>First day<input name="starts_on" type="date" required value="${E(t ? t.starts_on : '')}"></label><label>Last day<input name="ends_on" type="date" required value="${E(t ? t.ends_on : '')}"></label></div>
      <label class="check"><input type="checkbox" name="is_current" ${!t || t.is_current ? 'checked' : ''}> This is the current term</label>
      ${t ? '<p class="note">Deleting a term removes its report cards. Marks stay, without a term.</p><button type="button" class="btn ghost sm danger del">Delete this term</button>' : ''}`, 'Save',
      { onOpen: (f, m) => { const d = f.querySelector('.del'); if (d) d.onclick = async () => { if (!await ui.confirm(`Delete “${t.name}”?`, 'Delete', true)) return; try { await store().deleteTerm(t.id); m.close(); ui.toast('Deleted'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } }; },
        submit: f => store().saveTerm({ ...form(f, ['name', 'starts_on', 'ends_on', 'is_current']), id: t && t.id, school_id: sc.id }) });
  };
  el.querySelectorAll('.addt').forEach(b => b.onclick = () => edit(null));
  el.querySelectorAll('.ed').forEach(b => b.onclick = () => edit(terms.find(t => t.id === b.dataset.id)));
});

/* =================================================================== My school: Sections */
add('school', 'sections', async el => {
  const sc = needSchool(el); if (!sc) return;
  const head = D.head('Sections', 'Homeroom groups such as 9A and 9B. Each student is in one section; attendance is taken by section.', SA() ? `<button class="btn y sm adds">${ico('plus')} Add a section</button>` : '');
  el.innerHTML = head + ui.loading;
  const [secs, people] = await Promise.all([safe(() => store().listSections(sc.id), []), safe(() => store().schoolPeople(sc.id), [])]);
  const students = people.filter(p => p.role === 'student'), teachers = people.filter(p => ['teacher', 'admin'].includes(p.role));
  const placed = new Set(secs.flatMap(s => s.members)), loose = students.filter(p => !placed.has(p.id));
  const name = id => (people.find(p => p.id === id) || {}).full_name || '—';
  const grades = [...new Set(secs.map(s => s.grade || ''))];
  el.innerHTML = head + D.stats([{ label: 'Sections', value: secs.filter(s => !s.archived).length, icon: 'layers' }, { label: 'Students in a section', value: placed.size, icon: 'user', tone: 'var(--ok)' },
      { label: 'Students without a section', value: loose.length, icon: 'clock', tone: loose.length ? 'var(--warn)' : 'var(--ok)' }]) +
    (secs.length ? grades.map(g => D.panel(g ? E(gradeText(g).replace(/^grade/, 'Grade')) : 'Sections', `<div class="secgrid">${secs.filter(s => (s.grade || '') === g).map(s => `<div class="seccard${s.archived ? ' arch' : ''}"><div class="row between"><b>${E(s.name)}</b>${s.archived ? D.chip('Archived') : ''}</div>
        <small class="muted">${ico('user')} ${s.members.length} student${s.members.length === 1 ? '' : 's'}</small><small class="muted">${ico('users')} Homeroom: ${E(s.homeroom_teacher ? name(s.homeroom_teacher) : 'not set')}</small>
        <div class="row tight"><a class="btn ghost sm" href="#my/academy/attendance" data-section="${E(s.id)}">Attendance</a>${SA() ? `<button class="btn ghost sm mem" data-id="${E(s.id)}">Students</button><button class="btn ghost sm ed" data-id="${E(s.id)}">Edit</button>` : `<button class="btn ghost sm view" data-id="${E(s.id)}">Students</button>`}</div></div>`).join('')}</div>`)).join('')
      : D.empty(SA() ? 'No sections yet. Add one for each homeroom, for example 9A, 9B and 10A.' : 'The school\'s admins have not set up sections yet.', SA() ? `<button class="btn y sm adds">${ico('plus')} Add a section</button>` : '')) +
    (loose.length && secs.length ? D.panel('Students without a section', `<p class="muted">${loose.slice(0, 40).map(p => E(p.full_name) + (p.grade ? ` <small>(${E(gradeText(p.grade))})</small>` : '')).join(', ')}${loose.length > 40 ? ` and ${loose.length - 40} more` : ''}</p>${SA() ? '<p class="note">Open a section\'s <b>Students</b> to add them.</p>' : ''}`) : '');
  const edit = s => {
    dialog(s ? 'Edit the section' : 'Add a section', `<div class="row2"><label>Name<input name="name" required maxlength="30" placeholder="e.g. 9A" value="${E(s ? s.name : '')}"></label><label>Grade<input name="grade" maxlength="20" placeholder="e.g. 9" value="${E(s ? s.grade : '')}"></label></div>
      <label>Homeroom teacher<select name="homeroom_teacher"><option value="">Not set</option>${teachers.map(t => `<option value="${E(t.id)}" ${s && s.homeroom_teacher === t.id ? 'selected' : ''}>${E(t.full_name)}</option>`).join('')}</select></label>
      ${s ? `<label class="check"><input type="checkbox" name="archived" ${s.archived ? 'checked' : ''}> Archived (last year's section)</label><button type="button" class="btn ghost sm danger del">Delete this section</button>` : ''}`, 'Save',
      { onOpen: (f, m) => { const d = f.querySelector('.del'); if (d) d.onclick = async () => { if (!await ui.confirm(`Delete ${s.name}? Its attendance records are deleted too.`, 'Delete', true)) return; try { await store().deleteSection(s.id); m.close(); ui.toast('Deleted'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } }; },
        submit: f => store().saveSection({ ...form(f, s ? ['name', 'grade', 'homeroom_teacher', 'archived'] : ['name', 'grade', 'homeroom_teacher']), id: s && s.id, school_id: sc.id }) });
  };
  const members = (s, readOnly) => {
    const other = id => secs.find(x => x.id !== s.id && x.members.includes(id));
    const rows = students.slice().sort((a, b) => (s.members.includes(b.id) - s.members.includes(a.id)) || String(a.grade).localeCompare(String(b.grade)) || a.full_name.localeCompare(b.full_name));
    if (readOnly) { const m = ui.modal(`<h3>${E(s.name)}: students</h3>${s.members.length ? `<ol class="plain2">${s.members.map(id => `<li>${E(name(id))}</li>`).join('')}</ol>` : '<p class="empty">No students yet.</p>'}`); return m; }
    dialog(`${E(s.name)}: students`, `<div class="fsearch">${ico('search')}<input type="search" class="mq" placeholder="Search by name or grade" aria-label="Search students"></div>
      <p class="note">Tick the students of ${E(s.name)}. A student moves here from another section when you tick them.</p>
      <div class="mlist">${rows.map(p => { const o = other(p.id); return `<label class="check mrow" data-q="${E((p.full_name + ' ' + (p.grade || '')).toLowerCase())}"><input type="checkbox" value="${E(p.id)}" ${s.members.includes(p.id) ? 'checked' : ''}> <span>${E(p.full_name)}${p.grade ? ` <small class="muted">${E(gradeText(p.grade))}</small>` : ''}${o ? ` <small class="chip2">in ${E(o.name)}</small>` : ''}</span></label>`; }).join('') || '<p class="empty">No students in the school yet.</p>'}</div>`, 'Save',
      { wide: true, onOpen: f => { f.querySelector('.mq').oninput = e => { const v = e.target.value.toLowerCase().trim(); f.querySelectorAll('.mrow').forEach(x => x.hidden = !!v && !x.dataset.q.includes(v)); }; },
        submit: f => store().setSectionMembers(s.id, [...f.querySelectorAll('.mrow input:checked')].map(i => i.value)) });
  };
  el.querySelectorAll('.adds').forEach(b => b.onclick = () => edit(null));
  el.querySelectorAll('.ed').forEach(b => b.onclick = () => edit(secs.find(s => s.id === b.dataset.id)));
  el.querySelectorAll('.mem').forEach(b => b.onclick = () => members(secs.find(s => s.id === b.dataset.id)));
  el.querySelectorAll('.view').forEach(b => b.onclick = () => members(secs.find(s => s.id === b.dataset.id), true));
  el.querySelectorAll('[data-section]').forEach(a => a.onclick = () => { try { sessionStorage.setItem('branaSection', a.dataset.section); } catch (e) {} });
});

/* =================================================================== My school: Calendar */
add('school', 'calendar', async el => {
  const sc = needSchool(el); if (!sc) return;
  const head = D.head('School calendar', 'Holidays, exam weeks, meetings and events. Public ones also show on the school\'s site.', SA() ? `<button class="btn y sm adde">${ico('plus')} Add to the calendar</button>` : '');
  el.innerHTML = head + ui.loading;
  const evs = await safe(() => store().listEvents(sc.id), []), now = today();
  const up = evs.filter(e => (e.ends_on || e.starts_on) >= now), past = evs.filter(e => (e.ends_on || e.starts_on) < now).reverse();
  el.innerHTML = head + D.panel('Coming up', up.length ? `<ul class="drows evlist">${up.map(e => eventRow(e, SA())).join('')}</ul>` : D.empty('Nothing planned yet.', SA() ? `<button class="btn y sm adde">${ico('plus')} Add to the calendar</button>` : '')) +
    (past.length ? `<details class="panel pastev"><summary>Past (${past.length})</summary><ul class="drows evlist">${past.slice(0, 60).map(e => eventRow(e, SA())).join('')}</ul></details>` : '');
  const edit = e => {
    dialog(e ? 'Edit' : 'Add to the calendar', `<label>Title<input name="title" required maxlength="120" placeholder="e.g. Parents' day" value="${E(e ? e.title : '')}"></label>
      <label>Kind<select name="kind">${Object.entries(EVK).map(([k, [t]]) => `<option value="${k}" ${(e ? e.kind : 'event') === k ? 'selected' : ''}>${t}</option>`).join('')}</select></label>
      <div class="row2"><label>Day<input name="starts_on" type="date" required value="${E(e ? e.starts_on : today())}"></label><label>Until <small class="muted">(optional)</small><input name="ends_on" type="date" value="${E(e && e.ends_on ? e.ends_on : '')}"></label></div>
      <label>Details <small class="muted">(optional)</small><textarea name="details" rows="2" maxlength="500">${E(e ? e.details : '')}</textarea></label>
      <label class="check"><input type="checkbox" name="public" ${!e || e.public ? 'checked' : ''}> Show on the school's public site</label>
      ${e ? '<button type="button" class="btn ghost sm danger del">Delete</button>' : ''}`, 'Save',
      { onOpen: (f, m) => { const d = f.querySelector('.del'); if (d) d.onclick = async () => { if (!await ui.confirm(`Delete “${e.title}”?`, 'Delete', true)) return; try { await store().deleteEvent(e.id); m.close(); ui.toast('Deleted'); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } }; },
        submit: f => store().saveEvent({ ...form(f, ['title', 'kind', 'starts_on', 'ends_on', 'details', 'public']), id: e && e.id, school_id: sc.id }) });
  };
  el.querySelectorAll('.adde').forEach(b => b.onclick = () => edit(null));
  el.querySelectorAll('.ed').forEach(b => b.onclick = () => edit(evs.find(x => x.id === b.dataset.id)));
});

/* =================================================================== My school: Report cards */
let rcPick = { term: '', section: '' };
add('school', 'reportcards', async el => {
  const sc = needSchool(el); if (!sc) return;
  el.innerHTML = D.head('Report cards', 'Each student\'s results and attendance for a term, with comments.') + ui.loading;
  const [terms, secs] = await Promise.all([safe(() => store().listTerms(sc.id), []), safe(() => store().listSections(sc.id), [])]);
  if (!terms.length) { el.innerHTML = D.head('Report cards') + D.empty('Report cards need the school\'s terms first.', SA() ? '<a class="btn y sm" href="#my/school/year">Add the terms</a>' : ''); return; }
  if (!secs.length) { el.innerHTML = D.head('Report cards') + D.empty('Put students in sections first, then prepare report cards one section at a time.', SA() ? '<a class="btn y sm" href="#my/school/sections">Set up sections</a>' : ''); return; }
  const term = terms.find(t => t.id === rcPick.term) || pickTerm(terms);
  const mine = secs.find(s => s.homeroom_teacher === me().id), sec = secs.find(s => s.id === rcPick.section) || mine || secs.find(s => !s.archived) || secs[0];
  rcPick = { term: term.id, section: sec.id };
  const people = await safe(() => store().schoolPeople(sc.id), []), nameOf = id => (people.find(p => p.id === id) || {}).full_name || '';
  const ids = sec.members.slice().sort((a, b) => nameOf(a).localeCompare(nameOf(b)));
  el.innerHTML = D.head('Report cards', 'Each student\'s results and attendance for a term. Homeroom teachers write a comment; the school\'s admins publish.',
      SA() ? `<button class="btn y sm pub">${ico('check')} Publish for ${E(sec.name)}</button><button class="btn ghost sm unpub">Take back</button>` : '') +
    `<div class="filters"><label class="fpick">Term <select class="pt">${termOpts(terms, term)}</select></label><label class="fpick">Section <select class="ps">${secs.map(s => `<option value="${E(s.id)}" ${s.id === sec.id ? 'selected' : ''}>${E(s.name)}${s.grade ? ` (${E(gradeText(s.grade))})` : ''}</option>`).join('')}</select></label>
      <button class="btn ghost sm csv">${ico('file')} Download as CSV</button></div>
    <div class="panel"><div class="pbody rcwrap">${ids.length ? ui.loading : D.empty(`No students in ${E(sec.name)} yet.`, SA() ? '<a class="btn sm" href="#my/school/sections">Add students</a>' : '')}</div></div>
    <p class="note">Publishing sends the report card to the student and to their linked parents. You can take it back and publish again after changes.</p>`;
  el.querySelector('.pt').onchange = e => { rcPick.term = e.target.value; STEM.route({ keepScroll: true }); };
  el.querySelector('.ps').onchange = e => { rcPick.section = e.target.value; STEM.route({ keepScroll: true }); };
  const pub = async on => { if (!await ui.confirm(on ? `Publish the ${term.name} report cards of ${sec.name}? Students and their parents are told.` : `Take back the ${term.name} report cards of ${sec.name}? Students and parents can no longer see them.`, on ? 'Publish' : 'Take back')) return;
    try { const n = await store().publishReportCards(term.id, sec.id, on); ui.toast(on ? `Published ${n} report card${n === 1 ? '' : 's'}` : 'Taken back'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  el.querySelectorAll('.pub').forEach(b => b.onclick = () => pub(true)); el.querySelectorAll('.unpub').forEach(b => b.onclick = () => pub(false));
  if (!ids.length) return;
  // the whole section in one call; on a database without that call, one report card per student, a few at a time
  let cards = store().reportCardsFor ? await safe(() => store().reportCardsFor(term.id, sec.id), null) : null;
  if (!cards) { cards = {}; for (let i = 0; i < ids.length; i += 6) await Promise.all(ids.slice(i, i + 6).map(async id => { cards[id] = await safe(() => store().reportCard(id, term.id), null); })); }
  if (!el.isConnected) return;
  const rows = ids.map(id => ({ id, rc: cards[id] })).filter(x => x.rc);
  el.querySelector('.rcwrap').innerHTML = `<div class="scroll">${ui.table([
    { h: 'Student', v: x => `<b>${E(x.rc.student.full_name)}</b>` },
    { h: 'Overall', v: x => { const o = avg(x.rc.subjects.map(s => s.percent)); return o == null ? '<span class="muted">No marks</span>' : `<b>${pctText(o)}</b> ${D.bar(o)}`; } },
    { h: 'Classes', v: x => `${x.rc.subjects.filter(s => s.percent != null).length} of ${x.rc.subjects.length} with marks` },
    { h: 'Attendance', v: x => attRate(x.rc.attendance) == null ? '<span class="muted">—</span>' : attRate(x.rc.attendance) + '%' },
    { h: 'Comments', v: x => `${x.rc.homeroom_comment ? D.chip('Homeroom', 'green') : D.chip('Homeroom', 'amber')} ${x.rc.principal_comment ? D.chip('Principal', 'green') : ''}` },
    { h: 'Status', v: x => x.rc.published ? D.chip('Published', 'green') : D.chip('Draft') },
    { h: '', v: x => `<span class="row tight nowrap"><button class="btn ghost sm cm" data-id="${E(x.id)}">Comment</button><button class="btn ghost sm vw" data-id="${E(x.id)}">${ico('eye')} View</button></span>` }], rows)}</div>`;
  el.querySelectorAll('.vw').forEach(b => b.onclick = () => showCard(b.dataset.id, term.id));
  el.querySelectorAll('.cm').forEach(b => b.onclick = () => { const rc = cards[b.dataset.id];
    dialog(`${E(rc.student.full_name)} · ${E(term.name)}`, `<p class="muted">Overall ${pctText(avg(rc.subjects.map(s => s.percent)))} · attendance ${attRate(rc.attendance) == null ? '—' : attRate(rc.attendance) + '%'}</p>
      <label>Homeroom teacher's comment<textarea name="homeroom_comment" rows="4" maxlength="1000">${E(rc.homeroom_comment)}</textarea></label>
      ${SA() ? `<label>Principal's comment<textarea name="principal_comment" rows="3" maxlength="1000">${E(rc.principal_comment)}</textarea></label>` : rc.principal_comment ? `<p><b>Principal:</b> ${E(rc.principal_comment)}</p>` : ''}`, 'Save', { submit: f => store().saveReportComment(sc.id, term.id, b.dataset.id, form(f, SA() ? ['homeroom_comment', 'principal_comment'] : ['homeroom_comment'])) }); });
  el.querySelector('.csv').onclick = () => ui.download(`report-cards-${sec.name}-${term.name}.csv`.replace(/[^\w.-]+/g, '-'), ui.csv([['Student', 'Overall %', 'Attendance %', 'Present', 'Late', 'Absent', 'Excused', 'Published', ...new Set(rows.flatMap(x => x.rc.subjects.map(s => s.class)))]].concat(rows.map(x => {
    const cls = [...new Set(rows.flatMap(y => y.rc.subjects.map(s => s.class)))], a = x.rc.attendance;
    return [x.rc.student.full_name, avg(x.rc.subjects.map(s => s.percent)) ?? '', attRate(a) ?? '', a.present, a.late, a.absent, a.excused, x.rc.published ? 'yes' : 'no', ...cls.map(c => { const s = x.rc.subjects.find(y => y.class === c); return s && s.percent != null ? s.percent : ''; })]; }))));
});

/* =================================================================== My school: Families */
const codeSlip = (code, student, sc) => `<article class="rcard slip"><header class="rchead"><span class="rclogo">${E((sc ? sc.name : 'A').charAt(0))}</span><div><h2>${E(sc ? sc.name : 'Supademy')}</h2><p>Family code for <b>${E(student)}</b></p></div></header>
  <p class="slipcode">${E(code)}</p><ol><li>Create a parent account on Supademy (choose <b>Parent</b> when signing up), or log in.</li><li>Open <b>My family → Link a child</b> and type the code.</li><li>You then see report cards, attendance and classes.</li></ol><p class="muted">The code works once and for 14 days. Keep it private.</p></article>`;
const showCode = (code, student) => { const m = ui.modal(`<h3>Family code</h3>${codeSlip(code, student, school())}<div class="row end"><button class="btn ghost sm cp">${ico('copy')} Copy</button><button class="btn y sm pr">${ico('file')} Print the slip</button></div>`);
  m.el.querySelector('.cp').onclick = () => ui.copy(code); m.el.querySelector('.pr').onclick = () => printSheet(codeSlip(code, student, school())); };
add('school', 'families', async el => {
  const sc = needSchool(el); if (!sc) return;
  el.innerHTML = D.head('Families', 'Parents link to their child with a one-time family code. Then they see report cards, attendance and classes.') + ui.loading;
  const [people, secs] = await Promise.all([safe(() => store().schoolPeople(sc.id), []), safe(() => store().listSections(sc.id), [])]);
  const students = people.filter(p => p.role === 'student'), secOf = id => (secs.find(s => s.members.includes(id)) || {}).name || '';
  el.innerHTML = D.head('Families', 'Parents link to their child with a one-time family code. Then they see report cards, attendance and classes.') +
    `<div class="dgrid"><div>${D.panel('Make a code for a student', `<div class="filters"><div class="fsearch">${ico('search')}<input type="search" class="fq" placeholder="Search students" aria-label="Search students"></div></div>
      <ul class="drows flist">${students.map(p => `<li data-q="${E((p.full_name + ' ' + (p.grade || '') + ' ' + secOf(p.id)).toLowerCase())}"><div><span class="ricon">${ico('user')}</span><span class="rtext"><b>${E(p.full_name)}</b><small>${[gradeText(p.grade), secOf(p.id)].filter(Boolean).map(E).join(' · ') || '&nbsp;'}</small></span><span class="rside"><button class="btn ghost sm mk" data-id="${E(p.id)}">Make a family code</button></span></div></li>`).join('') || '<li class="empty">No students yet.</li>'}</ul>`)}</div>
      <div>${D.panel('How it works', `<ol class="steps2"><li>Make a code for the student here, or the student makes one in <b>My Supademy → My family</b>.</li><li>Give the printed slip to the parent.</li><li>The parent creates a <b>parent account</b> and types the code.</li></ol>
        <ul class="checks"><li>A code works once, for 14 days. Making a new one cancels the old one.</li><li>Parents only see their own child: report cards once published, attendance and class results.</li><li>The student is told when a parent links, and can remove the link.</li></ul>`)}</div></div>`;
  el.querySelector('.fq').oninput = e => { const v = e.target.value.toLowerCase().trim(); el.querySelectorAll('.flist li[data-q]').forEach(x => x.hidden = !!v && !x.dataset.q.includes(v)); };
  el.querySelectorAll('.mk').forEach(b => b.onclick = () => busy(b, async () => { try { const code = await store().makeFamilyCode(b.dataset.id); showCode(code, (students.find(p => p.id === b.dataset.id) || {}).full_name || ''); } catch (e) { ui.toast(ui.err(e), 'bad'); } }));
});

/* ---------- My school overview: the school year at a glance ---------- */
const schoolOverview = before['school/overview'];
add('school', 'overview', async (el, u, rest) => {
  if (schoolOverview) await schoolOverview(el, u, rest);
  const sc = school(); if (!sc || !el.isConnected) return;
  const [terms, secs, evs] = await Promise.all([safe(() => store().listTerms(sc.id), []), safe(() => store().listSections(sc.id), []), safe(() => store().listEvents(sc.id, today()), [])]);
  const t = pickTerm(terms), steps = [[terms.length > 0, 'Add the terms of the school year', '#my/school/year'], [secs.length > 0, 'Create sections (homerooms) and add students', '#my/school/sections'], [evs.length > 0, 'Put holidays and exam weeks on the calendar', '#my/school/calendar']];
  el.insertAdjacentHTML('beforeend', `${SA() ? '<div class="ewslot"></div>' : ''}<div class="dgrid sacad">${D.panel('School year', `<dl class="kv"><dt>Current term</dt><dd>${t ? `${E(t.name)} <small class="muted">until ${E(ui.fmtDate(t.ends_on))}</small>` : '<span class="muted">Not set</span>'}</dd><dt>Sections</dt><dd>${secs.filter(s => !s.archived).length}</dd></dl>
      <div class="row tight"><a class="btn ghost sm" href="#my/academy/attendance">${ico('clock')} Take attendance</a><a class="btn ghost sm" href="#my/school/section">${ico('layers')} Section portal</a><a class="btn ghost sm" href="#my/school/timetable">${ico('clock')} Timetable</a>${SA() ? `<a class="btn ghost sm" href="#my/school/office">${ico('chart')} Whole school</a>` : ''}</div>`)}
    ${D.panel('Coming up', evs.length ? `<ul class="drows evlist">${evs.slice(0, 5).map(e => eventRow(e, false)).join('')}</ul>` : D.empty('Nothing on the calendar.'), '<a href="#my/school/calendar">Calendar →</a>')}</div>`);
  // what waits for this person comes first; a database without this part shows nothing
  if (ui.isSchoolStaff()) { const w = document.createElement('div'); (el.querySelector('.phead') || el.firstElementChild).after(w); STEM.schoolReportCode().then(() => STEM.schoolWaiting(w, sc)).catch(() => {}); }
  const ew = el.querySelector('.ewslot'); if (ew) STEM.loadScript('assets/js/space/early-warnings.js').then(() => STEM.earlyWarnings(ew, sc.id)).catch(() => {});
  // the school year's first steps join the set-up checklist
  const list = el.querySelector('ul.setup'); if (list) list.insertAdjacentHTML('beforeend', steps.map(([done, tx, h]) => `<li class="${done ? 'done' : ''}">${ico(done ? 'check' : 'dot')}<a href="${h}">${E(tx)}</a></li>`).join(''));
});

/* =================================================================== Academy: Gradebook (teachers) */
let gbPick = { cls: '', term: '' };
// what the school office pages share with these (school-office.js)
STEM.schoolKit = { dialog, printSheet, needSchool, pickTerm, termOpts, form, openGradebook: (cls, term) => { gbPick = { cls, term }; STEM.at.hash = '#my/academy/gradebook'; } };
add('academy', 'gradebook', async el => {
  const head = (acts = '') => D.head('Gradebook', 'Tests, quizzes and other marks for each class. Students see their marks; the weighted result goes on the report card.', acts);
  el.innerHTML = head() + ui.loading;
  const u = me(), classes = (await safe(() => store().listClasses(), [])).filter(c => !c.archived && (ui.isSchoolStaff() || c.owner_id === u.id));
  if (!classes.length) { el.innerHTML = head() + D.empty('Create a class first. Its students then appear here.', '<a class="btn sm" href="#classes">Create a class</a>'); return; }
  const cls = classes.find(c => c.id === gbPick.cls) || classes.find(c => c.owner_id === u.id) || classes[0];
  const sc = school(), terms = sc ? await safe(() => store().listTerms(sc.id), []) : [];
  const term = terms.find(t => t.id === gbPick.term) || (gbPick.term === 'all' ? null : pickTerm(terms));
  gbPick = { cls: cls.id, term: term ? term.id : 'all' };
  const [detail, all, scores] = await Promise.all([safe(() => store().getClass(cls.id), null), safe(() => store().listAssessments(cls.id), []), safe(() => store().classScores(cls.id), [])]);
  const students = ((detail || {}).people || []).filter(p => p.role === 'student').sort((a, b) => String(a.full_name).localeCompare(String(b.full_name)));
  const as = all.filter(a => !term || a.term_id === term.id);
  const sc0 = {}; scores.forEach(x => { sc0[x.assessment_id + '|' + x.user_id] = x.score; });
  const val = (a, uid) => sc0[a + '|' + uid];
  const weighted = uid => { let w = 0, s = 0; as.filter(a => a.published).forEach(a => { const v = val(a.id, uid); if (v != null && v !== '') { w += +a.weight; s += +a.weight * v / a.max_points; } }); return w ? Math.round(1000 * s / w) / 10 : null; };
  const own = !!sc && !!term && cls.owner_id === u.id;   // the class's own teacher sets up the term and hands in its marks
  el.innerHTML = head(`${own && as.length ? `<button class="btn ghost sm hand">${ico('inbox')} Hand in</button>` : ''}<button class="btn y sm adda">${ico('plus')} Add a test or task</button>`) +
    `<div class="filters"><label class="fpick">Class <select class="gc">${classes.map(c => `<option value="${E(c.id)}" ${c.id === cls.id ? 'selected' : ''}>${E(c.name)}</option>`).join('')}</select></label>
      ${terms.length ? `<label class="fpick">Term <select class="gt">${termOpts(terms, term)}<option value="all" ${!term ? 'selected' : ''}>All terms</option></select></label>` : ''}
      <button class="btn ghost sm csv">${ico('file')} Download as CSV</button></div>
    ${!students.length ? D.empty('No students in this class yet. Share the class code with them.', `<a class="btn sm" href="#class-${E(cls.id)}">Open the class</a>`)
      : !as.length ? D.empty(`No tests or tasks${term ? ' in ' + E(term.name) : ''} yet. Add one, then type each student's mark.`, `${own ? `<button class="btn y sm setup">${ico('list')} Set up the term</button> ` : ''}<button class="btn y sm adda">${ico('plus')} Add a test or task</button>`)
      : `<div class="panel"><div class="pbody"><div class="gbwrap"><table class="gbook"><thead><tr><th class="gname">Student</th>${as.map(a => `<th><button type="button" class="gbh" data-id="${E(a.id)}" title="Edit"><b>${E(a.title)}</b><small>${E(KIND[a.kind] || a.kind)} · out of ${+a.max_points} · weight ${+a.weight}${a.published ? '' : ' · hidden'}</small></button></th>`).join('')}<th>Result</th></tr></thead>
        <tbody>${students.map(p => `<tr data-u="${E(p.user_id)}"><th class="gname">${E(p.full_name)}</th>${as.map(a => `<td><input class="gin" inputmode="decimal" aria-label="${E(p.full_name)}: ${E(a.title)}" data-a="${E(a.id)}" data-max="${+a.max_points}" value="${val(a.id, p.user_id) ?? ''}" size="4"></td>`).join('')}<td class="gbres">${pctText(weighted(p.user_id))}</td></tr>`).join('')}</tbody>
        <tfoot><tr><th class="gname">Class average</th>${as.map(a => { const v = students.map(p => val(a.id, p.user_id)).filter(x => x != null && x !== ''); return `<td>${v.length ? Math.round(10 * v.reduce((s, x) => s + +x, 0) / v.length) / 10 : '—'}</td>`; }).join('')}<td>${pctText(avg(students.map(p => weighted(p.user_id))))}</td></tr></tfoot></table></div>
        <div class="row end sticky-save"><p class="formmsg" aria-live="polite"></p><span class="muted gchg"></span><button class="btn y gsave" disabled>Save marks</button></div></div></div>
        <p class="note">Leave a box empty for “not marked”. The result is the weighted average of the marked tasks. Students see a mark as soon as it is saved, unless the task is hidden.</p><p class="note">You can copy a column of marks in Excel and paste it into the first box.</p>`}`;
  const more = (c, f) => { const b = el.querySelector(c); if (b) b.onclick = async () => { b.disabled = true; try { await STEM.schoolReportCode(); await f(); } catch (e) { ui.toast(ui.err(e), 'bad'); } b.disabled = false; }; };
  more('.hand', () => { if (changed.size) throw new Error('Save the marks first'); return STEM.handInClass(sc.id, cls.id, term.id); });
  more('.setup', () => STEM.setupTerm({ id: cls.id, name: cls.name }, term));
  el.querySelector('.gc').onchange = e => { gbPick.cls = e.target.value; STEM.route({ keepScroll: true }); };
  const gt = el.querySelector('.gt'); if (gt) gt.onchange = e => { gbPick.term = e.target.value; STEM.route({ keepScroll: true }); };
  const changed = new Map(), save = el.querySelector('.gsave');
  el.querySelectorAll('.gin').forEach(i => { i.oninput = () => { const v = i.value.trim().replace(',', '.'), bad = v !== '' && (!(+v >= 0) || +v > +i.dataset.max);
      i.classList.toggle('bad', bad); const k = i.dataset.a + '|' + i.closest('tr').dataset.u; if ((val(i.dataset.a, i.closest('tr').dataset.u) ?? '') + '' === v) changed.delete(k); else changed.set(k, v);
      save.disabled = !changed.size || !!el.querySelector('.gin.bad'); el.querySelector('.gchg').textContent = changed.size ? `${changed.size} change${changed.size === 1 ? '' : 's'} not saved` : ''; };
    i.onpaste = e => { const t = ((e.clipboardData || {}).getData ? e.clipboardData.getData('text') : '').replace(/\r/g, '').replace(/\n+$/, ''); if (!/[\n\t]/.test(t)) return; e.preventDefault();   // cells from a spreadsheet fill down and across
      const trs = [...el.querySelectorAll('.gbook tbody tr')], r = trs.indexOf(i.closest('tr')), c = [...i.closest('tr').querySelectorAll('.gin')].indexOf(i);
      t.split('\n').forEach((l, y) => l.split('\t').forEach((v, x) => { const n = trs[r + y] && trs[r + y].querySelectorAll('.gin')[c + x]; if (n) { n.value = v.trim(); n.oninput(); } })); };
    i.onkeydown = e => { if (e.key === 'Enter' || e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); const td = i.closest('td'), col = [...td.parentNode.children].indexOf(td), tr = e.key === 'ArrowUp' ? td.parentNode.previousElementSibling : td.parentNode.nextElementSibling; const n = tr && tr.children[col] && tr.children[col].querySelector('input'); if (n) n.focus(); } }; });
  if (save) save.onclick = () => busy(save, async () => { const m = el.querySelector('.formmsg'); m.textContent = 'Saving…';
    try { await store().saveScores([...changed].map(([k, v]) => { const [assessment_id, user_id] = k.split('|'); return { assessment_id, user_id, score: v }; })); changed.clear(); m.textContent = ''; ui.toast('Marks saved'); STEM.route({ keepScroll: true }); } catch (e) { m.textContent = ui.err(e); } });
  addEventListener('hashchange', function warn() { removeEventListener('hashchange', warn); if (changed.size) ui.toast('Marks you typed were not saved.', 'bad'); });
  const edit = a => {
    dialog(a ? 'Edit' : 'Add a test or task', `<label>Title<input name="title" required maxlength="120" placeholder="e.g. Chapter 3 test" value="${E(a ? a.title : '')}"></label>
      <div class="row2"><label>Kind<select name="kind">${Object.entries(KIND).map(([k, t]) => `<option value="${k}" ${(a ? a.kind : 'test') === k ? 'selected' : ''}>${t}</option>`).join('')}</select></label><label>Date <small class="muted">(optional)</small><input name="due_on" type="date" value="${E(a && a.due_on ? a.due_on : '')}"></label></div>
      <div class="row2"><label>Out of (points)<input name="max_points" type="number" min="1" max="1000" step="0.5" required value="${a ? +a.max_points : 100}"></label><label>Weight <small class="muted">(how much it counts)</small><input name="weight" type="number" min="0" max="100" step="0.5" required value="${a ? +a.weight : 10}"></label></div>
      ${terms.length ? `<label>Term<select name="term_id"><option value="">No term</option>${terms.map(t => `<option value="${E(t.id)}" ${(a ? a.term_id : term && term.id) === t.id ? 'selected' : ''}>${E(t.name)}</option>`).join('')}</select></label>` : '<input type="hidden" name="term_id" value="">'}
      <label class="check"><input type="checkbox" name="published" ${!a || a.published ? 'checked' : ''}> Students can see their marks</label>
      <p class="note">Example weights: tests 20 each, quizzes 5 each, final exam 40. Only the ratio between weights matters.</p>
      ${a ? '<button type="button" class="btn ghost sm danger del">Delete with all its marks</button>' : ''}`, 'Save',
      { onOpen: (f, m) => { const d = f.querySelector('.del'); if (d) d.onclick = async () => { if (!await ui.confirm(`Delete “${a.title}” and all its marks?`, 'Delete', true)) return; try { await store().deleteAssessment(a.id); m.close(); ui.toast('Deleted'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } }; },
        submit: f => store().saveAssessment({ ...form(f, ['title', 'kind', 'due_on', 'max_points', 'weight', 'term_id', 'published']), id: a && a.id, class_id: cls.id }) });
  };
  el.querySelectorAll('.adda').forEach(b => b.onclick = () => edit(null));
  el.querySelectorAll('.gbh').forEach(b => b.onclick = () => edit(as.find(a => a.id === b.dataset.id)));
  el.querySelector('.csv').onclick = () => ui.download(`gradebook-${cls.name}.csv`.replace(/[^\w.-]+/g, '-'), ui.csv([['Student', ...as.map(a => `${a.title} (/${+a.max_points})`), 'Result %']].concat(students.map(p => [p.full_name, ...as.map(a => val(a.id, p.user_id) ?? ''), weighted(p.user_id) ?? '']))));
});

/* =================================================================== Academy: Attendance */
let atPick = { section: '', day: '' };
const staffAttendance = async el => {
  const sc = school(); if (!sc) { noSchool(el); return; }
  const head = D.head('Attendance', 'Take the register for a section and a day. Marks can be changed for up to 60 days.');
  el.innerHTML = head + ui.loading;
  const secs = (await safe(() => store().listSections(sc.id), [])).filter(s => !s.archived);
  if (!secs.length) { el.innerHTML = head + D.empty('Attendance is taken by section. The school\'s admins set up sections first.', SA() ? '<a class="btn y sm" href="#my/school/sections">Set up sections</a>' : ''); return; }
  let want = ''; try { want = sessionStorage.getItem('branaSection') || ''; sessionStorage.removeItem('branaSection'); } catch (e) {}
  const sec = secs.find(s => s.id === (want || atPick.section)) || secs.find(s => s.homeroom_teacher === me().id) || secs[0];
  const day = atPick.day && atPick.day <= today() ? atPick.day : today();
  atPick = { section: sec.id, day };
  const [people, rows, month] = await Promise.all([safe(() => store().schoolPeople(sc.id), []), safe(() => store().attendanceFor(sec.id, day), []), safe(() => store().attendanceRange(sec.id, dayOf(day, -29), day), [])]);
  const kids = sec.members.map(id => people.find(p => p.id === id)).filter(Boolean).sort((a, b) => a.full_name.localeCompare(b.full_name));
  const cur = Object.fromEntries(rows.map(r => [r.user_id, { status: r.status, note: r.note || '' }])), taken = rows.length > 0;
  const marks = Object.fromEntries(kids.map(k => [k.id, cur[k.id] || { status: 'present', note: '' }]));
  const days = [...new Set(month.map(r => r.day))].sort();
  el.innerHTML = head + `<div class="filters"><label class="fpick">Section <select class="as">${secs.map(s => `<option value="${E(s.id)}" ${s.id === sec.id ? 'selected' : ''}>${E(s.name)}${s.grade ? ` (${E(gradeText(s.grade))})` : ''}</option>`).join('')}</select></label>
      <label class="fpick">Day <input type="date" class="ad" value="${E(day)}" max="${E(today())}" min="${E(dayOf(today(), -60))}"></label>
      <span class="muted">${taken ? `${ico('check')} Taken for this day` : 'Not taken yet for this day'}</span></div>
    ${kids.length ? `<div class="panel"><header><h3>${E(sec.name)} · ${E(ui.fmtDate(day))}</h3><span class="atsum"></span></header><div class="pbody">
      <div class="row tight"><button class="btn ghost sm allp">Everyone present</button><span class="muted">Tap P, L, A or E for each student.</span></div>
      <ul class="atlist">${kids.map(k => `<li data-u="${E(k.id)}"><b>${E(k.full_name)}</b><span class="seg atseg" role="group" aria-label="${E(k.full_name)}">${Object.entries(ST).map(([s, [t, l]]) => `<button type="button" data-s="${s}" title="${t}" aria-label="${t}" class="st-${s}">${l}</button>`).join('')}</span><input class="atnote" maxlength="200" placeholder="Note (optional)" aria-label="Note for ${E(k.full_name)}" value="${E(marks[k.id].note)}"></li>`).join('')}</ul>
      <div class="row end sticky-save"><p class="formmsg" aria-live="polite"></p><button class="btn y asave">${taken ? 'Save changes' : 'Save the register'}</button></div></div></div>`
      : D.empty(`No students in ${E(sec.name)} yet.`, SA() ? '<a class="btn sm" href="#my/school/sections">Add students</a>' : '')}
    ${kids.length && days.length ? D.panel('The last 30 days', `<div class="scroll">${ui.table([{ h: 'Student', v: k => `<b>${E(k.full_name)}</b>` },
      ...['present', 'late', 'absent', 'excused'].map(s => ({ h: ST[s][0], v: k => String(month.filter(r => r.user_id === k.id && r.status === s).length) })),
      { h: 'Attended', v: k => { const pct = attRate(STEM.attendanceCounts(month.filter(r => r.user_id === k.id))); return pct == null ? '—' : `${pct}%`; } }], kids)}</div><p class="note">${days.length} day${days.length === 1 ? '' : 's'} recorded.</p>`) : ''}`;
  el.querySelector('.as').onchange = e => { atPick.section = e.target.value; STEM.route({ keepScroll: true }); };
  el.querySelector('.ad').onchange = e => { if (e.target.value) { atPick.day = e.target.value; STEM.route({ keepScroll: true }); } };
  if (!kids.length) return;
  const draw = () => { el.querySelectorAll('.atlist li').forEach(li => li.querySelectorAll('.atseg button').forEach(b => b.setAttribute('aria-pressed', String(marks[li.dataset.u].status === b.dataset.s))));
    const c = s => kids.filter(k => marks[k.id].status === s).length; el.querySelector('.atsum').innerHTML = `${D.chip(c('present') + ' present', 'green')} ${c('late') ? D.chip(c('late') + ' late', 'amber') : ''} ${c('absent') ? D.chip(c('absent') + ' absent', 'red') : ''} ${c('excused') ? D.chip(c('excused') + ' excused') : ''}`; };
  el.querySelectorAll('.atseg button').forEach(b => b.onclick = () => { marks[b.closest('li').dataset.u].status = b.dataset.s; draw(); });
  el.querySelectorAll('.atnote').forEach(i => i.oninput = () => { marks[i.closest('li').dataset.u].note = i.value; });
  el.querySelector('.allp').onclick = () => { kids.forEach(k => { marks[k.id].status = 'present'; }); draw(); };
  const sv = el.querySelector('.asave');
  sv.onclick = () => busy(sv, async () => { const m = el.querySelector('.formmsg'); m.textContent = 'Saving…';
    try { const n = await store().saveAttendance(sec.id, day, kids.map(k => ({ user_id: k.id, status: marks[k.id].status, note: marks[k.id].note }))); m.textContent = ''; ui.toast(`Saved for ${n} student${n === 1 ? '' : 's'}`); STEM.route({ keepScroll: true }); } catch (e) { m.textContent = ui.err(e); } });
  draw();
};
const myAttendance = async el => {
  el.innerHTML = D.head('Attendance', 'Your school\'s register for you.') + ui.loading;
  const rows = await safe(() => store().myAttendance(), []), since = dayOf(today(), -29), last = rows.filter(r => r.day >= since);
  const c = (list, s) => list.filter(r => r.status === s).length, rate = list => attRate(STEM.attendanceCounts(list));
  el.innerHTML = D.head('Attendance', 'Your school\'s register for you.') + (rows.length ? D.stats([{ label: 'Attended (30 days)', value: rate(last) == null ? '—' : rate(last) + '%', icon: 'check', tone: 'var(--ok)' },
      { label: 'Late (30 days)', value: c(last, 'late'), icon: 'clock', tone: 'var(--warn)' }, { label: 'Absent (30 days)', value: c(last, 'absent'), icon: 'flag', tone: 'var(--bad)' }, { label: 'Days recorded', value: rows.length, icon: 'calendar', tone: 'var(--brand)' }]) +
    D.panel('Days you were not marked present', rows.some(r => r.status !== 'present') ? D.rows(rows.filter(r => r.status !== 'present').slice(0, 40).map(r => D.row({ icon: 'calendar', tone: r.status === 'absent' ? '#dc2626' : r.status === 'late' ? 'var(--warn)' : '#64748b', title: ui.fmtDate(r.day), sub: r.note || '', side: D.chip(ST[r.status][0], ST[r.status][2]) }))) : D.empty('You were present every day recorded. Well done!'))
    : D.empty('Nothing recorded yet. When your school takes attendance, it shows here.'));
};
add('academy', 'attendance', async (el, u) => ui.isStaff() ? staffAttendance(el) : myAttendance(el));

/* =================================================================== Academy: students' report cards, grades and calendar */
add('academy', 'reportcards', async el => {
  el.innerHTML = D.head('Report cards', 'Your school\'s report cards, once published.') + ui.loading;
  const list = await safe(() => store().myReportCards(), []), u = me();
  el.innerHTML = D.head('Report cards', 'Your school\'s report cards, once published.') + (list.length ? D.panel(`${list.length} report card${list.length === 1 ? '' : 's'}`, `<ul class="drows">${list.map(r => `<li><div><span class="ricon" style="--tone:var(--brand)">${ico('award')}</span><span class="rtext"><b>${E(r.term.name)}</b><small>Published ${E(ui.fmtDate(r.published_at))}</small></span><span class="rside"><button class="btn y sm vw" data-t="${E(r.term_id)}">${ico('eye')} Open</button></span></div></li>`).join('')}</ul>`)
    : D.empty('No report card yet. It appears here when your school publishes it, and you get a notification.'));
  el.querySelectorAll('.vw').forEach(b => b.onclick = () => showCard(u.id, b.dataset.t));
});
const grades0 = before['academy/grades'];
add('academy', 'grades', async (el, u, rest) => {
  if (grades0) await grades0(el, u, rest);
  if (!el.isConnected || ui.isStaff()) return;
  const sc = await safe(() => store().myScores(), []);
  if (!sc.length) return;
  const classes = await safe(() => store().listClasses(), []), byClass = {};
  sc.forEach(x => { (byClass[x.assessment.class_id] = byClass[x.assessment.class_id] || []).push(x); });
  const w = list => { let a = 0, s = 0; list.forEach(x => { a += +x.assessment.weight; s += +x.assessment.weight * x.score / x.assessment.max_points; }); return a ? Math.round(1000 * s / a) / 10 : null; };
  el.querySelector('.phead').insertAdjacentHTML('afterend', D.panel('Class marks', Object.entries(byClass).map(([cid, list]) => { const c = classes.find(x => x.id === cid) || {}, r = w(list);
    return `<details class="gclass"><summary><b>${E(c.name || 'Class')}</b><span>${pctText(r)} ${r != null ? D.bar(r) : ''}</span></summary><div class="scroll">${ui.table([{ h: 'Task', v: x => `<b>${E(x.assessment.title)}</b><br><small class="muted">${E(KIND[x.assessment.kind] || '')}${x.assessment.due_on ? ' · ' + E(ui.fmtDate(x.assessment.due_on)) : ''}</small>` },
      { h: 'Mark', v: x => `<b>${+x.score}</b> / ${+x.assessment.max_points}` }, { h: '%', v: x => Math.round(100 * x.score / x.assessment.max_points) + '%' }, { h: 'Comment', v: x => E(x.comment || '—') }], list.sort((a, b) => String(b.assessment.due_on || '').localeCompare(String(a.assessment.due_on || ''))))}</div></details>`; }).join('') +
    `<p class="note">The class result is the weighted average of the marked tasks. <a href="#my/academy/reportcards">Report cards →</a></p>`));
});
const cal0 = before['academy/calendar'];
add('academy', 'calendar', async (el, u, rest) => {
  if (cal0) await cal0(el, u, rest);
  const sc = school(); if (!sc || !el.isConnected) return;
  const evs = await safe(() => store().listEvents(sc.id, today()), []);
  if (!evs.length) return;
  el.querySelector('.phead').insertAdjacentHTML('afterend', D.panel('School calendar', `<ul class="drows evlist">${evs.slice(0, 6).map(e => eventRow(e, false)).join('')}</ul>`, ['teacher', 'admin'].includes(u.role) ? '<a href="#my/school/calendar">All →</a>' : ''));
});

/* =================================================================== Families: students and parents */
add('home', 'family', async el => {
  el.innerHTML = D.head('My family', 'Link a parent or guardian to your account. They then see your report cards and attendance.') + ui.loading;
  const fam = await safe(() => store().myFamily(), { parents: [] }), u = me();
  el.innerHTML = D.head('My family', 'Link a parent or guardian to your account. They then see your report cards and attendance.') + `<div class="dgrid">
    ${D.panel('Linked parents', fam.parents.length ? `<ul class="drows">${fam.parents.map(p => `<li><div><span class="ricon">${ico('user')}</span><span class="rtext"><b>${E(p.full_name)}</b><small>Parent or guardian</small></span><span class="rside"><button class="btn ghost sm rm" data-id="${E(p.id)}">Remove</button></span></div></li>`).join('')}</ul>` : D.empty('No parent is linked yet.'))}
    ${D.panel('Link a parent', `<ol class="steps2"><li>Make a family code here.</li><li>Your parent creates a <b>parent account</b> on Supademy, or logs in.</li><li>They type the code in <b>My family → Link a child</b>.</li></ol><button class="btn y mk">${ico('key')} Make a family code</button><p class="note">The code works once, for 14 days. Only give it to your parent or guardian.</p>`)}</div>`;
  el.querySelector('.mk').onclick = e => busy(e.target, async () => { try { showCode(await store().makeFamilyCode(), u.full_name); } catch (er) { ui.toast(ui.err(er), 'bad'); } });
  el.querySelectorAll('.rm').forEach(b => b.onclick = async () => { if (!await ui.confirm('Remove this parent? They will no longer see your report cards and attendance.', 'Remove', true)) return;
    try { await store().unlinkFamily(b.dataset.id, u.id); ui.toast('Removed'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
});
const childCard = c => `<a class="kidcard" href="#my/family/child/${E(c.id)}"><span class="kidav">${E((c.full_name || '?').charAt(0))}</span><span><b>${E(c.full_name)}</b><small>${[c.school, gradeText(c.grade), c.section].filter(Boolean).map(E).join(' · ') || 'Not in a school'}</small></span>${ico('chev')}</a>`;
add('family', 'overview', async (el, u) => {
  el.innerHTML = D.head(`Hello, ${E((u.full_name || '').split(' ')[0] || u.username)}`, 'Your children\'s school life: report cards, attendance and class results.') + ui.loading;
  const [fam, sch] = await Promise.all([safe(() => store().myFamily(), { children: [] }), safe(() => store().familySchool(), null)]);
  // the children's schools: their newest notices and coming public events
  const notices = (sch && sch.notices) || [], events = (sch && sch.events) || [], schools = (sch && sch.schools) || [];
  if (notices.length && store().markNoticesRead) store().markNoticesRead(notices.slice(0, 5).map(n => n.id)).catch(() => {});
  const from = id => schools.length > 1 ? (schools.find(s => s.id === id) || {}).name : '';   // with one school, its card above already names it
  const school = !schools.length ? '' : `<div class="dgrid2">${D.panel('School notices', (notices.length ? D.rows(notices.slice(0, 5).map(n => D.row({ icon: 'megaphone', tone: 'var(--brand)', title: n.title, sub: [ui.fmtDate(n.date), from(n.school_id), n.body].filter(Boolean).join(' · '), href: /^(https:\/\/|#)/.test(n.link || '') ? n.link : '' }))) : D.empty('No notices yet.')))}${D.panel('Coming up', events.length ? `<ul class="drows evlist">${events.slice(0, 5).map(e => eventRow(e, false)).join('')}</ul>` : D.empty('Nothing planned yet.'))}</div>`;
  el.innerHTML = D.head(`Hello, ${E((u.full_name || '').split(' ')[0] || u.username)}`, 'Your children\'s school life: report cards, attendance and class results.', `<a class="btn y sm" href="#my/family/link">${ico('plus')} Link a child</a>`) +
    (fam.children.length ? `<div class="kids">${fam.children.map(childCard).join('')}</div>` : D.empty('No child is linked yet. Ask your child, or their school, for a family code.', `<a class="btn y sm" href="#my/family/link">${ico('link')} Link a child</a>`)) + school +
    `<div class="dgrid2">${D.panel('Find a tutor', '<p>Checked tutors for extra help, online or in person.</p><a class="btn ghost sm" href="#my/tutors">Find a tutor</a>')}${D.panel('Labs at home', '<p>Every Supademy lab is free to try with your child, no account needed.</p><a class="btn ghost sm" href="#labs">Open the labs</a>')}</div>`;
  if (fam.children.length) STEM.loadScript('assets/js/space/weekly-goal.js').then(() => {   // the child's week, with the six cheers
    const kids = el.querySelector('.kids'); if (!kids) return; const wrap = document.createElement('div'); wrap.className = 'wgkids'; kids.after(wrap);
    fam.children.slice(0, 6).forEach(c => { const h = document.createElement('div'); wrap.appendChild(h); STEM.weekGoal.card(h, { person: c.id, name: (c.full_name || '').split(' ')[0], cheer: true }).then(w => { if (!w) h.remove(); }); }); }).catch(() => {});
  if (STEM.nextUpCard) await STEM.nextUpCard(el, u);          // a child absent today comes first
  if (STEM.classroom) await STEM.classroom.strip(el);          // a class my child is in is live: I can watch
});
add('family', 'link', async el => {
  el.innerHTML = D.head('Link a child', 'Type the family code from your child or their school.') + `<div class="dgrid"><div class="panel"><div class="pbody"><form class="stackform lnk">
      <label>Family code<input name="code" required maxlength="12" autocapitalize="characters" spellcheck="false" autocomplete="off" placeholder="e.g. 7KQ2MXPA" style="text-transform:uppercase;letter-spacing:3px;font-size:20px"></label>
      <div class="row"><button class="btn y">Link</button></div><p class="formmsg" aria-live="polite"></p></form></div></div>
    ${D.panel('Where do I get a code?', '<ul class="checks"><li>Your child makes one in <b>My Supademy → My family</b>.</li><li>Or the school gives you a printed slip.</li><li>Each code works once, for 14 days.</li></ul>')}</div>`;
  const f = el.querySelector('.lnk');
  f.onsubmit = e => { e.preventDefault(); busy(f.querySelector('button'), async () => { const m = f.querySelector('.formmsg'); m.textContent = 'Checking…';
    try { const r = await store().useFamilyCode(f.code.value); ui.toast(`Linked to ${r.full_name}`); STEM.at.hash = 'my/family/child/' + r.student_id; } catch (er) { m.textContent = ui.err(er); } }); };
});
const childPage = async (el, id) => {
  el.innerHTML = D.head('My child') + ui.loading;
  let o = null; try { o = await store().childOverview(id); } catch (e) { el.innerHTML = D.head('Not available') + D.empty(E(ui.err(e)), '<a class="btn" href="#my/family">Back</a>'); return; }
  const a = o.attendance || {}, n = (a.present || 0) + (a.late || 0) + (a.absent || 0) + (a.excused || 0);
  STEM.shell.title(o.student.full_name);
  el.innerHTML = D.head(E(o.student.full_name), E([o.student.school, gradeText(o.student.grade)].filter(Boolean).join(' · ')), `<button class="btn ghost sm unl">Remove the link</button>`) +
    D.stats([{ label: 'Attended (30 days)', value: n ? attRate(a) + '%' : '—', icon: 'check', tone: 'var(--ok)', sub: n ? `${a.absent || 0} absent · ${a.late || 0} late` : 'Not recorded' }, { label: 'Report cards', value: o.report_cards.length, icon: 'award', tone: 'var(--brand)' },
      { label: 'Labs completed', value: o.labs_completed, icon: 'flask', tone: 'var(--brand)' }, { label: 'Certificates', value: o.certificates, icon: 'star', tone: 'var(--warn)' }]) +
    `<div class="dgrid">${D.panel('Report cards', o.report_cards.length ? `<ul class="drows">${o.report_cards.map(r => `<li><div><span class="ricon" style="--tone:var(--brand)">${ico('award')}</span><span class="rtext"><b>${E(r.term)}</b><small>Published ${E(ui.fmtDate(r.published_at))}</small></span><span class="rside"><button class="btn y sm vw" data-t="${E(r.term_id)}">Open</button></span></div></li>`).join('')}</ul>` : D.empty('No report card published yet.'))}
      ${D.panel('Absences and late days', o.absences.length ? D.rows(o.absences.map(x => D.row({ icon: 'calendar', tone: x.status === 'absent' ? '#dc2626' : 'var(--warn)', title: ui.fmtDate(x.day), sub: x.note || '', side: D.chip((ST[x.status] || ST.absent)[0], (ST[x.status] || ST.absent)[2]) }))) : D.empty('None recorded.'))}</div>
    <div class="dgrid">${D.panel('Classes', o.classes.length ? `<div class="scroll">${ui.table([{ h: 'Class', v: c => `<b>${E(c.name)}</b>` }, { h: 'Marks so far', v: c => c.percent == null ? '<span class="muted">No marks yet</span>' : `${pctText(c.percent)} ${D.bar(+c.percent)}` }], o.classes)}</div>` : D.empty('Not in a class yet.'))}
      ${D.panel('Recent exams', o.exams.length ? D.rows(o.exams.map(x => D.row({ icon: 'edit', title: x.title, sub: ui.fmtDate(x.at), side: D.chip(Math.round(+x.percent) + '%', x.passed ? 'green' : 'amber') }))) : D.empty('No exams taken yet.'))}</div>`;
  if (STEM.schoolWeek) { const w = document.createElement('div'); el.querySelector('.dgrid').before(w); STEM.schoolWeek.child(w, id); }
  const gr = document.createElement('div'); el.querySelector('.dgrid').before(gr); STEM.graphs('child', gr, o);
  el.querySelectorAll('.vw').forEach(b => b.onclick = () => showCard(id, b.dataset.t));
  el.querySelector('.unl').onclick = async () => { if (!await ui.confirm(`Remove the link to ${o.student.full_name}? You need a new family code to link again.`, 'Remove', true)) return;
    try { await store().unlinkFamily(me().id, id); ui.toast('Removed'); STEM.at.hash = 'my/family'; } catch (e) { ui.toast(ui.err(e), 'bad'); } };
};
add('family', 'child', async (el, u, rest) => { if (rest && rest[0]) return childPage(el, rest[0]); location.replace('#my/family'); });
})();
