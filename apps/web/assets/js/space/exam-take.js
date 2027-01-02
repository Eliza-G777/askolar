/* Taking an exam, with questions of every kind. Loaded by name from pages/exams.js. */
(() => {
const ui = STEM.ui, { E, subj } = ui, store = () => STEM.store, Q = STEM.questions;
let timerId = null;
STEM.onLeave = STEM.onLeave || [];
STEM.onLeave.push(() => { clearInterval(timerId); timerId = null; });

/* ---------- Take an exam ---------- */
const offlineErr = x => !navigator.onLine || /fetch|network|connection|timed? ?out/i.test(String(x && x.message || x));
STEM.examTake = async (el, { id }) => {
    el.innerHTML = `<div class="band"><div class="wrap narrow">${ui.loading}</div></div>`;
    const wrap = el.querySelector('.wrap');
    let paper; try { paper = await store().getPaper(id); } catch (e) { wrap.innerHTML = `<p class="empty">${E(ui.err(e))}</p><a href="#exams">Back to exams</a>`; return; }
    const { exam: e, questions: qs, attempts_used } = paper, S = subj(e.subject_id);
    const left = e.max_attempts === 0 ? Infinity : e.max_attempts - attempts_used;
    const total = qs.reduce((t, q) => t + (q.points || 0), 0);
    // answers not sent yet are kept on this device, for this person only: closing the page or losing the connection costs nothing, and the clock goes on
    const kept = STEM.kept('exam:' + id); let saved = kept.get() || {};
    const over = saved.started && e.time_limit && Date.now() > new Date(saved.started).getTime() + e.time_limit * 60000;
    // it did arrive, only the reply was lost; or nothing was answered in time
    const got = saved.started && attempts_used > (saved.used || 0) ? '<p class="out" role="status">Your answers were received.</p>' : '';
    if (saved.started && (got || (over && !Object.keys(saved.answers || {}).length))) { kept.clear(); saved = {}; }
    if (left <= 0) { wrap.innerHTML = `<h2>${E(e.title)}</h2>${got}<p>You have used all your attempts for this exam.</p><a class="btn" href="#exams">Back to exams</a>`; return; }
    wrap.innerHTML = `<div class="card examintro" style="--c:${S.color}"><small>${E(S.name)}</small><h2>${E(e.title)}</h2><p>${E(e.description || '')}</p>
      <div class="stats four"><div class="stat"><small>Questions</small><b>${qs.length}</b></div><div class="stat"><small>Marks</small><b>${total}</b></div><div class="stat"><small>Time</small><b>${e.time_limit ? e.time_limit + ' min' : 'No limit'}</b></div><div class="stat"><small>Pass mark</small><b>${e.pass_mark}%</b></div></div>
      <p class="note">${e.max_attempts === 0 ? 'Practice exam: unlimited attempts.' : `Attempts left: ${left}.`} ${e.time_limit ? 'The exam submits itself when time runs out.' : ''}</p>
      ${ui.isStaff() && !e.published ? '<p class="note">Draft preview: students cannot see this exam yet.</p>' : ''}
      ${got}${saved.started ? `<p class="out" role="status">${over ? 'Your time is up. Your answers were kept: hand them in now.' : 'You have started this exam. Your answers are still here.'}</p>` : ''}
      <button class="btn y go" ${qs.length ? '' : 'disabled'}>${!saved.started ? 'Start now' : over ? 'Hand in my answers' : 'Continue'}</button> <a class="btn ghost" href="#exams">Not now</a></div>`;
    wrap.querySelector('.go').onclick = () => start();

    function start() {
      const started = saved.started || new Date().toISOString(), answers = saved.answers || {};
      const save = () => kept.set({ started, answers, used: attempts_used }), end = e.time_limit ? new Date(started).getTime() + e.time_limit * 60000 : Infinity;
      save();
      wrap.innerHTML = `<div class="examtop"><b>${E(e.title)}</b><span class="answered"></span><span class="clock"></span></div>
        <ol class="paper">${qs.map((q, i) => `<li data-q="${E(q.id)}"><p class="qtext"><span data-noi18n>${E(q.question)}</span> <small class="muted">(${q.points} mark${q.points === 1 ? '' : 's'})</small></p>
          <div class="qbox"></div></li>`).join('')}</ol>
        <div class="row end"><button class="btn y submit">Submit exam</button></div>`;
      const upd = () => { const n = Object.keys(answers).length; wrap.querySelector('.answered').textContent = `${n} of ${qs.length} answered`; };
      const drawn = qs.map((q, i) => Q.draw(wrap.querySelectorAll('.paper>li')[i].querySelector('.qbox'), q, { value: answers[q.id], onChange: v => { if (v == null) delete answers[q.id]; else answers[q.id] = v; save(); upd(); } }));
      upd();
      let done = false, unsure = false;
      const submit = async () => {
        if (done) return; done = true; clearInterval(timerId);
        wrap.querySelector('.submit').disabled = true; wrap.querySelector('.submit').textContent = 'Marking…';
        try {
          // the last send had no reply: ask first whether it arrived, so that no second attempt is used
          if (unsure && (await store().getPaper(id)).attempts_used > attempts_used) { kept.clear(); ui.toast('Your answers were received.'); STEM.at.hash = 'exams'; return; }
          const res = await store().submitExam(id, answers, started); kept.clear(); showResult(res); }
        catch (x) { done = false; wrap.querySelector('.submit').disabled = false; wrap.querySelector('.submit').textContent = 'Submit exam'; const gone = offlineErr(x); unsure = unsure || gone; if (!wrap.isConnected) return;
          if (Date.now() >= end) { drawn.forEach(d => d.lock()); if (gone) timerId = setInterval(() => { if (navigator.onLine) submit(); }, 15000); } else if (e.time_limit) timerId = setInterval(tick, 1000);
          ui.toast(gone ? 'No connection. Your answers are kept on this device and will not be lost.' : ui.err(x), 'bad'); }
      };
      wrap.querySelector('.submit').onclick = async () => {
        const missing = qs.length - Object.keys(answers).length;
        if (missing && !await ui.confirm(`You have ${missing} unanswered question${missing > 1 ? 's' : ''}. Submit anyway?`, 'Submit')) return;
        submit();
      };
      const clock = wrap.querySelector('.clock');
      function tick() { const s = Math.max(0, Math.round((end - Date.now()) / 1000)); clock.textContent = `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')} left`; clock.classList.toggle('low', s < 60); if (s <= 0) { ui.toast('Time is up. Submitting…'); submit(); } }
      if (e.time_limit) { timerId = setInterval(tick, 1000); tick(); }
    }
    function showResult(r) {
      const key = r.answers_key || {}, rights = r.rights || Object.fromEntries(Object.entries(key).map(([k, v]) => [k, { right: v }])), hasKey = Object.keys(rights).length > 0, waiting = r.waiting || 0;
      const det = Object.fromEntries((r.detail || []).map(d => [d.id, d]));
      wrap.innerHTML = `<div class="card result ${waiting ? '' : r.passed ? 'pass' : 'fail'}"><p class="big">${waiting ? `${r.score} / ${r.max_score}` : r.percent + '%'}</p><h2>${waiting ? 'So far' : r.passed ? 'You passed!' : 'Not passed this time'}</h2>
        <p>${waiting ? `${waiting} answer${waiting > 1 ? 's' : ''} to be marked by your teacher. You get a message when the result is ready.` : `${r.score} of ${r.max_score} marks. Pass mark ${e.pass_mark}%.`}</p>
        <div class="row"><a class="btn y" href="#dashboard">See my progress</a><a class="btn ghost" href="#certificates">My certificates</a><a class="btn ghost" href="#exams">All exams</a></div></div>
        <h3 class="sec">Your answers</h3><ol class="paper review">${qs.map(q => { const d = det[q.id] || {}, k = key[q.id] !== undefined ? key[q.id] : (rights[q.id] || {}).right, ask = `<p class="qtext"><span aria-hidden="true">${d.correct ? '✓' : d.pending ? '…' : '✗'}</span> <span data-noi18n>${E(q.question)}</span></p>`;
          if (Q.kindOf(q) !== 'choice') return `<li class="${d.correct ? 'right' : d.pending ? 'wait' : 'wrong'}">${ask}<p><b>${E(Q.why(d))}</b>${d.pending ? '' : ` <small class="muted">${d.got || 0} of ${q.points} marks</small>`}</p>${Q.review(q, d, rights[q.id])}</li>`;
          return `<li class="${d.correct ? 'right' : 'wrong'}">${ask}<div class="opts">${q.options.map((o, j) => `<div class="opt ro ${d.chosen === j ? 'chosen' : ''} ${hasKey && k === j ? 'key' : ''}"><span data-noi18n>${E(o)}</span>${d.chosen === j ? ' <small>(your answer)</small>' : ''}${hasKey && k === j ? ' <small>(correct)</small>' : ''}</div>`).join('')}</div>${rights[q.id] && rights[q.id].explanation ? `<p class="note" data-noi18n>${E(rights[q.id].explanation)}</p>` : ''}</li>`; }).join('')}</ol>
        ${hasKey ? '' : '<p class="note">Correct answers are shown after your last attempt.</p>'}`;
      window.scrollTo(0, 0);
    }
};
})();
