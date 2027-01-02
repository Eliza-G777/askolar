/* Progress graphs. Loaded by name (STEM.graphs in doors.js); the words are in lang/fronts-words.js.
   line: marks over time, with the average as a dashed line.   bars: one bar for each subject, class or exam.   columns: a count for each week.
   One colour (--fresh), words in the colours of text, a value on hover, on touch and with the arrow keys, and the same numbers as a table.
   student / child / teacher put the right graphs together from what that person may already read. Nothing is drawn from made-up numbers:
   with fewer than two marks the box says what will appear there. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store;
const safe = async (f, d) => { try { return (await f()) || d; } catch (e) { return d; } };
const css = document.createElement('style');
css.textContent = `
.gsec{margin:0 0 18px}.ggrid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,330px),1fr));gap:16px}
.gbox{min-width:0;margin:0;padding:18px 20px 12px;border:1px solid var(--line2);border-radius:18px;background:var(--panel);color:var(--ink)}.gbox.wide{grid-column:1/-1}.gbox.bare{border:0;padding:0;background:none}
.gbox figcaption{display:flex;flex-wrap:wrap;gap:2px 16px;align-items:baseline;justify-content:space-between;margin:0 0 10px}.gbox figcaption b{font-size:1.08rem}.gbox figcaption span{color:var(--mut);font-size:.92rem}
.gplot{position:relative;outline-offset:4px;border-radius:8px;touch-action:pan-y}.gplot svg{display:block;width:100%;overflow:visible}.gplot text{fill:var(--mut);font:500 12px var(--font)}.gplot .gv{fill:var(--ink);font-weight:700;font-size:var(--text)}
.gplot .ggl{stroke:var(--line2);stroke-width:1}.gplot .gavg{stroke:var(--mut);stroke-width:1.5;stroke-dasharray:6 4}.gplot .gl{fill:none;stroke:var(--fresh);stroke-width:2;stroke-linejoin:round;stroke-linecap:round}.gplot .ga{fill:var(--fresh);opacity:.1}
.gplot .gd{fill:var(--fresh);stroke:var(--panel);stroke-width:2}.gplot .gc{stroke:var(--mut);stroke-width:1}.gplot .gb{fill:var(--fresh)}.gplot .gb.on{fill:color-mix(in srgb,var(--fresh) 78%,var(--ink))}
.gtip{position:absolute;z-index:2;top:0;left:0;pointer-events:none;max-width:210px;padding:8px 12px;border-radius:10px;background:var(--panel);border:1px solid var(--line);box-shadow:var(--sh2);font-size:.88rem;line-height:1.35}.gtip b{display:block;font-size:1.05rem}.gtip span{color:var(--mut)}.gtip[hidden]{display:none}
.gbars{list-style:none;margin:0;padding:0;display:grid;gap:12px}.gbars li{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:4px 12px;align-items:baseline}.gbars b{font-weight:600;overflow-wrap:anywhere}.gbars small{color:var(--mut);font-size:var(--text);font-weight:400}.gbars .gn{font-weight:700;font-variant-numeric:tabular-nums}
.gbars i{grid-column:1/-1;display:block;height:10px;border-radius:0 4px 4px 0;background:color-mix(in srgb,var(--fresh) 13%,var(--panel))}.gbars i::before{content:"";display:block;height:100%;width:calc(var(--w)*100%);min-width:2px;border-radius:0 4px 4px 0;background:var(--fresh)}
.gtab summary{display:flex;align-items:center;min-height:44px;width:fit-content;color:var(--mut);font-size:.9rem;cursor:pointer}.gtab table{width:100%;border-collapse:collapse;font-size:.92rem;margin:0 0 10px}.gtab :is(th,td){text-align:start;padding:7px 10px 7px 0;border-top:1px solid var(--line);font-weight:400}.gtab td:last-child{font-weight:600;font-variant-numeric:tabular-nums}
.gnone{display:grid;grid-template-columns:52px minmax(0,1fr);gap:4px 16px;align-items:center}.gnone .tile{grid-row:span 2}.gnone p{margin:0;color:var(--mut)}`;
document.head.appendChild(css);

const NS = 'http://www.w3.org/2000/svg', pct = v => Math.round(v) + '%', day = (d, o = { day: 'numeric', month: 'short' }) => STEM.fmt.date(d, o);
const el = (n, a, t) => { const x = document.createElementNS(NS, n); for (const k in a) x.setAttribute(k, a[k]); if (t != null) x.textContent = t; return x; };
const table = (heads, rows) => `<details class="gtab"><summary>Show as a table</summary><table><thead><tr>${heads.map(h => `<th scope="col">${h}</th>`).join('')}</tr></thead><tbody>${rows.map(r => `<tr>${r.map(c => `<td>${E(c)}</td>`).join('')}</tr>`).join('')}</tbody></table></details>`;
const frame = (host, o, body, tab) => { host.innerHTML = `<figure class="gbox ${o.cls || ''}"><figcaption><b>${o.title}</b>${o.note ? `<span>${o.note}</span>` : ''}</figcaption>${body}${tab}</figure>`; return host.firstElementChild; };
const mean = a => a.reduce((s, x) => s + x, 0) / a.length;

// a plot that is drawn again when its box changes width. draw(w) returns where each point stands, for the pointer and the arrow keys.
const plot = (fig, label, draw, tip) => {
  const box = fig.querySelector('.gplot'), out = document.createElement('div'); out.className = 'gtip'; out.hidden = true; let spots = [], on = -1, svg = null, wide = 0;
  box.tabIndex = 0; box.setAttribute('role', 'group'); box.setAttribute('aria-label', label); out.setAttribute('aria-live', 'polite');
  const show = i => { on = i; svg.querySelectorAll('.gc').forEach(x => x.remove()); svg.querySelectorAll('.on').forEach(x => x.classList.remove('on')); if (i < 0) { out.hidden = true; return; }
    const s = spots[i], [v, name, sub] = tip(i); out.replaceChildren(...[['b', v], ['span', name], sub && ['span', sub]].filter(Boolean).flatMap(([t, x], k) => { const n = document.createElement(t); n.textContent = x; return k > 1 ? [document.createElement('br'), n] : [n]; })); out.hidden = false;
    if (s.mark) s.mark.classList.add('on'); else svg.prepend(el('line', { class: 'gc', x1: s.x, x2: s.x, y1: s.top, y2: s.base }));
    out.style.transform = `translate(${Math.max(0, Math.min(wide - out.offsetWidth, s.x - out.offsetWidth / 2))}px,${s.y > out.offsetHeight + 14 ? s.y - out.offsetHeight - 12 : s.y + 14}px)`; };
  const near = e => { const x = e.clientX - box.getBoundingClientRect().left; let b = 0; spots.forEach((s, i) => { if (Math.abs(s.x - x) < Math.abs(spots[b].x - x)) b = i; }); if (b !== on) show(b); };
  box.addEventListener('pointermove', near); box.addEventListener('pointerdown', near); box.addEventListener('pointerleave', () => { if (document.activeElement !== box) show(-1); });
  box.addEventListener('focus', () => { if (on < 0 && box.matches(':focus-visible')) show(spots.length - 1); }); box.addEventListener('blur', () => show(-1));
  box.addEventListener('keydown', e => { const d = { ArrowLeft: -1, ArrowRight: 1 }[e.key]; if (d) { e.preventDefault(); show(Math.max(0, Math.min(spots.length - 1, (on < 0 ? spots.length - 1 : on) + d))); } else if (e.key === 'Escape') show(-1); });
  const again = () => { const w = Math.round(box.clientWidth); if (!w || w === wide) return; wide = w; if (svg) svg.remove(); svg = el('svg', { 'aria-hidden': 'true' }); box.prepend(svg); spots = draw(svg, w); on = -1; out.hidden = true; };
  box.appendChild(out); new ResizeObserver(again).observe(box); again();
};

// points: [{ at, value 0..100, name }]
const line = (host, o) => {
  const P = o.points.slice().sort((a, b) => new Date(a.at) - new Date(b.at)).slice(-24), avg = mean(P.map(p => p.value)), last = P[P.length - 1];
  const fig = frame(host, o, '<div class="gplot"></div>', table(['What', 'When', 'Mark'], P.map(p => [p.name, day(p.at), pct(p.value)])));
  plot(fig, o.label || o.title, (svg, w) => {
    const h = 190, L = 38, R = 44, T = 18, B = 28, X = i => P.length > 1 ? L + 6 + i * (w - L - R - 6) / (P.length - 1) : (L + w - R) / 2, Y = v => T + (100 - v) * (h - T - B) / 100;
    svg.setAttribute('viewBox', `0 0 ${w} ${h}`); svg.setAttribute('height', h);
    [0, 50, 100].forEach(v => svg.append(el('line', { class: 'ggl', x1: L, x2: w - R, y1: Y(v), y2: Y(v) }), el('text', { x: L - 8, y: Y(v) + 4, 'text-anchor': 'end' }, v + '%')));
    const d = P.map((p, i) => `${i ? 'L' : 'M'}${X(i).toFixed(1)} ${Y(p.value).toFixed(1)}`).join('');
    svg.append(el('path', { class: 'ga', d: `${d}L${X(P.length - 1)} ${Y(0)}L${X(0)} ${Y(0)}Z` }), el('line', { class: 'gavg', x1: L, x2: w - R, y1: Y(avg), y2: Y(avg) }), el('path', { class: 'gl', d }));
    P.forEach((p, i) => svg.append(el('circle', { class: 'gd', cx: X(i), cy: Y(p.value), r: 5 })));
    svg.append(el('text', { class: 'gv', x: X(P.length - 1) + 10, y: Y(last.value) + 4 }, pct(last.value)), el('text', { x: L, y: h - 6 }, day(P[0].at)));
    if (P.length > 1) svg.append(el('text', { x: w - R, y: h - 6, 'text-anchor': 'end' }, day(last.at)));
    return P.map((p, i) => ({ x: X(i), y: Y(p.value), top: T, base: Y(0) }));
  }, i => [pct(P[i].value), P[i].name, day(P[i].at)]);
};
// rows: [{ name, value, sub }], the longest first
const bars = (host, o) => { const max = o.max || 100, f = o.show || pct;
  frame(host, o, `<ul class="gbars">${o.rows.map(r => `<li><b>${E(r.name)}${r.sub ? ` <small>${r.sub}</small>` : ''}</b><span class="gn">${E(f(r.value))}</span><i style="--w:${Math.max(0, Math.min(1, r.value / max))}"></i></li>`).join('')}</ul>`, ''); };
// cols: [{ at (the first day of the week), value }]
const columns = (host, o) => {
  const C = o.cols, max = Math.max(1, ...C.map(c => c.value)), top = max <= 4 ? 4 : Math.ceil(max / 5) * 5, fig = frame(host, o, '<div class="gplot"></div>', table(['Week from', o.unit], C.map(c => [day(c.at), String(c.value)])));
  plot(fig, o.label || o.title, (svg, w) => {
    const h = 190, L = 26, T = 18, B = 28, base = h - B, step = (w - L) / C.length, bw = Math.min(24, step - 6), Y = v => T + (top - v) * (base - T) / top, spots = [];
    svg.setAttribute('viewBox', `0 0 ${w} ${h}`); svg.setAttribute('height', h);
    [0, top / 2, top].forEach(v => svg.append(el('line', { class: 'ggl', x1: L, x2: w, y1: Y(v), y2: Y(v) }), el('text', { x: L - 8, y: Y(v) + 4, 'text-anchor': 'end' }, String(+v.toFixed(1)))));
    C.forEach((c, i) => { const x = L + step * i + (step - bw) / 2, y = Y(c.value), r = Math.min(4, base - y); let mark = null;
      if (c.value) { mark = el('path', { class: 'gb', d: `M${x} ${base}V${y + r}Q${x} ${y} ${x + r} ${y}H${x + bw - r}Q${x + bw} ${y} ${x + bw} ${y + r}V${base}Z` }); svg.append(mark); }
      if (i === 0 || i === C.length - 1) svg.append(el('text', { x: i ? w : L, y: h - 6, 'text-anchor': i ? 'end' : 'start' }, day(c.at)));
      spots.push({ x: x + bw / 2, y, top: T, base, mark }); });
    return spots;
  }, i => [String(C[i].value), o.unit, day(C[i].at)]);
};
const none = (host, title, text, link = '') => { host.innerHTML = `<div class="gbox gnone"><span class="tile">${ico('chart')}</span><b>${title}</b><p>${text}</p>${link}</div>`; };

/* ---------- Which graphs, for whom ---------- */
const num = v => v == null || v === '' || isNaN(+v) ? null : +v;
const weeks = (list, n = 8) => { const t = new Date(), mon = new Date(t.getFullYear(), t.getMonth(), t.getDate() - (t.getDay() + 6) % 7), at = i => new Date(mon.getFullYear(), mon.getMonth(), mon.getDate() - 7 * i);
  return Array.from({ length: n }, (_, k) => { const a = at(n - 1 - k), b = at(n - 2 - k); return { at: a, value: list.filter(d => d >= a && d < b).length }; }); };
