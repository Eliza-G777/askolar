/* Data challenges: the page of a person (data, a small Python editor, questions, a file of answers, an instant score on the open half)
   and the organizer's panel (data, questions with answers, method). Loaded by name (arena.js, arena-edit.js). */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, safe = D.safe, store = () => STEM.arenaCodeStore();
const css = document.createElement('style');
css.textContent = `.adt{display:grid;gap:14px;max-width:920px}.adt .row{display:flex;flex-wrap:wrap;gap:10px;align-items:end}.adt label{display:grid;gap:4px;font-size:var(--text)}
.adt input:not([type=checkbox]),.adt select,.adt textarea{font:inherit;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);padding:9px 11px;min-height:44px;max-width:100%}
.adt textarea.code,.adt pre{font:15px/1.5 ui-monospace,Menlo,Consolas,monospace}.adt pre{margin:0;padding:10px 12px;border:1px solid var(--line2);border-radius:10px;background:var(--panel);color:var(--ink);overflow:auto;max-height:260px;white-space:pre-wrap}
.adt .note{font-size:.9rem;margin:0}.adt .card{border:1px solid var(--line2);border-radius:14px;padding:14px;background:var(--panel);display:grid;gap:10px}.adt .chk{display:flex;gap:8px;align-items:center;min-height:44px}
.adt .qrow{display:grid;gap:6px;border-top:1px solid var(--line2);padding-top:10px}.adt .qrow:first-of-type{border-top:0;padding-top:0}.adt .score{font-size:1.3rem;font-weight:700}`;
document.head.appendChild(css);
const STARTER = "import sys\ntext = sys.stdin.read()\nrows = [line.split(',') for line in text.strip().split('\\n')]\nprint(rows[0])\nprint(len(rows) - 1, 'rows')\n";
const blobUrl = f => URL.createObjectURL(new Blob([f.content], { type: 'text/csv' }));

// read a file of answers: JSON, or one answer on each line as  q1: 42  or  q1,42  or  q1=42
function parseAnswers(text) {
  const t = String(text || '').trim(); if (!t) return {};
  try { const j = JSON.parse(t); if (j && typeof j === 'object' && !Array.isArray(j)) return j; } catch (e) {}
  const o = {}; t.split(/\r?\n/).forEach(l => { const m = /^\s*([a-z0-9_]{1,20})\s*[:=,]\s*(.*?)\s*$/i.exec(l); if (m) o[m[1]] = m[2]; }); return o;
}

