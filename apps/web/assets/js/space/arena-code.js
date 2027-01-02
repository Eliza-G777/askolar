/* The code arena: practice problems, the problems of a code round, and the final check of a judge. Loaded by name from arena.js.
   #competitions/code               every practice problem, by topic
   #competitions/code/<problem>     one problem: read, write, Run (the examples), Send (the hidden tests)
   #competition/<id>/code[/<p>]     the same desk inside a round: the clock runs, no hints and no solutions of others
   #competition/<id>/final          for judges, after the end: every best program runs again in their browser, with more tests
   Programs run in arena-run.js. What is right is counted by the database (store-arena-code.js). Words: lang/arena-words.js. */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, ico = STEM.ico, safe = D.safe, me = () => STEM.state.user, store = () => STEM.arenaCodeStore();
const LEVEL = ['', 'Easy', 'Medium', 'Hard'], LANG = { python: 'Python', javascript: 'JavaScript' }, topicName = k => (STEM.ARENA_TOPICS.find(t => t[0] === k) || [k, k])[1];
const AI_RULE = STEM.AI_RULE;
const css = document.createElement('style');
css.textContent = `
.acd h1{margin:0;font-size:clamp(1.6rem,4vw,2.3rem);line-height:1.12;text-wrap:balance}.acd h2{font-size:1.15rem;margin:0 0 8px}.acd h3{font-size:var(--read);margin:0 0 6px}
.acback{display:inline-flex;align-items:center;gap:6px;min-height:32px;color:var(--mut);text-decoration:none;font-size:var(--text)}.acback:hover{color:var(--ink);text-decoration:underline;text-underline-offset:3px}.acback .ico{width:16px;height:16px;transform:scaleX(-1)}[dir=rtl] .acback .ico{transform:none}
.acmeta{display:flex;flex-wrap:wrap;gap:4px 16px;margin:8px 0 0;color:var(--mut);font-size:var(--text)}
.acdesk{display:grid;gap:26px 40px;margin-top:22px;grid-template-columns:minmax(0,1fr)}@media(min-width:1000px){.acdesk{grid-template-columns:minmax(0,5fr) minmax(0,6fr)}}
.acread{font-size:var(--read);line-height:1.6}.acread p{margin:0 0 14px;max-width:62ch}.acread section{margin-top:20px}
.acex{display:grid;grid-template-columns:1fr 1fr;border:1px solid var(--line);border-radius:12px;overflow:hidden;background:var(--panel)}.acex>div{min-width:0;padding:10px 14px}.acex>div+div{border-inline-start:1px solid var(--line2)}.acex small{display:block;color:var(--mut);margin-bottom:4px}
.acex p{grid-column:1/-1;margin:0;padding:10px 14px;border-top:1px solid var(--line2);font-size:var(--text);line-height:1.5}.acex+.acex{margin-top:12px}
.acd pre{margin:0;padding:0;background:none;border-radius:0;font:var(--text)/1.5 ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;white-space:pre-wrap;overflow-wrap:anywhere;color:var(--ink)}
.aclang{display:flex;gap:4px;margin-bottom:10px}.aclang button{min-height:44px;padding:0 16px;border:1px solid var(--line);border-radius:10px;background:var(--panel);color:var(--ink);font:inherit;font-weight:600;cursor:pointer}.aclang button[aria-pressed=true]{background:var(--brand);border-color:var(--brand);color:var(--onbrand,#fff)}
.acrow{display:flex;flex-wrap:wrap;align-items:center;gap:10px;margin:12px 0 0}.acrow .note{margin:0}.acout{margin-top:16px}.acout:empty{display:none}
.acres{list-style:none;margin:0;padding:0;border:1px solid var(--line);border-radius:12px;background:var(--panel);overflow:hidden}.acres>li{padding:12px 14px}.acres>li+li{border-top:1px solid var(--line2)}
.acst{display:flex;align-items:center;gap:8px;font-weight:600}.acst .ico{width:18px;height:18px;flex:none}.acst small{font-weight:400;color:var(--mut);margin-inline-start:auto}.ok>.acst .ico{color:var(--ok)}.bad>.acst .ico{color:light-dark(#b42318,#fda29b)}
.accmp{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,150px),1fr));gap:10px 16px;margin-top:10px}.accmp small{display:block;color:var(--mut)}.accmp>div{min-width:0}.accmp pre{max-height:180px;overflow:auto}.acerr{margin:10px 0 0;color:light-dark(#b42318,#fda29b)!important}
.acsay{border:1px solid var(--line);border-radius:12px;background:var(--panel);padding:16px}.acsay h3{font-size:1.15rem;margin:0 0 4px}.acsay p{margin:0 0 12px;max-width:60ch}.acsay p:last-child{margin-bottom:0}.acsay .acrow{margin-top:4px}
.acbar{height:8px;border-radius:8px;background:var(--line2);overflow:hidden;margin:8px 0 12px}.acbar i{display:block;height:100%;width:calc(var(--p)*100%);background:var(--brand)}.acbar.ok i{background:var(--ok)}
.achints{margin:22px 0 0;padding-top:18px;border-top:1px solid var(--line2)}.achints ol{margin:0 0 12px;padding-inline-start:22px;display:grid;gap:8px;line-height:1.55}.acai{border-inline-start:3px solid var(--brand);padding-inline-start:12px;margin:0 0 12px}
.acsol{margin-top:22px;padding-top:18px;border-top:1px solid var(--line2)}.acsol details{border-top:1px solid var(--line2)}.acsol details:first-of-type{border-top:0}.acsol summary{display:flex;align-items:center;gap:10px;min-height:48px;cursor:pointer}.acsol summary small{color:var(--mut);margin-inline-start:auto}.acsol details pre{padding:12px 14px;border-radius:10px;background:var(--surface,var(--soft));margin-bottom:10px;overflow:auto;white-space:pre}
.acd details.acown summary{min-height:44px;display:flex;align-items:center;cursor:pointer;color:var(--link,var(--brand));font-weight:600}.acown textarea,.acsay textarea{width:100%;font:16px/1.5 ui-monospace,Menlo,Consolas,monospace;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);padding:10px 12px}.acsay textarea{font-family:inherit}
.aclist{list-style:none;margin:0;padding:0;border:1px solid var(--line);border-radius:14px;background:var(--panel);overflow:hidden}.aclist li+li{border-top:1px solid var(--line2)}.aclist a{display:flex;align-items:center;gap:14px;min-height:56px;padding:10px 16px;color:var(--ink);text-decoration:none}.aclist a:hover{background:var(--soft)}.aclist a>span:nth-child(2){flex:1;min-width:0}.aclist b{display:block}.aclist small{color:var(--mut)}
.acmark{width:24px;height:24px;border-radius:50%;border:2px solid var(--field);flex:none;display:grid;place-items:center}.acmark .ico{width:14px;height:14px}.acmark.ok{background:var(--ok);border-color:var(--ok);color:var(--panel)}.acmark.half{border-color:var(--brand);background:linear-gradient(90deg,var(--brand) 50%,transparent 50%)}
.actop{margin:30px 0 10px;display:flex;align-items:baseline;gap:12px}.actop h2{margin:0}.actop small{color:var(--mut)}.aclv{flex:none;min-width:64px;text-align:end}
.acclock{font-variant-numeric:tabular-nums;font-weight:600;color:var(--ink)}.acsteps{display:flex;flex-wrap:wrap;gap:6px;margin:16px 0 0;padding:0;list-style:none}.acsteps a{display:inline-flex;align-items:center;gap:8px;min-height:44px;padding:0 14px;border:1px solid var(--line);border-radius:10px;background:var(--panel);color:var(--ink);text-decoration:none}.acsteps a[aria-current]{border-color:var(--brand);box-shadow:inset 0 0 0 1px var(--brand)}.acsteps .ico{width:16px;height:16px;color:var(--ok)}
.acfin table{width:100%;border-collapse:collapse;font-size:var(--text)}.acfin th,.acfin td{text-align:start;padding:10px 12px;border-top:1px solid var(--line2);vertical-align:top}.acfin th{color:var(--mut);font-weight:600}.acfin pre{margin:0;padding:0;background:none;color:var(--ink);font-size:var(--small)}.acfin td pre{max-height:320px;overflow:auto;white-space:pre}.acfin .tablewrap{border:1px solid var(--line);border-radius:12px;background:var(--panel);overflow:auto;margin-top:18px}`;
document.head.appendChild(css);

