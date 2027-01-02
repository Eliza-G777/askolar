/* Tutor recruiting: the subject-check exam, a short voice or video sample (or a talk with the team instead),
   the safety question, and the Supademy team's decision. Loaded by name: STEM.teach('recruit', 'store-recruit').
   LIVE: backend/supabase/migrations/20270220120000_supademy_tutor_recruit.sql, 20270221120000_supademy_tutor_recruit_review.sql.
   A video sample has no AI step in this release: a person on the team watches it, the same as "talk with the team". */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const me = () => STEM.state.user;
const MAX_SECONDS = 180;
const KINDS = [['voice', 'Record my voice', 'A short teaching sample, heard by an AI helper first and then by the Supademy team.'],
  ['video', 'Record a video', 'A short teaching sample, watched only by the Supademy team (no AI step for video).'],
  ['none', 'Talk with the team instead', 'A person from Supademy calls or messages you instead of a recording.']];
const AI_COMPANY = 'Google (Gemini)';

/* ---------- the subject-check exam, taken inline (a small paper, marked at once) ---------- */
const takeCheck = async (box, exam) => new Promise(resolve => {
  (async () => {
    box.innerHTML = ui.loading;
    await STEM.teach('questions');
    const Q = STEM.questions; let paper;
    try { paper = await store().getPaper(exam.id); } catch (e) { box.innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; return; }
    const qs = paper.questions, answers = {};
    box.innerHTML = `<ol class="paper">${qs.map(q => `<li data-q="${E(q.id)}"><p class="qtext"><span data-noi18n>${E(q.question)}</span></p><div class="qbox"></div></li>`).join('')}</ol>
      <div class="row end"><button type="button" class="btn y go">Submit</button></div>`;
    qs.forEach((q, i) => Q.draw(box.querySelectorAll('.paper>li')[i].querySelector('.qbox'), q, { onChange: v => { if (v == null) delete answers[q.id]; else answers[q.id] = v; } }));
    box.querySelector('.go').onclick = async () => {
      const b = box.querySelector('.go'); b.disabled = true; b.textContent = 'Marking…';
      try {
        const res = await store().submitExam(exam.id, answers, new Date().toISOString());
        const attempt = res.id || await store().recruitLastAttempt(exam.id);
        const passed = await store().recruitRecordSubjectCheck(attempt);
        resolve({ passed, percent: res.percent });
      } catch (e) { b.disabled = false; b.textContent = 'Submit'; ui.toast(ui.err(e), 'bad'); }
    };
  })();
});
const subjectStep = async (box, t) => {
  const exams = await safe(() => store().recruitSubjectExams(), []);
  if (!exams.length) { box.innerHTML = D.empty('The Supademy team has not set up a subject check yet. Check again soon.'); return; }
  box.innerHTML = exams.length === 1 ? '' : `<label>Choose a subject<select class="pick">${exams.map(e => `<option value="${E(e.id)}">${E(e.title)}</option>`).join('')}</select></label>`;
  const area = document.createElement('div'); box.appendChild(area);
  const go = async id => { const exam = exams.find(e => e.id === id) || exams[0];
    area.innerHTML = `<button type="button" class="btn y start">Start the subject check</button>`;
    area.querySelector('.start').onclick = async () => {
      const r = await takeCheck(area, exam);
      area.innerHTML = r.passed ? `<p class="okline">${ico('check')} You passed (${r.percent}%). Go on to the next step below.</p>` : `<p class="badbox">Not passed this time (${r.percent}%). You can try again.</p><button type="button" class="btn ghost sm again">Try again</button>`;
      const ag = area.querySelector('.again'); if (ag) ag.onclick = () => go(exam.id);
      if (r.passed) STEM.route({ keepScroll: true });
    }; };
  const p = box.querySelector('.pick'); if (p) p.onchange = () => go(p.value);
  go(exams[0].id);
};

