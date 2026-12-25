/* Askolar 2.0c: one activity, many steps.
   A teacher turns an assignment into steps: Read (a short lesson), Lab, Python and Quiz. The student goes through them
   in one flow, with a progress line, and hands in once. The database marks the quiz (students never see the answers)
   and checks lab visits itself; the teacher confirms the mark with one click.
   See backend/supabase/migrations/*_askolar_activities.sql. */
(() => {
const ui = STEM.ui, { E, subj } = ui, store = () => STEM.store, ico = STEM.ico;
const KINDS = { read: ['book', 'Read', '#4f46e5'], lab: ['flask', 'Lab', '#2563eb'], code: ['code', 'Python', '#0f766e'], quiz: ['check', 'Quiz', '#e11d48'] };
const clean = steps => (steps || []).slice(0, 12).map(s => {
  if (s.kind === 'read') return { kind: 'read', title: String(s.title || '').slice(0, 120), body: String(s.body || '').slice(0, 8000) };
  if (s.kind === 'lab') { if (!STEM.state.labs.some(l => l.id === s.lab_id)) throw new Error('Choose a lab for each Lab step'); return { kind: 'lab', lab_id: s.lab_id, task: String(s.task || '').slice(0, 500) }; }
  if (s.kind === 'code') return { kind: 'code', prompt: String(s.prompt || '').slice(0, 2000), starter: String(s.starter || '').slice(0, 4000) };
  if (s.kind === 'quiz') { const qs = (s.questions || []).map((q, i) => { const o = (q.options || []).map(x => String(x || '').trim()).filter(Boolean);
      if (!String(q.q || '').trim() || o.length < 2) throw new Error(`Each quiz question needs a question and two answers (question ${i + 1})`); return { q: String(q.q).trim().slice(0, 500), options: o.slice(0, 6) }; });
    if (!qs.length) throw new Error('A quiz needs at least one question'); return { kind: 'quiz', questions: qs }; }
  throw new Error('Unknown step');
});
// keys: { "<step index>": [right option, …] } built from the editor's quiz questions
const keysOf = steps => Object.fromEntries(steps.map((s, i) => s.kind === 'quiz' ? [String(i), s.questions.map(q => +q.correct || 0)] : null).filter(Boolean));

/* ---------- data: LIVE and DEMO ---------- */
const live = s => { const { sb, q, rpc } = s._space; return {
  async saveActivity(aid, steps) { const st = clean(steps), keys = keysOf(steps);
    await q(sb().from('assignments').update({ steps: st }).eq('id', aid)); await q(sb().from('assignment_keys').upsert({ assignment_id: aid, answers: keys })); return st; },
  async activityKey(aid) { const r = await q(sb().from('assignment_keys').select('answers').eq('assignment_id', aid)); return (r[0] || {}).answers || {}; },
  submitActivity: (aid, answer, quiz, done) => rpc('submit_activity', { p_assignment: aid, p_answer: answer, p_quiz: quiz || {}, p_done: done || {} })
}; };
const demo = s => { const S = s._space, { db, save } = S, me = () => S.me();
  const run = f => { try { const v = f(); save(); return Promise.resolve(JSON.parse(JSON.stringify(v === undefined ? null : v))); } catch (e) { return Promise.reject(e); } };
  const A = id => (db().assignments || []).find(a => a.id === id);
  const tutorCourse = a => a && (db().courses || []).find(c => c.id === a.course_id && c.tutor_id);
  return {
    saveActivity: (aid, steps) => run(() => { const a = A(aid), tc = tutorCourse(a); if (!me() || !(tc ? S.ownsCourse(tc) || me().role === 'admin' : ['teacher', 'admin', 'educator'].includes(me().role))) throw new Error('Only teachers can build activities'); if (!a) throw new Error('Assignment not found');
      a.steps = clean(steps); (db().assignment_keys = db().assignment_keys || {})[aid] = keysOf(steps); return a.steps; }),
    activityKey: aid => run(() => ((db().assignment_keys || {})[aid]) || {}),
    submitActivity: (aid, answer, quiz = {}, done = {}) => run(() => { const u = me(); if (!u) throw new Error('Log in first'); const a = A(aid), tc = tutorCourse(a); if (!a || (tc && !S.courseVisible(tc))) throw new Error('Activity not found');
      const subs = db().submissions; let sub = subs.find(x => x.assignment_id === aid && x.user_id === u.id); if (sub && sub.grade != null) throw new Error('This work has been marked, so it can no longer be changed');
      const key = (db().assignment_keys || {})[aid] || {}; let sc = 0, mx = 0; const d = {};
      (a.steps || []).forEach((st, i) => { if (st.kind === 'quiz') { st.questions.forEach((_, j) => { mx++; if (quiz[i] && quiz[i][j] != null && +quiz[i][j] === +(key[i] || [])[j]) sc++; }); d[i] = !!quiz[i]; }
        else if (st.kind === 'lab') d[i] = (db().progress || []).some(p => p.user_id === u.id && p.lab_id === st.lab_id); else d[i] = !!done[i]; });
      if (!sub) { sub = { id: S.uid(), assignment_id: aid, user_id: u.id, grade: null, feedback: '' }; subs.push(sub); }
      Object.assign(sub, { answer: String(answer || ''), submitted_at: S.nowISO(), auto_score: mx ? sc : null, auto_max: mx ? mx : null, steps_done: d });
      return { score: mx ? sc : null, max: mx ? mx : null, done: d }; })
  }; };
const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };

/* ---------- Teachers: build the steps ---------- */
const labOptions = sel => STEM.state.subjects.filter(s => s.published !== false).map(s => `<optgroup label="${E(s.name)}">${STEM.state.labs.filter(l => l.subject_id === s.id && l.published !== false).map(l => `<option value="${E(l.id)}" ${l.id === sel ? 'selected' : ''}>${E(l.title)}</option>`).join('')}</optgroup>`).join('');
const builder = async (box, a) => {
  let steps = JSON.parse(JSON.stringify(a.steps || [])); const key = await STEM.ds.safe(() => store().activityKey(a.id), {});
  steps.forEach((s, i) => { if (s.kind === 'quiz') s.questions.forEach((q, j) => { q.correct = (key[i] || [])[j] || 0; }); });
  const read = () => [...box.querySelectorAll('.abstep')].map(b => { const k = b.dataset.k, v = c => (b.querySelector(c) || {}).value || '';
    if (k === 'read') return { kind: k, title: v('.at'), body: v('.ab') };
    if (k === 'lab') return { kind: k, lab_id: v('.al'), task: v('.ak') };
    if (k === 'code') return { kind: k, prompt: v('.ap'), starter: v('.as') };
    return { kind: k, questions: [...b.querySelectorAll('.abq')].map(q => ({ q: q.querySelector('.aq').value, options: [...q.querySelectorAll('.ao')].map(o => o.value), correct: +((q.querySelector('.ac:checked') || {}).value || 0) })) }; });
  const qHTML = (q, i, j) => `<div class="abq"><input class="aq" maxlength="500" placeholder="Question ${j + 1}" value="${E(q.q || '')}">${(q.options || ['', '']).map((o, k) => `<label class="qorow"><input type="radio" class="ac" name="ac${i}_${j}" value="${k}" ${+q.correct === k ? 'checked' : ''} aria-label="Right answer"><input class="ao" maxlength="200" placeholder="Answer ${'ABCDEF'[k]}" value="${E(o)}"></label>`).join('')}
    <div class="row"><button type="button" class="linkbtn aoadd" data-i="${i}" data-j="${j}">+ answer</button><button type="button" class="linkbtn aqdel" data-i="${i}" data-j="${j}">Remove question</button></div></div>`;
  const draw = () => {
    box.innerHTML = `<div class="abhead"><div><p class="hkick">Activity</p><h3>Steps in one flow</h3><p class="note">Build this assignment from a short reading, a lab, a Python exercise and a quiz. Students go through them in order and hand in once; the quiz is marked for you.</p></div></div>
      <ol class="ablist">${steps.map((s, i) => { const [ic, name, col] = KINDS[s.kind]; return `<li class="abstep" data-k="${s.kind}" style="--pc:${col}"><div class="abtop"><span class="abn">${i + 1}</span><span class="abk">${ico(ic)}${name}</span>
        <span class="row"><button type="button" class="iconbtn abup" data-i="${i}" aria-label="Move up" ${i ? '' : 'disabled'}>${ico('up')}</button><button type="button" class="iconbtn abdel" data-i="${i}" aria-label="Remove step ${i + 1}">${ico('trash')}</button></span></div>
        ${s.kind === 'read' ? `<input class="at" maxlength="120" placeholder="Title" value="${E(s.title || '')}"><textarea class="ab" rows="4" placeholder="What students read: a short explanation, an example, a question to think about">${E(s.body || '')}</textarea>`
        : s.kind === 'lab' ? `<select class="al">${labOptions(s.lab_id)}</select><input class="ak" maxlength="500" placeholder="What to do in the lab (e.g. find the current at 6 V)" value="${E(s.task || '')}">`
        : s.kind === 'code' ? `<textarea class="ap" rows="2" placeholder="The task">${E(s.prompt || '')}</textarea><textarea class="as code" rows="4" placeholder="Starter code (optional)" spellcheck="false">${E(s.starter || '')}</textarea>`
        : `${(s.questions || []).map((q, j) => qHTML(q, i, j)).join('')}<button type="button" class="btn ghost sm aqadd" data-i="${i}">${ico('plus')} Question</button><p class="note">Tick the right answer. Students never see it.</p>`}</li>`; }).join('')}</ol>
      <div class="abadd">${Object.entries(KINDS).map(([k, [ic, n, c]]) => `<button type="button" class="abaddb" data-k="${k}" style="--pc:${c}">${ico(ic)}<span>${{ read: 'Add a reading', lab: 'Add a lab', code: 'Add Python', quiz: 'Add a quiz' }[k]}</span></button>`).join('')}</div>
      <div class="row"><button type="button" class="btn y absave">Save the activity</button><span class="formmsg" aria-live="polite"></span></div>`;
    box.querySelectorAll('.abaddb').forEach(b => b.onclick = () => { steps = read(); const k = b.dataset.k;
      steps.push(k === 'read' ? { kind: k, title: '', body: '' } : k === 'lab' ? { kind: k, lab_id: (STEM.state.labs[0] || {}).id } : k === 'code' ? { kind: k, prompt: '', starter: '' } : { kind: k, questions: [{ q: '', options: ['', '', '', ''], correct: 0 }] }); draw(); });
    box.querySelectorAll('.abdel').forEach(b => b.onclick = () => { steps = read(); steps.splice(+b.dataset.i, 1); draw(); });
    box.querySelectorAll('.abup').forEach(b => b.onclick = () => { steps = read(); const i = +b.dataset.i; [steps[i - 1], steps[i]] = [steps[i], steps[i - 1]]; draw(); });
    box.querySelectorAll('.aqadd').forEach(b => b.onclick = () => { steps = read(); steps[+b.dataset.i].questions.push({ q: '', options: ['', '', '', ''], correct: 0 }); draw(); });
    box.querySelectorAll('.aqdel').forEach(b => b.onclick = () => { steps = read(); steps[+b.dataset.i].questions.splice(+b.dataset.j, 1); draw(); });
    box.querySelectorAll('.aoadd').forEach(b => b.onclick = () => { steps = read(); const q = steps[+b.dataset.i].questions[+b.dataset.j]; if (q.options.length < 6) q.options.push(''); draw(); });
    box.querySelector('.absave').onclick = async () => { const m = box.querySelector('.formmsg'); m.textContent = 'Saving…';
      try { steps = read(); const st = await store().saveActivity(a.id, steps); a.steps = st; m.textContent = ''; ui.toast('Activity saved'); } catch (er) { m.textContent = ui.err(er); } };
  };
  draw();
};

/* ---------- Students: one flow ---------- */
const flow = async (el, a, c, mine) => {
  const KEY = 'askolarAct:' + a.id; let st = {}; try { st = JSON.parse(sessionStorage.getItem(KEY) || '{}'); } catch (e) {}
  st = { i: 0, quiz: {}, done: {}, code: {}, answer: mine ? mine.answer : '', ...st };
  const save = () => { try { sessionStorage.setItem(KEY, JSON.stringify(st)); } catch (e) {} };
  const prog = await STEM.ds.safe(() => store().myProgress(), []);
  const steps = a.steps, N = steps.length, graded = mine && mine.grade != null;
  const isDone = (s, i) => s.kind === 'lab' ? prog.some(p => p.lab_id === s.lab_id) : s.kind === 'quiz' ? !!st.quiz[i] && s.questions.every((_, j) => st.quiz[i][j] != null) : !!st.done[i];
  const draw = () => {
    const i = st.i, s = steps[i], last = i >= N;
    el.innerHTML = `<div class="band actband"><div class="wrap narrow2">
      <a class="btn ghost sm" href="${c ? '#course-' + E(c.id) : '#my/academy/assignments'}">← ${E(c ? c.title : 'Assignments')}</a>
      <header class="acthead"><p class="hkick">Activity · ${a.points} points${a.due_date ? ' · due ' + ui.fmtDate(a.due_date) : ''}</p><h2>${E(a.title)}</h2>${a.instructions ? `<div class="note">${ui.richText(a.instructions)}</div>` : ''}</header>
      <ol class="actline" aria-label="Steps">${steps.map((x, k) => `<li class="${k === i ? 'on' : ''}${isDone(x, k) ? ' ok' : ''}" style="--pc:${KINDS[x.kind][2]}"><button type="button" data-k="${k}" aria-label="Step ${k + 1}: ${KINDS[x.kind][1]}">${isDone(x, k) ? ico('check') : ico(KINDS[x.kind][0])}</button><small>${KINDS[x.kind][1]}</small></li>`).join('')}
        <li class="${last ? 'on' : ''}${mine ? ' ok' : ''}" style="--pc:#16a34a"><button type="button" data-k="${N}" aria-label="Hand in">${ico('flag')}</button><small>Hand in</small></li></ol>
      <section class="card actcard" style="--pc:${last ? '#16a34a' : KINDS[s.kind][2]}">${last ? handIn() : stepHTML(s, i)}</section>
      ${last ? '' : `<div class="row between actnav"><button type="button" class="btn ghost aprev" ${i ? '' : 'disabled'}>Back</button><button type="button" class="btn y anext">${i === N - 1 ? 'Review and hand in' : 'Next step'} ${ico('arrow')}</button></div>`}
      <p class="note center actai">Stuck? <button type="button" class="btn ghost sm aihelp">${ico('spark')} Ask the AI helper</button> It gives hints about this step; it does not hand in for you.</p></div></div>`;
    el.querySelectorAll('.actline button').forEach(b => b.onclick = () => { st.i = +b.dataset.k; save(); draw(); });
    const p = el.querySelector('.aprev'); if (p) p.onclick = () => { st.i--; save(); draw(); };
    const n = el.querySelector('.anext'); if (n) n.onclick = () => { if (s && (s.kind === 'read')) st.done[i] = true; st.i++; save(); draw(); };
    const h = el.querySelector('.aihelp'); if (h) h.onclick = () => { if (!STEM.tutor) return; const l = s && s.kind === 'lab' ? STEM.state.labs.find(x => x.id === s.lab_id) : null;
      const ctx = !s ? `Handing in the activity "${a.title}"` : s.kind === 'read' ? `Reading "${s.title}": ${String(s.body || '').slice(0, 600)}` : s.kind === 'lab' ? `Doing the lab "${l ? l.title : ''}". Task: ${s.task || ''}` : s.kind === 'code' ? `A Python exercise: ${s.prompt}\nMy code:\n${st.code[i] || s.starter || ''}` : `A quiz in the activity "${a.title}". Give hints, never the answers.`;
      STEM.tutor.open({ subjectId: l ? l.subject_id : null, labId: l ? l.id : null, context: `Student activity "${a.title}", step ${Math.min(i + 1, N)} of ${N}. ${ctx}` }); };
    wire(i, s, last);
  };
  const stepHTML = (s, i) => {
    if (s.kind === 'read') return `<p class="hkick">${ico('book')} Read</p><h3>${E(s.title || 'Read this')}</h3><div class="actread">${ui.richText(s.body || '')}</div>`;
    if (s.kind === 'lab') { const l = STEM.state.labs.find(x => x.id === s.lab_id) || {}, sb = subj(l.subject_id); const ok = prog.some(p => p.lab_id === s.lab_id);
      return `<p class="hkick">${ico('flask')} Lab</p><h3>${E(l.title || 'Lab')}</h3>${s.task ? `<p class="acttask"><b>Your task:</b> ${E(s.task)}</p>` : ''}
        <a class="actlab" href="#${E(l.id)}" style="--pc:${sb.color}"><span class="ccvis">${ico('flask')}<i></i><i></i></span><span><b>${E(l.title)}</b><small>${E(sb.name)} · ${ok ? 'Opened: this step is done' : 'Open the lab; come back here when you are done'}</small></span>${ico('arrow')}</a>`; }
    if (s.kind === 'code') return `<p class="hkick">${ico('code')} Python</p><h3>Write and run</h3><div class="actread">${ui.richText(s.prompt || '')}</div>
      <textarea class="actcode" rows="9" spellcheck="false" aria-label="Your code">${E(st.code[i] != null ? st.code[i] : s.starter || '')}</textarea><div class="row"><button type="button" class="btn sm arun">${ico('code')} Run</button><span class="note astat"></span></div><pre class="actout" aria-live="polite"></pre>`;
    return `<p class="hkick">${ico('check')} Quiz</p><h3>${s.questions.length} question${s.questions.length === 1 ? '' : 's'}</h3>${s.questions.map((q, j) => `<fieldset class="actq"><legend>${j + 1}. ${E(q.q)}</legend>${q.options.map((o, k) => `<label class="qopt${st.quiz[i] && st.quiz[i][j] === k ? ' on' : ''}"><input type="radio" name="q${i}_${j}" value="${k}" ${st.quiz[i] && st.quiz[i][j] === k ? 'checked' : ''} ${graded ? 'disabled' : ''}><span>${'ABCDEF'[k]}</span>${E(o)}</label>`).join('')}</fieldset>`).join('')}`;
  };
  const handIn = () => {
    const left = steps.map((s, k) => isDone(s, k) ? null : k + 1).filter(Boolean);
    if (graded) return `<div class="qresult"><span class="qring" style="--p:${Math.round(100 * mine.grade / (a.points || 1))};--cc:#16a34a"><b>${mine.grade}/${a.points}</b></span><h3>Marked</h3>${mine.feedback ? `<p>${E(mine.feedback)}</p>` : ''}</div>`;
    return `<p class="hkick">${ico('flag')} Hand in</p><h3>${left.length ? `${left.length} step${left.length === 1 ? '' : 's'} not finished yet (${left.join(', ')})` : 'Every step is done'}</h3>
      <label>Anything to tell your teacher? <small class="muted">(what you found, what was hard)</small><textarea class="actans" rows="5">${E(st.answer || '')}</textarea></label>
      ${mine ? `<p class="note">Handed in ${ui.fmtDate(mine.submitted_at)}${mine.auto_max ? ` · quiz ${+mine.auto_score}/${+mine.auto_max}` : ''}. You can hand in again until it is marked.</p>` : ''}
      <div class="row"><button type="button" class="btn y asend">${mine ? 'Hand in again' : 'Hand in'}</button><span class="formmsg" aria-live="polite"></span></div>`;
  };
  const wire = (i, s, last) => {
    if (last && !graded) { const b = el.querySelector('.asend'), ta = el.querySelector('.actans'); ta.oninput = () => { st.answer = ta.value; save(); };
      b.onclick = async () => { const m = el.querySelector('.formmsg'); m.textContent = 'Handing in…';
        const code = steps.map((x, k) => x.kind === 'code' && st.code[k] ? `\n\nPython (step ${k + 1}):\n${st.code[k]}` : '').join('');
        try { const r = await store().submitActivity(a.id, (st.answer || '') + code, st.quiz, st.done); try { sessionStorage.removeItem(KEY); } catch (e) {}
          ui.toast(r && r.max ? `Handed in. Quiz: ${r.score} of ${r.max}` : 'Handed in. Your teacher will mark it.'); STEM.route(); } catch (er) { m.textContent = ui.err(er); } }; }
    if (!s) return;
    if (s.kind === 'quiz') el.querySelectorAll('.actq input').forEach(r => r.onchange = () => { const [, a2, b2] = /^q(\d+)_(\d+)$/.exec(r.name); (st.quiz[a2] = st.quiz[a2] || [])[+b2] = +r.value; save();
      r.closest('fieldset').querySelectorAll('.qopt').forEach(x => x.classList.toggle('on', x.contains(r))); });
    if (s.kind === 'code') { const ta = el.querySelector('.actcode'), out = el.querySelector('.actout'), stat = el.querySelector('.astat'); ta.oninput = () => { st.code[i] = ta.value; save(); };
      el.querySelector('.arun').onclick = async () => { if (!STEM.python) { stat.textContent = 'Python is not available here.'; return; } if (STEM.python.busy) { stat.textContent = 'Another program is still running.'; return; }
        out.textContent = ''; st.code[i] = ta.value; save();
        try { await STEM.python.run({ code: ta.value, input: '', onOut: t => { out.textContent += t; }, onErr: t => { out.textContent += t; }, onStatus: t => { stat.textContent = t || ''; } }); st.done[i] = true; save();
          el.querySelectorAll('.actline li')[i].classList.add('ok'); } catch (er) { stat.textContent = ui.err(er); } }; }
  };
  draw();
};

/* ---------- Plug into the assignment page ---------- */
const wrap = () => { const i = STEM.pages.findIndex(p => p.name === 'assignment'); if (i < 0 || STEM.pages[i]._act) return; const base = STEM.pages[i];
  STEM.pages[i] = { ...base, _act: true, async render(el, params) {
    let d = null; try { d = await store().getAssignment(params.id); } catch (e) {}
    const a = d && d.assignment;
    const teaches = a && (STEM.teachesCourse ? STEM.teachesCourse(d.course) : ui.isStaff());
    if (a && !teaches && (a.steps || []).length) { const mine = (await STEM.ds.safe(() => store().mySubmissions(), [])).find(s => s.assignment_id === a.id); return flow(el, a, d.course, mine); }
    await base.render(el, params);
    if (!a || !teaches) return;
    const wrapEl = el.querySelector('.band:last-of-type .wrap'), box = document.createElement('section'); box.className = 'card actbuild';
    const task = wrapEl && wrapEl.querySelector('.out.task'); if (task) task.insertAdjacentElement('afterend', box); else if (wrapEl) wrapEl.prepend(box);
    builder(box, a);
    // the automatic part of each submission, and one click to use it as the grade
    const subs = await STEM.ds.safe(() => store().submissionsFor(a.id), []);
    el.querySelectorAll('.subcard').forEach(card => { const s = subs.find(x => x.id === card.dataset.id); if (!s || (!s.auto_max && !Object.keys(s.steps_done || {}).length)) return;
      const nd = Object.values(s.steps_done || {}).filter(Boolean).length, sug = s.auto_max ? Math.round(a.points * s.auto_score / s.auto_max) : null;
      card.querySelector('.answerbox').insertAdjacentHTML('beforebegin', `<div class="actauto">${(a.steps || []).length ? `<span>${ico('check')} ${nd} of ${(a.steps || []).length} steps done</span>` : ''}${s.auto_max ? `<span>${ico('edit')} Quiz ${+s.auto_score}/${+s.auto_max}</span><button type="button" class="btn ghost sm useauto">Use ${sug} / ${a.points} as the grade</button>` : ''}</div>`);
      const b = card.querySelector('.useauto'); if (b) b.onclick = () => { card.querySelector('.gv').value = sug; card.querySelector('.gv').focus(); }; });
  } };
};
wrap(); setTimeout(wrap, 0);
})();
