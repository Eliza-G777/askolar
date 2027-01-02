/* AI tutor: a chat panel that knows the current subject and lab. Also the doors to the pages that need AI or questions, whose code is loaded when one is opened. */
(() => {
const ui = STEM.ui, { E, subj } = ui, store = () => STEM.store;
const KEY = id => 'dscTutor_' + id;
let state = { subjectId: null, labId: null, context: null, msgs: [] }, panel = null;

// safe, tiny formatting: escape first, then **bold**, `code`, ```blocks```, "- " lists
const fmt = t => {
  const parts = String(t).split(/```(?:\w+)?\n?([\s\S]*?)```/g);
  return parts.map((p, i) => i % 2 ? `<pre class="tcode">${E(p)}</pre>` : E(p)
    .replace(/\*\*(.+?)\*\*/g, '<b>$1</b>').replace(/`([^`]+)`/g, '<code>$1</code>')
    .split('\n').map(l => /^\s*[-•]\s+/.test(l) ? `<li>${l.replace(/^\s*[-•]\s+/, '')}</li>` : l + '<br>').join('')
    .replace(/(<li>.*?<\/li>)+/g, m => `<ul>${m}</ul>`).replace(/^(<br>)+|(<br>)+$/g, '').replace(/<\/ul><br>/g, '</ul>')).join('');
};

const canUse = s => STEM.state.user && (s ? s.ai_enabled !== false || ui.isStaff() : true);

function build() {
  panel = document.createElement('aside');
  panel.className = 'tutor'; panel.hidden = true; panel.setAttribute('aria-label', 'AI tutor');
  panel.innerHTML = `<header><div><b>AI tutor</b><small class="tsub"></small></div><span class="tuse"></span><button class="x" aria-label="Close tutor">×</button></header>
    <div class="tmsgs" aria-live="polite"></div>
    <div class="tchips"></div>
    <form class="aichat"><textarea rows="2" placeholder="Ask a question in your language…" aria-label="Your question"></textarea><button class="btn y" type="submit">Send</button></form>
    <p class="tnote">The tutor can make mistakes. Check important facts with your teacher. <button class="linkbtn tclear">New chat</button></p>`;
  document.body.appendChild(panel);
  panel.querySelector('.x').onclick = () => STEM.tutor.close();
  panel.querySelector('.tclear').onclick = () => { state.msgs = []; persist(); draw(); };
  const f = panel.querySelector('.aichat'), ta = f.querySelector('textarea');
  f.onsubmit = e => { e.preventDefault(); const q = ta.value.trim(); if (q) { ta.value = ''; ask(q); } };
  ta.addEventListener('keydown', e => { if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); f.requestSubmit(); } });
  const fab = document.createElement('button');
  fab.className = 'fab'; fab.hidden = true; fab.innerHTML = '<span aria-hidden="true">✦</span> Ask the tutor';
  fab.onclick = () => STEM.tutor.open({ subjectId: state.subjectId });
  document.body.appendChild(fab);
  STEM.tutor.fab = fab;
}

const persist = () => { try { sessionStorage.setItem(KEY(state.subjectId || 'general'), JSON.stringify(state.msgs.slice(-30))); } catch (e) {} };
const restore = id => { try { return JSON.parse(sessionStorage.getItem(KEY(id || 'general')) || '[]'); } catch (e) { return []; } };

function draw(thinking) {
  const s = state.subjectId ? subj(state.subjectId) : null, lab = STEM.state.labs.find(l => l.id === state.labId);
  panel.style.setProperty('--c', s ? s.color : 'var(--blue)');
  panel.querySelector('.tsub').textContent = s ? ` · ${s.name}${lab ? ' · ' + lab.title : ''}` : '';
  const box = panel.querySelector('.tmsgs');
  box.innerHTML = (state.msgs.length ? '' : `<div class="tmsg bot">${E(STEM.i18n.t('Hello! Ask me anything about this lesson or lab. A hint comes first, and the answer after you have tried.'))}</div>`) +
    state.msgs.map(m => `<div class="tmsg ${m.role === 'user' ? 'me' : m.error ? 'bot err' : 'bot'}">${m.role === 'user' ? E(m.content).replace(/\n/g, '<br>') : fmt(m.content)}${m.off && STEM.privacyAi ? '<p><button type="button" class="btn ghost sm aion">Turn the AI on</button></p>' : ''}</div>`).join('') +
    (thinking ? '<div class="tmsg bot thinking"><i></i><i></i><i></i></div>' : '');
  box.scrollTop = box.scrollHeight;
  box.querySelectorAll('.aion').forEach(b => b.onclick = async () => { if (await STEM.privacyAi()) { state.msgs = state.msgs.filter(m => !m.off); persist(); draw(); panel.querySelector('textarea').focus(); } });
  const chips = lab ? ['Explain this lab simply', 'Give me a hint', 'Check my thinking', 'Why does this happen?'] : ['Explain the main ideas', 'Give me a hint', 'Quiz me with one question', 'Give me a real-life example'];
  panel.querySelector('.tchips').innerHTML = state.msgs.length > 2 ? '' : chips.map(c => `<button type="button">${c}</button>`).join('');
  panel.querySelectorAll('.tchips button').forEach(b => b.onclick = () => ask(b.textContent));
}

const left = r => { if (r && r.limit) panel.querySelector('.tuse').textContent = `${Math.max(0, r.limit - r.used)} left today`; };
async function ask(q, codeCtx) {
  state.msgs.push({ role: 'user', content: q }); persist(); draw(true);
  const form = panel.querySelector('.aichat button'); form.disabled = true;
  try {
    const body = codeCtx ? { mode: 'code', subject_id: state.subjectId, lab_id: state.labId, code: codeCtx.code, output: codeCtx.output, language: codeCtx.language || 'Python', question: q }
      : { mode: 'tutor', subject_id: state.subjectId, lab_id: state.labId, context: state.context, messages: state.msgs.filter(m => !m.error).map(({ role, content }) => ({ role, content })) };
    const r = await store().ai(body);
    state.msgs.push({ role: 'assistant', content: r.reply });
    left(r);
  } catch (e) { state.msgs.push({ role: 'assistant', content: ui.err(e), error: true, off: !!e.off }); }
  form.disabled = false; persist(); draw();
}

STEM.tutor = {
  fmt,
  open({ subjectId, labId, code, context } = {}) {
    if (!panel) build();
    if (!STEM.state.user) { ui.toast('Log in to use the AI tutor'); STEM.at.hash = 'login'; return; }
    const s = subjectId ? subj(subjectId) : null;
    if (s && !canUse(s)) { ui.toast(`The AI tutor is turned off for ${s.name}.`); return; }
    if (subjectId !== state.subjectId) state = { subjectId, labId: null, msgs: restore(subjectId) };
    if (labId !== undefined) state.labId = labId || null;
    state.context = context || null;
    panel.hidden = false; this.fab.hidden = true; draw(); if (STEM.i18n.lang !== 'en') STEM.loadScript('assets/js/lang/teach-words.js').then(() => { STEM.i18n.refresh(); if (!state.msgs.length) draw(); }, () => {});
    if (!code && store().mode === 'live') store().ai({ mode: 'left' }).then(left, () => {});
    if (code) ask(code.output && /Error|Traceback/.test(code.output) ? 'Why does my code give this error? Give me a hint to fix it.' : 'Can you check my code and give me a hint to improve it?', code);
    else panel.querySelector('textarea').focus();
  },
  close() { if (panel) panel.hidden = true; this.showFab(state.subjectId); },
  // show the floating button on subject and code pages
  showFab(subjectId) {
    if (!panel) build();
    const s = subjectId ? subj(subjectId) : null;
    const on = !!subjectId && canUse(s) && panel.hidden;
    this.fab.hidden = !on;
    if (on) { this.fab.style.setProperty('--c', s.color); if (subjectId !== state.subjectId) state = { subjectId, labId: null, msgs: restore(subjectId) }; }
  },
  hideAll() { if (panel) { panel.hidden = true; this.fab.hidden = true; } }
};

// The teaching code that most visits never need, loaded by name with its words: STEM.teach('questions', 'ai-course')
STEM.teach = async (...files) => { if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/teach-words.js').catch(() => {}); await STEM.loadScript('assets/js/space/store-teach.js'); STEM.teachStore(); for (const f of files) await STEM.loadScript(`assets/js/space/${f}.js`); STEM.teachStore(); };
STEM.pages.push({ name: 'ai-course', match: r => /^ai-course(-[\w-]+)?$/.test(r) ? { id: r.slice(10) } : null, roles: ['teacher', 'admin', 'educator', 'tutor'], async render(el, { id }) { if (!STEM.aiCourse) { el.innerHTML = ui.loading; await STEM.teach('questions', 'store-questions', 'store-course-drafts', 'question-edit', 'ai-course'); } STEM.teachStore(); await STEM.aiCourse(el, id); } });
STEM.pages.push({ name: 'ai', match: r => r === 'ai' ? {} : null, roles: ['student', 'teacher', 'admin', 'educator', 'tutor'], async render(el) { if (!STEM.aiPage) { el.innerHTML = ui.loading; await STEM.teach(); await STEM.loadScript('assets/js/pages/studio.js'); } await STEM.aiPage(el); } });
})();