/* ---------- Small pieces ---------- */
const kept = id => { const K = STEM.kept('arena:' + id); return K; };
// a visitor's work goes with them into their account, when that account has nothing for this problem yet
const draft = id => { const mine = kept(id).get(); if (mine || !me()) return mine || {}; try { const k = 'askolarKept:guest:arena:' + id, g = JSON.parse(localStorage.getItem(k) || 'null'); if (g && Date.now() - (g.at || 0) < 864e5) { kept(id).set(g); localStorage.removeItem(k); return g; } } catch (e) {} return {}; };
const clean = s => STEM.arenaTidy(s);
const problemText = p => { const b = p.body || p; return { story: b.story || '', input: b.input || '', output: b.output || '', ex: b.ex || [], hints: b.hints || [], read: b.read || [] }; };
const starter = (p, lang) => { const read = problemText(p).read; return read.length ? STEM.arenaStarter({ read }, lang) : lang === 'python' ? '# Read with input()\n# Write with print()\n' : '// Read with prompt()\n// Write with console.log()\n'; };
const english = () => STEM.i18n.lang === 'en' ? '' : '<p class="note">The problem itself is written in English.</p>';
const mins = s => s < 60 ? 'less than a minute' : Math.round(s / 60) === 1 ? '1 minute' : `${Math.round(s / 60)} minutes`;
const factsLine = f => [f.seconds != null ? mins(f.seconds) : '', f.runs === 1 ? '1 run' : `${+f.runs || 0} runs`, +f.pasted ? `${+f.pasted} characters pasted` : 'nothing pasted', +f.hints ? (+f.hints === 1 ? '1 hint' : `${+f.hints} hints`) : ''].filter(Boolean).map(x => `<span>${x}</span>`).join(' · ');
const tr = () => { if (STEM.i18n.lang !== 'en') STEM.i18n.refresh(); };
const left = ms => { const s = Math.max(0, Math.round(ms / 1000)), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60; return h ? `${h}:${String(m).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}` : `${m}:${String(s % 60).padStart(2, '0')}`; };