const slot = box => { const d = document.createElement('div'); d.className = 'gslot'; d.style.display = 'contents'; box.appendChild(d); return d; };
const student = async (host, opt = {}) => {
  const [att, exams, scores, prog, classes] = await Promise.all([safe(() => store().myAttempts(), []), safe(() => store().listExams(), []), safe(() => store().myScores ? store().myScores() : [], []), safe(() => store().myProgress(), []), safe(() => store().listClasses(), [])]);
  const cls = id => classes.find(c => c.id === id), marks = [
    ...att.filter(a => num(a.percent) != null && a.submitted_at).map(a => { const x = exams.find(e => e.id === a.exam_id) || {}; return { at: a.submitted_at, value: +a.percent, name: x.title || 'Exam', subject: x.subject_id || (cls(x.class_id) || {}).subject_id }; }),
    ...scores.filter(s => s.assessment && num(s.score) != null && +s.assessment.max_points > 0).map(s => ({ at: s.assessment.due_on || s.updated_at || s.assessment.created_at, value: 100 * s.score / s.assessment.max_points, name: s.assessment.title, subject: (cls(s.assessment.class_id) || {}).subject_id, cls: (cls(s.assessment.class_id) || {}).name }))].filter(m => m.at);
  const labs = prog.filter(p => p.completed).map(p => new Date(p.last_at || p.first_at)).filter(d => !isNaN(d));
  if (!host.isConnected && host.dataset.seen) return; host.className = 'gsec'; host.innerHTML = '<div class="ggrid"></div>'; const g = host.firstChild;
  if (marks.length > 1) { const by = {}; marks.forEach(m => { const k = m.subject ? (ui.subj(m.subject) || {}).name || m.cls : m.cls; if (k) (by[k] = by[k] || []).push(m.value); });
    const rows = Object.entries(by).map(([name, v]) => ({ name, value: mean(v), sub: v.length === 1 ? '1 mark' : `${v.length} marks` })).sort((a, b) => b.value - a.value);
    line(slot(g), { title: 'Your marks over time', note: `Average ${pct(mean(marks.map(m => m.value)))}`, points: marks, cls: opt.short || (rows.length > 1) === !!labs.length ? 'wide' : '' });
    if (!opt.short && rows.length > 1) bars(slot(g), { title: 'Average by subject', rows });
  } else if (!opt.short) none(slot(g), 'Your marks over time', marks.length ? 'You have one mark. The graph starts with the second one.' : 'The graph starts when you have two marks from exams or from your school.');
  if (!opt.short && labs.length) columns(slot(g), { title: 'Labs you finished', note: 'By the week you last used them', unit: 'labs finished', cols: weeks(labs) });
  if (!g.children.length) host.remove(); };
