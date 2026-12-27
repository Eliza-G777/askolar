/* Coding: Python exercise cards inside lab pages (kind "code") and the code playground (#code, #code/<language>). */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const draftKey = id => `dscCode_${(STEM.state.user || {}).id || 'guest'}_${id}`;
const load = (k, d) => { try { const v = localStorage.getItem(k); return v == null ? d : v; } catch (e) { return d; } };
const save = (k, v) => { try { localStorage.setItem(k, v); } catch (e) {} };

const panelHTML = (withChecks) => `
  <div class="codebox"></div>
  <div class="row coderow"><button class="btn y run">▶ Run</button>${withChecks ? '<button class="btn chk">Check my answer</button>' : ''}<button class="btn ghost stop" hidden>Stop</button><button class="btn ghost rst">Reset code</button><button class="btn ghost ask">Ask the tutor</button><span class="note kbd">Ctrl + Enter runs your code</span></div>
  <details class="inbox"><summary>Program input <small class="muted">(for input(), one answer per line)</small></summary><textarea class="pin" aria-label="Program input" rows="3" spellcheck="false"></textarea></details>
  <pre class="console" aria-live="polite" data-status=""></pre><div class="plots"></div>${withChecks ? '<ul class="checks"></ul>' : ''}`;

/* Wire a code panel. opts: { id, starter, tests, lab, subjectId, onPass } */
function wire(box, opts) {
  const out = STEM.codeOutput(box);
  const ed = STEM.editor(box.querySelector('.codebox'), { value: load(draftKey(opts.id), opts.starter), onRun: () => go(false), onChange: v => save(draftKey(opts.id), v) });
  const btn = sel => box.querySelector(sel);
  const busy = on => { btn('.run').disabled = on; if (btn('.chk')) btn('.chk').disabled = on; btn('.stop').hidden = !on; };
  async function go(check) {
    if (STEM.python.busy) { ui.toast('Another program is still running. Press Stop first.'); return; }
    out.clear(); busy(true); out.status('Starting…');
    const tests = check ? String(opts.tests || '').split('\n') : [];
    const r = await STEM.python.run({ code: ed.get(), tests, input: btn('.pin').value, onOut: t => out.out(t), onErr: t => out.out(t, 'err'), onStatus: t => out.status(t) });
    busy(false); out.status('');
    if (r.error) out.out(r.error, 'err');
    out.images(r.images);
    if (!r.error && !out.text().trim() && !(r.images || []).length) out.out('(Your program ran but printed nothing. Use print() to show results.)', 'muted');
    if (check) {
      if (r.error) { out.checks([['', false, 'Fix the error above first, then check again.']]); return; }
      out.checks(r.results);
      const pass = r.results.length > 0 && r.results.every(x => x[1]);
      if (pass) { ui.toast('All checks passed. Excellent work!'); opts.onPass && opts.onPass(); }
      else ui.toast(`${r.results.filter(x => x[1]).length} of ${r.results.length} checks passed. Keep going!`);
    }
  }
  btn('.run').onclick = () => go(false);
  if (btn('.chk')) btn('.chk').onclick = () => go(true);
  btn('.stop').onclick = () => STEM.python.stop('Stopped by you.');
  btn('.rst').onclick = async () => { if (await ui.confirm('Go back to the starting code? Your changes will be lost.', 'Reset')) { ed.set(opts.starter); save(draftKey(opts.id), opts.starter); out.clear(); } };
  btn('.ask').onclick = () => STEM.tutor.open({ subjectId: opts.subjectId, labId: opts.lab && opts.lab.id, code: { code: ed.get(), output: out.text() } });
  return { editor: ed, run: go };
}

/* ---------- Coding exercise inside a lab page ---------- */
STEM.codeLabHTML = l => `${l.instructions ? `<div class="out task"><b>Your task</b>${ui.richText(l.instructions)}</div>` : ''}<div class="codepanel">${panelHTML(!!String(l.tests || '').trim())}</div>`;
STEM.mountCodeLab = (article, l) => wire(article.querySelector('.codepanel'), {
  id: l.id, starter: l.starter_code || '', tests: l.tests, lab: l, subjectId: l.subject_id,
  onPass: async () => {
    if (!STEM.state.user) { ui.toast('Log in to save this as completed.'); return; }
    try { await store().completeCodeLab(l.id); const b = article.querySelector('.pbadge'); if (b) b.innerHTML = '<span class="badge ok">✓ Completed</span>'; }
    catch (e) { ui.toast(ui.err(e), 'bad'); }
  }
});