/* ---------- The problem of the day: the same for everybody, easier at the start of the week ---------- */
const today = (d = new Date()) => { const day = Math.floor((d.getTime() - d.getTimezoneOffset() * 6e4) / 864e5), wd = (day + 3) % 7, lv = wd < 3 ? 1 : wd < 6 ? 2 : 3, L = STEM.ARENA_PROBLEMS.filter(p => p.level === lv), week = Math.floor((day + 3) / 7); return L[(week * (lv === 3 ? 1 : 3) + (lv === 1 ? wd : lv === 2 ? wd - 3 : 0)) % L.length]; };
const ended = o => o && o.solved ? 'ok' : o && o.tries ? 'half' : '';
const mark = o => { const k = ended(o); return `<span class="acmark ${k}">${k === 'ok' ? ico('check') : ''}<span class="vh">${k === 'ok' ? 'Solved' : k ? 'Tried' : 'Not tried yet'}</span></span>`; };

/* ---------- The list ---------- */
let filter = { level: '', show: '' };
const list = async el => {
  const mine = me() ? await safe(() => store().myArena(), {}) : {}, all = STEM.ARENA_PROBLEMS, done = all.filter(p => (mine[p.id] || {}).solved).length, t = today();
  el.innerHTML = `<div class="band"><div class="wrap acd"><a class="acback" href="#competitions">${ico('arrow')} Compete</a><h1>Code problems</h1>
    <p class="acmeta"><span>${all.length} problems in Python or JavaScript</span>${me() ? `<span>${done} solved</span>` : '<span>Try any of them without an account</span>'}</p>${me() && done ? `<div class="acbar" style="--p:${(done / all.length).toFixed(3)};max-width:420px"><i></i></div>` : ''}
    <div class="fbar" style="margin-top:20px">${STEM.fcell('Level', 'data-l', [['', 'All levels'], ['1', 'Easy'], ['2', 'Medium'], ['3', 'Hard']], filter.level)}${me() ? STEM.fcell('Show', 'data-s', [['', 'All problems'], ['open', 'Not solved yet'], ['done', 'Solved']], filter.show) : ''}</div><div class="acall"></div></div></div>`;
  const draw = () => { const L = all.filter(p => (!filter.level || p.level === +filter.level) && (!filter.show || !me() || !!(mine[p.id] || {}).solved === (filter.show === 'done')));
    el.querySelector('.acall').innerHTML = STEM.ARENA_TOPICS.map(([k, n]) => { const l = L.filter(p => p.topic === k).sort((a, b) => a.level - b.level); return l.length ? `<div class="actop"><h2>${n}</h2>${me() ? `<small>${l.filter(p => (mine[p.id] || {}).solved).length} of ${l.length} solved</small>` : ''}</div><ul class="aclist">${l.map(p => row(p, mine[p.id], p === t)).join('')}</ul>` : ''; }).join('') || '<p class="empty">No problem fits this choice.</p>'; tr(); };
  const bind = (q, k) => { const s = el.querySelector(q); if (s) s.onchange = () => { filter[k] = s.value; draw(); }; }; bind('[data-l]', 'level'); bind('[data-s]', 'show'); draw();
};
const row = (p, o, now) => `<li><a href="#competitions/code/${E(p.id)}">${mark(o)}<span><b data-noi18n>${E(p.title)}</b>${now ? '<small>Today’s problem</small>' : ''}</span><small class="aclv">${LEVEL[p.level]}</small></a></li>`;