/* ---------- recording a short sample in the browser (nothing leaves it until you press Use this) ---------- */
const supports = () => !!(window.MediaRecorder && navigator.mediaDevices);
const mimeOf = video => [video ? 'video/webm;codecs=vp8,opus' : 'audio/webm;codecs=opus', video ? 'video/webm' : 'audio/webm'].find(t => MediaRecorder.isTypeSupported && MediaRecorder.isTypeSupported(t)) || (video ? 'video/webm' : 'audio/webm');
// resolves with a Blob once the applicant is happy with a take, or null if they cancel
const recordSample = (box, kind) => new Promise(resolve => {
  const video = kind === 'video';
  box.innerHTML = `<p class="note">Recording starts when you press the button. Say the code you are given, then give a very short teaching example (up to 3 minutes).</p>
    <div class="recwrap">${video ? '<video class="recview" autoplay muted playsinline></video>' : ''}<div class="rectime">0:00</div></div>
    <div class="row recbtns"><button type="button" class="btn y recgo">Start recording</button></div>`;
  let stream = null, rec = null, chunks = [], timer = null, seconds = 0;
  const stopTracks = () => { if (stream) stream.getTracks().forEach(t => t.stop()); stream = null; };
  const cancel = () => { clearInterval(timer); if (rec && rec.state !== 'inactive') rec.stop(); stopTracks(); resolve(null); };
  box.querySelector('.recgo').onclick = async () => {
    try { stream = await navigator.mediaDevices.getUserMedia(video ? { video: { width: { ideal: 640 }, height: { ideal: 480 } }, audio: true } : { audio: true }); }
    catch (e) { ui.toast('Could not use the camera or microphone. Check the browser\'s permission.', 'bad'); return; }
    if (video) { const v = box.querySelector('.recview'); v.srcObject = stream; }
    chunks = []; rec = new MediaRecorder(stream, { mimeType: mimeOf(video) });
    rec.ondataavailable = e => { if (e.data.size) chunks.push(e.data); };
    rec.onstop = () => { clearInterval(timer); stopTracks();
      const blob = new Blob(chunks, { type: mimeOf(video) });
      box.innerHTML = `<p>${Math.round(blob.size / 1024)} KB recorded.</p>${video ? `<video class="recplay" src="${URL.createObjectURL(blob)}" controls playsinline></video>` : `<audio class="recplay" src="${URL.createObjectURL(blob)}" controls></audio>`}
        <div class="row"><button type="button" class="btn y use">Use this</button><button type="button" class="btn ghost again">Record again</button></div>`;
      box.querySelector('.use').onclick = () => resolve(blob);
      box.querySelector('.again').onclick = () => resolve(recordSample(box, kind));
    };
    rec.start(); seconds = 0; box.querySelector('.rectime').textContent = '0:00';
    box.querySelector('.recbtns').innerHTML = '<button type="button" class="btn bad stopb">Stop</button>';
    box.querySelector('.stopb').onclick = () => rec.stop();
    timer = setInterval(() => { seconds++; box.querySelector('.rectime').textContent = Math.floor(seconds / 60) + ':' + String(seconds % 60).padStart(2, '0'); if (seconds >= MAX_SECONDS) rec.stop(); }, 1000);
  };
  box.dataset.cancel = '1'; box._recCancel = cancel;
});