// a parent's child: what the child overview already holds
const child = (host, o) => { const ex = (o.exams || []).filter(x => num(x.percent) != null && x.at), cl = (o.classes || []).filter(c => num(c.percent) != null); if (ex.length < 2 && cl.length < 2) { host.remove(); return; }
  host.className = 'gsec'; host.innerHTML = '<div class="ggrid"></div>'; const g = host.firstChild;
  if (ex.length > 1) line(slot(g), { title: 'Exams over time', note: ex.length < 5 ? '' : 'The latest 5', points: ex.map(x => ({ at: x.at, value: +x.percent, name: x.title })) });
  if (cl.length > 1) bars(slot(g), { title: 'Marks in each class', rows: cl.map(c => ({ name: c.name, value: +c.percent })).sort((a, b) => b.value - a.value) }); };
// a teacher: how each exam went, and how many students handed it in
const teacher = (host, exams, att) => { const rows = exams.map(e => { const a = att.filter(x => x.exam_id === e.id && num(x.percent) != null), best = {}; a.forEach(x => { best[x.user_id] = Math.max(best[x.user_id] || 0, +x.percent); }); const v = Object.values(best);
    return v.length ? { name: e.title, value: mean(v), sub: v.length === 1 ? '1 student' : `${v.length} students`, at: a.reduce((m, x) => String(x.submitted_at) > m ? String(x.submitted_at) : m, '') } : null; }).filter(Boolean).sort((a, b) => b.at.localeCompare(a.at)).slice(0, 6);
  if (rows.length < 2) { host.remove(); return; } host.className = 'gsec'; bars(host, { title: 'Average mark in each exam', note: 'Each student’s best try', rows }); };
STEM.graph = { line, bars, columns, none, student, child, teacher };
})();