/* ---------- The desk: read on one side, write on the other ---------- */
// o: { p, round: { id, c, end } or null, before: my best so far, done(result) }
const desk = (host, o) => {
  const { p, round } = o, x = problemText(p), K = kept(p.id), d = draft(p.id); d.code = d.code || {}; d.facts = d.facts || { seconds: 0, runs: 0, pastes: 0, pasted: 0, typed: 0, hints: 0 };
  if (o.before && o.before.code && !d.code[o.before.lang]) { d.code[o.before.lang] = o.before.code; d.lang = d.lang || o.before.lang; }
  let lang = LANG[d.lang] ? d.lang : 'python', busy = false, lastRun = null, step = d.hint || 0, closed = false;
  const save = () => { d.lang = lang; d.at = Date.now(); d.hint = step; K.set(d); };
  host.innerHTML = `<div class="acdesk"><div class="acread">${english()}<div data-noi18n>${x.story.split('\n').map(s => `<p>${E(s)}</p>`).join('')}</div>
      <section><h2>What goes in</h2><p data-noi18n>${E(x.input)}</p></section><section><h2>What comes out</h2><p data-noi18n>${E(x.output)}</p></section>
      <section><h2>${x.ex.length === 1 ? 'Example' : 'Examples'}</h2>${x.ex.map(([i, out, why]) => `<div class="acex"><div><small>In</small><pre data-noi18n>${E(i)}</pre></div><div><small>Out</small><pre data-noi18n>${E(out)}</pre></div>${why ? `<p data-noi18n>${E(why)}</p>` : ''}</div>`).join('')}</section>
      ${round ? '' : '<section class="achints"></section>'}</div>
    <div class="acwrite"><div class="aclang" role="group" aria-label="Language">${Object.entries(LANG).map(([k, n]) => `<button type="button" data-k="${k}" aria-pressed="${k === lang}">${n}</button>`).join('')}</div>
      <div class="codebox"></div><div class="acrow"><button type="button" class="btn ghost acrun">Run</button><button type="button" class="btn y acsend">Send</button><button type="button" class="btn ghost acstop" hidden>Stop</button><button type="button" class="linkbtn acreset">Start again</button><span class="note acwait" role="status"></span></div>
      <details class="acown"><summary>Try your own input</summary><textarea rows="3" spellcheck="false" aria-label="Your own input">${E(d.own || '')}</textarea><div class="acrow"><button type="button" class="btn ghost sm acownrun">Run with this input</button></div></details>
      <div class="acout" aria-live="polite"></div><div class="acafter"></div></div></div>`;
  const $ = s => host.querySelector(s), wait = $('.acwait'), out = $('.acout');
  const ed = STEM.editor($('.codebox'), { value: d.code[lang] || starter(p, lang), lang, rows: 12, onRun: () => run(), onChange: v => { d.code[lang] = v; save(); } });
  ed.setLang(lang);
  // how the work is done: shown to the person and, in a round, to the judges. Information, never a verdict.
  ed.el.addEventListener('paste', e => { const t = ((e.clipboardData || {}).getData ? e.clipboardData.getData('text') : '') || ''; if (!t || Object.values(d.code).some(c => c.includes(t))) return; d.facts.pastes++; d.facts.pasted += t.length; });
  ed.el.addEventListener('beforeinput', e => { if (e.inputType === 'insertText') d.facts.typed++; });
  const clock = setInterval(() => { if (!host.isConnected) { clearInterval(clock); return; } if (!document.hidden && document.hasFocus()) { d.facts.seconds++; if (d.facts.seconds % 10 === 0 && (d.code[lang] || d.facts.runs)) save(); } }, 1000);
  const setBusy = (on, t = '') => { busy = on; [$('.acrun'), $('.acsend'), $('.acownrun')].forEach(b => { b.disabled = on || closed; }); host.querySelectorAll('.aclang button').forEach(b => { b.disabled = on; }); $('.acstop').hidden = !on; wait.textContent = t; tr(); };
  const status = s => { wait.textContent = s === 'load' ? (STEM.lowData.on() ? 'Getting Python ready. The first time it downloads about 10 MB.' : 'Getting Python ready…') : 'Running…'; tr(); };
  host.querySelectorAll('.aclang button').forEach(b => b.onclick = () => { if (b.dataset.k === lang) return; d.code[lang] = ed.get(); lang = b.dataset.k; host.querySelectorAll('.aclang button').forEach(y => y.setAttribute('aria-pressed', String(y === b))); ed.set(d.code[lang] || starter(p, lang)); ed.setLang(lang); out.innerHTML = ''; save(); });
  $('.acstop').onclick = () => STEM.arenaRun.stop();
  $('.acreset').onclick = async () => { if (await ui.confirm('Go back to the starting code? Your changes will be lost.', 'Start again')) { ed.set(starter(p, lang)); delete d.code[lang]; save(); out.innerHTML = ''; } };
  const go = async (inputs, onStep) => { try { return await STEM.arenaRun({ lang, code: ed.get(), inputs, onStatus: status, onStep }); } catch (e) { out.innerHTML = `<div class="acsay"><p class="acerr" style="margin:0">${E(ui.err(e))}</p></div>`; return null; } };
  const near = (a, b) => a !== b && a.replace(/\s+/g, '').toLowerCase() === b.replace(/\s+/g, '').toLowerCase();
  const one = (r, n, want) => { const got = clean(r.out), ok = want !== null && !r.error && !r.slow && got === clean(want), title = want === null ? 'Your input' : `Example ${n}`;
    return `<li class="${want === null ? '' : ok ? 'ok' : 'bad'}"><div class="acst">${want === null ? '' : ico(ok ? 'check' : 'x')}<span>${title}${want === null ? '' : ok ? ': right' : ': not yet'}</span><small>${r.slow ? '' : `${r.ms} ms`}</small></div>
      ${r.slow ? '<p class="acerr">It ran for more than 5 seconds and was stopped. Is there a loop that never ends, or a faster way?</p>' : ok ? '' : `<div class="accmp">${want === null ? '' : `<div><small>Expected</small><pre data-noi18n>${E(clean(want))}</pre></div>`}<div><small>Yours</small><pre data-noi18n>${E(got) || '—'}</pre></div></div>${!got && !r.error ? `<p class="note">It printed nothing. Write the answer with <span data-noi18n>${lang === 'python' ? 'print()' : 'console.log()'}</span>.</p>` : want !== null && near(got, clean(want)) ? '<p class="note">Only spaces, lines or capital letters are different.</p>' : ''}`}
      ${r.error ? `<pre class="acerr" data-noi18n>${E(r.error)}</pre>` : ''}</li>`; };
  const run = async () => { if (busy) return; d.facts.runs++; save(); setBusy(true, 'Running…'); const res = await go(x.ex.map(e => e[0])); setBusy(false); if (!host.isConnected) return; if (res === null) { if (!out.querySelector('.acsay')) out.innerHTML = ''; return; }
    const i = res.findIndex((r, k) => r.error || r.slow || clean(r.out) !== clean(x.ex[k][1])); lastRun = i < 0 ? null : { input: x.ex[i][0], expected: clean(x.ex[i][1]), got: res[i].error || (res[i].slow ? 'It ran for more than 5 seconds' : clean(res[i].out)) };
    out.innerHTML = `<ul class="acres">${res.map((r, k) => one(r, k + 1, x.ex[k][1])).join('')}</ul>${i < 0 ? '<p class="note">All examples are right. Send it: the hidden tests try other cases too.</p>' : ''}`; hints(); tr(); };
  const ownRun = async () => { if (busy) return; const t = $('.acown textarea'); d.own = t.value; d.facts.runs++; save(); setBusy(true, 'Running…'); const res = await go([t.value]); setBusy(false); if (res && host.isConnected) { out.innerHTML = `<ul class="acres">${one(res[0], 1, null)}</ul>`; tr(); } };
  const join = () => { out.innerHTML = `<div class="acsay"><h3>Keep this, and see if it is right</h3><p>Make a free account to send your program. What you wrote stays here, and you come straight back to it.</p><div class="acrow"><a class="btn y" href="#signup" data-from="challenges">Create an account</a><a class="btn ghost" href="#login">Log in</a></div></div>`;
    save(); out.querySelectorAll('a').forEach(a => a.addEventListener('click', () => { const r = STEM.at.hash.slice(1); STEM.enterAfter.set(p.id, r); try { sessionStorage.setItem('dscNext', r); } catch (e) {} })); tr(); out.querySelector('a').focus({ preventScroll: true }); };
  const send = async () => { if (busy) return; if (!me()) return join(); const code = ed.get(); if (!code.trim()) { ui.toast('Write your program first', 'bad'); return; }
    if (navigator.onLine === false) { out.innerHTML = '<div class="acsay"><p>You are offline. Your program is kept on this device: send it when you are back.</p></div>'; tr(); return; }
    setBusy(true, 'Running the tests…');
    try { const inputs = await store().arenaInputs(p.id), res = await STEM.arenaRun({ lang, code, inputs, onStatus: s => s === 'load' ? status(s) : 0, onStep: i => { wait.textContent = `Test ${i + 1} of ${inputs.length}`; tr(); } });
      if (!res) { setBusy(false); out.innerHTML = ''; return; } wait.textContent = 'Checking…'; const ai = host.querySelector('.acainote');
      const r = await store().arenaSend(p.id, { lang, code, outputs: inputs.map((_, i) => res[i] && !res[i].error && !res[i].slow ? String(res[i].out).slice(0, 2e5) : ''), facts: d.facts, ai_note: ai ? ai.value : '' });
      setBusy(false); if (!host.isConnected) return; const slow = res.some(y => y.slow), err = res.find(y => y.error);
      out.innerHTML = `<div class="acsay"><h3 tabindex="-1">${r.accepted ? 'Solved. Every test passed.' : `${r.passed} of ${r.total} tests passed`}</h3><div class="acbar${r.accepted ? ' ok' : ''}" style="--p:${(r.passed / (r.total || 1)).toFixed(3)}"><i></i></div>
        ${r.accepted ? '' : slow ? '<p>One of the tests ran for more than 5 seconds. The hidden tests can be large: look for a faster way.</p>' : err ? `<p>In one of the tests the program stopped with this error:</p><pre class="acerr" data-noi18n>${E(err.error)}</pre>` : '<p>The hidden tests try other cases than the examples: very small ones, equal ones, large ones. Try some with your own input.</p>'}
        ${round ? `<p class="note">Your score for now: ${+r.score}. Your best program counts. The judges run it once more after the end.</p>` : ''}<p class="note">How you worked: ${factsLine(d.facts)}.${round ? ' The judges see the same.' : ''}</p></div>`;
      if (r.accepted && r.first && !round) ui.toast('Solved!'); tr(); out.querySelector('h3').focus({ preventScroll: true }); if (o.done) o.done(r); if (r.accepted && !round) after(r.id); }
    catch (e) { setBusy(false); out.innerHTML = `<div class="acsay"><p class="acerr" style="margin:0 0 6px">${E(ui.err(e))}</p><p class="note">Your program is kept on this device.</p></div>`; tr(); } };
  $('.acrun').onclick = run; $('.acsend').onclick = send; $('.acownrun').onclick = ownRun;

  /* hints, one step at a time; then the AI may look at the program itself (practice only, and only when somebody is logged in) */
  const ai = []; let aiStep = 0, aiOff = '';
  const hints = () => { const box = $('.achints'); if (!box || !x.hints.length) return; const all = step >= x.hints.length;
    box.innerHTML = `<h2>Hints</h2>${step ? `<ol data-noi18n>${x.hints.slice(0, step).map(h => `<li>${E(h)}</li>`).join('')}</ol>` : ''}${ai.map(h => `<p class="acai" data-noi18n>${E(h)}</p>`).join('')}${aiOff ? `<p class="note">${E(aiOff)}</p>` : ''}
      ${!all ? `<button type="button" class="btn ghost sm achint">${step ? 'The next hint' : 'Show a hint'}</button>` : lastRun && me() && store().mode === 'live' && aiStep < 3 && !aiOff ? '<button type="button" class="btn ghost sm acask">Ask the AI about my program</button><p class="note">It points at the problem. It does not write the program for you.</p>' : ''}`;
    const h = box.querySelector('.achint'); if (h) h.onclick = () => { step++; d.facts.hints++; save(); hints(); const l = box.querySelector('ol li:last-child'); if (l) { l.tabIndex = -1; l.focus({ preventScroll: true }); } };
    const a = box.querySelector('.acask'); if (a) a.onclick = async () => { a.disabled = true; a.textContent = 'Reading your program…'; tr(); try { const r = await STEM.store.ai({ mode: 'code-hint', title: p.title, story: [x.story, x.input, x.output].join('\n'), lang, code: ed.get(), example: lastRun, step: ++aiStep, lang_ui: STEM.i18n.lang }); ai.push(r.hint); d.facts.hints++; save(); } catch (e) { aiStep--; aiOff = ui.err(e); } hints(); };
    tr(); };
  hints();

  /* after it is solved: show mine, read others, go on */
  const after = async sid => { const box = $('.acafter'), [sol, mine] = await Promise.all([safe(() => store().arenaSolutions(p.id), []), safe(() => store().arenaMine(p.id), [])]); if (!box || !box.isConnected) return; const best = mine.find(m => m.shared) || mine.find(m => m.id === sid) || mine.find(m => m.accepted), nx = o.next && o.next();
    box.innerHTML = `<section class="acsol">${nx ? `<div class="acrow" style="margin:0 0 20px"><a class="btn y" href="#competitions/code/${E(nx.id)}">Next problem</a><span data-noi18n>${E(nx.title)}</span></div>` : ''}<h2>How others solved it</h2>
      ${best ? `<label class="chk"><input type="checkbox" class="acshare"${best.shared ? ' checked' : ''}> Show my program to people who solved it too</label>` : ''}
      ${sol.filter(s => !s.mine).length ? sol.filter(s => !s.mine).map(s => `<details><summary><b data-noi18n>${E(s.name)}</b><span>${LANG[s.lang] || ''}</span><small>${s.thanks === 1 ? '1 person found it helpful' : s.thanks ? `${s.thanks} people found it helpful` : ''}</small></summary><pre data-noi18n>${E(s.code)}</pre><p><button type="button" class="btn ghost sm acthank" data-id="${E(s.id)}" aria-pressed="${!!s.thanked}">${s.thanked ? 'Marked as helpful' : 'This helped me'}</button> <button type="button" class="btn ghost sm acrep" data-id="${E(s.id)}">Report</button></p></details>`).join('') : '<p class="note">Nobody has shown a program for this one yet.</p>'}</section>`;
    const sh = box.querySelector('.acshare'); if (sh) sh.onchange = async () => { try { await store().arenaShare(best.id, sh.checked); ui.toast(sh.checked ? 'Others who solved it can read it now' : 'Only you can see it now'); } catch (e) { sh.checked = !sh.checked; ui.toast(ui.err(e), 'bad'); } };
    box.querySelectorAll('.acrep').forEach(b => b.onclick = () => { const p2 = b.parentNode; p2.innerHTML = '<label style="display:grid;gap:6px">What is wrong with it?<input class="acrwhy" maxlength="300" style="font:inherit;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);padding:9px 11px;min-height:44px"></label><span class="acrow"><button type="button" class="btn y sm acrsend">Send the report</button></span><span class="note acrmsg" aria-live="polite"></span>'; p2.querySelector('.acrsend').onclick = async () => { try { await store().reportSolution(b.dataset.id, p2.querySelector('.acrwhy').value); p2.innerHTML = '<span class="note">Thank you. The organizers will look at it.</span>'; } catch (e) { p2.querySelector('.acrmsg').textContent = ui.err(e); } }; p2.querySelector('input').focus(); });
    box.querySelectorAll('.acthank').forEach(b => b.onclick = async () => { const on = b.getAttribute('aria-pressed') !== 'true'; b.disabled = true; try { await store().arenaThank(b.dataset.id, on); b.setAttribute('aria-pressed', String(on)); b.textContent = on ? 'Marked as helpful' : 'This helped me'; } catch (e) { ui.toast(ui.err(e), 'bad'); } b.disabled = false; tr(); });
    tr(); };
  if (o.solved) after();
  STEM.onLeave.push(() => { if (d.code[lang] || d.facts.runs) save(); });
  return { close(t) { closed = true; STEM.arenaRun.stop(); setBusy(false, t); } };
};

