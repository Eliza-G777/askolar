/* Exams: the list. Taking one (space/exam-take.js), the editor and the results (space/exam-edit.js) are loaded when they are opened. */
(() => {
const ui = STEM.ui, { E, subj, fmtDate } = ui, store = () => STEM.store;

/* ---------- Exams list ---------- */
STEM.pages.push({
  name: 'exams', match: r => r === 'exams' ? {} : null, roles: ['student', 'teacher', 'admin', 'educator'],
  async render(el) {
    const staff = ui.isStaff();
    el.innerHTML = ui.band(staff ? 'Exam builder' : 'Exams', staff ? 'Create exams, publish them to students and read the results.' : 'Exams are marked straight away. Passing them moves you towards your certificates.') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const wrap = el.querySelector('.band:last-child .wrap');
    const exams = await store().listExams();
    if (staff) {
      const atts = await store().allAttempts();
      wrap.innerHTML = `<div class="row between"><div class="row"><select class="fs" aria-label="Subject"><option value="">All subjects</option>${STEM.state.subjects.map(s => `<option value="${E(s.id)}">${E(s.name)}</option>`).join('')}</select></div><a class="btn y" href="#edit-new">+ New exam</a></div><div class="list2"></div>`;
      const draw = () => {
        const f = wrap.querySelector('.fs').value;
        if (!exams.length) { wrap.innerHTML = '<div class="dempty"><p>No exams yet. Write the questions yourself, paste them from a text, or let the AI draft them for you to check.</p><a class="btn y" href="#edit-new">+ New exam</a></div>'; return; }
        wrap.querySelector('.list2').innerHTML = ui.table([
          { h: 'Exam', v: e => `<b>${E(e.title)}</b><br><small class="muted">${E(subj(e.subject_id).name)}${e.grade ? ' · ' + E(e.grade) : ''}</small>` },
          { h: 'Questions', v: e => e.question_count ?? '', cls: 'num' },
          { h: 'Status', v: e => e.published ? '<span class="badge ok">Published</span>' : '<span class="badge soft">Draft</span>' },
          { h: 'Attempts', v: e => atts.filter(a => a.exam_id === e.id).length, cls: 'num' },
          { h: '', v: e => `<div class="row tight"><a class="btn ghost sm" href="#edit-${E(e.id)}">Edit</a><a class="btn ghost sm" href="#results-${E(e.id)}">Results</a><button class="btn ghost sm dup" data-id="${E(e.id)}">Copy</button><button class="btn ghost sm del" data-id="${E(e.id)}">Delete</button></div>` }
        ], exams.filter(e => !f || e.subject_id === f), 'No exams in this subject yet.');
        wrap.querySelectorAll('.del').forEach(b => b.onclick = async () => {
          if (!await ui.confirm('Delete this exam and all its results? This cannot be undone.', 'Delete', true)) return;
          try { await store().deleteExam(b.dataset.id); ui.toast('Exam deleted'); STEM.route(); } catch (e) { ui.toast(ui.err(e), 'bad'); }
        });
        wrap.querySelectorAll('.dup').forEach(b => b.onclick = async () => {
          try { const { exam, questions } = await store().getExamForEdit(b.dataset.id); const id = await store().saveExam({ ...exam, id: null, title: exam.title + ' (copy)', published: false }, questions); ui.toast('Copied as a draft'); STEM.at.hash = 'edit-' + id; } catch (e) { ui.toast(ui.err(e), 'bad'); }
        });
      };
      wrap.querySelector('.fs').onchange = draw; draw(); return;
    }
    const atts = await store().myAttempts();
    const pub = exams.filter(e => e.published);
    if (!pub.length) { wrap.innerHTML = '<div class="dempty"><p>No exams are open right now. You can prepare with a lesson or a lab.</p><div class="row"><a class="btn y" href="#learn">Courses</a><a class="btn ghost" href="#labs">Explore labs</a></div></div>'; return; }
    wrap.innerHTML = `<div class="examgrid">${pub.map(e => {
      const mine = atts.filter(a => a.exam_id === e.id), best = mine.reduce((m, a) => Math.max(m, +a.percent), -1), passed = mine.some(a => a.passed);
      const left = e.max_attempts === 0 ? Infinity : e.max_attempts - mine.length, S = subj(e.subject_id);
      return `<div class="examcard" style="--c:${S.color}"><small>${E(S.name)}${e.grade ? ' · ' + E(e.grade) : ''}</small><h3>${E(e.title)}</h3><p>${E(e.description || '')}</p>
        <p class="note">${e.time_limit ? e.time_limit + ' minutes' : 'No time limit'} · pass mark ${e.pass_mark}% · ${e.max_attempts === 0 ? 'practice, unlimited tries' : `${Math.max(left, 0)} of ${e.max_attempts} attempt${e.max_attempts > 1 ? 's' : ''} left`}</p>
        ${mine.length ? `<p>${passed ? '<span class="badge ok">Passed</span>' : '<span class="badge bad">Not passed yet</span>'} Best score ${best}%</p>` : ''}
        ${left > 0 ? `<a class="btn ${mine.length ? 'ghost' : 'y'}" href="#exam-${E(e.id)}">${mine.length ? 'Try again' : 'Start exam'}</a>` : '<p class="note">No attempts left.</p>'}</div>`;
    }).join('')}</div>`;
  }
});

/* ---------- One exam: its pages are loaded by name ---------- */
const door = (name, match, roles, files, show) => STEM.pages.push({ name, match, roles, async render(el, m) {
  if (!STEM[show]) { el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`; try { await STEM.teach('questions', 'store-questions', ...files); } catch (e) { el.innerHTML = `<div class="band"><div class="wrap"><p class="empty">This page did not load. Check your internet and try again.</p><button class="btn ghost" onclick="STEM.route()">Try again</button></div></div>`; return; } }
  STEM.teachStore(); await STEM[show](el, m); } });
const STAFF = ['teacher', 'admin', 'educator'];
door('exam', r => r.startsWith('exam-') && r !== 'exam-builder' ? { id: r.slice(5) } : null, ['student', ...STAFF], ['exam-take'], 'examTake');
door('edit', r => r.startsWith('edit-') ? { id: r.slice(5) } : null, STAFF, ['question-edit', 'exam-edit'], 'examEdit');
door('results', r => r.startsWith('results-') ? { id: r.slice(8) } : null, STAFF, ['question-edit', 'exam-edit'], 'examResults');
})();