async function page(el, id) {
  const s = store(), u = STEM.state.user;
  const c = await safe(() => s.getCompetition(id), null), entry = u && c && await safe(() => s.myCompetitionEntry(id), null);
  el.innerHTML = ui.band(c ? c.title : 'Data challenge', 'Download the data, find the answers, and send a file of answers.') + '<div class="band"><div class="wrap adt"></div></div>';
  const host = el.querySelector('.adt');
  if (!u) { host.innerHTML = '<p>Log in and join the competition first.</p><a class="btn y" href="#login">Log in</a>'; return; }
  if (!c || c.kind !== 'data') { host.innerHTML = '<p>This is not a data challenge.</p>'; return; }
  if (!entry) { host.innerHTML = `<p>Join the competition first.</p><a class="btn y" href="#competition/${E(id)}">Back to the competition</a>`; return; }
  try { await s.startCompetition(id); } catch (e) { host.innerHTML = `<p>${E(ui.err(e))}</p><a class="btn ghost" href="#competition/${E(id)}">Back to the competition</a>`; return; }
  let data; try { data = await s.myData(id); } catch (e) { host.innerHTML = `<p>${E(ui.err(e))}</p><a class="btn ghost" href="#competition/${E(id)}">Back to the competition</a>`; return; }
  const method = await safe(() => s.dataMethod(id), null);
  const files = data.files || [], qs = data.questions || [];
  host.innerHTML = `<section class="card"><h2>The data</h2>${files.map((f, i) => `<div><b>${E(f.name)}</b> <span class="note">${E(f.license)}${f.source ? ' · ' + E(f.source) : ''}</span><div class="row"><a class="btn ghost sm adl" data-i="${i}" download="${E(f.name)}" href="${blobUrl(f)}">Download</a><button type="button" class="btn ghost sm aded" data-i="${i}">Open in the Python editor</button></div><pre>${E(f.content.split('\n').slice(0, 6).join('\n'))}</pre></div>`).join('')}<p class="note">This data has nothing about real people.</p></section>
    <section class="card adpy" hidden><h2>Python editor</h2><label>File to read<select class="adfile">${files.map((f, i) => `<option value="${i}">${E(f.name)}</option>`).join('')}</select></label><label>Your program. The file comes in as input.<textarea class="code adcode" rows="9" spellcheck="false">${E(STARTER)}</textarea></label><div class="row"><button type="button" class="btn y sm adrun">Run</button></div><pre class="adout" aria-live="polite">Press Run.</pre></section>
    <section class="card"><h2>Questions</h2><p class="note">The first half of the questions is scored at once. The other half decides the result and is counted after the end. You may send ${+data.tries_left} more time${data.tries_left === 1 ? '' : 's'} today, up to five in a day.</p>
    <form class="adform">${qs.map((q, i) => `<div class="qrow"><label>${i + 1}. ${E(q.prompt)}<input name="${E(q.id)}" data-id="${E(q.id)}" ${q.kind === 'number' ? 'inputmode="decimal"' : ''} autocomplete="off"></label></div>`).join('')}
    <div class="row"><label>Or load a file of answers<input type="file" class="adfilein" accept=".json,.txt,.csv"></label><button class="btn y adsend">Send my answers</button></div><p class="note">A file is one answer on each line, like q1: 42, or a JSON file.</p><p class="formmsg" aria-live="polite"></p><p class="score adres" aria-live="polite">${data.last ? `Last try: ${+data.last.open_score} on the open half` : ''}</p></form></section>
    ${method ? `<section class="card"><h2>How it was solved</h2><p>${E(method).replace(/\n/g, '<br>')}</p></section>` : ''}`;
  const py = host.querySelector('.adpy'), out = host.querySelector('.adout'), msg = host.querySelector('.formmsg'), res = host.querySelector('.adres');
  host.querySelectorAll('.aded').forEach(b => b.onclick = () => { py.hidden = false; host.querySelector('.adfile').value = b.dataset.i; py.scrollIntoView({ block: 'nearest' }); host.querySelector('.adcode').focus(); });
  host.querySelector('.adrun').onclick = async () => {
    out.textContent = 'Running…'; try { await STEM.loadScript('assets/js/space/arena-run.js'); const f = files[+host.querySelector('.adfile').value], r = await STEM.arenaRun({ lang: 'python', code: host.querySelector('.adcode').value, inputs: [f.content], limit: 15000 }); const x = r[0] || {}; out.textContent = (x.out || '') + (x.error ? '\n' + x.error : '') || '(nothing printed)'; } catch (e) { out.textContent = ui.err(e); } };
  host.querySelector('.adfilein').onchange = async e => { const f = e.target.files[0]; if (!f) return; const a = parseAnswers(await f.text()); let n = 0; host.querySelectorAll('.adform [data-id]').forEach(i => { if (a[i.dataset.id] !== undefined) { i.value = a[i.dataset.id]; n++; } }); msg.textContent = n ? `${n} answers read from the file.` : 'No answers found in this file.'; };
  host.querySelector('.adform').onsubmit = async e => { e.preventDefault(); msg.textContent = ''; const a = {}; host.querySelectorAll('.adform [data-id]').forEach(i => { if (i.value.trim()) a[i.dataset.id] = i.value.trim(); });
    try { const r = await s.sendData(id, a); res.textContent = `Open half: ${r.open_right} of ${r.open_total} right, score ${r.open_score}. Best so far ${r.best_open}. Tries left today: ${Math.max(0, r.tries_left)}.`; ui.toast('Sent'); } catch (x) { msg.textContent = ui.err(x); } };
}