/* ---------- One practice problem ---------- */
const problem = async (el, pid) => {
  const p = STEM.ARENA_PROBLEMS.find(x => x.id === pid);
  if (!p) { el.innerHTML = ui.band('This problem does not exist', 'It may have been moved.') + '<div class="band"><div class="wrap"><a class="btn" href="#competitions/code">All problems</a></div></div>'; return; }
  const mine = me() ? await safe(() => store().myArena(), {}) : {}, o = mine[pid] || {}, path = STEM.ARENA_TOPICS.flatMap(([k]) => STEM.ARENA_PROBLEMS.filter(x => x.topic === k).sort((a, b) => a.level - b.level)), at = path.indexOf(p);
  el.innerHTML = `<div class="band"><div class="wrap acd"><a class="acback" href="#competitions/code">${ico('arrow')} Code problems</a><h1 data-noi18n>${E(p.title)}</h1><p class="acmeta"><span>${LEVEL[p.level]}</span><span>${topicName(p.topic)}</span>${p === today() ? '<span>Today’s problem</span>' : ''}<span class="acmine">${o.solved ? 'Solved' : o.tries ? `${o.passed} of ${o.total} tests passed so far` : ''}</span></p><div class="achost"></div></div></div>`;
  desk(el.querySelector('.achost'), { p, solved: o.solved, next: () => [...path.slice(at + 1), ...path.slice(0, at)].find(x => !(mine[x.id] || {}).solved), done: r => { const m = el.querySelector('.acmine'); m.textContent = r.accepted || o.solved ? 'Solved' : `${Math.max(r.passed, o.passed || 0)} of ${r.total} tests passed so far`; } });
};

