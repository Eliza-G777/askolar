/* Mathematics: calculus in motion. Tangent and slope, Riemann sums against the exact integral,
   and a car whose position, velocity and acceleration are f(t), f′(t) and f″(t). */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const FN = {
  poly: { name: 'Polynomial', show: (a, b, c, d) => `f(x) = ${kit.poly([a, b, c, d])}`, f: (x, a, b, c, d) => a * x ** 3 + b * x * x + c * x + d, d1: (x, a, b, c) => 3 * a * x * x + 2 * b * x + c, d2: (x, a, b) => 6 * a * x + 2 * b, F: (x, a, b, c, d) => a * x ** 4 / 4 + b * x ** 3 / 3 + c * x * x / 2 + d * x, labels: ['a (x³)', 'b (x²)', 'c (x)', 'd'] },
  sine: { name: 'Sine wave', show: (a, b, c) => `f(x) = ${kit.sum([[Math.abs(b) < 0.005 ? 0 : a, kit.coef(a) + `sin(${kit.arg(b)})`], [c, String(Math.abs(c))]])}`, f: (x, a, b, c) => a * Math.sin(b * x) + c, d1: (x, a, b) => a * b * Math.cos(b * x), d2: (x, a, b) => -a * b * b * Math.sin(b * x), F: (x, a, b, c) => (b ? -a / b * Math.cos(b * x) : 0) + c * x, labels: ['a (height)', 'b (frequency)', 'c (shift up)', '–'] },
  exp: { name: 'Exponential', show: (a, b, c) => `f(x) = ${kit.sum([[a, (kit.coef(a) + (Math.abs(b) < 0.005 ? '' : `e^(${kit.arg(b)})`)) || '1'], [c, String(Math.abs(c))]])}`, f: (x, a, b, c) => a * Math.exp(b * x) + c, d1: (x, a, b) => a * b * Math.exp(b * x), d2: (x, a, b) => a * b * b * Math.exp(b * x), F: (x, a, b, c) => (b ? a / b * Math.exp(b * x) : a * x) + c * x, labels: ['a', 'b (growth)', 'c (shift up)', '–'] },
  rat: { name: 'Rational (has an asymptote)', show: (a, b, c) => `f(x) = ${kit.sum([[a, `${String(Math.abs(a))} ÷ (${kit.shift('x', b) === 'x' ? 'x' : kit.shift('x', b)})`], [c, String(Math.abs(c))]])}`, f: (x, a, b, c) => Math.abs(x - b) < 1e-9 ? NaN : a / (x - b) + c, d1: (x, a, b) => -a / (x - b) ** 2, d2: (x, a, b) => 2 * a / (x - b) ** 3, F: (x, a, b, c) => a * Math.log(Math.abs(x - b)) + c * x, labels: ['a', 'b (asymptote at x = b)', 'c (shift up)', '–'], pole: (a, b) => b }
};
const DEF = { poly: [-1, 0, 3, 0], sine: [2, 1, 0, 0], exp: [1, 0.5, -1, 0], rat: [1, 1, 0, 0] };
SIMS.push({ id: 'calculus-motion', subject: 'math', position: 0, title: 'Calculus in motion', level: 'Grade 11–12',
  blurb: 'Drag a tangent along a curve, shade the area with Riemann rectangles, and drive a car whose position, speed and acceleration come from f, f′ and f″.',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['Function view', 'Car on a track'], aria: 'Graph of f(x) with tangent and Riemann rectangles', panel: `
      <label><b>Function</b><select class="fn">${Object.entries(FN).map(([k, v]) => `<option value="${k}">${v.name}</option>`).join('')}</select></label>
      <div class="mathbox fshow"></div>
      <div class="grid2 coefs">${['ca', 'cb', 'cc', 'cd'].map((k, i) => slider(k, '–', -3, 3, 0.25, 0, '')).join('')}</div>
      ${slider('xp', 'Point x (tangent)', -4, 4, 0.01, 0.5, '')}
      <div class="grid2"><label><b>Riemann method</b><select class="rm"><option value="L">Left</option><option value="R">Right</option><option value="M" selected>Midpoint</option><option value="T">Trapezoid</option></select></label>${slider('rn', 'Subintervals n', 2, 100, 1, 6, '')}</div>
      <div class="grid2">${slider('lo', 'From x =', -4, 4, 0.5, -1, '')}${slider('hi', 'To x =', -4, 4, 0.5, 2, '')}</div>
      <div class="checks"><label><input type="checkbox" class="ot" checked> Tangent line</label><label><input type="checkbox" class="od"> f′(x) curve</label><label><input type="checkbox" class="oa" checked> Area shading</label></div>
      <div class="stats"><div class="stat"><small>Slope f′(x)</small><b class="o-s">–</b></div><div class="stat"><small>f(x)</small><b class="o-f">–</b></div><div class="stat"><small>Riemann area</small><b class="o-r">–</b></div><div class="stat"><small>Exact integral</small><b class="o-e">–</b></div><div class="stat"><small>Error</small><b class="o-err">–</b></div><div class="stat"><small>f″(x)</small><b class="o-2">–</b></div></div>
      <div class="kgraphbox"><b class="note">f(x) and f′(x) side by side</b><canvas class="kgraph" aria-label="f and f prime"></canvas></div>
      <div class="row"><button type="button" class="btn y rec">Record point</button><button type="button" class="btn ghost home">Reset view</button></div>
      <div class="out msg" aria-live="polite"></div>` });
    const g = k => +$('.' + k, el).value, setv = (k, v) => { $('.' + k, el).value = v; $('.' + k + 'v', el).textContent = (+v).toFixed(k === 'xp' ? 2 : k === 'rn' ? 0 : 2).replace(/\.00$/, ''); };
    ['ca', 'cb', 'cc', 'cd', 'xp', 'rn', 'lo', 'hi'].forEach(k => $('.' + k, el).addEventListener('input', () => setv(k, g(k))));
    let kind = 'poly', view = 0, cam = { cx: 0, cy: 0, s: 50 }, carT = 0;
    const setFn = k => { kind = k; DEF[k].forEach((v, i) => setv(['ca', 'cb', 'cc', 'cd'][i], v)); FN[k].labels.forEach((l, i) => { const lab = $('.coefs', el).children[i]; lab.querySelector('b').firstChild.nodeValue = l; lab.hidden = l === '–'; }); };
    $('.fn', el).onchange = () => setFn($('.fn', el).value); setFn('poly'); ['xp', 'rn', 'lo', 'hi'].forEach(k => setv(k, g(k)));
    kit.views(el, ['Function view', 'Car on a track'], v => { view = v; carT = 0; });
    $('.home', el).onclick = () => { cam = { cx: 0, cy: 0, s: 50 }; };
    const log = kit.logger(el, ['x', 'f(x)', 'f′(x)', 'Riemann area', 'Exact area', 'Error (%)'], { name: 'calculus-points' });
    const C = () => [g('ca'), g('cb'), g('cc'), g('cd')];
    const f = x => FN[kind].f(x, ...C()), d1 = x => FN[kind].d1(x, ...C()), d2 = x => FN[kind].d2(x, ...C());
    const pole = () => FN[kind].pole ? FN[kind].pole(...C()) : null;
    const riemann = () => {
      const a = Math.min(g('lo'), g('hi')), b = Math.max(g('lo'), g('hi')), n = g('rn'), h = (b - a) / n, m = $('.rm', el).value; let s = 0; const rects = [];
      for (let i = 0; i < n; i++) { const x0 = a + i * h, x1 = x0 + h; let y;
        if (m === 'T') { y = (f(x0) + f(x1)) / 2; rects.push([x0, x1, f(x0), f(x1)]); } else { y = f(m === 'L' ? x0 : m === 'R' ? x1 : x0 + h / 2); rects.push([x0, x1, y, y]); }
        s += y * h; }
      return { a, b, s, rects };
    };
    const exact = (a, b) => { const p = pole(); if (p != null && p >= a && p <= b) return NaN; return FN[kind].F(b, ...C()) - FN[kind].F(a, ...C()); };
    const TARGET = x => 3 * x * x - 2; // velocity target for mission 3
    const mis = kit.missions(el, [
      { id: 'max', title: 'Find a local maximum, where f′(x) = 0', hint: 'Move the point to a hilltop: the tangent goes flat and f″(x) is negative.', check: s => Math.abs(s.s) < 0.03 && s.d2 < -0.05 },
      { id: 'err', title: 'Make the Riemann error smaller than 1%', hint: 'Increase n, or try a different method. Which method gets there with the smallest n?', check: s => isFinite(s.err) && Math.abs(s.ex) > 0.05 && s.err < 1 },
      { id: 'vel', title: 'Match the target velocity v(t) = 3t² − 2', hint: 'Car view, Polynomial: choose a, b, c so that f′(t) = 3at² + 2bt + c equals the dashed target.', check: s => s.kind === 'poly' && s.match }
    ], 'calculus-motion');
    $('.rec', el).onclick = () => { const x = g('xp'), R = riemann(), ex = exact(R.a, R.b); log.add([x.toFixed(2), isFinite(f(x)) ? f(x).toFixed(4) : 'undefined', isFinite(d1(x)) ? d1(x).toFixed(4) : 'undefined', R.s.toFixed(4), isFinite(ex) ? ex.toFixed(4) : 'undefined', isFinite(ex) && ex ? (Math.abs(R.s - ex) / Math.abs(ex) * 100).toFixed(2) : '–']); };
    // pan, zoom, drag the point
    const cv = $('.fig canvas', el); let drag = null;
    const toW = (px, py, w, h) => [(px - w / 2) / cam.s + cam.cx, -(py - h / 2) / cam.s + cam.cy];
    cv.addEventListener('pointerdown', e => { if (view) return; const r = cv.getBoundingClientRect(), [wx, wy] = toW(e.clientX - r.left, e.clientY - r.top, r.width, r.height), x = g('xp');
      drag = Math.abs(wx - x) * cam.s < 18 && Math.abs(wy - f(x)) * cam.s < 22 ? { pt: 1 } : { pan: 1, x: e.clientX, y: e.clientY, cx: cam.cx, cy: cam.cy }; cv.setPointerCapture(e.pointerId); });
    cv.addEventListener('pointermove', e => { if (!drag) return; const r = cv.getBoundingClientRect();
      if (drag.pt) { const [wx] = toW(e.clientX - r.left, e.clientY - r.top, r.width, r.height); setv('xp', clamp(Math.round(wx * 100) / 100, -4, 4)); }
      else { cam.cx = drag.cx - (e.clientX - drag.x) / cam.s; cam.cy = drag.cy + (e.clientY - drag.y) / cam.s; } });
    cv.addEventListener('pointerup', () => drag = null);
    cv.addEventListener('wheel', e => { if (view) return; e.preventDefault(); cam.s = clamp(cam.s * (e.deltaY < 0 ? 1.12 : 1 / 1.12), 8, 400); }, { passive: false });
    let lastMsg = '';
    return { frame(dt) {
      const x = g('xp'), y = f(x), s = d1(x), s2 = d2(x), R = riemann(), ex = exact(R.a, R.b), err = isFinite(ex) && ex ? Math.abs(R.s - ex) / Math.abs(ex) * 100 : NaN;
      $('.fshow', el).textContent = FN[kind].show(...C().map(v => +v.toFixed(2)));
      $('.o-s', el).textContent = isFinite(s) ? s.toFixed(3) : 'undefined'; $('.o-f', el).textContent = isFinite(y) ? y.toFixed(3) : 'undefined'; $('.o-2', el).textContent = isFinite(s2) ? s2.toFixed(3) : 'undefined';
      $('.o-r', el).textContent = isFinite(R.s) ? R.s.toFixed(4) : 'undefined'; $('.o-e', el).textContent = isFinite(ex) ? ex.toFixed(4) : 'undefined'; $('.o-err', el).textContent = isFinite(err) ? err.toFixed(2) + '%' : '–';
      const p = pole(), poleIn = p != null && p >= R.a && p <= R.b;
      kit.warn(el, p != null && Math.abs(x - p) < 0.02 ? `<b>Undefined:</b> at x = ${p} the bottom of the fraction is 0, and you cannot divide by zero. Near it, f(x) shoots towards +∞ on one side and −∞ on the other (a vertical asymptote).` : poleIn ? `<b>No exact area:</b> the interval crosses the asymptote at x = ${p}. The area there is infinite (an improper integral that does not converge), so the Riemann sum is meaningless.` : null);
      let match = false; if (kind === 'poly') { match = true; for (let t = -2; t <= 2; t += .25) if (Math.abs(d1(t) - TARGET(t)) > 0.15) { match = false; break; } }
      mis.check({ s, d2: s2, err, ex, kind, match });
      const m = Math.abs(s) < 0.03 ? (s2 < -0.05 ? 'The tangent is flat and f″ < 0: a local maximum (a hilltop).' : s2 > 0.05 ? 'The tangent is flat and f″ > 0: a local minimum (a valley).' : 'The tangent is flat here.') : `At x = ${x.toFixed(2)} the curve is ${s > 0 ? 'rising' : 'falling'}: the slope is ${s.toFixed(2)}.`;
      if (m !== lastMsg) { $('.msg', el).innerHTML = `<p>${m}</p><p class="note">Drag the point on the graph, drag empty space to move around, and scroll to zoom.</p>`; lastMsg = m; }
      const { c, w, h } = fit(cv); c.clearRect(0, 0, w, h); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      const SX = wx => w / 2 + (wx - cam.cx) * cam.s, SY = wy => h / 2 - (wy - cam.cy) * cam.s;
      const xmin = cam.cx - w / 2 / cam.s, xmax = cam.cx + w / 2 / cam.s;
      const curve = (fun, col, lw, dash) => { c.strokeStyle = col; c.lineWidth = lw; c.setLineDash(dash || []); c.beginPath(); let pen = false, prev = null;
        for (let px = 0; px <= w; px += 1.5) { const wx = xmin + px / cam.s, wy = fun(wx); const jump = prev != null && Math.abs(wy - prev) * cam.s > h * 1.5;
          if (!isFinite(wy) || jump || (p != null && prev != null && Math.sign(wx - p) !== Math.sign(wx - 1.5 / cam.s - p))) { pen = false; prev = isFinite(wy) ? wy : null; continue; }
          pen ? c.lineTo(px, SY(wy)) : c.moveTo(px, SY(wy)); pen = true; prev = wy; } c.stroke(); c.setLineDash([]); };
      if (view === 0) {
        // grid + axes
        const step = cam.s > 120 ? 0.5 : cam.s > 40 ? 1 : cam.s > 15 ? 2 : 5; c.lineWidth = 1; c.font = '11px system-ui,sans-serif'; c.fillStyle = T.mut; c.textAlign = 'center';
        for (let gx = Math.ceil(xmin / step) * step; gx <= xmax; gx += step) { c.strokeStyle = T.mut; c.globalAlpha = .15; c.beginPath(); c.moveTo(SX(gx), 0); c.lineTo(SX(gx), h); c.stroke(); c.globalAlpha = 1; if (Math.abs(gx) > 1e-9) c.fillText(+gx.toFixed(2), SX(gx), clamp(SY(0) + 14, 12, h - 4)); }
        const ymin = cam.cy - h / 2 / cam.s, ymax = cam.cy + h / 2 / cam.s; c.textAlign = 'right';
        for (let gy = Math.ceil(ymin / step) * step; gy <= ymax; gy += step) { c.strokeStyle = T.mut; c.globalAlpha = .15; c.beginPath(); c.moveTo(0, SY(gy)); c.lineTo(w, SY(gy)); c.stroke(); c.globalAlpha = 1; if (Math.abs(gy) > 1e-9) c.fillText(+gy.toFixed(2), clamp(SX(0) - 4, 24, w - 4), SY(gy) + 4); }
        c.strokeStyle = T.ink; c.lineWidth = 1.3; c.beginPath(); c.moveTo(0, SY(0)); c.lineTo(w, SY(0)); c.moveTo(SX(0), 0); c.lineTo(SX(0), h); c.stroke();
        // Riemann rectangles
        if ($('.oa', el).checked && !poleIn) R.rects.forEach(([x0, x1, y0, y1]) => { if (!isFinite(y0) || !isFinite(y1)) return; c.fillStyle = (y0 + y1) / 2 >= 0 ? 'rgba(61,111,230,.22)' : 'rgba(214,69,53,.22)'; c.strokeStyle = (y0 + y1) / 2 >= 0 ? 'rgba(61,111,230,.7)' : 'rgba(214,69,53,.7)'; c.lineWidth = 1; c.beginPath(); c.moveTo(SX(x0), SY(0)); c.lineTo(SX(x0), SY(y0)); c.lineTo(SX(x1), SY(y1)); c.lineTo(SX(x1), SY(0)); c.closePath(); c.fill(); c.stroke(); });
        if (p != null) { c.strokeStyle = '#d64535'; c.setLineDash([6, 5]); c.lineWidth = 1.5; c.beginPath(); c.moveTo(SX(p), 0); c.lineTo(SX(p), h); c.stroke(); c.setLineDash([]); c.fillStyle = '#d64535'; c.textAlign = 'left'; c.fillText(`x = ${p} (undefined)`, SX(p) + 6, 16); }
        if ($('.od', el).checked) curve(d1, '#2c9a59', 2, [6, 4]);
        curve(f, '#1b3a8c', 2.8);
        if ($('.ot', el).checked && isFinite(y) && isFinite(s)) { c.strokeStyle = '#e5483a'; c.lineWidth = 2; c.beginPath(); c.moveTo(SX(x - 3), SY(y - 3 * s)); c.lineTo(SX(x + 3), SY(y + 3 * s)); c.stroke(); }
        if (isFinite(y)) { c.fillStyle = '#e5483a'; c.beginPath(); c.arc(SX(x), SY(y), 7, 0, 7); c.fill(); c.strokeStyle = '#fff'; c.lineWidth = 2; c.stroke(); c.fillStyle = T.ink; c.textAlign = 'left'; c.font = '12px system-ui'; c.fillText(`(${x.toFixed(2)}, ${y.toFixed(2)})  slope ${s.toFixed(2)}`, SX(x) + 10, SY(y) - 10); }
        c.textAlign = 'left'; c.font = '12px system-ui'; let lx = 12; [['#1b3a8c', 'f(x)'], ['#2c9a59', "f′(x)"], ['#e5483a', 'tangent'], ['rgba(61,111,230,.6)', `${({ L: 'left', R: 'right', M: 'midpoint', T: 'trapezoid' })[$('.rm', el).value]} sum, n = ${g('rn')}`]].forEach(([col, t]) => { c.fillStyle = col; c.fillRect(lx, h - 18, 14, 4); c.fillStyle = T.ink; c.fillText(t, lx + 18, h - 12); lx += c.measureText(t).width + 34; });
      } else {
        // car whose position is f(t), velocity f′(t), acceleration f″(t), for t from the lower to the upper limit
        const a = R.a, b = R.b; carT += dt / 4 * (b - a); if (carT > b - a) carT = 0; const t = a + carT;
        let lo = Infinity, hi = -Infinity; for (let q = a; q <= b; q += (b - a) / 100) { const v = f(q); if (isFinite(v)) { lo = Math.min(lo, v); hi = Math.max(hi, v); } } if (hi - lo < 1) { hi += .5; lo -= .5; }
        const TX = v => 50 + (v - lo) / (hi - lo) * (w - 100), ty = h * .28;
        c.fillStyle = '#4b5563'; c.fillRect(30, ty + 18, w - 60, 10); c.fillStyle = '#f2b705'; for (let px = 40; px < w - 40; px += 30) c.fillRect(px, ty + 22, 14, 2);
        c.fillStyle = T.mut; c.font = '11px system-ui'; c.textAlign = 'center'; for (let i = 0; i <= 4; i++) { const v = lo + (hi - lo) * i / 4; c.fillText((Math.abs(v) < 0.05 ? 0 : v).toFixed(1), TX(v), ty + 44); }
        const pos = f(t), vel = d1(t), acc = d2(t);
        if (isFinite(pos)) { const cx = TX(pos); c.save(); c.translate(cx, ty); if (vel < 0) c.scale(-1, 1); c.fillStyle = '#d64535'; c.beginPath(); c.roundRect(-26, -6, 52, 18, 6); c.fill(); c.fillStyle = '#b91c1c'; c.beginPath(); c.roundRect(-12, -18, 26, 14, 5); c.fill(); c.fillStyle = '#111827'; c.beginPath(); c.arc(-15, 14, 6, 0, 7); c.arc(15, 14, 6, 0, 7); c.fill(); c.restore();
          const arr = (len, col, y, lab) => { c.strokeStyle = col; c.fillStyle = col; c.lineWidth = 3; c.beginPath(); c.moveTo(cx, y); c.lineTo(cx + len, y); c.stroke(); c.beginPath(); c.moveTo(cx + len, y); c.lineTo(cx + len - Math.sign(len) * 8, y - 5); c.lineTo(cx + len - Math.sign(len) * 8, y + 5); c.fill(); c.font = 'bold 12px system-ui'; c.textAlign = 'left'; c.fillText(lab, cx + len + (len >= 0 ? 6 : -60), y + 4); };
          arr(clamp(vel * 12, -160, 160), '#2c9a59', ty - 34, 'v ' + vel.toFixed(2)); arr(clamp(acc * 8, -160, 160), '#7a4fd6', ty - 52, 'a ' + acc.toFixed(2)); }
        // three synced graphs
        const gh = (h * .62 - 30) / 3, gx = 50, gw = w - 70, rows = [['position f(t)', f, '#1b3a8c'], ['velocity f′(t)', d1, '#2c9a59'], ['acceleration f″(t)', d2, '#7a4fd6']];
        rows.forEach(([name, fun, col], i) => { const y0 = h * .38 + i * (gh + 10), pts = []; for (let q = a; q <= b + 1e-9; q += (b - a) / 120) pts.push([q, fun(q)]);
          const extra = i === 1 && kind === 'poly' ? [{ pts: pts.map(([q]) => [q, TARGET(q)]), color: '#e9a400', dash: [6, 4], width: 2 }] : [];
          const vals = pts.concat(extra.length ? extra[0].pts : []).map(q => q[1]).filter(isFinite); let mn = Math.min(...vals), mx = Math.max(...vals); if (mx - mn < .5) { mx += .25; mn -= .25; }
          kit.plot(c, gx, y0, gw, gh - 14, { xr: [a, b], yr: [mn, mx], yl: '', xticks: 4, yticks: 2, series: [{ pts, color: col, width: 2.2 }, ...extra], marks: [{ x: t, y: fun(t), color: col, r: 4 }] });
          c.fillStyle = col; c.font = 'bold 12px system-ui'; c.textAlign = 'left'; c.fillText(name + (i === 1 && kind === 'poly' ? '   (dashed: target 3t² − 2)' : ''), gx + 6, y0 + 14); });
        c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText(`t = ${t.toFixed(2)}`, 12, 18);
      }
      // side graph f and f′
      const G = fit($('.kgraph', el)); G.c.clearRect(0, 0, G.w, G.h); const pts = [], dpts = []; for (let q = -4; q <= 4; q += .04) { pts.push([q, f(q)]); dpts.push([q, d1(q)]); }
      const vv = pts.concat(dpts).map(q => q[1]).filter(v => isFinite(v) && Math.abs(v) < 50); const mn = Math.max(-20, Math.min(...vv)), mx = Math.min(20, Math.max(...vv));
      kit.plot(G.c, 36, 8, G.w - 46, G.h - 40, { xr: [-4, 4], yr: [Math.floor(mn), Math.ceil(mx) || 1], xl: 'x', yl: '', series: [{ pts, color: '#1b3a8c' }, { pts: dpts, color: '#2c9a59', dash: [5, 4] }], marks: [{ x, y: s, color: '#2c9a59' }, { x, y, color: '#e5483a' }], vline: x });
    } };
  } });
})();