// the organizer's panel
async function panel(host, c) {
  const s = store(), setup = await safe(() => s.dataSetup(c.id), null);
  const box = document.createElement('section'); box.className = 'adt'; host.append(box);
  if (!setup) { box.innerHTML = D.panel('Data and questions', '<p class="note">This opens when the database has been updated.</p>'); return; }
  let files = setup.files.length ? setup.files.map(f => ({ ...f })) : [{ name: 'data.csv', content: '', license: '', source: '', no_people: false }], qs = setup.questions.map(q => ({ ...q }));
  if (!qs.length) qs = [{ id: 'q1', prompt: '', kind: 'number', half: 'open', answer: '', tolerance: 0, points: 10 }];
  const read = () => { box.querySelectorAll('.adfile').forEach((d, i) => Object.assign(files[i], { name: d.querySelector('.fn').value, license: d.querySelector('.fl').value, source: d.querySelector('.fs').value, content: d.querySelector('.fc').value, no_people: d.querySelector('.fp').checked }));
    box.querySelectorAll('.adq').forEach((d, i) => Object.assign(qs[i], { id: d.querySelector('.qi').value.trim(), prompt: d.querySelector('.qp').value, kind: d.querySelector('.qk').value, half: d.querySelector('.qh').value, answer: d.querySelector('.qa').value, tolerance: d.querySelector('.qt').value, points: d.querySelector('.qpt').value })); };
  const draw = (method = box.querySelector('.adm') ? box.querySelector('.adm').value : setup.method) => {
    box.innerHTML = D.panel('Data challenge', `<p class="note">Use your own data or data with an open licence. Never data about real people. Nobody who takes part can read the answers. Half of the questions are scored at once ("open"), the other half decide ("hidden").</p>
      ${files.map((f, i) => `<div class="card adfile"><div class="row"><label>File name<input class="fn" maxlength="60" value="${E(f.name)}"></label><label>Licence or owner<input class="fl" maxlength="200" value="${E(f.license)}"></label><label>Source (optional)<input class="fs" maxlength="300" value="${E(f.source || '')}"></label></div><label>The data (CSV or text)<textarea class="code fc" rows="6" spellcheck="false">${E(f.content)}</textarea></label><label class="chk"><input type="checkbox" class="fp"${f.no_people ? ' checked' : ''}> This data has nothing about real people</label>${files.length > 1 ? `<button type="button" class="btn ghost sm adrm" data-i="${i}">Remove this file</button>` : ''}</div>`).join('')}
      <div class="row"><button type="button" class="btn ghost sm adaddf">Add a file</button></div>
      ${qs.map((q, i) => `<div class="card adq"><div class="row"><label>Id<input class="qi" maxlength="20" value="${E(q.id)}" size="6"></label><label>Kind<select class="qk"><option value="number"${q.kind === 'number' ? ' selected' : ''}>A number</option><option value="text"${q.kind === 'text' ? ' selected' : ''}>A word</option></select></label><label>Half<select class="qh"><option value="open"${q.half === 'open' ? ' selected' : ''}>Open: scored at once</option><option value="hidden"${q.half === 'hidden' ? ' selected' : ''}>Hidden: decides</option></select></label><label>Points<input class="qpt" type="number" min="1" max="100" value="${+q.points || 10}" style="width:90px"></label></div><label>The question<textarea class="qp" rows="2" maxlength="1000">${E(q.prompt)}</textarea></label><div class="row"><label>The answer<input class="qa" maxlength="200" value="${E(q.answer)}"></label><label>How close (for a number)<input class="qt" type="number" step="any" min="0" value="${+q.tolerance || 0}" style="width:120px"></label>${qs.length > 4 ? `<button type="button" class="btn ghost sm aqrm" data-i="${i}">Remove</button>` : ''}</div></div>`).join('')}
      <div class="row"><button type="button" class="btn ghost sm adaddq">Add a question</button></div>
      <label>How it is solved (shown to everybody after the end)<textarea class="adm" rows="4" maxlength="6000">${E(method)}</textarea></label>
      <div class="row"><button type="button" class="btn y adsave">Save</button><span class="note adm2" aria-live="polite"></span></div>`, '', 'span2');
    box.querySelector('.adaddf').onclick = () => { read(); files.push({ name: 'data' + (files.length + 1) + '.csv', content: '', license: '', source: '', no_people: false }); draw(); };
    box.querySelector('.adaddq').onclick = () => { read(); qs.push({ id: 'q' + (qs.length + 1), prompt: '', kind: 'number', half: qs.length % 2 ? 'hidden' : 'open', answer: '', tolerance: 0, points: 10 }); draw(); };
    box.querySelectorAll('.adrm').forEach(b => b.onclick = () => { read(); files.splice(+b.dataset.i, 1); draw(); });
    box.querySelectorAll('.aqrm').forEach(b => b.onclick = () => { read(); qs.splice(+b.dataset.i, 1); draw(); });
    box.querySelector('.adsave').onclick = async () => { read(); const m = box.querySelector('.adm2'); try { await s.saveData(c.id, files.map(f => ({ ...f })), qs.map(q => ({ ...q, tolerance: +q.tolerance || 0, points: +q.points || 10 })), box.querySelector('.adm').value); m.textContent = 'Saved'; ui.toast('Saved'); } catch (e) { m.textContent = ui.err(e); } };
  };
  draw(setup.method);
}
STEM.arenaData = { page, panel, parseAnswers };
})();
