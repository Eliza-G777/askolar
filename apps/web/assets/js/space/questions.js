/* Questions of every kind, in exams, lessons and practice (contract G of Supademy 1.1). Loaded by name: await STEM.teach('questions').
   STEM.questions.draw(box, q, { value, onChange, check })   draws one question; returns { get(), lock() }. check: code may be tried against its checks
   STEM.questions.check(q, answer)      → { ok, got, pending, why, hit, of }   why: none, right, wrong, unit, part, teacher (a person decides)
   STEM.questions.why(result)           the reason in words          .review(q, detail, right)   the answer given and the right one, as HTML
   STEM.questions.fault(q)              null when q is complete, else what is missing
   q = { kind, question, options, answer, points, explanation, spec }   what spec holds for each kind is written in backend/supabase/migrations/20270218120000_supademy_questions.sql.
   The database marks with the same rules; the cases in backend/tests/sql/questions_test.sql are read by both (tests/tools/questions_test.mjs). Change one, change the other. */
(() => {
/* ---------- The rules: no page is needed for these ---------- */
const KINDS = [['choice', 'Choose one'], ['number', 'Number'], ['short', 'Short answer'], ['order', 'Put in order'], ['match', 'Match pairs'], ['label', 'Label a picture'], ['lab', 'Read from a lab'], ['code', 'Write code']];
const swap = (s, from, to) => { let o = ''; for (const c of String(s == null ? '' : s)) { const i = from.indexOf(c); o += i < 0 ? c : to[i]; } return o; };
const text = s => swap(s, '’‘“”', '\'\'""').toLowerCase().replace(/\s+/g, ' ').replace(/^[ .,;:!?"']+|[ .,;:!?"']+$/g, '');
const unit = s => swap(s, '²³⁻¹µ·×', '23-1uxx').replace(/[\s*^]/g, '').replace(/ohms|ohm/g, 'Ω');
const number = s => {
  let t = swap(s, '−–', '--').replace(/\s/g, ''); if (t.length > 40) return null;
  t = t.replace(/[x×*]10\^?/i, 'e'); t = /^[-+]?\d{1,3}(,\d{3})+(\.\d+)?$/.test(t) ? t.replace(/,/g, '') : t.replace(/,/g, '.');
  const m = /^([-+]?\d+(?:\.\d+)?)\/(\d+(?:\.\d+)?)$/.exec(t); if (m) return +m[2] === 0 ? null : m[1] / m[2];
  return /^[-+]?(\d+\.?\d*|\.\d+)(e[-+]?\d{1,2})?$/i.test(t) ? +t : null;
};
const list = x => Array.isArray(x) ? x : [], kindOf = q => q.kind || 'choice';
const right = q => { const s = q.spec || {}; switch (kindOf(q)) {
  case 'choice': return q.answer; case 'number': case 'lab': return { n: String(s.value == null ? '' : s.value), u: s.unit || '', margin: String(s.margin == null ? '' : s.margin) };
  case 'short': return s.model || list(s.accept)[0] || ''; case 'order': return list(s.items); case 'match': return list(s.pairs).map(p => p[1]); case 'label': return list(s.points).map(p => p.label); default: return s.solution || ''; } };
const check = (q, a, trust = true) => {
  const s = q.spec || {}, kind = kindOf(q), points = q.points == null ? 1 : +q.points || 0, none = { ok: false, got: 0, pending: false, why: 'none' };
  if (a == null || a === '' || (typeof a === 'object' && !Object.keys(a).length)) return none;
  let ok = false, why = 'wrong', got = 0, pending = false, more = {};
  if (kind === 'choice') ok = /^\d{1,3}$/.test(String(a)) && +a === q.answer;
  else if (kind === 'number' || kind === 'lab') {
    const v = number(typeof a === 'object' ? a.n : a), w = number(s.value), d = number(s.margin) || 0; if (v == null) return none;
    if (Math.abs(v - w) <= d + Math.max(Math.abs(w), 1) * 1e-9) { ok = true; if (s.unit) { const u = unit(typeof a === 'object' ? a.u : ''); ok = u !== '' && [s.unit, ...list(s.units)].some(x => unit(x) === u); if (!ok) why = 'unit'; } }
  } else if (kind === 'short') { const t = text(a); if (!t) return none; ok = list(s.accept).some(x => text(x) === t); if (!ok) { pending = true; why = 'teacher'; } }
  else if (kind === 'code') { if (!String(a.code || '').trim()) return none; if (trust && s.tests) ok = a.passed === true; else { pending = true; why = 'teacher'; } }
  else { const r = right(q), of = r.length, hit = Array.isArray(a) ? r.filter((x, i) => text(a[i]) && text(a[i]) === text(x)).length : 0; ok = hit === of; more = { hit, of }; if (!ok && hit) { why = 'part'; got = Math.floor(points * hit / of); } }
  if (ok) { why = 'right'; got = points; }
  return { ok, got, pending, why, ...more };
};
const fault = q => {
  const s = q.spec || {}, k = kindOf(q), full = x => text(x) !== '';
  if (!KINDS.some(x => x[0] === k)) return 'This kind of question is not known';
  if (String(q.question || '').trim().length < 2) return 'Write the question';
  if (JSON.stringify(s).length > 390000) return 'This question is too large';
  if (k === 'choice') { if (list(q.options).length < 2) return 'Give at least 2 options'; if (!(q.answer >= 0 && q.answer < q.options.length)) return 'Mark the correct option'; }
  if (k === 'number' || k === 'lab') { if (number(s.value) == null) return 'Give the correct number'; if (String(s.margin == null ? '' : s.margin) !== '' && !(number(s.margin) >= 0)) return 'The margin must be a number'; if (k === 'lab' && !/^[a-z0-9][a-z0-9-]{1,60}$/.test(s.lab_id || '')) return 'Choose a lab'; }
  if (k === 'order') { const n = list(s.items).length; if (n < 3 || n > 10) return 'Give 3 to 10 things to put in order'; if (new Set(s.items.map(text).filter(Boolean)).size < n) return 'Every line must be different'; }
  if (k === 'match') { const n = list(s.pairs).length; if (n < 2 || n > 10) return 'Give 2 to 10 pairs'; if (!s.pairs.every(p => Array.isArray(p) && full(p[0]) && full(p[1]))) return 'Fill in both sides of every pair'; }
  if (k === 'label') { const n = list(s.points).length; if (!/^data:image\/(png|jpeg|webp);base64,/.test(s.image || '')) return 'Choose a picture'; if (n < 2 || n > 12) return 'Mark 2 to 12 places on the picture'; if (!s.points.every(p => full(p.label) && p.x >= 0 && p.y >= 0)) return 'Give every place its name'; }
  if (k === 'code' && !['python', 'javascript'].includes(s.language || 'python')) return 'Choose Python or JavaScript';
  return null;
};
// what the person who answers receives, as question_public() in the database makes it (for the sample site and for a teacher's own preview)
const hash = s => { let h = 2166136261; for (const c of s) h = Math.imul(h ^ c.codePointAt(0), 16777619) >>> 0; return h; };
const mixed = (a, seed) => [...new Set(a.filter(x => String(x).trim()))].sort((x, y) => hash(seed + x) - hash(seed + y));
const open = (q, seed = '', tests = false) => { const s = q.spec || {}; let o = {};
  switch (kindOf(q)) {
    case 'number': case 'lab': o = { needs_unit: !!s.unit, ...(s.lab_id ? { lab_id: s.lab_id } : {}), ...(s.steps ? { steps: s.steps } : {}) }; break;
    case 'order': o = { mixed: mixed(list(s.items), seed) }; if (o.mixed.join('\n') === list(s.items).join('\n')) o.mixed.reverse(); break;
    case 'match': o = { left: list(s.pairs).map(p => p[0]), right: mixed([...list(s.pairs).map(p => p[1]), ...list(s.extra)], seed) }; break;
    case 'label': o = { image: s.image, alt: s.alt || '', points: list(s.points).map(p => ({ x: p.x, y: p.y })), words: mixed([...list(s.points).map(p => p.label), ...list(s.extra)], seed) }; break;
    case 'code': o = { language: s.language || 'python', starter: s.starter || '', ...(tests ? { tests: s.tests || '' } : {}) }; }
  return { id: q.id, kind: kindOf(q), question: q.question, options: list(q.options), points: q.points, spec: o }; };
const why = k => k.why === 'right' ? 'Right' : k.why === 'unit' ? 'The number is right, the unit is not' : k.why === 'part' ? (k.hit == null ? 'Partly right' : `${k.hit} of ${k.of} right`) : k.why === 'teacher' ? 'Your teacher reads this answer' : k.why === 'none' ? 'Not answered' : 'Not right';
const Q = STEM.questions = { KINDS, kindOf, number, text, unit, right, check, fault, open, why, name: k => (KINDS.find(x => x[0] === k) || KINDS[0])[1] };
if (typeof document === 'undefined') return;   // the test of the rules reads this file without a page

/* ---------- Drawing ---------- */
const { E } = STEM.ui, ico = n => STEM.ico ? STEM.ico(n) : '', own = s => `<span data-noi18n>${E(s)}</span>`;
const css = document.createElement('style');
css.textContent = `
.qk{display:grid;gap:10px;min-width:0}.qk p{margin:0}.qk .qline{display:flex;flex-wrap:wrap;gap:10px;align-items:end}.qk .qline label{display:grid;gap:4px;font-size:var(--text)}
.qk :is(input[type=text],select,textarea){min-height:44px;padding:8px 12px;border:1px solid var(--field,var(--line));border-radius:10px;background:var(--panel);color:var(--ink);font:inherit;max-width:100%}.qk textarea{width:100%}.qk .qn{width:11em}.qk .qu{width:7em}
.qk .qord{list-style:none;margin:0;padding:0;border-top:1px solid var(--line2)}.qk .qord li{display:flex;align-items:center;gap:10px;min-height:48px;border-bottom:1px solid var(--line2);padding:2px 0}.qk .qord li>span{flex:1;min-width:0;overflow-wrap:anywhere}.qk .qord b{width:1.6em;color:var(--mut);font-weight:500}
.qk .qmv{display:grid;place-items:center;width:44px;height:44px;border:0;background:none;color:var(--ink);border-radius:10px;cursor:pointer;padding:0}.qk .qmv:disabled{opacity:.3;cursor:default}.qk .qmv .ico{width:18px;height:18px}.qk .qmv:hover:not(:disabled){background:var(--soft)}
.qk .qpair{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:12px;align-items:center;min-height:52px;border-bottom:1px solid var(--line2);padding:4px 0}.qk .qpair:first-child{border-top:1px solid var(--line2)}.qk .qpair select{width:100%}.qk .qpair>span{overflow-wrap:anywhere}
.qk .qpic{position:relative;width:fit-content;max-width:100%}.qk .qpic img{display:block;max-width:100%;max-height:420px;border:1px solid var(--line);border-radius:10px;background:#fff}
.qk .qdot{position:absolute;transform:translate(-50%,-50%);display:grid;place-items:center;min-width:30px;height:30px;padding:0 4px;border-radius:15px;border:2px solid #fff;background:var(--navy);color:#fff;font:inherit;font-size:14px;font-weight:600;line-height:1;cursor:pointer}.qk .qdot.done{background:var(--oks)}.qk .qdot:focus-visible{outline:3px solid var(--brand);outline-offset:2px}
.qgiven{display:grid;gap:6px;margin:0}.qgiven div{display:grid;grid-template-columns:minmax(90px,140px) minmax(0,1fr);gap:4px 12px}.qgiven dt{color:var(--mut);font-size:var(--text)}.qgiven dd{margin:0;overflow-wrap:anywhere;white-space:pre-wrap}.qgiven ol{margin:0;padding-inline-start:1.4em}.qgiven pre{margin:0;max-height:320px;overflow:auto}
@media(max-width:480px){.qgiven div{grid-template-columns:minmax(0,1fr)}}`;
const style = () => { if (!css.isConnected) document.head.appendChild(css); };
let serial = 0;
Q.draw = (box, q, { value = null, onChange = () => {}, check: tries = false } = {}) => {
  style(); const s = q.spec || {}, k = kindOf(q), id = 'qk' + (++serial); let a = value, lock = () => {};
  const set = v => { a = v; onChange(v); }, pick = (words, cur, label) => `<select aria-label="${E(label)}" data-noi18n><option value="">–</option>${words.map(w => `<option ${w === cur ? 'selected' : ''}>${E(w)}</option>`).join('')}</select>`;
  const el = document.createElement('div'); el.className = 'qk qk-' + k; box.replaceChildren(el);
  if (k === 'choice') {
    el.className = 'opts'; el.innerHTML = list(q.options).map((o, j) => `<label class="opt"><input type="radio" name="${id}" value="${j}" ${String(a) === String(j) ? 'checked' : ''}><span data-noi18n>${E(o)}</span></label>`).join('');
    el.querySelectorAll('input').forEach(i => i.onchange = () => set(+i.value));
  } else if (k === 'number' || k === 'lab') {
    const v = a || {}, lab = k === 'lab' && ((STEM.state.labs || []).find(l => l.id === s.lab_id) || STEM.SIMS.find(l => l.id === s.lab_id));
    el.innerHTML = `${k === 'lab' ? `${s.steps ? `<p>${own(s.steps)}</p>` : ''}<p><a class="btn ghost" href="#${E(s.lab_id || '')}" target="_blank" rel="noopener">${ico('flask')} Open the lab</a> <span class="note">${lab ? E(lab.title) : ''}</span></p>` : ''}
      <div class="qline"><label>Your number<input type="text" class="qn" inputmode="text" autocomplete="off" maxlength="40" value="${E(v.n || '')}"></label>${s.needs_unit ? `<label>Unit<input type="text" class="qu" autocomplete="off" autocapitalize="off" maxlength="20" value="${E(v.u || '')}"></label>` : ''}</div>`;
    const n = el.querySelector('.qn'), u = el.querySelector('.qu'), up = () => set(n.value.trim() || (u && u.value.trim()) ? { n: n.value.trim(), ...(u ? { u: u.value.trim() } : {}) } : null);
    n.oninput = up; if (u) u.oninput = up;
  } else if (k === 'short') {
    el.innerHTML = `<textarea rows="3" maxlength="1500" aria-label="Your answer" placeholder="Your answer">${E(a || '')}</textarea>`; const t = el.firstChild; t.oninput = () => set(t.value.trim() ? t.value : null);
  } else if (k === 'order') {
    const items = Array.isArray(a) && a.length ? [...a] : [...list(s.mixed)];
    const draw = f => { el.innerHTML = `<ol class="qord">${items.map((x, i) => `<li><b>${i + 1}</b>${own(x)}<button type="button" class="qmv" data-i="${i}" data-d="-1" aria-label="Move up" ${i ? '' : 'disabled'}>${ico('up')}</button><button type="button" class="qmv" data-i="${i}" data-d="1" aria-label="Move down" ${i < items.length - 1 ? '' : 'disabled'}>${ico('down')}</button></li>`).join('')}</ol>`;
      el.querySelectorAll('.qmv').forEach(b => b.onclick = () => { const i = +b.dataset.i, d = +b.dataset.d; [items[i], items[i + d]] = [items[i + d], items[i]]; set([...items]); draw([i + d, d]); });
      if (f) { const bs = [...el.querySelectorAll(`.qmv[data-i="${f[0]}"]`)], b = bs.find(x => +x.dataset.d === f[1] && !x.disabled) || bs.find(x => !x.disabled); if (b) b.focus(); } };
    draw();
  } else if (k === 'match' || k === 'label') {
    const words = list(k === 'match' ? s.right : s.words), rows = k === 'match' ? list(s.left) : list(s.points), v = rows.map((_, i) => (Array.isArray(a) && a[i]) || '');
    el.innerHTML = `${k === 'label' ? `<div class="qpic"><img src="${E(s.image || '')}" alt="${E(s.alt || '')}">${rows.map((p, i) => `<button type="button" class="qdot ${v[i] ? 'done' : ''}" style="left:${+p.x || 0}%;top:${+p.y || 0}%" data-i="${i}" aria-label="Place ${i + 1}">${i + 1}</button>`).join('')}</div>` : ''}
      <div>${rows.map((l, i) => `<div class="qpair">${k === 'match' ? own(l) : `<span>Place ${i + 1}</span>`}${pick(words, v[i], k === 'match' ? l : `Place ${i + 1}`)}</div>`).join('')}</div>`;
    const sel = [...el.querySelectorAll('select')], dots = [...el.querySelectorAll('.qdot')];
    sel.forEach((x, i) => x.onchange = () => { v[i] = x.value; if (dots[i]) dots[i].classList.toggle('done', !!x.value); set(v.some(Boolean) ? [...v] : null); });
    dots.forEach((d, i) => d.onclick = () => sel[i].focus());
  } else if (k === 'code') {
    const lang = s.language || 'python', v = a || {}; let busy = false;
    el.innerHTML = `<div class="codebox"></div><div class="row coderow"><button type="button" class="btn ghost run">Run</button>${tries && s.tests ? '<button type="button" class="btn ghost chk">Check my code</button>' : ''}<button type="button" class="btn ghost stop" hidden>Stop</button></div><pre class="console" aria-live="polite" data-status=""></pre><div class="plots"></div><ul class="checks"></ul>`;
    const out = STEM.codeOutput(el), ed = STEM.editor(el.querySelector('.codebox'), { value: v.code || s.starter || '', lang, rows: 8, onRun: () => go(false), onChange: c => set(c.trim() && c !== (s.starter || '') ? { code: c } : null) });
    const go = async checks => { if (busy || STEM.python.busy) return; busy = true; out.clear(); const stop = el.querySelector('.stop'), run = el.querySelector('.run'); stop.hidden = false; run.disabled = true; stop.onclick = () => STEM.langs[lang].stop('Stopped by you.');
      const r = await Q.run(s, ed.get(), { checks, out }).catch(e => ({ error: STEM.ui.err(e), results: [] })); busy = false; stop.hidden = true; run.disabled = false; out.status(''); if (r.error) out.out(r.error, 'err'); out.images(r.images || []);
      if (checks) { if (!r.error) out.checks(r.results); set({ code: ed.get(), passed: !r.error && r.results.length > 0 && r.results.every(x => x[1]) }); } };
    el.querySelector('.run').onclick = () => go(false); const c = el.querySelector('.chk'); if (c) c.onclick = () => go(true);
  }
  lock = () => el.querySelectorAll('input,select,textarea,.qmv,.coderow button').forEach(x => { x.disabled = true; });
  return { get: () => a, lock, el };
};
// runs code with its checks: lines of Python, or of JavaScript, that must be true
Q.run = async (spec, code, { checks = true, out, input = '' } = {}) => {
  const lang = spec.language || 'python', tests = checks ? String(spec.tests || '').split('\n').filter(x => x.trim()) : [], io = { onOut: t => out && out.out(t), onErr: t => out && out.out(t, 'err'), onStatus: t => out && out.status(t) };
  if (lang === 'python') return STEM.python.run({ code, tests, input, ...io });
  if (!tests.length) return STEM.langs.javascript.run({ code, input, ...io });
  const mark = '\u0001' + Math.random().toString(36).slice(2), rows = []; let text = '';
  const wrapped = `${code}\n;${tests.map((t, i) => `try { console.log(${JSON.stringify(mark)} + ${i} + ((${t.split(/\s\/\/\s/)[0].trim().replace(/;$/, '') || 'false'}) ? 'y' : 'n')); } catch (e) { console.log(${JSON.stringify(mark)} + ${i} + 'n'); }`).join('\n')}`;
  const r = await STEM.langs.javascript.run({ code: wrapped, input, ...io, onOut: t => { text += t; if (!t.includes(mark)) io.onOut(t); } });
  tests.forEach((t, i) => rows.push([(t.split(/\s\/\/\s/)[1] || t).trim(), text.includes(mark + i + 'y'), '']));
  return { ...r, results: rows };
};
/* ---------- Showing what was answered ---------- */
const ordered = a => `<ol>${list(a).map(x => `<li>${E(x || '–')}</li>`).join('')}</ol>`;
const shown = (q, v) => { const s = q.spec || {}, k = kindOf(q); if (v == null || v === '') return '–';
  if (k === 'choice') return E(list(q.options)[v] == null ? '–' : q.options[v]);
  if (k === 'number' || k === 'lab') return E(typeof v === 'object' ? [v.n, v.u].filter(Boolean).join(' ') + (v.margin && +v.margin ? ` (± ${v.margin})` : '') : v);
  if (k === 'order') return ordered(v); if (k === 'label') return ordered(v);
  if (k === 'match') { const left = list(s.left).length ? s.left : list(s.pairs).map(p => p[0]); return list(v).map((x, i) => `${E(left[i] || i + 1)} → ${E(x || '–')}`).join('<br>'); }
  if (k === 'code') return `<pre>${E(typeof v === 'object' ? v.code : v)}</pre>`; return E(v); };
// d: { given | chosen, correct | ok, why, note }   r: { right, explanation } once it may be shown
Q.review = (q, d = {}, r = null) => { style(); const ok = d.correct || d.ok, given = d.given !== undefined ? d.given : d.chosen;
  return `<dl class="qgiven"><div><dt>Your answer</dt><dd data-noi18n>${shown(q, given)}</dd></div>${r && !ok && r.right != null && r.right !== '' ? `<div><dt>${kindOf(q) === 'short' ? 'A good answer' : 'Right answer'}</dt><dd data-noi18n>${shown(q, r.right)}</dd></div>` : ''}${r && r.explanation ? `<div><dt>Why</dt><dd data-noi18n>${E(r.explanation)}</dd></div>` : ''}${d.note ? `<div><dt>From your teacher</dt><dd data-noi18n>${E(d.note)}</dd></div>` : ''}</dl>`; };
Q.shown = (q, v) => { style(); return shown(q, v); };
Q.style = style;
})();