/* ---------- Playground: Python, JavaScript, web pages and SQL ---------- */
const BADGE = { python: 'Py', javascript: 'JS', web: '</>', sql: 'SQL' };
const pgKey = id => id === 'python' ? 'playground' : 'playground-' + id;
let pgStop = null;
STEM.onLeave.push(() => { if (pgStop) { pgStop(); pgStop = null; } });
const savedKey = id => id === 'python' ? 'playground-saved' : 'playground-saved-' + id;
STEM.pages.push({
  name: 'code', match: r => { if (r === 'code') return { lang: load('dscCodeLang', 'python') }; const m = /^code\/([a-z]+)$/.exec(r); return m && STEM.langs[m[1]] ? { lang: m[1] } : null; },
  title: () => 'Code playground',
  render(el, { lang: id }) {
    const L = STEM.langs[id] || STEM.langs.python; id = L.id; save('dscCodeLang', id);
    const subj = STEM.state.subjects.find(s => s.id === 'coding');
    el.innerHTML = ui.band('Code playground', 'Write and run real code in your browser: Python, JavaScript, web pages and SQL. Pick a language, try an example, change it and see what happens.', subj ? subj.color : '#0e8a8a') + `<div class="band"><div class="wrap">
      <nav class="langtabs" aria-label="Language">${STEM.langList.map(k => { const x = STEM.langs[k]; return `<a href="#code/${k}" class="langtab${k === id ? ' on' : ''}" style="--lc:${x.color}" ${k === id ? 'aria-current="page"' : ''}><span class="lb">${E(BADGE[k])}</span><span><b>${E(x.name)}</b><small>${E(x.note)}</small></span></a>`; }).join('')}</nav>
      <div class="row between pgbar"><label class="inline">Example <select class="ex">${L.examples.map((x, i) => `<option value="${i}">${E(x[0])}</option>`).join('')}<option value="mine">My saved code</option></select></label>
        <div class="row"><button class="btn ghost sv">Save my code</button><button class="btn ghost dl">Download .${L.ext}</button>${subj && id === 'python' ? `<a class="btn ghost" href="#coding">Coding exercises</a>` : ''}</div></div>
      <div class="codepanel big lang-${id}">
        ${L.page ? `<div class="websplit"><div class="codebox"></div><div class="webpane"><div class="webbar"><b>Preview</b><label class="inline"><input type="checkbox" class="livep" checked> Update as I type</label></div><iframe class="webframe" title="Preview of your web page"></iframe></div></div>` : '<div class="codebox"></div>'}
        <div class="row coderow"><button class="btn y run">▶ Run</button><button class="btn ghost stop" hidden>Stop</button><button class="btn ghost rst">Reset code</button><button class="btn ghost ask">Ask the tutor</button><span class="note kbd">Ctrl + Enter runs your code</span></div>
        ${L.input ? `<details class="inbox"><summary>Program input <small class="muted">(for ${id === 'python' ? 'input()' : 'prompt()'}, one answer per line)</small></summary><textarea class="pin" aria-label="Program input" rows="3" spellcheck="false"></textarea></details>` : ''}
        <pre class="console" aria-live="polite" data-status=""></pre><div class="plots"></div>
      </div>
      <p class="note">${E(L.first)} Your code runs on your own device, so nothing is sent away.</p>
    </div></div>`;
    const box = el.querySelector('.codepanel'), out = STEM.codeOutput(box), b = sel => box.querySelector(sel), pin = b('.pin'), frame = b('.webframe');
    const starter = L.examples[0][1];
    const ed = STEM.editor(b('.codebox'), { value: load(draftKey(pgKey(id)), starter), lang: id, onRun: () => go(), onChange: v => { save(draftKey(pgKey(id)), v); if (L.page) livePreview(); } });
    if (pin && !load(draftKey(pgKey(id)), '')) pin.value = L.examples[0][2] || '';
    const busy = on => { b('.run').disabled = on; b('.stop').hidden = !on; };
    let t = null;
    const showPage = scripts => STEM.webPreview(frame, ed.get(), { scripts, onOut: x => out.out(x), onErr: x => out.out(x, 'err') });
    const livePreview = () => { if (!b('.livep').checked) return; clearTimeout(t); t = setTimeout(() => showPage(false), 500); };
    async function go() {
      if (L.page) { out.clear(); showPage(true); out.status('Running your page. Messages from console.log() appear here.'); return; }
      if (L.busy) { ui.toast('Another program is still running. Press Stop first.'); return; }
      out.clear(); busy(true); out.status('Starting…');
      const r = await L.run({ code: ed.get(), input: pin ? pin.value : '', onOut: x => out.out(x), onErr: x => out.out(x, 'err'), onStatus: x => out.status(x) });
      busy(false); out.status('');
      if (r.error) out.out(r.error, 'err');
      out.images(r.images);
      if ((r.tables || []).length) b('.plots').insertAdjacentHTML('beforeend', STEM.renderTables(r.tables));
      if (!r.error && !out.text().trim() && !(r.images || []).length && !(r.tables || []).length) out.out(id === 'javascript' ? '(Your program ran but showed nothing. Use console.log() to show results.)' : '(Your program ran but printed nothing. Use print() to show results.)', 'muted');
    }
    if (L.page) { showPage(false); out.status('Press Run to run the scripts on your page.'); }
    b('.run').onclick = () => go();
    b('.stop').onclick = () => L.stop && L.stop('Stopped by you.');
    b('.rst').onclick = async () => { if (await ui.confirm('Go back to the starting code? Your changes will be lost.', 'Reset')) { ed.set(starter); save(draftKey(pgKey(id)), starter); out.clear(); if (L.page) showPage(false); } };
    b('.ask').onclick = () => STEM.tutor.open({ subjectId: 'coding', code: { code: ed.get(), output: out.text(), language: L.name } });
    el.querySelector('.ex').onchange = e => {
      const v = e.target.value;
      if (v === 'mine') { const m = load(draftKey(savedKey(id)), ''); if (!m) { ui.toast('You have not saved any code yet'); return; } ed.set(m); }
      else { const x = L.examples[+v]; ed.set(x[1]); if (pin) { pin.value = x[2] || ''; if (x[2]) b('.inbox').open = true; } }
      save(draftKey(pgKey(id)), ed.get()); out.clear(); if (L.page) showPage(false);
    };
    el.querySelector('.sv').onclick = () => { save(draftKey(savedKey(id)), ed.get()); ui.toast('Saved on this device. Choose “My saved code” to open it again.'); };
    el.querySelector('.dl').onclick = () => ui.download((L.page ? 'my_page.' : 'my_program.') + L.ext, ed.get(), L.mime);
    pgStop = () => { if (L.busy && L.stop) L.stop('Stopped.'); };
    STEM.tutor.showFab('coding');
  }
});
})();