/* ---------- The problems of a round ---------- */
const round = async (el, id, pid) => {
  const back = `<a class="btn" href="#competition/${E(id)}">Back to the competition</a>`, s = store(), no = (t, x) => { el.innerHTML = ui.band(E(t), E(x)) + `<div class="band"><div class="wrap">${back}</div></div>`; };
  const c = await safe(() => s.getCompetition(id), null), entry = c && await safe(() => s.myCompetitionEntry(id), null); if (!c || c.kind !== 'code') return no('Not found', 'This round has no code problems.');
  const over = STEM.competitionPhase(c) === 'past', view = over || c.organizer; if (!view && !entry) return no(c.title, 'Join the competition first.');
  let started = entry && (entry._started || (entry.answers || {})._started || entry.started_at);
  try { if (!view) started = await s.startCompetition(id); } catch (e) { return no(c.title, ui.err(e)); }
  let L; try { L = await s.arenaRound(id); } catch (e) { return no(c.title, ui.err(e)); } if (!L.length) return no(c.title, over ? 'This round is over.' : 'The problems are not ready yet.');
  const extra = await safe(() => s.competitionExtra(id), null) || {}, rule = AI_RULE[extra.ai_rule], p = L.find(x => x.id === pid) || L.find(x => !(x.passed && x.passed === x.total)) || L[0];
  const end = Math.min(new Date(c.ends_at).getTime(), c.minutes && started && !view ? new Date(started).getTime() + c.minutes * 6e4 : Infinity), sum = () => L.reduce((n, x) => n + Math.round(10 * x.points * (x.passed || 0) / (x.total || 1)) / 10, 0), max = L.reduce((n, x) => n + x.points, 0);
  el.innerHTML = `<div class="band"><div class="wrap acd"><a class="acback" href="#competition/${E(id)}">${ico('arrow')} <span>${E(c.title)}</span></a><h1 data-noi18n>${E(p.title)}</h1><p class="acmeta"><span>${p.points} points</span><span class="acsum"></span>${view ? '<span>This round is not open for answers</span>' : '<span>Time left <span class="acclock"></span></span>'}</p>
    <ol class="acsteps" aria-label="Problems">${L.map((x, i) => `<li><a href="#competition/${E(id)}/code/${E(x.id)}" data-p="${E(x.id)}"${x === p ? ' aria-current="page"' : ''}>${i + 1}<span class="vh" data-noi18n>${E(x.title)}</span></a></li>`).join('')}</ol>
    ${rule ? `<p class="note" style="margin:14px 0 0"><b>${rule[0]}.</b> ${rule[1]}</p>` : ''}<div class="achost"></div></div></div>`;
  const marks = () => { el.querySelector('.acsum').textContent = `${Math.round(sum() * 10) / 10} of ${max} so far`; L.forEach(x => { const a = el.querySelector(`.acsteps [data-p="${CSS.escape(x.id)}"]`), ok = x.passed && x.passed === x.total; if (ok && !a.querySelector('.ico')) a.insertAdjacentHTML('beforeend', ico('check')); }); tr(); }; marks();
  const k = desk(el.querySelector('.achost'), { p, round: { id, c, end }, before: p.last, done: r => { p.passed = Math.max(p.passed || 0, r.passed); p.total = r.total; marks(); } });
  if (view) { k.close('This round is not open for answers.'); return; }
  if (['say', 'tool'].includes(extra.ai_rule)) el.querySelector('.acwrite .acrow').insertAdjacentHTML('beforebegin', `<label style="display:block;margin-top:12px">Did you use AI? Say for what.<textarea class="acainote" rows="2" maxlength="600" style="width:100%;margin-top:6px;font:inherit;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);padding:10px 12px"></textarea></label>`);
  const note = el.querySelector('.acainote'); if (note) { const N = STEM.kept('arena-ai:' + p.id); note.value = N.get() || ''; note.oninput = () => N.set(note.value); }
  const tick = () => { const b = el.querySelector('.acclock'); if (!b || !b.isConnected) { clearInterval(h); return; } const ms = end - STEM.arenaTools.now(); b.textContent = ms > 1728e5 ? `${Math.round(ms / 864e5)} days` : left(ms); if (ms <= 0) { clearInterval(h); k.close('The time is up. Your best programs are in.'); } }, h = setInterval(tick, 1000); tick(); STEM.onLeave.push(() => clearInterval(h));
};

