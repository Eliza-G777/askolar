/* E-learning: course catalog, lessons, assignments, course editor, marking and reports. */
(() => {
const cc = c => (STEM.ui.subj(c.subject_id) || {}).color && c.subject_id ? STEM.ui.subj(c.subject_id).color : (c.color || '#1b3a8c');
const ui = STEM.ui, { E, subj, fmtDate } = ui, store = () => STEM.store;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const pctOf = (done, total) => total ? Math.round(100 * done / total) : 0;

/* used on the student dashboard */
STEM.coursesSummary = async () => {
  try {
    const [courses, prog] = await Promise.all([store().listCourses(), store().myLessonProgress()]);
    const pub = courses.filter(c => c.published); if (!pub.length) return '';
    const counts = await Promise.all(pub.map(c => store().getCourse(c.id).then(d => d.lessons.length).catch(() => 0)));
    return `<h3 class="sec">My courses</h3><div class="cgrid">${pub.map((c, i) => { const done = prog.filter(p => p.course_id === c.id).length;
      return `<a class="ccard" href="#course-${E(c.id)}" style="--c:${E(cc(c))}">${STEM.logos.html(c.logo, cc(c), c.subject_id, 'logo')}<div class="cmeta"><small>${E(subj(c.subject_id).name)}${c.grade ? ' · ' + E(c.grade) : ''}</small><b>${E(c.title)}</b></div><div class="cfoot">${ui.bar(done, counts[i] || 1, cc(c))}<small>${done} of ${counts[i]} lessons done</small></div></a>`; }).join('')}</div>`;
  } catch (e) { return ''; }
};

/* ---------- Catalog ---------- */
const learnFilter = { subject: '', grade: '', q: '' };
STEM.pages.push({
  name: 'learn', match: r => r === 'learn' ? {} : null, roles: ['student', 'teacher', 'admin', 'educator'],
  async render(el) {
    const staff = ui.isStaff();
    el.innerHTML = ui.band('Courses', 'Short courses that combine lessons, videos, labs, assignments and exams.', '#1f3f99') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const wrap = el.querySelector('.band:last-child .wrap');
    const [courses, prog] = await Promise.all([store().listCourses(), store().myLessonProgress()]);
    const details = await Promise.all(courses.map(c => store().getCourse(c.id).catch(() => ({ lessons: [], assignments: [] }))));
    // Classified by subject (same colours as the labs) and grade, with search
    const subjects = STEM.state.subjects.filter(sb => courses.some(c => c.subject_id === sb.id));
    const general = courses.some(c => !subjects.some(sb => sb.id === c.subject_id));
    const grades = [...new Set(courses.map(c => c.grade).filter(Boolean))].sort();
    const st = learnFilter;
    const card = (c, i) => { const n = details[i].lessons.length, done = prog.filter(p => p.course_id === c.id).length, col = cc(c);
      return `<a class="ccard" href="#course-${E(c.id)}" style="--c:${E(col)}">${STEM.logos.html(c.logo, col, c.subject_id, 'logo')}<div class="cmeta"><small>${c.code ? '<b class="ccode">' + E(c.code) + '</b> · ' : ''}${c.grade ? E(c.grade) : 'All grades'}${c.tutor_id ? ' · Tutor course' : ''}${c.published ? '' : ' · <b>Draft</b>'}${done && done >= n ? ' · <b class="okc">Completed</b>' : done ? ' · In progress' : ''}</small><b>${E(c.title)}</b></div>
        <span class="cdesc">${E(c.description)}</span><span class="rsum" data-rsum="course:${E(c.id)}" data-title="${E(c.title)}"></span>
        <div class="cfoot"><small>${n} lecture${n === 1 ? '' : 's'}${details[i].assignments.length ? ` · ${details[i].assignments.length} assignment${details[i].assignments.length > 1 ? 's' : ''}` : ''}</small>${ui.bar(done, n || 1, col)}</div></a>`; };
    const draw = () => {
      const q = st.q.toLowerCase();
      const pick = courses.map((c, i) => [c, i]).filter(([c]) => (!st.subject || (st.subject === '_' ? !subjects.some(sb => sb.id === c.subject_id) : c.subject_id === st.subject)) && (!st.grade || c.grade === st.grade) && (!q || (c.title + ' ' + c.description).toLowerCase().includes(q)));
      const groups = subjects.map(sb => [sb, pick.filter(([c]) => c.subject_id === sb.id)]).concat(general ? [[{ id: '_', name: 'General', color: '#334155' }, pick.filter(([c]) => !subjects.some(sb => sb.id === c.subject_id))]] : []).filter(g => g[1].length);
      wrap.querySelector('.cresults').innerHTML = groups.length ? groups.map(([sb, list]) => `<section class="cgroup" style="--c:${E(sb.color)}"><h3 class="cgh">${sb.id !== '_' ? STEM.logos.html('', sb.color, sb.id, 'logo sm') : ''}${E(sb.name)} <span>${list.length}</span></h3><div class="cgrid big">${list.map(([c, i]) => card(c, i)).join('')}</div></section>`).join('')
        : `<p class="empty">${courses.length ? 'No courses match. Try another subject or grade.' : 'No courses yet.' + (staff ? ' Create the first one.' : '')}</p>`;
      wrap.querySelectorAll('.cchips button').forEach(b => b.classList.toggle('on', b.dataset.s === st.subject));
      STEM.stars.fill(wrap);
    };
    wrap.innerHTML = `<div class="cfilters"><div class="cchips chips" role="group" aria-label="Subject"><button data-s="">All subjects</button>${subjects.map(sb => `<button data-s="${E(sb.id)}" style="--c:${E(sb.color)}"><i style="background:var(--brand)"></i>${E(sb.name)}</button>`).join('')}${general ? '<button data-s="_">General</button>' : ''}</div>
      <div class="row"><input type="search" class="cq" placeholder="Search courses" aria-label="Search courses" value="${E(st.q)}">${grades.length ? `<select class="cgr" aria-label="Grade"><option value="">All grades</option>${grades.map(g => `<option ${g === st.grade ? 'selected' : ''}>${E(g)}</option>`).join('')}</select>` : ''}${staff ? '<a class="btn y" href="#course-edit-new">+ New course</a>' : ''}</div></div>
      <div class="cresults"></div>`;
    wrap.querySelectorAll('.cchips button').forEach(b => b.onclick = () => { st.subject = b.dataset.s; draw(); });
    wrap.querySelector('.cq').oninput = e => { st.q = e.target.value; draw(); };
    const g = wrap.querySelector('.cgr'); if (g) g.onchange = () => { st.grade = g.value; draw(); };
    draw();
    if (!staff && STEM.front) { wrap.insertAdjacentHTML('beforeend', '<section class="frmore"></section>'); STEM.front('more', wrap.querySelector('.frmore'), courses); }
  }
});

/* The course page, the lecture theatre and the course editor are in pages/lectures.js (Lecture Hall). */

/* ---------- Assignment (students answer, teachers mark) ---------- */
// who marks: in a tutor's course its tutor (and the Supademy team), in every other course the teachers
const teaches = STEM.teachesCourse = c => { const u = STEM.state.user || {}; return c && c.tutor_id ? u.role === 'admin' || (u.role === 'tutor' && c.tutor_id === u.id) : ui.isStaff(); };
// the students of a tutor's course come from its places (a child's name is shortened); elsewhere from the school's people
const peopleOf = async c => c && c.tutor_id ? (await store().tutorCoursePeople(c.id)).filter(m => m.status === 'active' || m.done || m.status === 'left' || m.status === 'removed' || m.status === 'stopped').map(m => ({ id: m.user_id, full_name: m.name, username: '', grade: m.grade, role: 'student', place: m.status === 'active' })) : store().listProfiles();
// Photos of paper work: the thumbnails of a hand-in, filled in once their addresses are known.
const photoRow = (files, removable) => files && files.length ? `<div class="photorow">${files.map(f => `<span class="shot"><img data-path="${E(f)}" alt="Photo of your work">${removable ? `<button type="button" class="rm" data-path="${E(f)}" aria-label="Remove photo">×</button>` : ''}</span>`).join('')}</div>` : '';
const showPhotos = el => el.querySelectorAll('img[data-path]').forEach(async img => {
  const path = img.dataset.path;
  try { img.src = await store().handInUrl(path); img.onclick = () => ui.modal(`<img class="shotfull" src="${E(img.src)}" alt="Photo of your work">`, { wide: true }); }
  catch (e) { img.alt = 'This photo is still on its way, or it could not be loaded.'; const t = ev => { if (!img.isConnected) removeEventListener('uploads', t); else if (ev.detail.path === path && ev.detail.state === 'done') { removeEventListener('uploads', t); showPhotos(img.parentElement); } }; addEventListener('uploads', t); }
});
/* Long editors (an exam, a course): what is typed is kept on this device until it is saved.
   take() gives the editor's contents, put(contents) shows them. Returns { saved() } for after a successful save. */
STEM.keepEditor = (el, name, { take, put, fresh }) => {
  const K = STEM.kept('edit:' + name), text = () => JSON.stringify(take()), stampOf = s => { let h = 5381; for (let i = 0; i < s.length; i++) h = (h * 33 ^ s.charCodeAt(i)) >>> 0; return h; };
  const first = text(), stamp = fresh ? 0 : stampOf(first), old = K.get(); let timer = null, over = false;
  const bar = (msg, label, act) => { const b = document.createElement('div'); b.className = 'out row between keptbar'; b.setAttribute('role', 'status'); b.style.marginBottom = '14px';
    b.innerHTML = `<span>${E(msg)}</span><button type="button" class="btn ghost sm">${E(label)}</button>`; b.querySelector('button').onclick = () => { b.remove(); act(); }; (el.querySelector('.wrap form') || el.firstElementChild).before(b); };
  const drop = () => { clearTimeout(timer); K.clear(); };
  if (old && old.text && old.text !== first) {
    if (old.stamp === stamp) { put(JSON.parse(old.text)); bar('Your unsaved changes are back.', 'Discard them', () => { over = true; drop(); STEM.route(); }); }
    else { over = true; bar('This was saved again after your unsaved changes.', 'Show my changes', () => { over = false; put(JSON.parse(old.text)); }); }   // never over a colleague's work without asking
  }
  const look = () => { if (over) return; clearTimeout(timer); timer = setTimeout(() => { const now = text(); if (now === first) K.clear(); else K.set({ stamp, text: now }); }, 300); };
  ['input', 'change', 'click'].forEach(ev => el.addEventListener(ev, look));
  return { saved: () => { over = true; drop(); } };
};
const recount = () => { if (STEM.refreshTabBadges) STEM.refreshTabBadges(true); };   // the menu's number follows at once
STEM.pages.push({
  name: 'assignment', match: r => r.startsWith('assignment-') ? { id: r.slice(11) } : null, roles: ['student', 'teacher', 'admin', 'educator', 'tutor'],
  async render(el, { id }) {
    let d; try { d = await store().getAssignment(id); } catch (e) { el.innerHTML = ui.band('Assignment not found'); return; }
    const { assignment: a, course: c } = d;
    const head = ui.band(E(a.title), `${E(c ? c.title : '')} · ${a.points} points${a.due_date ? ' · Due ' + fmtDate(a.due_date) : ''}`, c ? cc(c) : undefined);
    const lastDay = String(a.due_date || '').slice(0, 10), after = d => !!lastDay && new Date(d || Date.now()).toLocaleDateString('en-CA') > lastDay;   // work is late from the day after
    const back = c ? `<a class="btn ghost" style="margin-bottom:12px" href="#course-${E(c.id)}">← ${E(c.title)}</a>` : '';
    if (teaches(c)) {
      const [subs, people] = await Promise.all([store().submissionsFor(id), peopleOf(c)]);
      const who = u => people.find(p => p.id === u) || { full_name: 'Deleted user', grade: '' };
      const students = people.filter(p => p.role === 'student' && p.place !== false).length;
      el.innerHTML = head + `<div class="band"><div class="wrap">${back}
        <div class="out task"><b>Instructions</b>${ui.richText(a.instructions)}</div>
        <div class="stats four"><div class="stat"><small>Submitted</small><b>${subs.length} / ${students}</b></div><div class="stat"><small>Marked</small><b>${subs.filter(s => s.grade != null).length}</b></div><div class="stat"><small>Average</small><b>${subs.some(s => s.grade != null) ? Math.round(10 * subs.filter(s => s.grade != null).reduce((t, s) => t + s.grade, 0) / subs.filter(s => s.grade != null).length) / 10 + ' / ' + a.points : '—'}</b></div><div class="stat"><small>Points</small><b>${a.points}</b></div></div>
        <h3 class="sec">Submissions</h3>
        ${subs.length ? subs.sort((x, y) => (x.grade != null) - (y.grade != null) || String(y.submitted_at).localeCompare(String(x.submitted_at))).map(s => `<div class="card subcard" data-id="${E(s.id)}">
          <div class="row between"><b>${E(who(s.user_id).full_name)} <small class="muted">${E(who(s.user_id).grade)}</small></b><small class="muted">Submitted ${fmtDate(s.submitted_at)}${after(s.submitted_at) ? ' <span class="badge soft">Late</span>' : ''}</small></div>
          <div class="answerbox">${E(s.answer).replace(/\n/g, '<br>')}</div>
          ${photoRow(s.files)}
          <div class="gradeRow"><label class="inline">Grade <input type="number" class="gv" min="0" max="${a.points}" value="${s.grade ?? ''}"> / ${a.points}</label>
          <label class="grow">Feedback<textarea class="fbk" rows="2">${E(s.feedback || '')}</textarea></label><button class="btn ${s.grade != null ? 'ghost' : 'y'} sg">Save grade</button></div></div>`).join('') : '<p class="empty">No one has submitted yet.</p>'}
      </div></div>`;
      showPhotos(el);
      el.querySelectorAll('.subcard').forEach(card => card.querySelector('.sg').onclick = async () => {
        const g = card.querySelector('.gv').value; if (g === '' || +g < 0 || +g > a.points) { ui.toast(`Enter a grade from 0 to ${a.points}`, 'bad'); return; }
        try { await store().gradeSubmission(card.dataset.id, Math.round(+g), card.querySelector('.fbk').value.trim()); ui.toast('Grade saved'); recount(); card.querySelector('.sg').className = 'btn ghost sg'; } catch (e) { ui.toast(ui.err(e), 'bad'); }
      });
      return;
    }
    const mine = (await store().mySubmissions()).find(s => s.assignment_id === id), graded = mine && mine.grade != null;
    // an answer not sent yet is kept on this device, for this person only, until it is handed in
    const K = STEM.kept('answer:' + id), sent = mine ? mine.answer || '' : '';
    let kept = (!graded && K.get()) || ''; if (kept === sent) kept = ''; if (!kept) K.clear();
    el.innerHTML = head + `<div class="band"><div class="wrap narrow2">${back}
      <div class="out task"><b>Instructions</b>${ui.richText(a.instructions)}</div>
      ${graded ? `<div class="out okbox"><p class="eq">Grade: ${mine.grade} / ${a.points}</p>${mine.feedback ? `<p><b>Feedback from your teacher:</b> ${E(mine.feedback)}</p>` : ''}</div>` : ''}
      ${!mine && after() ? '<p class="out latenote" role="status">The due date has passed. You can still hand this in: your teacher will see that it is late.</p>' : ''}<form class="card stackform"><label>Your answer<textarea name="ans" rows="10" ${graded ? 'disabled' : ''}>${E(kept || sent)}</textarea></label>${kept ? '<p class="note keptnote" role="status">This is your unsent answer, kept on this device.</p>' : ''}
        ${photoRow(mine && mine.files, !graded)}<div class="photorow newshots"></div>
        ${graded ? '' : '<label>Photos of your work <small class="muted">(up to four; they are made smaller by themselves)</small><input type="file" class="shots" accept="image/*" multiple></label>'}
        ${graded ? '<p class="note">This work has been marked, so it can no longer be changed.</p>' : `<div class="row between"><span class="note">${mine ? 'Submitted ' + fmtDate(mine.submitted_at) + '. You can update your answer until it is marked.' : 'Not submitted'}</span><button class="btn y">${mine ? 'Update answer' : 'Submit'}</button></div>`}
      </form><p class="note">Write in your own words. You may ask the AI tutor for hints, but your teacher wants to see your thinking.</p></div></div>`;
    const f = el.querySelector('form');
    f.ans.oninput = () => { if (f.ans.value.trim() && f.ans.value !== sent) K.set(f.ans.value); else K.clear(); };
    showPhotos(el);
    const had = (mine && mine.files) || [], add = [];
    let keep = [...had];
    el.querySelectorAll('.photorow .rm').forEach(b => b.onclick = () => { keep = keep.filter(x => x !== b.dataset.path); b.parentElement.remove(); });
    const drawNew = () => {
      const row = el.querySelector('.newshots');
      row.innerHTML = add.map((p, i) => `<span class="shot"><img src="${E(p.data)}" alt="Photo of your work"><button type="button" class="rm" data-i="${i}" aria-label="Remove photo">×</button></span>`).join('');
      row.querySelectorAll('.rm').forEach(b => b.onclick = () => { const [p] = add.splice(+b.dataset.i, 1); STEM.uploads.cancel(p.up.id); drawNew(); });
    };
    const input = el.querySelector('.shots');
    // a photo is made small and goes up the moment it is chosen, while the answer is still being written
    if (input) input.onchange = () => {
      for (const file of input.files) {
        if (keep.length + add.length >= 4) { ui.toast('Four photos is the most.', 'bad'); break; }
        const up = STEM.uploads.add(file, { bucket: 'hand-ins', folder: id, kind: 'photo', near: f }), p = { up, path: up.path, data: URL.createObjectURL(file) }; add.push(p);
        STEM.uploads.wait([up]).catch(er => { const at = add.indexOf(p); if (at >= 0) { add.splice(at, 1); drawNew(); ui.toast(ui.err(er), 'bad'); } });
      }
      input.value = ''; drawNew();
    };
    f.onsubmit = async e => { e.preventDefault(); const ans = f.ans.value.trim(); if (!ans && !keep.length && !add.length) { ui.toast('Write your answer or add a photo first', 'bad'); return; }
      const btn = f.querySelector('button.y'); btn.disabled = true;
      try { await store().submitAssignment(id, ans, { add, keep, had }); K.clear(); const going = add.filter(p => p.up.state !== 'done').length; add.splice(0).forEach(p => STEM.uploads.after(p.up.id, { do: 'kept' }).catch(() => {}));
        ui.toast(going ? 'Submitted. Your photos are still uploading: keep Supademy open until they are saved.' : 'Submitted. Your teacher will mark it.'); recount(); STEM.route({ keepScroll: true }); } catch (er) { btn.disabled = false; ui.toast(ui.err(er), 'bad'); } };
  }
});

/* ---------- Course editor (teachers) ---------- */
/* ---------- Course progress report (teachers) ---------- */
STEM.pages.push({
  name: 'course-report', match: r => r.startsWith('course-report-') ? { id: r.slice(14) } : null, roles: ['teacher', 'admin', 'educator', 'tutor'],
  async render(el, { id }) {
    let d; try { d = await store().getCourse(id); } catch (e) { el.innerHTML = ui.band('Course not found'); return; }
    if (!teaches(d.course)) { el.innerHTML = ui.band('Only the course\'s teachers can see this report'); return; }
    const [prog, subs, people] = await Promise.all([store().allLessonProgress(), store().allSubmissions(), peopleOf(d.course)]);
    const { course: c, lessons, assignments } = d, aIds = new Set(assignments.map(a => a.id));
    const rows = people.filter(p => p.role === 'student').map(p => { const lp = prog.filter(x => x.user_id === p.id && x.course_id === id), ss = subs.filter(s => s.user_id === p.id && aIds.has(s.assignment_id)), g = ss.filter(s => s.grade != null);
      const pts = g.reduce((t, s) => t + s.grade, 0), max = g.reduce((t, s) => t + ((assignments.find(a => a.id === s.assignment_id) || {}).points || 0), 0);
      return { p, done: lp.length, subs: ss.length, marked: g.length, pct: max ? Math.round(100 * pts / max) : null }; }).sort((a, b) => b.done - a.done || a.p.full_name.localeCompare(b.p.full_name));
    el.innerHTML = ui.band(`Progress: ${E(c.title)}`, `${lessons.length} lessons · ${assignments.length} assignments`, cc(c)) + `<div class="band"><div class="wrap">
      <div class="row between"><a class="btn ghost" href="#course-${E(id)}">← Course</a><button class="btn ghost csv">Download CSV</button></div>
      <div class="stats four"><div class="stat"><small>Students started</small><b>${rows.filter(r => r.done).length} / ${rows.length}</b></div><div class="stat"><small>Finished all lessons</small><b>${rows.filter(r => lessons.length && r.done >= lessons.length).length}</b></div><div class="stat"><small>Assignments submitted</small><b>${subs.filter(s => aIds.has(s.assignment_id)).length}</b></div><div class="stat"><small>Waiting to be marked</small><b>${subs.filter(s => aIds.has(s.assignment_id) && s.grade == null).length}</b></div></div>
      ${ui.table([{ h: 'Student', v: r => c.tutor_id ? E(r.p.full_name) : `<a href="#student-${E(r.p.id)}">${E(r.p.full_name)}</a>` }, { h: 'Grade', v: r => E(r.p.grade) },
        { h: 'Lessons done', v: r => `${ui.bar(r.done, lessons.length || 1, cc(c))}<small>${r.done} / ${lessons.length}</small>` },
        { h: 'Assignments', v: r => `${r.subs} / ${assignments.length}${r.marked ? ` (${r.marked} marked)` : ''}`, cls: 'num' }, { h: 'Assignment score', v: r => r.pct == null ? '—' : r.pct + '%', cls: 'num' }], rows, 'No students yet.')}
      ${assignments.length ? `<h3 class="sec">Mark assignments</h3><div class="alist">${assignments.map(a => `<a class="acard" href="#assignment-${E(a.id)}"><b>${E(a.title)}</b><small>${subs.filter(s => s.assignment_id === a.id).length} submitted · ${subs.filter(s => s.assignment_id === a.id && s.grade == null).length} to mark</small></a>`).join('')}</div>` : ''}
    </div></div>`;
    el.querySelector('.csv').onclick = () => ui.download(`${c.title.replace(/\W+/g, '-')}-progress.csv`, ui.csv([['Student', 'Username', 'Grade', 'Lessons done', 'Lessons total', 'Assignments submitted', 'Assignments marked', 'Assignment score %'], ...rows.map(r => [r.p.full_name, r.p.username, r.p.grade, r.done, lessons.length, r.subs, r.marked, r.pct ?? ''])]));
  }
});
})();