/* ---------- the safety question, the sample, both sent together ---------- */
const reviewStep = (box, t) => {
  let kind = t.sample_kind || '', code = t.sample_code || '', blob = null, path = t.sample_path || '';
  box.innerHTML = `
    <label>What would you do if a student told you they felt unsafe at home? <small class="muted">(a few sentences; there is no single right answer, we want to see how you think about it)</small>
      <textarea class="safety" rows="5" maxlength="3000" placeholder="Write your answer">${E(t.safety_answer || (STEM.tutorDraft.get('safety') || {}).text || '')}</textarea></label>
    <p class="lbl" style="margin-top:1rem">Your teaching sample</p>
    <div class="tchoose">${KINDS.map(([k, l]) => `<label class="tchip"><input type="radio" name="skind" value="${k}" ${kind === k ? 'checked' : ''}><span>${E(l)}</span></label>`).join('')}</div>
    <p class="note kinddesc">${E((KINDS.find(([k]) => k === kind) || [, , ''])[2])}</p>
    <div class="consentbox" hidden><div class="badbox" style="background:var(--bg2,#f1f5f9);color:inherit"><p><b>Before you record:</b></p>
      <ul><li>We keep the recording only until a person of the Supademy team has seen it, then it is deleted.</li>
      <li>Only you, and the Supademy team, can see or hear it -- never other tutors or families.</li>
      <li>For a voice sample, an AI helper (${E(AI_COMPANY)}) reads it first for a fixed checklist (it never decides; a person always does). A video sample has no AI step: a person watches it directly.</li>
      <li>You will be given a short code to say at the start, so we know the recording is really from you.</li></ul>
      <label class="check"><input type="checkbox" class="consentck"> I understand, and I am ready to record.</label></div></div>
    <div class="samplearea"></div>
    <div class="row end" style="margin-top:1rem"><button type="button" class="btn y save">Save</button></div>`;
  box.querySelector('.safety').oninput = e => STEM.tutorDraft.set('safety', { text: e.target.value });
  const area = box.querySelector('.samplearea'), kindbox = box.querySelector('.consentbox'), ck = box.querySelector('.consentck');
  const ready = () => { area.innerHTML = '<button type="button" class="btn y readyb">I am ready</button>'; area.querySelector('.readyb').onclick = tryRecord; };
  const showCode = () => { area.innerHTML = `<p class="okline">Say this code at the start of your recording: <b style="font-size:1.3em;letter-spacing:.1em">${E(code)}</b></p><button type="button" class="btn y recbtn">${path || blob ? 'Record again' : 'Start recording'}</button>`;
    area.querySelector('.recbtn').onclick = () => {
      if (!supports()) { area.innerHTML += '<p class="badbox">This browser cannot record. Try a recent Chrome, Edge or Firefox, or choose "Talk with the team instead".</p>'; return; }
      recordSample(area, kind).then(b => { if (b) { blob = b; area.innerHTML = `<p class="okline">${ico('check')} Recorded. Press Save below to send it.</p>`; } else showCode(); });
    };
  };
  const tryRecord = async () => {
    if (!ck.checked) { ui.toast('Please tick the box first', 'bad'); return; }
    try { code = await store().recruitStartSample(kind, kind === 'voice' ? AI_COMPANY : ''); } catch (e) { ui.toast(ui.err(e), 'bad'); return; }
    showCode();
  };
  const pickKind = async v => {
    kind = v; box.querySelector('.kinddesc').textContent = (KINDS.find(([k]) => k === kind) || [, , ''])[2];
    kindbox.hidden = kind === 'none'; path = t.sample_kind === kind ? t.sample_path || '' : ''; blob = null; code = t.sample_kind === kind ? t.sample_code || '' : '';
    if (kind === 'none') { area.innerHTML = ''; try { await store().recruitStartSample('none', ''); } catch (e) { ui.toast(ui.err(e), 'bad'); } }
    else if (code) showCode(); else ready();
  };
  box.querySelectorAll('input[name=skind]').forEach(r => r.onchange = () => pickKind(r.value));
  if (kind) pickKind(kind);
  box.querySelector('.save').onclick = async () => {
    const safety = box.querySelector('.safety').value.trim();
    if (!safety) { ui.toast('Write your answer to the safety question first', 'bad'); return; }
    if (!kind) { ui.toast('Choose how you will be checked first', 'bad'); return; }
    if (kind !== 'none' && !path && !blob) { ui.toast('Record your sample first, or choose "Talk with the team instead"', 'bad'); return; }
    const btn = box.querySelector('.save'); btn.disabled = true; btn.textContent = 'Saving…';
    try {
      if (blob) { path = await store().recruitUploadSample(blob); await store().recruitSampleDone(path); }
      let transcript = null;
      if (kind === 'voice' && blob) {
        const dataUrl = await new Promise((res, rej) => { const fr = new FileReader(); fr.onerror = () => rej(new Error('Could not read the recording')); fr.onload = () => res(fr.result); fr.readAsDataURL(blob); });
        try { transcript = await store().recruitAiReview(dataUrl, code, safety); } catch (e) { ui.toast('The AI review did not finish, but your sample and answer are saved. ' + ui.err(e), 'bad'); }
      }
      await store().recruitSaveReview(safety, transcript); STEM.tutorDraft.clear('safety');
      ui.toast('Sent. The Supademy team will look at it.');
      STEM.route({ keepScroll: true });
    } catch (e) { btn.disabled = false; btn.textContent = 'Save'; ui.toast(ui.err(e), 'bad'); }
  };
};