/* ---------- The final check ---------- */
const final = async (el, id) => {
  const s = store(), c = await safe(() => s.competitionPublic(id), null) || await safe(() => s.getCompetition(id), null); let Q, why = ''; try { Q = await s.arenaFinalQueue(id); } catch (e) { why = ui.err(e); }
  if (!Q) { el.innerHTML = ui.band('Final check', E(why)) + `<div class="band"><div class="wrap"><a class="btn" href="#competition/${E(id)}">Back to the competition</a></div></div>`; return; }
  const open = () => Q.filter(x => x.final_passed == null);
  el.innerHTML = `<div class="band"><div class="wrap acd acfin"><a class="acback" href="#competition/${E(id)}">${ico('arrow')} <span>${E((c || {}).title || 'The competition')}</span></a><h1>Final check</h1>
    <p style="max-width:65ch">Every person’s best program runs again here, in this browser, with more tests than before. Only this result counts. The programs run in a closed place that cannot reach your account. Keep this page open until it is done.</p>
    <div class="acrow"><button type="button" class="btn y acgo"></button><button type="button" class="btn ghost acstop" hidden>Stop</button><span class="note acwait" role="status"></span></div><div class="acbar" hidden><i></i></div>
    ${Q.length ? `<div class="tablewrap"><table><thead><tr><th>Entry</th><th>Problem</th><th>When sent</th><th>Final</th><th>How it was made</th></tr></thead><tbody>${Q.map((x, i) => `<tr data-i="${i}"><td>${E(x.ref)}</td><td><span data-noi18n>${E(x.title)}</span><details><summary>${LANG[x.lang]}</summary><pre data-noi18n>${E(x.code)}</pre></details></td><td>${x.passed} / ${x.total}</td><td class="acf"></td><td>${factsLine(x.facts || {})}${x.ai_note ? `<br><span>About AI: </span><span data-noi18n>${E(x.ai_note)}</span>` : ''}</td></tr>`).join('')}</tbody></table></div>` : '<p class="empty">Nobody sent a program in this round.</p>'}</div></div>`;
  const $ = q => el.querySelector(q), go = $('.acgo'), wait = $('.acwait'), bar = $('.acbar'); let stop = false;
  const draw = () => { const n = open().length; go.textContent = !Q.length ? 'Nothing to check' : n === Q.length ? `Check ${n === 1 ? '1 program' : n + ' programs'}` : n ? `Go on: ${n} left` : 'Check all again'; go.disabled = !Q.length; Q.forEach((x, i) => { $(`tr[data-i="${i}"] .acf`).innerHTML = x.final_passed == null ? '<span class="muted">Not yet</span>' : `<b>${x.final_passed} / ${x.final_total}</b>`; }); tr(); }; draw();
  $('.acstop').onclick = () => { stop = true; STEM.arenaRun.stop(); };
  go.onclick = async () => { const todo = open().length ? open() : [...Q], tests = {}; stop = false; go.hidden = true; $('.acstop').hidden = false; bar.hidden = false; let n = 0, failed = '';
    for (const x of todo) { if (stop || !el.isConnected) break; wait.textContent = `Program ${n + 1} of ${todo.length}`; tr(); bar.style.setProperty('--p', (n / todo.length).toFixed(3));
      try { const inputs = tests[x.problem] = tests[x.problem] || await s.arenaFinalInputs(x.problem), r = await STEM.arenaRun({ lang: x.lang, code: x.code, inputs, limit: 8000, closed: true }); if (!r) break; const f = await s.arenaFinalSave(x.submission, inputs.map((_, i) => r[i] && !r[i].error && !r[i].slow ? String(r[i].out).slice(0, 2e5) : '')); x.final_passed = f.passed; x.final_total = f.total; n++; draw(); }
      catch (e) { failed = ui.err(e); break; } }
    bar.hidden = true; $('.acstop').hidden = true; go.hidden = false; draw(); wait.textContent = failed || (open().length ? 'Stopped. You can go on later.' : 'Done. The final scores are saved, and the results can be published.'); tr(); };
  STEM.onLeave.push(() => { stop = true; });
};
STEM.arenaCode = { list, problem, round, final, today, mark, row, LEVEL, topicName };
})();
