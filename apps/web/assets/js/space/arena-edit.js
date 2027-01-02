/* For organizers, on the page "Prizes, judges" of a round: what the round says about AI, and the problems of a code round with their tests.
   The hidden tests go straight to the database, where only the organizers can read them. Loaded by name (arena-org.js). */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, ico = STEM.ico, safe = D.safe, store = () => STEM.arenaCodeStore();
const css = document.createElement('style');
css.textContent = `
.aeq{border-top:1px solid var(--line2);padding:4px 0}.aeq:first-child{border-top:0}.aeq>summary{display:flex;align-items:center;gap:10px;min-height:48px;cursor:pointer;font-weight:600}.aeq>summary small{margin-inline-start:auto;font-weight:400;color:var(--mut)}.aeq>div{display:grid;gap:14px;padding:6px 0 18px}
.aeq label{display:grid;gap:6px;font-size:var(--text)}.aeq textarea{width:100%;font:15px/1.5 ui-monospace,Menlo,Consolas,monospace;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);padding:8px 10px}.aeq textarea.words{font-family:inherit;font-size:16px}
.aet{display:grid;grid-template-columns:1fr 1fr 44px;gap:8px;align-items:start}.aet+.aet{margin-top:8px}.aet select{grid-column:1/-1;max-width:260px}.aebox{grid-column:1/-1;display:grid;gap:14px}.aeq h4{margin:6px 0 0;font-size:var(--read)}.aeq .note{margin:0}`;
document.head.appendChild(css);
const RULES = [['', 'Say nothing'], ['none', 'No AI'], ['say', 'AI is allowed, and they say what they used it for'], ['tool', 'AI is the tool: the round is about working with it']];
const slug = t => String(t || '').toLowerCase().normalize('NFD').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 24) || 'problem';

const reports = async (host, c) => {
  const s = store(), L = await safe(() => s.reportsToReview(c.id), []); if (!L.length) return;
  const box = document.createElement('div'); box.className = 'aebox'; host.append(box);
  const draw = () => { box.innerHTML = D.panel('Reported solutions', `<p class="note">People who solved a problem reported these shown programs. Read each one, then take it down or keep it.</p>${box.list.map(r => `<details class="aeq aerep" data-id="${E(r.id)}"><summary><span class="aename" data-noi18n>${E(r.problem)}</span><small>${E(r.reason)}</small></summary><pre data-noi18n style="white-space:pre-wrap;overflow:auto;margin:8px 0">${E(r.code)}</pre><div class="row"><button type="button" class="btn y sm aerdown">Take it down</button><button type="button" class="btn ghost sm aerkeep">Keep it</button></div></details>`).join('')}`, '', 'span2');
    box.querySelectorAll('.aerep').forEach(d => { const go = async down => { try { await s.decideReport(d.dataset.id, down); box.list = box.list.filter(x => x.id !== d.dataset.id); box.list.length ? draw() : box.remove(); ui.toast(down ? 'Taken down' : 'Kept'); } catch (e) { ui.toast(ui.err(e), 'bad'); } }; d.querySelector('.aerdown').onclick = () => go(true); d.querySelector('.aerkeep').onclick = () => go(false); }); };
  box.list = L; draw();
};