STEM.recruitPage = async el => {
  const u = me(); if (!u || u.role !== 'tutor') { location.replace('#my/tutors'); return; }
  el.innerHTML = D.head('Getting checked') + ui.loading;
  const t = await safe(() => store().myTutorProfile(), null);
  if (!t) { el.innerHTML = D.head('Getting checked') + D.empty('Write your tutor profile first.', '<a class="btn y" href="#my/tutors/profile">My profile</a>'); return; }
  if (t.recruit_decision === 'approved') { el.innerHTML = D.head('Getting checked') + `<div class="panel"><p class="okline">${ico('check')} You are approved. Welcome to Supademy.</p></div>`; return; }
  if (t.recruit_decision === 'refused') {
    el.innerHTML = D.head('Getting checked') + `<div class="panel"><p class="badbox">${E(t.recruit_decision_note || 'Your application was not approved this time.')}</p>
      ${t.recruit_appeal ? `<p class="note">Your reply: ${E(t.recruit_appeal)}</p>` : `<label>If you think this was a mistake, write a short reply<textarea class="appeal" rows="4" maxlength="2000"></textarea></label><button type="button" class="btn y send">Send</button>`}</div>`;
    const b = el.querySelector('.send'); if (b) b.onclick = async () => { try { await store().recruitAppeal(el.querySelector('.appeal').value.trim()); ui.toast('Sent'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    return;
  }
  const passed = t.subject_check && t.subject_check.passed;
  const reviewDone = !!t.safety_answer && (t.sample_kind === 'none' || t.sample_kind === '' || !!t.sample_path || !!t.sample_recorded_at);
  el.innerHTML = D.head('Getting checked', 'Two short steps before a person on the Supademy team checks your ID and a reference.') +
    D.panel('1. A quick subject check', passed ? `<p class="okline">${ico('check')} Passed.</p>` : '<div class="subjbox"></div>') +
    (passed ? D.panel('2. A short sample and a safety question', reviewDone ? `<p class="okline">${ico('check')} Sent. Waiting for the Supademy team.</p>` : '<div class="revbox"></div>') : '');
  if (!passed) await subjectStep(el.querySelector('.subjbox'), t);
  else if (!reviewDone) await reviewStep(el.querySelector('.revbox'), t);
};

/* ---------- the Supademy team's review of one applicant (in Admin -> Tutors) ---------- */
const CHECKLIST_DONE = t => (t.sample_transcript && Array.isArray(t.sample_transcript.points)) ? t.sample_transcript.points : [];
STEM.recruitAdminPanel = async (box, t) => {
  const passed = t.subject_check && t.subject_check.passed;
  const kind = (KINDS.find(([k]) => k === t.sample_kind) || [, t.sample_kind || 'Not chosen yet'])[1];
  const decided = !!t.recruit_decision;
  box.innerHTML = `<div class="rpanel">
    <p><b>Subject check:</b> ${t.subject_check ? `${passed ? ico('check') + ' Passed' : 'Not passed'} (${t.subject_check.percent}%)` : 'Not taken yet'}</p>
    <p><b>Sample:</b> ${E(kind)}</p>
    ${t.sample_kind && t.sample_kind !== 'none' ? `<div class="samplebox">${t.sample_path ? '<button type="button" class="btn ghost sm openb">Open the recording</button><span class="openurl"></span>' : '<p class="muted small">Not recorded yet.</p>'}</div>` : ''}
    ${t.sample_transcript && t.sample_transcript.transcript ? `<p><b>AI transcript:</b> ${E(t.sample_transcript.transcript)}</p>
      <ul class="rpoints">${CHECKLIST_DONE(t).map(p => `<li><b>${E(p.item)}</b>${p.quote ? `: "${E(p.quote)}"` : ' -- not found'}</li>`).join('') || '<li>No points found.</li>'}</ul>` : ''}
    <p><b>Safety answer:</b> ${t.safety_answer ? E(t.safety_answer) : '<span class="muted">Not answered yet.</span>'}</p>
    ${t.sample_seen_at ? `<p class="muted small">Seen ${E(D.ago(t.sample_seen_at))}.</p>` : (t.sample_path ? '<button type="button" class="btn ghost sm seenb">Mark as seen</button>' : '')}
    ${decided ? `<p class="${t.recruit_decision === 'approved' ? 'okline' : 'badbox'}">${t.recruit_decision === 'approved' ? ico('check') + ' Approved' : 'Refused: ' + E(t.recruit_decision_note)}</p>${t.recruit_appeal ? `<p class="note">Their reply: ${E(t.recruit_appeal)}</p>` : ''}`
      : `<div class="decidebox"><label>Note <small class="muted">(only needed to refuse; the applicant reads it)</small><input class="dnote" maxlength="1000"></label>
        <div class="row"><button type="button" class="btn y decb" data-d="approved">Approve</button><button type="button" class="btn ghost decb" data-d="refused">Refuse</button></div></div>`}
  </div>`;
  const open = box.querySelector('.openb');
  if (open) open.onclick = async () => { open.disabled = true; try { const url = await store().recruitSampleUrl(t.sample_path); box.querySelector('.openurl').innerHTML = ` <a href="${E(url)}" target="_blank" rel="noopener">${ico('video')} Open (this link expires soon)</a>`; } catch (e) { ui.toast(ui.err(e), 'bad'); } open.disabled = false; };
  const seen = box.querySelector('.seenb');
  if (seen) seen.onclick = async () => { try { await store().recruitMarkSeen(t.user_id); ui.toast('Marked as seen'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  box.querySelectorAll('.decb').forEach(b => b.onclick = async () => {
    const d = b.dataset.d, note = box.querySelector('.dnote').value.trim();
    if (d === 'refused' && !note) { ui.toast('Write a note so the applicant knows why', 'bad'); return; }
    if (d === 'approved' && !await ui.confirm('Approve this applicant for recruiting? This does not yet list them: the ID and reference checks above still apply.', 'Approve')) return;
    try { await store().recruitDecide(t.user_id, d, note); ui.toast(d === 'approved' ? 'Approved' : 'Refused'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); }
  });
};
})();
