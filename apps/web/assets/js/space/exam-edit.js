/* The exam editor and the results of an exam, with the answers a teacher has to mark. Loaded by name from pages/exams.js. */
(() => {
const ui = STEM.ui, { E, subj, fmtDate } = ui, store = () => STEM.store, Q = STEM.questions;
const css = document.createElement('style');
css.textContent = `.marklist{list-style:none;margin:0 0 28px;padding:0}.marklist li{display:grid;gap:10px;padding:16px 0;border-top:1px solid var(--line2)}.marklist p{margin:0}.markrow{align-items:end;gap:12px}.markrow label{display:grid;gap:4px;font-size:var(--text)}.markrow .grow{flex:1 1 220px}.markrow input{min-height:44px;padding:8px 12px;border:1px solid var(--field,var(--line));border-radius:10px;background:var(--panel);color:var(--ink);font:inherit;width:100%}.markrow .mk{width:7em}`;
document.head.appendChild(css);

/* ---------- The editor ---------- */
STEM.examEdit = async (el, { id }) => {
    let exam = { title: '', subject_id: STEM.state.subjects[0] ? STEM.state.subjects[0].id : '', grade: '', description: '', time_limit: 20, pass_mark: 60, max_attempts: 1, published: false }, qs = [];
    if (id !== 'new') { const d = await store().getExamForEdit(id); if (!d.exam) { el.innerHTML = ui.band('Exam not found'); return; } exam = d.exam; qs = d.questions.map(q => ({ id: q.id, kind: q.kind, question: q.question, options: [...(q.options || [])], answer: q.answer, points: q.points, explanation: q.explanation, spec: q.spec })); }
    el.innerHTML = ui.band(id === 'new' ? 'New exam' : 'Edit exam', 'Write questions, choose the correct answer, then publish when ready.') + `<div class="band"><div class="wrap">
      <form class="card editor">
        <div class="grid2">
          <label>Title<input name="title" required maxlength="120"></label>
          <label>Subject<select name="subject_id">${STEM.state.subjects.map(s => `<option value="${E(s.id)}">${E(s.name)}</option>`).join('')}</select></label>
          <label>For grade<input name="grade" placeholder="e.g. Grade 9–10" maxlength="30"></label>
          <label>Time limit (minutes, 0 = none)<input name="time_limit" type="number" min="0" max="300"></label>
          <label>Pass mark (%)<input name="pass_mark" type="number" min="0" max="100"></label>
          <label>Attempts allowed (0 = unlimited practice)<input name="max_attempts" type="number" min="0" max="20"></label>
        </div>
        <label>Instructions for students<textarea name="description" rows="2" maxlength="600"></textarea></label>
        <label class="check"><input type="checkbox" name="published"> Published (students can see and take it)</label>
      </form>
      <div class="questions"></div>
      <div class="row end" style="margin-top:18px"><a class="btn ghost" href="#exams">Cancel</a><button class="btn y save">Save exam</button></div>
    </div></div>`;
    const f = el.querySelector('form');
    ['title', 'subject_id', 'grade', 'description', 'time_limit', 'pass_mark', 'max_attempts'].forEach(k => f[k].value = exam[k] ?? '');
    f.published.checked = !!exam.published;
    const ed = STEM.questionEditor(el.querySelector('.questions'), qs, { about: () => ({ subject_id: f.subject_id.value, grade: f.grade.value, topic: f.title.value }) });
    const FIELDS = ['title', 'subject_id', 'grade', 'description', 'time_limit', 'pass_mark', 'max_attempts'];
    const work = STEM.keepEditor(el, 'exam:' + id, { fresh: id === 'new', take: () => ({ f: FIELDS.map(k => f[k].value), pub: f.published.checked, qs }),
      put: d => { FIELDS.forEach((k, i) => { f[k].value = d.f[i]; }); f.published.checked = d.pub; qs.splice(0, qs.length, ...d.qs.map(STEM.questions.tidy)); ed.draw(); } });
    el.querySelector('.save').onclick = async () => {
      const data = { id: id === 'new' ? null : id, title: f.title.value.trim(), subject_id: f.subject_id.value, grade: f.grade.value.trim(), description: f.description.value.trim(),
        time_limit: +f.time_limit.value || 0, pass_mark: Math.min(100, Math.max(0, +f.pass_mark.value || 0)), max_attempts: Math.max(0, +f.max_attempts.value || 0), published: f.published.checked };
      if (!data.title) { ui.toast('Give the exam a title', 'bad'); f.title.focus(); return; }
      let clean; try { clean = ed.clean(); } catch (x) { ui.toast(x.message, 'bad'); return; }
      if (!clean.length) { ui.toast('Add at least one question', 'bad'); return; }
      try { const newId = await store().saveExam(data, clean); work.saved(); ui.toast(data.published ? 'Saved and published' : 'Saved as draft'); STEM.at.hash = 'edit-' + newId; if (id === newId) STEM.route(); }
      catch (e) { ui.toast(ui.err(e), 'bad'); }
    };
};

/* ---------- Exam results (teachers) ---------- */
STEM.examResults = async (el, { id }) => {
    el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const [{ exam, questions }, atts, people] = await Promise.all([store().getExamForEdit(id), store().allAttempts(), store().listProfiles()]);
    if (!exam) { el.innerHTML = ui.band('Exam not found'); return; }
    const mine = atts.filter(a => a.exam_id === id), who = uid => people.find(p => p.id === uid) || { full_name: 'Deleted user', grade: '' };
    const best = {}; mine.forEach(a => { if (!best[a.user_id] || a.percent > best[a.user_id].percent) best[a.user_id] = a; });
    const rows = Object.values(best).map(a => ({ ...a, p: who(a.user_id), n: mine.filter(x => x.user_id === a.user_id).length })).sort((a, b) => b.percent - a.percent);
    // answers a rule cannot mark: the teacher reads them here, one question at a time
    const byId = Object.fromEntries(questions.map(q => [q.id, q])), wait = mine.flatMap(a => (a.detail || []).filter(d => d.pending && byId[d.id]).map(d => ({ a, d, q: byId[d.id], p: who(a.user_id) }))).sort((x, y) => x.q.position - y.q.position || String(x.a.submitted_at).localeCompare(String(y.a.submitted_at)));
    const avg = rows.length ? Math.round(rows.reduce((t, r) => t + +r.percent, 0) / rows.length) : 0, pass = rows.filter(r => r.passed).length;
    const item = questions.map(q => { const ds = mine.map(a => (a.detail || []).find(d => d.id === q.id)).filter(Boolean); return { q, n: ds.length, ok: ds.filter(d => d.correct).length }; });
    el.innerHTML = ui.band(`Results: ${E(exam.title)}`, `${E(subj(exam.subject_id).name)} · pass mark ${exam.pass_mark}%`) + `<div class="band"><div class="wrap">
      <div class="stats four"><div class="stat"><small>Students</small><b>${rows.length}</b></div><div class="stat"><small>Attempts</small><b>${mine.length}</b></div><div class="stat"><small>Average best score</small><b>${rows.length ? avg + '%' : '—'}</b></div><div class="stat"><small>Pass rate</small><b>${rows.length ? Math.round(100 * pass / rows.length) + '%' : '—'}</b></div></div>
      ${wait.length ? `<section class="tomark"><h3 class="sec">To mark <small class="muted">${wait.length}</small></h3><ol class="marklist">${wait.map((w, i) => `<li data-i="${i}"><p class="qtext"><span data-noi18n>${E(w.q.question)}</span></p><p class="muted" data-noi18n>${E(w.p.full_name)}</p>${Q.review(w.q, w.d, { right: Q.right(w.q) })}
        ${w.q.kind === 'code' && (w.q.spec || {}).tests ? '<div class="row"><button type="button" class="btn ghost sm runc">Run the checks</button><span class="note said" role="status"></span></div>' : ''}
        <div class="row markrow"><label>Marks (0 to ${w.q.points})<input type="number" class="mk" min="0" max="${w.q.points}" inputmode="numeric"></label><label class="grow">A word to the student<input class="mn" maxlength="600"></label><button type="button" class="btn y sm give">Save the marks</button></div></li>`).join('')}</ol></section>` : ''}
      <div class="row between"><h3 class="sec">Students (best attempt)</h3><div class="row"><button class="btn ghost csv">Download CSV</button><a class="btn ghost" href="#edit-${E(id)}">Edit exam</a></div></div>
      ${ui.table([{ h: 'Student', v: r => `<a href="#student-${E(r.user_id)}">${E(r.p.full_name)}</a>` }, { h: 'Grade', v: r => E(r.p.grade) }, { h: 'Score', v: r => `${r.score} / ${r.max_score}`, cls: 'num' }, { h: '%', v: r => r.percent + '%', cls: 'num' },
        { h: 'Result', v: r => r.waiting ? '<span class="badge soft">To mark</span>' : r.passed ? '<span class="badge ok">Passed</span>' : '<span class="badge bad">Not passed</span>' }, { h: 'Attempts', v: r => r.n, cls: 'num' }, { h: 'Date', v: r => fmtDate(r.submitted_at) }], rows, 'No one has taken this exam yet.')}
      <h3 class="sec">Question analysis</h3><p class="note">Share of attempts that got each question right. Low bars show topics to teach again.</p>
      <div class="items">${item.map((x, i) => `<div class="itemrow"><span data-noi18n>${i + 1}. ${E(x.q.question)}</span>${ui.bar(x.ok, x.n || 1, x.n && x.ok / x.n < 0.5 ? 'var(--red)' : 'var(--bio)')}<b>${x.n ? Math.round(100 * x.ok / x.n) + '%' : '—'}</b></div>`).join('')}</div>
    </div></div>`;
    el.querySelectorAll('.marklist li').forEach(li => { const w = wait[+li.dataset.i], run = li.querySelector('.runc'), mk = li.querySelector('.mk');
      if (run) run.onclick = async () => { const said = li.querySelector('.said'); run.disabled = true; said.textContent = 'Running…'; const r = await Q.run(w.q.spec, (w.d.given || {}).code || '').catch(x => ({ error: ui.err(x), results: [] })); run.disabled = false; const n = r.results.filter(x => x[1]).length;
        said.textContent = r.error ? String(r.error).split('\n').pop() : `${n} of ${r.results.length} checks passed`; if (!mk.value && r.results.length) mk.value = Math.floor(w.q.points * n / r.results.length); };
      li.querySelector('.give').onclick = async e => { const n = mk.value.trim() === '' ? NaN : +mk.value; if (!Number.isInteger(n) || n < 0 || n > w.q.points) { ui.toast(`Give from 0 to ${w.q.points} marks`, 'bad'); mk.focus(); return; } e.target.disabled = true;
        try { await store().markAttempt(w.a.id, w.q.id, n, li.querySelector('.mn').value.trim()); ui.toast('Marks saved'); const y = scrollY; await STEM.examResults(el, { id }); scrollTo(0, y); } catch (x) { e.target.disabled = false; ui.toast(ui.err(x), 'bad'); } }; });
    el.querySelector('.csv').onclick = () => ui.download(`${exam.title.replace(/\W+/g, '-')}-results.csv`, ui.csv([['Student', 'Username', 'Grade', 'Score', 'Max', 'Percent', 'Passed', 'Attempts', 'Date'], ...rows.map(r => [r.p.full_name, r.p.username, r.p.grade, r.score, r.max_score, r.percent, r.passed ? 'yes' : 'no', r.n, String(r.submitted_at).slice(0, 10)])]));
};
})();