STEM.arenaEdit = async (host, c) => {
  const s = store(), extra = await safe(() => s.competitionExtra(c.id), null);
  const box = document.createElement('div'); box.className = 'aebox'; host.append(box);
  if (!extra) { box.innerHTML = D.panel('Rules about AI', '<p class="note">This opens when the database has been updated.</p>'); return; }
  box.innerHTML = D.panel('Rules about AI', `<label class="aiwrap">What does this round say?<select class="aerule">${RULES.map(([k, n]) => `<option value="${k}"${k === extra.ai_rule ? ' selected' : ''}>${n}</option>`).join('')}</select></label><p class="note">Everybody sees this before they enter.</p>`) + (c.kind === 'code' ? D.panel('Problems', '<div class="aeqs"></div><div class="row"><button type="button" class="btn y sm aeadd">Add a problem</button></div>', '', 'span2') : '');
  const sel = box.querySelector('.aerule'); let was = sel.value; sel.onchange = async () => { try { await s.saveAiRule(c.id, sel.value); was = sel.value; ui.toast('Saved'); } catch (e) { sel.value = was; ui.toast(ui.err(e), 'bad'); } };
  await STEM.loadScript('assets/js/space/arena-talks.js'); await STEM.arenaTalks.setting(box, c); await STEM.loadScript('assets/js/space/arena-prizes.js'); await STEM.arenaPrizes.organizer(box, c);
  if (c.kind === 'data') { await STEM.loadScript('assets/js/space/arena-data.js'); await STEM.arenaData.panel(host, c); return; }
  if (c.kind === 'quest') { await STEM.loadScript('assets/js/space/arena-quests.js'); await STEM.arenaQuests.panel(host, c); return; }
  if (c.kind === 'code') await reports(host, c);
  if (c.kind !== 'code') return;
  const L = await safe(() => s.arenaProblems(c.id), []), list = box.querySelector('.aeqs');
  const one = (p, open) => { const d = document.createElement('details'), b = p.body || {}; d.className = 'aeq'; d.open = !!open; let tests = (p.tests || []).map(t => ({ ...t })), ex = (b.ex || []).map(x => ({ input: x[0], output: x[1], why: x[2] || '' })); if (!ex.length) ex = [{ input: '', output: '' }]; if (!tests.length) tests = [{ kind: 'check', input: '', output: '' }];
    const pair = (t, i, k) => `<div class="aet" data-k="${k}" data-i="${i}"><textarea rows="3" class="in" spellcheck="false" aria-label="What goes in">${E(t.input)}</textarea><textarea rows="3" class="out" spellcheck="false" aria-label="What comes out">${E(t.output)}</textarea><button type="button" class="iconbtn aedel" aria-label="Remove">${ico('trash')}</button>${k === 'tests' ? `<select aria-label="When is it used?"><option value="check"${t.kind !== 'final' ? ' selected' : ''}>When somebody sends</option><option value="final"${t.kind === 'final' ? ' selected' : ''}>Only in the final check</option></select>` : ''}</div>`;
    const draw = v => { d.innerHTML = `<summary><span class="aename">${E(v.title || 'New problem')}</span><small>${+v.points || 100} points</small></summary><div>
      <div class="grid2"><label>Title<input class="ti" maxlength="120" value="${E(v.title || '')}"></label><label>Points<input class="po" type="number" min="1" max="1000" value="${+v.points || 100}"></label><label>Level<select class="le">${[1, 2, 3].map(n => `<option value="${n}"${+v.level === n ? ' selected' : ''}>${['Easy', 'Medium', 'Hard'][n - 1]}</option>`).join('')}</select></label></div>
      <label>The story<textarea class="words st" rows="4" maxlength="4000">${E(v.story || '')}</textarea></label><label>What goes in<textarea class="words wi" rows="2" maxlength="1500">${E(v.input || '')}</textarea></label><label>What comes out<textarea class="words wo" rows="2" maxlength="1500">${E(v.output || '')}</textarea></label>
      <h4>Examples</h4><p class="note">Everybody sees these. In on the left, out on the right.</p><div>${ex.map((t, i) => pair(t, i, 'ex')).join('')}</div><div><button type="button" class="btn ghost sm aeaddex">Add an example</button></div>
      <h4>Hidden tests</h4><p class="note">Nobody who takes part can see these. Use small, equal and large cases, and keep some for the final check.</p><div>${tests.map((t, i) => pair(t, i, 'tests')).join('')}</div><div><button type="button" class="btn ghost sm aeaddt">Add a test</button></div>
      <details class="aesol"><summary>Let my own program fill in the answers</summary><label>Your program in JavaScript or Python<textarea class="so" rows="6" spellcheck="false"></textarea></label><div class="row"><select class="sl" aria-label="Language"><option value="python">Python</option><option value="javascript">JavaScript</option></select><button type="button" class="btn ghost sm aefill">Fill in the answers</button></div><p class="note">It runs here and is not saved.</p></details>
      <div class="row"><button type="button" class="btn y sm aesave">Save the problem</button>${p.id ? '<button type="button" class="btn ghost sm aerm">Remove the problem</button>' : ''}</div><p class="formmsg" aria-live="polite"></p></div>`;
      const $ = q => d.querySelector(q), msg = $('.formmsg');
      const read = () => { ['ex', 'tests'].forEach(k => { const l = [...d.querySelectorAll(`.aet[data-k=${k}]`)].map((r, i) => ({ ...(k === 'ex' ? ex[i] : tests[i]), input: r.querySelector('.in').value, output: r.querySelector('.out').value, ...(k === 'tests' ? { kind: r.querySelector('select').value } : {}) })); if (k === 'ex') ex = l; else tests = l; }); return { title: $('.ti').value.trim(), points: $('.po').value, level: $('.le').value, story: $('.st').value.trim(), input: $('.wi').value.trim(), output: $('.wo').value.trim() }; };
      d.querySelectorAll('.aedel').forEach(x => x.onclick = () => { const v2 = read(), r = x.closest('.aet'); (r.dataset.k === 'ex' ? ex : tests).splice(+r.dataset.i, 1); draw(v2); });
      $('.aeaddex').onclick = () => { const v2 = read(); ex.push({ input: '', output: '' }); draw(v2); }; $('.aeaddt').onclick = () => { const v2 = read(); tests.push({ kind: tests.length > 3 ? 'final' : 'check', input: '', output: '' }); draw(v2); };
      $('.aefill').onclick = async () => { const v2 = read(), code = $('.so').value, lang = $('.sl').value, all = [...ex, ...tests]; if (!code.trim()) { msg.textContent = 'Write your program first'; return; } msg.textContent = 'Running…'; try { const r = await STEM.arenaRun({ lang, code, inputs: all.map(t => t.input) }), bad = r && r.find(x => x.error || x.slow); if (!r) { msg.textContent = ''; return; } if (bad) { msg.textContent = bad.slow ? 'It ran for more than 5 seconds' : bad.error; return; } all.forEach((t, i) => { t.output = STEM.arenaTidy(r[i].out); }); draw(v2); const so = d.querySelector('.aesol'); so.open = true; d.querySelector('.so').value = code; d.querySelector('.sl').value = lang; ui.toast('The answers are filled in'); } catch (e) { msg.textContent = ui.err(e); } };
      $('.aesave').onclick = async () => { const v2 = read(); msg.textContent = '';
        if (v2.title.length < 2 || !v2.story || !v2.input || !v2.output) { msg.textContent = 'Write the title, the story, what goes in and what comes out'; return; } if (!ex.some(t => t.output.trim())) { msg.textContent = 'Add at least one example'; return; } if (!tests.some(t => t.kind === 'check' && t.output.trim())) { msg.textContent = 'Add at least one hidden test for when somebody sends'; return; }
        const id = p.id || `${slug(v2.title)}-${Math.random().toString(36).slice(2, 8)}`, n = { check: 0, final: 0 };
        try { await s.saveArenaProblem(c.id, { id, level: +v2.level, points: +v2.points, position: p.position || list.children.length, topic: '', title: v2.title, body: { story: v2.story, input: v2.input, output: v2.output, ex: ex.filter(t => t.output.trim()).map(t => [t.input, t.output, t.why || '']) }, tests: tests.filter(t => t.output.trim()).map(t => ({ kind: t.kind, n: ++n[t.kind], input: t.input, output: t.output })) });
          p.id = id; ui.toast('Saved'); draw(v2); } catch (e) { msg.textContent = ui.err(e); } };
      const rm = $('.aerm'); if (rm) rm.onclick = async () => { if (!await ui.confirm('Remove this problem and its tests?', 'Remove', true)) return; try { await s.deleteArenaProblem(p.id); d.remove(); } catch (e) { msg.textContent = ui.err(e); } };
      if (STEM.i18n.lang !== 'en') STEM.i18n.refresh(); };
    draw({ title: p.title, points: p.points, level: p.level, story: b.story, input: b.input, output: b.output }); list.append(d); return d; };
  L.forEach(p => one(p)); if (!L.length) one({}, true);
  box.querySelector('.aeadd').onclick = () => one({ position: list.children.length + 1 }, true).querySelector('.ti').focus();
};
})();
