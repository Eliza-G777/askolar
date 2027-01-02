/* AI Studio: several AI models and learning tools in one place. Loaded by name when it is opened (the door is in pages/tutor.js); words in lang/teach-words.js. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const TOOLS = [
  { id: 'ask', name: 'Ask anything', desc: 'A patient tutor for any school question.', ph: 'Ask a question… e.g. Why is the sky blue?' },
  { id: 'simple', name: 'Explain simply', desc: 'Any topic explained in everyday words.', ph: 'A topic to explain… e.g. photosynthesis' },
  { id: 'solve', name: 'Step-by-step helper', desc: 'A hint first, then the method. The answer comes after your own try.', ph: 'Paste a problem… e.g. A car goes 120 km in 2 hours. What is its speed?' },
  { id: 'translate', name: 'Translate', desc: 'Between English and your language, with the key words.', ph: 'Text to translate…' },
  { id: 'flashcards', name: 'Flashcards', desc: 'Study cards you can flip, on any topic.', ph: 'A topic for flashcards… e.g. parts of a cell', widget: true },
  { id: 'quiz', name: 'Practice quiz', desc: 'Five questions to test yourself, marked instantly.', ph: 'A topic for a quiz… e.g. Ohm’s law', widget: true },
  { id: 'feedback', name: 'Feedback on my writing', desc: 'Strengths and how to improve your own work.', ph: 'Paste your answer, report or essay…' }
];
let st = { tool: 'ask', model: null, compare: false, model2: null, turns: [], models: [] };
STEM.userListeners.push(() => { st.models = []; st.turns = []; });
const css = document.createElement('style'); css.textContent = `
.aist{max-width:860px}.aist h1{margin:0 0 14px}.aist .tools{display:flex;flex-wrap:wrap;gap:0 22px;border-bottom:1px solid var(--line)}
.aist .tool{display:block;padding:0;min-height:44px;border:0;border-bottom:3px solid transparent;border-radius:0;background:none;color:var(--mut);font-size:var(--text,14px);font-weight:600}.aist .tool:hover{color:var(--ink)}.aist .tool[aria-pressed=true]{color:var(--ink);border-color:var(--brand)}
.aist .tdesc{margin:14px 0 8px;font-size:var(--read,16px)}.aist .sform{border:0;padding:0;gap:10px}.aist .sform textarea{border:1px solid var(--field,var(--line2));border-radius:var(--r,12px);background:var(--panel)}
.aiset{display:flex;flex-wrap:wrap;gap:8px 18px;align-items:center;font-size:var(--text,14px)}.aiset label{display:flex;flex-direction:row;gap:6px;align-items:center}.aiset select{width:auto;max-width:170px;min-height:40px;font-size:var(--text,14px)}
.ailine{margin:12px 0 0;font-size:var(--text,14px);color:var(--mut);min-height:24px}.aist .sturns{min-height:0;max-height:none;overflow:visible;padding:0;gap:0}.aist .sturn{padding:18px 0;border-top:1px solid var(--line);gap:12px}.aist .sturns:not(:empty){margin-bottom:10px;border-bottom:1px solid var(--line)}
.aist .sturn .me{justify-self:stretch;max-width:none;background:none;color:var(--ink);padding:0;border-radius:0;font-weight:650}.aist .answer{background:none;padding:0;border-radius:0;font-size:var(--read,16px);max-width:70ch}.aist .answer .mlabel{font-size:var(--small,13px);color:var(--mut)}.aist .answers.two{gap:28px}
.stepnext{display:grid;gap:12px;justify-items:start;padding:0 0 18px}.trybox{display:grid;gap:8px;width:100%;justify-items:start}.trybox label{display:grid;gap:4px;width:100%}.aist .fcard{max-width:520px}
@media(max-width:640px){.aist .tools{gap:0 18px}.aist .answers.two{grid-template-columns:1fr}.aist .go{width:100%;justify-content:center;text-align:center}}`; document.head.append(css);
const TO = [['am', 'አማርኛ'], ['om', 'Afaan Oromoo'], ['sw', 'Kiswahili']];
// the helper's three stages: what comes next, and what the person has to do for it
const NEXT = { hint: 'method', method: 'answer' };

const fmt = t => { // same safe formatting as the tutor panel
  const parts = String(t).split(/```(?:\w+)?\n?([\s\S]*?)```/g);
  return parts.map((p, i) => i % 2 ? `<pre class="tcode">${E(p)}</pre>` : E(p).replace(/\*\*(.+?)\*\*/g, '<b>$1</b>').replace(/`([^`]+)`/g, '<code>$1</code>')
    .split('\n').map(l => /^\s*[-•]\s+/.test(l) ? `<li>${l.replace(/^\s*[-•]\s+/, '')}</li>` : l + '<br>').join('').replace(/(<li>.*?<\/li>)+/g, m => `<ul>${m}</ul>`).replace(/^(<br>)+|(<br>)+$/g, '').replace(/<\/ul><br>/g, '</ul>')).join('');
};

function cardsWidget(box, cards) {
  let i = 0, flipped = false;
  const draw = () => {
    const c = cards[i];
    box.innerHTML = `<div class="fcard ${flipped ? 'flip' : ''}" tabindex="0" role="button" aria-label="Flashcard, press to flip"><div class="face front">${E(c.front)}</div><div class="face back">${E(c.back)}</div></div>
      <div class="row center"><button class="btn ghost sm pv" ${i ? '' : 'disabled'}>Previous</button><span class="muted">${i + 1} / ${cards.length}</span><button class="btn sm fl">Flip</button><button class="btn ghost sm nx" ${i < cards.length - 1 ? '' : 'disabled'}>Next</button></div>`;
    const card = box.querySelector('.fcard'), flip = () => { flipped = !flipped; card.classList.toggle('flip', flipped); };
    card.onclick = flip; card.onkeydown = e => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); flip(); } };
    box.querySelector('.fl').onclick = flip;
    box.querySelector('.pv').onclick = () => { i--; flipped = false; draw(); };
    box.querySelector('.nx').onclick = () => { i++; flipped = false; draw(); };
  };
  draw();
}
function quizWidget(box, qs) {
  const done = {};
  box.innerHTML = `<ol class="qz">${qs.map((q, i) => `<li><p>${E(q.question)}</p><div class="chips">${q.options.map((o, j) => `<button data-i="${i}" data-j="${j}">${E(o)}</button>`).join('')}</div><p class="fb"></p></li>`).join('')}</ol><p class="score"></p>`;
  box.querySelectorAll('.chips button').forEach(b => b.onclick = () => {
    const i = +b.dataset.i, j = +b.dataset.j, q = qs[i], li = b.closest('li'), okk = j === q.answer;
    li.querySelectorAll('button').forEach(x => x.classList.remove('on', 'bad')); b.classList.add(okk ? 'on' : 'bad');
    li.querySelector('.fb').textContent = (okk ? 'Correct. ' : `Not quite: the answer is “${q.options[q.answer]}”. `) + (q.why || ''); done[i] = okk;
    box.querySelector('.score').textContent = `Score: ${Object.values(done).filter(Boolean).length} of ${qs.length}`;
  });
}

STEM.aiPage = async el => {
    if (!st.models.length) { try { st.models = await store().aiModels(); } catch (e) { st.models = []; } }
    if (!st.model || !st.models.some(m => m.key === st.model)) st.model = st.models[0] ? st.models[0].key : null;
    if (!st.model2 || st.model2 === st.model) st.model2 = (st.models.find(m => m.key !== st.model) || {}).key || null;
    const demo = store().mode === 'demo';
    const opt = (v, n, on) => `<option value="${E(v)}" ${on ? 'selected' : ''}>${E(n)}</option>`;
    el.innerHTML = `<div class="band"><div class="wrap aist"><h1>AI Studio</h1>
      <div class="tools" role="group" aria-label="What do you need?">${TOOLS.map(t => `<button type="button" class="tool" data-t="${t.id}" aria-pressed="${t.id === st.tool}">${t.name}</button>`).join('')}</div>
      <p class="tdesc" aria-live="polite"></p>
      <form class="sform"><textarea rows="3" class="sin" aria-label="Message"></textarea>
        <div class="row between"><div class="aiset"><label class="tolang">Language <select class="to" data-noi18n>${TO.map(([k, n]) => opt(k, n, k === (st.to || STEM.i18n.lang))).join('')}</select></label>
          <label>Subject <select class="subj"><option value="">Any</option>${STEM.state.subjects.map(s => opt(s.id, s.name)).join('')}</select></label>
          ${st.models.length ? `<label>AI model <select class="m1" data-noi18n>${st.models.map(m => opt(m.key, m.label, m.key === st.model)).join('')}</select></label>` : '<span class="muted">No models available.</span>'}
          ${st.models.length > 1 ? `<label class="check"><input type="checkbox" class="cmpbox" ${st.compare ? 'checked' : ''}> Compare with another</label>${st.compare ? `<label><span class="sr">Second model</span><select class="m2" data-noi18n>${st.models.filter(m => m.key !== st.model).map(m => opt(m.key, m.label, m.key === st.model2)).join('')}</select></label>` : ''}` : ''}</div>
        <button class="btn y go">Send</button></div></form>
      <div class="row between ailine"><span class="suse"></span><button type="button" class="linkbtn clr" hidden>Clear</button></div>
      <div class="sturns" aria-live="polite"></div>
      <p class="note">${demo ? '<span>Here the AI gives saved examples. On the live site it really answers.</span> ' : ''}<span>AI can make mistakes. Check important facts with your teacher, and never write names or private things here.</span></p>
    </div></div>`;
    const tool = () => TOOLS.find(t => t.id === st.tool);
    const label = k => (st.models.find(m => m.key === k) || { label: k }).label;
    const turns = el.querySelector('.sturns'), input = el.querySelector('.sin'), go = el.querySelector('.go');
    const drawTurns = () => {
      const t = tool(); input.placeholder = t.ph; go.textContent = t.widget ? 'Make' : 'Send'; el.querySelector('.tdesc').textContent = t.desc; el.querySelector('.tolang').hidden = t.id !== 'translate'; el.querySelector('.clr').hidden = !st.turns.length;
      turns.innerHTML = st.turns.length ? st.turns.map((tn, i) => `<div class="sturn"><div class="tmsg me">${E(tn.q).replace(/\n/g, '<br>')}</div><div class="answers ${tn.answers.length > 1 ? 'two' : ''}">${tn.answers.map((a, k) => `<div class="answer"><small class="mlabel" data-noi18n>${E(a.label)}</small><div class="abody" data-i="${i}" data-k="${k}">${a.pending ? '<div class="thinking"><i></i><i></i><i></i></div>' : a.error ? `<p class="err">${E(a.error)}</p>` : a.reply ? fmt(a.reply) : ''}</div></div>`).join('')}</div></div>`).join('')
        : '';
      st.turns.forEach((tn, i) => tn.answers.forEach((a, k) => { const b = turns.querySelector(`.abody[data-i="${i}"][data-k="${k}"]`); if (!b || a.pending || a.error) return; if (a.cards) cardsWidget(b, a.cards); if (a.questions) quizWidget(b, a.questions); }));
      const last = st.turns[st.turns.length - 1], a = last && last.answers.length === 1 && last.answers[0];
      if (a && last.tool === 'solve' && st.tool === 'solve' && !a.pending && NEXT[a.step]) { const b = document.createElement('div'); b.className = 'stepnext';
        b.innerHTML = `${a.step === 'hint' ? '<button type="button" class="btn ghost sm more">Show me the method</button>' : ''}<form class="trybox"><label>My own try<textarea rows="3" maxlength="3000" placeholder="Write what you did and what you got. It may be wrong."></textarea></label><button class="btn sm">Check my try and show the answer</button></form>`;
        turns.append(b); const more = b.querySelector('.more'); if (more) more.onclick = () => ask('Show me the method', { step: 'method' });
        b.querySelector('form').onsubmit = e => { e.preventDefault(); const v = b.querySelector('textarea').value.trim(); if (v.length < 2) { ui.toast('Write your own try first. Then the answer is shown.', 'bad'); return; } ask('My try:\n' + v, { step: 'answer', tried: v }); }; }
    };
    el.querySelectorAll('.tool').forEach(b => b.onclick = () => { st.tool = b.dataset.t; el.querySelectorAll('.tool').forEach(x => x.setAttribute('aria-pressed', x === b)); drawTurns(); input.focus(); });
    el.querySelector('.to').onchange = e => { st.to = e.target.value; };
    const m1 = el.querySelector('.m1'), cb = el.querySelector('.cmpbox'), m2 = el.querySelector('.m2');
    if (m1) m1.onchange = () => { st.model = m1.value; if (st.model2 === st.model) st.model2 = (st.models.find(m => m.key !== st.model) || {}).key; if (st.compare) STEM.route({ keepScroll: true }); };
    if (cb) cb.onchange = e => { st.compare = e.target.checked; STEM.route({ keepScroll: true }); };
    if (m2) m2.onchange = e => { st.model2 = e.target.value; };
    el.querySelector('.clr').onclick = () => { st.turns = []; drawTurns(); };
    input.addEventListener('keydown', e => { if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) { e.preventDefault(); el.querySelector('.sform').requestSubmit(); } });
    const used = r => { if (r && r.limit) el.querySelector('.suse').textContent = `${Math.max(0, r.limit - r.used)} of ${r.limit} AI requests left today`; };
    if (!demo) store().ai({ mode: 'left' }).then(r => { if (el.isConnected) { used(r); if (r.on === false) { const p = document.createElement('p'); p.className = 'out row between aioff'; p.setAttribute('role', 'status'); p.innerHTML = `<span>The AI is switched off at the moment</span>${STEM.privacyAi ? '<button type="button" class="btn ghost sm">Turn the AI on</button>' : ''}`; el.querySelector('.sform').before(p); const b = p.querySelector('button'); if (b) b.onclick = async () => { if (await STEM.privacyAi()) p.remove(); }; } } }, () => {});
    // a new problem starts at the hint; the next stages are asked for with the buttons under the answer
    el.querySelector('.sform').onsubmit = e => { e.preventDefault(); const q = input.value.trim(); if (q) ask(q, st.tool === 'solve' ? { step: 'hint', fresh: true } : {}); };
    const ask = async (q, o = {}) => { if (!st.model) { ui.toast('No AI model is available', 'bad'); return; }
      const t = tool(), keys = st.compare && st.model2 && !o.step ? [st.model, st.model2] : [st.model];
      const history = t.widget || o.fresh ? [] : st.turns.filter(x => x.tool === t.id).slice(-4).flatMap(x => { const a = x.answers[0]; return a && a.reply ? [{ role: 'user', content: x.q }, { role: 'assistant', content: a.reply }] : []; });
      const turn = { q, tool: t.id, answers: keys.map(k => ({ key: k, label: label(k), pending: true })) };
      st.turns.push(turn); input.value = ''; drawTurns(); go.disabled = true;
      await Promise.all(turn.answers.map(async a => {
        try { const r = await store().ai({ mode: 'studio', tool: t.id, model: a.key, subject_id: el.querySelector('.subj').value || null, messages: [...history, { role: 'user', content: q }], ...(o.step ? { step: o.step, tried: o.tried } : {}), ...(t.id === 'translate' ? { to: el.querySelector('.to').value } : {}) });
          Object.assign(a, { pending: false, reply: r.reply, cards: r.cards, questions: r.questions, label: r.model || a.label, step: o.step ? r.step || o.step : '' }); used(r);
          if ((r.cards && !r.cards.length) || (r.questions && !r.questions.length)) a.error = 'Nothing came back. Try a clearer topic.';
        } catch (er) { Object.assign(a, { pending: false, error: ui.err(er) }); }
      }));
      go.disabled = false; drawTurns();
    };
    drawTurns();
};
})();
