/* The AI course maker: #ai-course (my drafts) and #ai-course-<id>. Five steps, each saved: Start, Plan, Lessons, Check, Publish.
   The AI only drafts: nothing is published until the teacher ticked every part (the database checks the ticks again). Files stay on this device:
   only their words go into the draft. Loaded by name: STEM.teach('questions', 'store-questions', 'store-course-drafts', 'question-edit', 'ai-course'). */
(() => {
const ui = STEM.ui, { E } = ui, ico = n => STEM.ico(n), store = () => STEM.store, Q = STEM.questions;
const LANGS = [['en', 'English'], ['am', 'አማርኛ'], ['om', 'Afaan Oromoo'], ['sw', 'Kiswahili']];
const PARTS = [['goal', 'Goal'], ['text', 'The lesson'], ['example', 'Worked example'], ['lab', 'Lab'], ['questions', 'Questions'], ['task', 'A small task']];
const HOW = [['easier', 'Easier'], ['shorter', 'Shorter'], ['another', 'Another example'], ['translate', 'Translate']];
const STEPS = [['start', 'Start'], ['plan', 'Plan'], ['lessons', 'Lessons'], ['check', 'Check']];
const LIB = new URL('assets/vendor/pdfjs-4.10.38/', document.baseURI).href;

const css = document.createElement('style');
css.textContent = `
.aic label.btn{position:relative;display:inline-flex}.aic label.btn input[type=file]{position:absolute;left:0;top:0;width:1px;height:1px;min-height:0;padding:0;border:0;opacity:0}.aic label.btn:focus-within{outline:3px solid var(--brand);outline-offset:2px}
.aic{display:grid;gap:18px;max-width:860px}.aic p{margin:0}.aic h3{margin:0}.aic label{display:grid;gap:4px;font-size:var(--text);font-weight:500;min-width:0}.aic label small{font-weight:400;color:var(--mut)}
.aic :is(input:not([type=checkbox],[type=radio],[type=number],[type=file]),select,textarea,input[type=number]){min-height:44px;padding:8px 12px;border:1px solid var(--field,var(--line));border-radius:10px;background:var(--panel);color:var(--ink);font:inherit;font-size:var(--read);max-width:100%;width:100%}.aic textarea{resize:vertical}
.aic .row{align-items:center;flex-wrap:wrap;gap:8px 12px}.aic .two{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px}.aic .chk{display:flex;gap:10px;align-items:center;min-height:44px;font-weight:400}.aic .chk input{width:20px;height:20px;flex:none}
.aic .steps{display:flex;flex-wrap:wrap;gap:4px 22px;list-style:none;margin:0;padding:0;border-bottom:1px solid var(--line2)}.aic .steps button{min-height:44px;border:0;background:none;color:var(--mut);font:inherit;cursor:pointer;padding:0;border-bottom:3px solid transparent}.aic .steps button[aria-current]{color:var(--ink);font-weight:600;border-color:var(--brand)}.aic .steps button:disabled{opacity:.45;cursor:default}
.aic .list{list-style:none;margin:0;padding:0}.aic .list>li{display:grid;gap:10px;padding:14px 0;border-top:1px solid var(--line2);min-width:0}.aic .list>li .lt{flex:1;min-width:0}.aic .ic{display:grid;place-items:center;width:44px;height:44px;padding:0;border:0;background:none;color:var(--ink);border-radius:10px;cursor:pointer;flex:none}.aic .ic:hover:not(:disabled){background:var(--soft)}.aic .ic:disabled{opacity:.3}.aic .ic .ico{width:18px;height:18px}
.aic .part{display:grid;gap:8px;padding:16px 0;border-top:1px solid var(--line2);min-width:0}.aic .part>header{display:flex;flex-wrap:wrap;gap:6px 14px;align-items:center;justify-content:space-between}.aic .part h4{margin:0;font-size:var(--read)}.aic .part.done h4::after{content:' ✓';color:var(--ok)}
.aic .unsure{border-inline-start:3px solid var(--red);padding:2px 0 2px 10px;font-size:var(--text)}.aic .small{font-size:var(--text);color:var(--mut)}.aic .out2{white-space:pre-wrap;overflow-wrap:anywhere}`;

/* ---------- reading the teacher's own material ---------- */
const fromPdf = async file => { const L = STEM.pdfLib ? await STEM.pdfLib() : await import(LIB + 'pdf.min.js'); if (!STEM.pdfLib) L.GlobalWorkerOptions.workerSrc = LIB + 'pdf.worker.min.js';
  const doc = await L.getDocument({ data: await file.arrayBuffer(), isEvalSupported: false, enableXfa: false, verbosity: 0 }).promise; let out = '';
  for (let p = 1; p <= Math.min(doc.numPages, 40) && out.length < 14000; p++) { const t = await (await doc.getPage(p)).getTextContent(); out += t.items.map(i => i.str + (i.hasEOL ? '\n' : ' ')).join('').replace(/[ \t]+/g, ' ') + '\n'; }
  return out.trim(); };
const jpeg = async file => { const bmp = await createImageBitmap(file); let size = 1600, out = ''; for (let i = 0; i < 5; i++) { const k = Math.min(1, size / Math.max(bmp.width, bmp.height)), c = document.createElement('canvas'); c.width = Math.max(1, Math.round(bmp.width * k)); c.height = Math.max(1, Math.round(bmp.height * k)); c.getContext('2d').drawImage(bmp, 0, 0, c.width, c.height); out = c.toDataURL('image/jpeg', .75); if (out.length < 600000) break; size *= .75; } return out; };

const subjects = () => STEM.state.subjects || [];
const labsFor = sid => { const all = STEM.SIMS.filter(l => l.title), own = sid ? all.filter(l => l.subject === sid) : all; return own.slice(0, 80); };
const words = s => String(s || '').trim();

/* ---------- the page ---------- */
STEM.aiCourse = async (el, id) => {
  if (!css.isConnected) document.head.appendChild(css);
  const band = (title, sub) => { el.innerHTML = ui.band(title, sub) + '<div class="band"><div class="wrap"><div class="aic"></div></div></div>'; return el.querySelector('.aic'); };
  if (!id) return list(band('Draft a course with AI', 'The AI drafts, you check every part, then you publish.'));
  let d = null, box;
  try { d = id === 'new' ? { id: null, title: '', step: 'start', data: { start: { topic: '', level: '', lang: STEM.i18n.lang || 'en', lessons: 6, subject_id: (subjects()[0] || {}).id || '', source: '', may: false }, title: '', about: '', lessons: [] } } : await store().courseDraft(id); }
  catch (e) { band('Draft a course with AI').innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; return; }
  if (!d) { band('Draft a course with AI').innerHTML = '<p class="empty">This draft was not found.</p><a class="btn ghost" href="#ai-course">My drafts</a>'; return; }
  box = band('Draft a course with AI', '');
  const data = d.data, S = data.start; let at = d.step === 'done' ? 'check' : d.step, busy = false, timer = null, saving = Promise.resolve(), open = 0;

  // saved a moment after every change, and before every step; one save at a time, so a new draft is made once
  const title = () => data.title || S.topic;
  const save = () => { clearTimeout(timer); saving = saving.catch(() => {}).then(async () => { if (d.step === 'done' || (!d.id && !words(S.topic) && !words(S.source))) return;
    const nid = await store().saveCourseDraft({ id: d.id, title: title(), step: d.step, data }); if (!d.id) { d.id = nid; history.replaceState(null, '', STEM.at.url('ai-course-' + nid)); } said('Saved'); }); return saving.catch(e => { said(ui.err(e)); }); };
  const later = () => { said('Saving…'); clearTimeout(timer); timer = setTimeout(() => { if (box.isConnected) save(); }, 900); };
  const said = t => { const s = box.querySelector('.saved'); if (s) s.textContent = t; };
  const note = (t, bad) => { const m = box.querySelector('.msg'); if (m) { m.textContent = t || ''; m.style.color = bad ? 'var(--red)' : ''; } };
  const ai = body => store().ai({ mode: 'course', subject_id: S.subject_id || null, topic: S.topic, level: S.level, lang_ui: S.lang, ...body });
  const run = async (button, doing, f) => { if (busy) return; busy = true; if (button) button.disabled = true; note(doing);
    try { await f(); note(''); } catch (e) { note(ui.err(e), true); if (e.off && STEM.privacyAi && await STEM.privacyAi()) note('The AI is on. Press the button again.'); }
    busy = false; if (button && button.isConnected) button.disabled = false; };
  const go = step => { at = step; if (d.step !== 'done' && STEPS.findIndex(x => x[0] === step) > STEPS.findIndex(x => x[0] === d.step)) d.step = step; save(); draw(); scrollTo(0, 0); };

  const draw = () => {
    const reach = STEPS.findIndex(x => x[0] === (d.step === 'done' ? 'check' : d.step));
    box.innerHTML = `<div class="row between"><ol class="steps">${STEPS.map(([k, n], i) => `<li><button type="button" data-s="${k}" ${k === at ? 'aria-current="step"' : ''} ${i <= reach ? '' : 'disabled'}>${i + 1}. ${n}</button></li>`).join('')}</ol><span class="small saved" role="status"></span></div><div class="body" style="display:grid;gap:18px"></div><p class="msg" role="status"></p>`;
    box.querySelectorAll('.steps button').forEach(b => b.onclick = () => { if (!busy) go(b.dataset.s); });
    ({ start, plan, lessons, check })[at](box.querySelector('.body'));
  };

  /* 1. Start */
  const start = body => {
    body.innerHTML = `<label>Topic<input class="tp" maxlength="300" value="${E(S.topic)}" placeholder="e.g. how light makes shadows"></label>
      <div class="two"><label>Subject<select class="sb"><option value="">Another subject</option>${subjects().map(s => `<option value="${E(s.id)}" ${s.id === S.subject_id ? 'selected' : ''}>${E(s.name)}</option>`).join('')}</select></label>
        <label>Level<input class="lv" maxlength="60" value="${E(S.level)}" placeholder="e.g. Grade 8, or adults"></label>
        <label>Language<select class="lg">${LANGS.map(([c, n]) => `<option value="${c}" ${c === S.lang ? 'selected' : ''}>${n}</option>`).join('')}</select></label>
        <label>Lessons<select class="ln">${[4, 5, 6, 7, 8].map(n => `<option ${n === +S.lessons ? 'selected' : ''}>${n}</option>`).join('')}</select></label></div>
      <label>Your own chapter or notes <small>not needed; the course then stays with them</small><textarea class="src" rows="7" maxlength="14000">${E(S.source)}</textarea></label>
      <div class="row"><label class="btn ghost" style="display:inline-flex">${ico('upload')} Add a PDF<input type="file" class="pdf sr" accept="application/pdf"></label><label class="btn ghost" style="display:inline-flex">${ico('image')} Add photos of notes<input type="file" class="pics sr" accept="image/*" multiple></label></div>
      <label class="chk may" ${words(S.source) ? '' : 'hidden'}><input type="checkbox" ${S.may ? 'checked' : ''}><span>I may use this text</span></label>
      <div class="row"><button type="button" class="btn y next">Make the plan</button></div>`;
    const v = c => body.querySelector(c), may = () => { v('.may').hidden = !words(S.source); };
    [['.tp', 'topic'], ['.sb', 'subject_id'], ['.lv', 'level'], ['.lg', 'lang'], ['.ln', 'lessons'], ['.src', 'source']].forEach(([c, k]) => { v(c).oninput = v(c).onchange = () => { S[k] = v(c).value; may(); later(); }; });
    v('.may input').onchange = e => { S.may = e.target.checked; later(); };
    const add = t => { S.source = [words(S.source), words(t)].filter(Boolean).join('\n\n').slice(0, 14000); v('.src').value = S.source; may(); later(); };
    v('.pdf').onchange = async e => { const f = e.target.files[0]; e.target.value = ''; if (!f) return; await run(null, 'Reading the PDF…', async () => { let t = ''; try { t = await fromPdf(f); } catch (x) { throw new Error('This PDF could not be read. Paste the text, or take photos of the pages.'); } if (t.length < 40) throw new Error('This PDF holds pictures, not text. Take photos of the pages, or paste the text.'); add(t); }); };
    v('.pics').onchange = async e => { const files = [...e.target.files].slice(0, 6); e.target.value = ''; await run(null, 'Reading the photos…', async () => { for (let i = 0; i < files.length; i++) { note(`Reading photo ${i + 1} of ${files.length}…`); add((await ai({ do: 'read', image: await jpeg(files[i]) })).text); } }); };
    v('.next').onclick = async e => { if (!words(S.topic) && !words(S.source)) { note('Write a topic, or add your own notes.', true); v('.tp').focus(); return; } if (words(S.source) && !S.may) { note('Tick “I may use this text” first.', true); v('.may input').focus(); return; }
      if (data.lessons.length && !await ui.confirm('Make a new plan? The lessons written so far are removed.', 'New plan', true)) return;
      await run(e.target, 'Making the plan…', async () => { const r = await ai({ do: 'plan', lessons: +S.lessons, source: S.source }); data.title = r.title; data.about = r.about; data.lessons = r.lessons.map(l => ({ title: l.title, goal: l.goal })); d.step = 'plan'; go('plan'); }); };
  };

  /* 2. Plan */
  const plan = body => {
    const ls = data.lessons;
    body.innerHTML = `<label>Name of the course<input class="tt" maxlength="160" value="${E(data.title)}"></label><label>About the course<textarea class="ab" rows="2" maxlength="600">${E(data.about)}</textarea></label>
      <ol class="list">${ls.map((l, i) => `<li data-i="${i}"><div class="row" style="flex-wrap:nowrap"><b>${i + 1}.</b><input class="lt" aria-label="Lesson ${i + 1}" maxlength="160" value="${E(l.title)}"><span class="row" style="gap:0;flex-wrap:nowrap"><button type="button" class="ic up" aria-label="Move up" ${i ? '' : 'disabled'}>${ico('up')}</button><button type="button" class="ic dn" aria-label="Move down" ${i < ls.length - 1 ? '' : 'disabled'}>${ico('down')}</button><button type="button" class="ic rm" aria-label="Remove">${ico('trash')}</button></span></div><input class="lgl" aria-label="Goal of lesson ${i + 1}" maxlength="400" value="${E(l.goal)}" placeholder="After this lesson you can…"></li>`).join('')}</ol>
      <div class="row"><button type="button" class="btn ghost add" ${ls.length < 8 ? '' : 'disabled'}>${ico('plus')} Add a lesson</button></div><div class="row"><button type="button" class="btn y next">Write the lessons</button></div>`;
    const v = c => body.querySelector(c);
    v('.tt').oninput = e => { data.title = e.target.value; later(); }; v('.ab').oninput = e => { data.about = e.target.value; later(); };
    body.querySelectorAll('.list>li').forEach(li => { const i = +li.dataset.i, l = ls[i], move = to => { [ls[i], ls[to]] = [ls[to], ls[i]]; later(); draw(); box.querySelectorAll('.list .lt')[to].focus(); };
      li.querySelector('.lt').oninput = e => { l.title = e.target.value; later(); }; li.querySelector('.lgl').oninput = e => { l.goal = e.target.value; later(); };
      li.querySelector('.up').onclick = () => move(i - 1); li.querySelector('.dn').onclick = () => move(i + 1);
      li.querySelector('.rm').onclick = async () => { if (l.text && !await ui.confirm('Remove this lesson and what was written in it?', 'Remove', true)) return; ls.splice(i, 1); later(); draw(); }; });
    v('.add').onclick = () => { ls.push({ title: '', goal: '' }); later(); draw(); box.querySelectorAll('.list .lt')[ls.length - 1].focus(); };
    v('.next').onclick = () => { if (ls.some(l => !words(l.title))) { note('Give every lesson a title, or remove it.', true); return; } if (ls.length < 1) { note('Add at least one lesson.', true); return; } d.step = 'lessons'; go('lessons'); };
  };

  /* 3. The lessons, one after another */
  const written = l => !!(words(l.text) && l.questions);
  const write = async (l, i) => {
    const plan = data.lessons.map(x => x.title), lesson = { title: l.title, goal: l.goal };
    if (!words(l.text)) { const r = await ai({ do: 'lesson', title: data.title, plan, lesson, source: S.source, labs: labsFor(S.subject_id).map(x => [x.id, x.title]) });
      Object.assign(l, { goal: r.goal, text: r.text, example: r.example, lab: r.lab, task: r.task, unsure: r.unsure, ok: {} }); delete l.questions; save(); }
    const q = await ai({ do: 'ask', title: data.title, plan, lesson: { title: l.title, goal: l.goal, text: l.text, lab: l.lab && l.lab.id }, source: S.source, labs: l.lab ? labsFor('').concat(STEM.SIMS).filter(x => x.id === l.lab.id).slice(0, 1).map(x => [x.id, x.title]) : [] });
    l.questions = q.questions.map(Q.tidy); save();
  };
  const lessons = body => {
    const ls = data.lessons, left = ls.filter(l => !written(l)).length;
    body.innerHTML = `<p>${left ? 'The AI writes one lesson at a time. You can stop and go on another day.' : 'Every lesson is written. Now check each part.'}</p><ol class="list">${ls.map((l, i) => `<li data-i="${i}"><div class="row between"><b data-noi18n>${i + 1}. ${E(l.title)}</b><span class="row"><span class="small">${written(l) ? 'Written' : words(l.text) ? 'Questions missing' : 'Not written yet'}</span>${written(l) ? '' : '<button type="button" class="btn ghost sm one">Write this one</button>'}</span></div></li>`).join('')}</ol>
      <div class="row">${left ? `<button type="button" class="btn y all">${left === ls.length ? 'Write the lessons' : 'Write the rest'}</button><button type="button" class="btn ghost stop" hidden>Stop after this lesson</button>` : ''}<button type="button" class="btn ${left ? 'ghost' : 'y'} next" ${ls.length - left ? '' : 'disabled'}>Check the lessons</button></div>`;
    let stop = false; const all = body.querySelector('.all'), st = body.querySelector('.stop');
    const many = async (button, which) => run(button, 'Writing…', async () => { if (st) st.hidden = which.length < 2; let ok = true;
      try { for (let n = 0; n < which.length; n++) { const i = which[n]; if (stop || !box.isConnected) break; note(`Writing lesson ${i + 1} of ${ls.length}… this can take a minute.`); await write(ls[i], i); mark(i); } }
      catch (e) { ok = false; throw e; } finally { if (ok && box.isConnected && at === 'lessons') setTimeout(draw); } });
    const mark = i => { const s = body.querySelector(`li[data-i="${i}"] .small`); if (s) s.textContent = 'Written'; };
    if (all) all.onclick = () => many(all, ls.map((l, i) => written(l) ? -1 : i).filter(i => i >= 0));
    if (st) st.onclick = () => { stop = true; st.disabled = true; };
    body.querySelectorAll('.one').forEach(b => b.onclick = () => many(b, [+b.closest('li').dataset.i]));
    body.querySelector('.next').onclick = () => { if (busy) return; d.step = d.step === 'done' ? 'done' : 'check'; go('check'); };
  };

  /* 4 and 5. Check every part, then publish */
  const ticks = l => PARTS.filter(([k]) => l.ok && l.ok[k]).length;
  const check = body => {
    const ls = data.lessons.filter(written); open = Math.min(open, ls.length - 1); const l = ls[open];
    const total = data.lessons.length * PARTS.length, done = data.lessons.reduce((t, x) => t + ticks(x), 0), unwritten = data.lessons.length - ls.length;
    if (!l) { body.innerHTML = '<p>No lesson is written yet.</p>'; return; }
    const labs = labsFor(S.subject_id), lab = l.lab && STEM.SIMS.find(x => x.id === l.lab.id);
    const part = (k, name, inner, how) => `<section class="part ${l.ok[k] ? 'done' : ''}" data-k="${k}"><header><h4>${name}</h4><label class="chk"><input type="checkbox" class="okb" ${l.ok[k] ? 'checked' : ''}><span>I have checked this</span></label></header>${(l.unsure || []).filter(u => u.part === k).map(u => `<p class="unsure">Please check: <span data-noi18n>${E(u.what)}</span></p>`).join('')}${inner}${how ? `<div class="row">${HOW.filter(h => how.includes(h[0])).map(([h, n]) => `<button type="button" class="btn ghost sm how" data-how="${h}">${n}</button>`).join('')}${l._before && l._before[k] != null ? '<button type="button" class="btn ghost sm back">Undo</button>' : ''}</div>` : ''}</section>`;
    body.innerHTML = `<div class="row between"><label style="flex:1 1 260px">Lesson<select class="pick">${ls.map((x, i) => `<option value="${i}" ${i === open ? 'selected' : ''}>${i + 1}. ${E(x.title)} (${ticks(x)} of ${PARTS.length})</option>`).join('')}</select></label><span class="small count">${done} of ${total} parts checked</span></div>
      <div>${part('goal', 'Goal', `<input class="f" data-f="goal" aria-label="Goal" maxlength="400" value="${E(l.goal)}">`, ['easier', 'shorter', 'translate'])}
      ${part('text', 'The lesson', `<textarea class="f" data-f="text" aria-label="The lesson" rows="12" maxlength="9000">${E(l.text)}</textarea>`, ['easier', 'shorter', 'translate'])}
      ${part('example', 'Worked example', `<textarea class="f" data-f="example" aria-label="Worked example" rows="6" maxlength="6000">${E(l.example)}</textarea>`, ['easier', 'another', 'translate'])}
      ${part('lab', 'Lab', `<select class="lab" aria-label="Lab"><option value="">No lab</option>${(lab && !labs.some(x => x.id === lab.id) ? [lab, ...labs] : labs).map(x => `<option value="${E(x.id)}" ${l.lab && x.id === l.lab.id ? 'selected' : ''}>${E(x.title)}</option>`).join('')}</select>${l.lab ? `<textarea class="f" data-f="steps" aria-label="What to do in the lab" rows="3" maxlength="900">${E(l.lab.steps)}</textarea><p><a href="#${E(l.lab.id)}" target="_blank" rel="noopener">Open the lab</a></p>` : ''}`)}
      ${part('questions', 'Questions', '<div class="qhere"></div>')}
      ${part('task', 'A small task', `<input class="f" data-f="title" aria-label="Name of the task" maxlength="160" value="${E((l.task || {}).title)}"><textarea class="f" data-f="body" aria-label="The task" rows="4" maxlength="3000">${E((l.task || {}).body)}</textarea>`, ['easier', 'shorter', 'translate'])}</div>
      <div class="row">${open < ls.length - 1 ? '<button type="button" class="btn nxt">Next lesson</button>' : ''}</div>
      ${d.step === 'done' ? `<p>This course was published from this draft. <a href="#course-${E(d.course_id || '')}">Open the course</a></p>` : `<label class="chk"><input type="checkbox" class="asg" ${data.assign ? 'checked' : ''}><span>Students hand in each small task, and I mark it</span></label>
      <div class="row"><button type="button" class="btn y pub">Publish the course</button><span class="small">${unwritten ? `${unwritten} lesson${unwritten > 1 ? 's are' : ' is'} not written yet.` : 'The course page says that AI drafted it and that you checked it.'}</span></div>`}`;
    const v = c => body.querySelector(c), count = () => { v('.count').textContent = `${data.lessons.reduce((t, x) => t + ticks(x), 0)} of ${total} parts checked`; v('.pick').options[open].textContent = `${open + 1}. ${l.title} (${ticks(l)} of ${PARTS.length})`; };
    // a change to a ticked part takes the tick away: it has to be looked at again
    const changed = k => { if (l.ok[k]) { l.ok[k] = false; const s = v(`.part[data-k="${k}"]`); if (s) { s.classList.remove('done'); s.querySelector('.okb').checked = false; } count(); } later(); };
    v('.pick').onchange = e => { if (busy) return; open = +e.target.value; draw(); };
    if (v('.nxt')) v('.nxt').onclick = () => { if (busy) return; open++; draw(); v('.pick') && v('.pick').focus(); scrollTo(0, 0); };
    const qs = l.questions = l.questions || [];
    STEM.questionEditor(v('.qhere'), qs, { start: false, title: '', about: () => ({ subject_id: S.subject_id, grade: S.level, topic: l.title, lang: S.lang }), onChange: () => {} });
    v('.qhere').addEventListener('input', () => changed('questions')); v('.qhere').addEventListener('change', () => changed('questions'));
    v('.qhere').addEventListener('click', e => { if (e.target.closest('.rm,.up,.down,.addq')) changed('questions'); });
    body.querySelectorAll('.part').forEach(s => { const k = s.dataset.k;
      s.querySelector('.okb').onchange = e => { l.ok[k] = e.target.checked; s.classList.toggle('done', e.target.checked); count(); later(); };
      s.querySelectorAll('.f').forEach(f => f.oninput = () => { const n = f.dataset.f; if (k === 'task') l.task[n] = f.value; else if (n === 'steps') l.lab.steps = f.value; else l[n] = f.value; changed(k); });
      s.querySelectorAll('.how').forEach(b => b.onclick = () => run(b, 'Writing again…', async () => { const value = k === 'task' ? l.task.body : l[k];
        const r = await ai({ do: 'part', part: k, how: b.dataset.how, value, lesson: { title: l.title } }); l._before = { ...(l._before || {}), [k]: value };
        if (k === 'task') l.task.body = r.value; else l[k] = r.value; l.ok[k] = false; save(); setTimeout(draw); }));
      const back = s.querySelector('.back'); if (back) back.onclick = () => { if (busy) return; if (k === 'task') l.task.body = l._before[k]; else l[k] = l._before[k]; delete l._before[k]; l.ok[k] = false; save(); draw(); }; });
    const ls2 = v('.lab'); ls2.onchange = () => { l.lab = ls2.value ? { id: ls2.value, steps: '', why: '' } : null; l.ok.lab = false; save(); draw(); };
    if (v('.asg')) v('.asg').onchange = e => { data.assign = e.target.checked; later(); };
    if (v('.pub')) v('.pub').onclick = e => run(e.target, 'Publishing…', async () => {
      const missing = data.lessons.findIndex(x => !written(x)); if (missing >= 0) throw new Error(`Write lesson ${missing + 1} first, or remove it in the plan.`);
      const short = data.lessons.findIndex(x => ticks(x) < PARTS.length); if (short >= 0) { open = short; draw(); throw new Error(`Check every part first: lesson ${short + 1}`); }
      data.lessons.forEach((x, i) => { x.questions = x.questions.map(Q.ready); x.questions.forEach(qq => { const f = Q.fault(qq); if (f) { open = i; draw(); throw new Error(`Lesson ${i + 1}: ${f}`); } }); });
      await publish();
    });
  };

  // an ordinary course afterwards: the same tables and the same editor as one written by hand
  const publish = async () => {
    await save(); const u = STEM.state.user, uuid = () => crypto.randomUUID(), tutor = u.role === 'tutor', color = (S.subject_id && (ui.subj(S.subject_id) || {}).color) || '#1f3f99';
    const head = { en: ['Worked example', 'In the lab', 'Your task'], am: ['የተሠራ ምሳሌ', 'በላብ ውስጥ', 'የእርስዎ ተግባር'], om: ['Fakkeenya hojjetame', 'Laabii keessatti', 'Hojii kee'], sw: ['Mfano uliotatuliwa', 'Katika maabara', 'Kazi yako'] }[S.lang] || ['Worked example', 'In the lab', 'Your task'];
    const made = data.made || (data.made = { course: null, lessons: data.lessons.map(uuid) });
    const ls = data.lessons.map((l, i) => ({ id: made.lessons[i] || (made.lessons[i] = uuid()), unit_id: null, title: l.title.slice(0, 160), kind: 'lesson', minutes: 20, lab_id: l.lab ? l.lab.id : '', takeaways: l.goal,
      body: [l.text, `## ${head[0]}\n${l.example}`, l.lab && words(l.lab.steps) ? `## ${head[1]}\n${l.lab.steps}` : '', `## ${head[2]}: ${l.task.title}\n${l.task.body}`].filter(Boolean).join('\n\n'),
      video_url: '', slides_url: '', slides: '', transcript: '', resources: '', exam_id: null, scheduled_at: null, release_at: null, lecturer_id: null, room: '' }));
    const asg = data.assign ? data.lessons.map(l => ({ title: l.task.title.slice(0, 160), instructions: l.task.body, points: 10, published: true, due_date: null })) : [];
    const course = { id: made.course, title: (data.title || S.topic).slice(0, 160), code: '', subject_id: S.subject_id || '', grade: S.level.slice(0, 30), description: data.about, color, published: false, position: 0, meets: '', syllabus: {}, instructor_id: u.id, term_id: null };
    // the course stays hidden until the database has seen every tick
    if (!made.course) { made.course = await store().saveCourseFull(course, [], ls, asg, null); save(); }
    else await store().saveCourseFull(course, [], ls, asg, null);
    for (let i = 0; i < data.lessons.length; i++) await store().saveQuestionSet({ lesson_id: ls[i].id }, data.lessons[i].questions);
    const r = await store().finishCourseDraft(d.id, made.course); d.step = 'done'; d.course_id = made.course;
    ui.toast(r.published ? 'The course is published' : 'The course is saved. Set its price and places, then publish it.'); STEM.at.hash = r.published ? 'course-' + made.course : 'course-edit-' + made.course; };

  draw();
};

/* ---------- my drafts ---------- */
const list = async box => {
  let rows; try { rows = await store().courseDrafts(); } catch (e) { box.innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; return; }
  const name = { start: 'Start', plan: 'Plan', lessons: 'Lessons', check: 'Check', done: 'Published' };
  box.innerHTML = `<div class="row"><a class="btn y" href="#ai-course-new">${ico('plus')} New draft</a></div>${rows.length ? `<ul class="list">${rows.map(r => `<li data-id="${E(r.id)}"><div class="row between"><a href="#ai-course-${E(r.id)}"><b data-noi18n>${E(r.title || '…')}</b></a><span class="row"><span class="small">${name[r.step] || ''}</span><button type="button" class="ic rm" aria-label="Delete">${ico('trash')}</button></span></div></li>`).join('')}</ul>` : '<p>No drafts yet. Start with a topic, or with a chapter of your own.</p>'}`;
  box.querySelectorAll('.rm').forEach(b => b.onclick = async () => { if (!await ui.confirm('Delete this draft? A course published from it stays.', 'Delete', true)) return; try { await store().deleteCourseDraft(b.closest('li').dataset.id); list(box); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
};
})();
