/* Mathematics: advanced calculus lab.
   1. Area and volume: shade the area under a curve and spin it round the x-axis to make a solid (volume of revolution).
   2. Series: watch Taylor polynomials wrap around sin x, cos x and eˣ, one term at a time.
   3. Slope fields: draw the direction field of a differential equation and trace solutions (exact and Euler steps). */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
const simpson = (f, a, b, n = 400) => { if (a === b) return 0; const h = (b - a) / n; let s = f(a) + f(b); for (let i = 1; i < n; i++) s += (i % 2 ? 4 : 2) * f(a + i * h); return s * h / 3; };
const r4 = v => +v.toFixed(4);
// Area / volume functions. F = antiderivative of f, G = antiderivative of f² (for the exact steps)
const AF = {
  x2: { name: 'y = x²', f: x => x * x, F: x => x ** 3 / 3, G: x => x ** 5 / 5, Fs: 'x³/3', Gs: 'x⁵/5', f2s: 'x⁴', dom: [-2, 3] },
  x: { name: 'y = x', f: x => x, F: x => x * x / 2, G: x => x ** 3 / 3, Fs: 'x²/2', Gs: 'x³/3', f2s: 'x²', dom: [-2, 3] },
  sqrt: { name: 'y = √x', f: x => Math.sqrt(Math.max(0, x)), F: x => 2 / 3 * Math.max(0, x) ** 1.5, G: x => x * x / 2, Fs: '(2/3)x^(3/2)', Gs: 'x²/2', f2s: 'x', dom: [0, 4] },
  sin: { name: 'y = sin x', f: Math.sin, F: x => -Math.cos(x), G: x => x / 2 - Math.sin(2 * x) / 4, Fs: '−cos x', Gs: 'x/2 − sin(2x)/4', f2s: 'sin²x', dom: [0, 6.3] },
  exp: { name: 'y = e^(−x)', f: x => Math.exp(-x), F: x => -Math.exp(-x), G: x => -Math.exp(-2 * x) / 2, Fs: '−e^(−x)', Gs: '−e^(−2x)/2', f2s: 'e^(−2x)', dom: [0, 4] },
  inv: { name: 'y = 1/x', f: x => 1 / x, F: x => Math.log(x), G: x => -1 / x, Fs: 'ln x', Gs: '−1/x', f2s: '1/x²', dom: [0.5, 5] }
};
// Taylor series about 0
const TS = {
  sin: { name: 'sin x', f: Math.sin, term: k => k % 2 ? ((k - 1) / 2 % 2 ? -1 : 1) / fact(k) : 0, tex: k => k % 2 ? `${(k - 1) / 2 % 2 ? '−' : '+'} x${sup(k)}/${k}!` : '' },
  cos: { name: 'cos x', f: Math.cos, term: k => k % 2 ? 0 : (k / 2 % 2 ? -1 : 1) / fact(k), tex: k => k % 2 ? '' : `${k / 2 % 2 ? '−' : '+'} ${k ? `x${sup(k)}/${k}!` : '1'}` },
  exp: { name: 'eˣ', f: Math.exp, term: k => 1 / fact(k), tex: k => `+ ${k ? `x${sup(k)}/${k}!` : '1'}` }
};
function fact(n) { let r = 1; for (let i = 2; i <= n; i++) r *= i; return r; }
function sup(k) { return k === 1 ? '' : String(k).replace(/\d/g, d => '⁰¹²³⁴⁵⁶⁷⁸⁹'[d]); }
// Differential equations dy/dx = f(x, y), with exact solutions where simple
const DE = {
  grow: { name: 'dy/dx = y (growth)', f: (x, y) => y, exact: (x0, y0) => x => y0 * Math.exp(x - x0), why: 'The slope equals the height: the bigger y is, the faster it grows. Solution y = C·eˣ.' },
  decay: { name: 'dy/dx = −0.5y (decay, cooling)', f: (x, y) => -0.5 * y, exact: (x0, y0) => x => y0 * Math.exp(-0.5 * (x - x0)), why: 'Like a cup of tea cooling: the hotter it is, the faster it cools. Solution y = C·e^(−0.5x).' },
  logistic: { name: 'dy/dx = y(1 − y) (logistic)', f: (x, y) => y * (1 - y), exact: (x0, y0) => x => y0 <= 0 ? y0 : 1 / (1 + (1 / y0 - 1) * Math.exp(-(x - x0))), why: 'Growth that slows down near a limit of 1, like a population running out of food. Solutions level off at y = 1.' },
  xminy: { name: 'dy/dx = x − y', f: (x, y) => x - y, exact: (x0, y0) => x => x - 1 + (y0 - x0 + 1) * Math.exp(-(x - x0)), why: 'Every solution gets pulled towards the line y = x − 1.' },
  circle: { name: 'dy/dx = −x/y (circles)', f: (x, y) => Math.abs(y) < 1e-6 ? NaN : -x / y, exact: null, why: 'Solutions are circles x² + y² = r²: the slope is always at right angles to the radius.' },
  xx: { name: 'dy/dx = x', f: (x) => x, exact: (x0, y0) => x => y0 + (x * x - x0 * x0) / 2, why: 'The slope only depends on x, so every solution is the same parabola y = x²/2 + C, moved up or down.' }
};
SIMS.push({ id: 'advanced-calculus', subject: 'math', position: 2, title: 'Advanced calculus: integrals, series and slope fields', level: 'Grade 12+',
  blurb: 'Find areas under curves and spin them into solids (volume of revolution). Watch polynomials wrap around sin x, cos x and eˣ term by term. Draw slope fields and trace solutions to differential equations.',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['Area and volume', 'Series', 'Slope fields'], aria: 'Calculus graph', panel: `
      <div class="pv pv0">
        <label><b>Curve</b><select class="af">${Object.entries(AF).map(([k, v]) => `<option value="${k}">${E(v.name)}</option>`).join('')}</select></label>
        <div class="grid2">${slider('aa', 'From x = a', -2, 5, 0.1, 0, '')}${slider('bb', 'To x = b', -2, 5, 0.1, 1, '')}</div>
        ${slider('spin', 'Spin round the x-axis', 0, 360, 1, 0, '°')}
        <div class="stats"><div class="stat"><small>Area ∫f dx</small><b class="o-area">–</b></div><div class="stat"><small>Volume π∫f² dx</small><b class="o-vol">–</b></div></div>
        <div class="steps mathbox o-steps"></div>
        <div class="grid2"><label><b>Your answer for the volume</b><input class="ans" inputmode="decimal" placeholder="e.g. 0.628"></label><div class="row" style="align-items:end"><button type="button" class="btn ghost sm chk">Check</button></div></div>
      </div>
      <div class="pv pv1" hidden>
        <label><b>Function</b><select class="tf">${Object.entries(TS).map(([k, v]) => `<option value="${k}">${v.name}</option>`).join('')}</select></label>
        ${slider('tn', 'Number of terms (degree)', 0, 15, 1, 3, '')}${slider('tx', 'Check at x =', -6, 6, 0.1, 2, '')}
        <div class="mathbox o-poly"></div>
        <div class="stats"><div class="stat"><small>Exact</small><b class="o-ex">–</b></div><div class="stat"><small>Polynomial</small><b class="o-ap">–</b></div><div class="stat"><small>Error</small><b class="o-er">–</b></div></div>
        <div class="row tight"><button type="button" class="btn ghost sm tplay">▶ Add terms one by one</button></div>
      </div>
      <div class="pv pv2" hidden>
        <label><b>Differential equation</b><select class="de">${Object.entries(DE).map(([k, v]) => `<option value="${k}">${E(v.name)}</option>`).join('')}</select></label>
        <p class="note o-why"></p>
        ${slider('eh', 'Euler step size h', 0.05, 1, 0.05, 0.5, '')}
        <div class="checks"><label><input type="checkbox" class="oeu" checked> Show Euler’s method (straight steps)</label></div>
        <p class="note">Click the graph to start a solution curve there. Click again for more.</p>
        <div class="row tight"><button type="button" class="btn ghost sm declr">Clear curves</button></div>
        <div class="mathbox o-de"></div>
      </div>
      <div class="row"><button type="button" class="btn y rec">Record</button></div>
      <div class="out msg" aria-live="polite"></div>` });
    const g = k => +$('.' + k, el).value, setv = (k, v, d = 1) => { $('.' + k, el).value = v; $('.' + k + 'v', el).textContent = (+v).toFixed(d).replace(/\.0$/, '') + (k === 'spin' ? '°' : ''); };
    [['aa', 1], ['bb', 1], ['spin', 0], ['tn', 0], ['tx', 1], ['eh', 2]].forEach(([k, d]) => $('.' + k, el).addEventListener('input', () => setv(k, g(k), d)));
    let view = 0; kit.views(el, ['Area and volume', 'Series', 'Slope fields'], v => { view = v; el.querySelectorAll('.pv').forEach((p, i) => p.hidden = i !== v); msg(); });
    const log = kit.logger(el, ['Tool', 'Setting', 'Value 1', 'Value 2', 'Value 3'], { name: 'advanced-calculus' });
    const flags = {};
    const mis = kit.missions(el, [
      { id: 'vol', title: 'Find the volume of revolution for y = x² from 0 to 1', hint: 'Work it out on paper: V = π∫₀¹ (x²)² dx. Type your answer and press Check. (Answer to 2 decimal places.)', check: () => flags.vol },
      { id: 'ser', title: 'Approximate sin(2) with an error below 0.001 using as few terms as possible', hint: 'Series view. Watch the error shrink as you add terms.', check: () => flags.ser },
      { id: 'lim', title: 'Show that logistic solutions level off at y = 1', hint: 'Slope fields: pick the logistic equation and start one curve below 1 and one above 1.', check: () => flags.lo && flags.hi }
    ], 'advanced-calculus');
    // ---- area / volume
    $('.af', el).onchange = () => { const d = AF[$('.af', el).value].dom; ['aa', 'bb'].forEach(k => { $('.' + k, el).min = d[0]; $('.' + k, el).max = d[1]; }); setv('aa', clamp(g('aa'), d[0], d[1])); setv('bb', clamp(g('bb'), d[0], d[1])); };
    const areaVals = () => { const F = AF[$('.af', el).value], a = g('aa'), b = g('bb'); return { F, a, b, A: simpson(F.f, a, b), V: Math.PI * simpson(x => F.f(x) ** 2, a, b) }; };
    $('.chk', el).onclick = () => { const v = parseFloat(String($('.ans', el).value).replace(',', '.')), { F, a, b, V } = areaVals(); if (!isFinite(v)) { STEM.ui.toast('Type a number first'); return; }
      const ok = Math.abs(v - V) <= Math.max(0.006, Math.abs(V) * 0.01);
      if ($('.af', el).value === 'x2' && a === 0 && b === 1 && ok) flags.vol = 1;
      msg(ok ? `<p class="eq">✓ Correct: V = ${r4(V)}</p>` : `<p class="eq">Not yet. Hint: square the function first: f(x)² = ${E(F.f2s)}. Then integrate and multiply by π.</p>`); if (STEM.sound) STEM.sound.play(ok ? 'ding' : 'click'); };
    // ---- series
    let playing = false, playT = 0;
    $('.tplay', el).onclick = () => { playing = true; playT = 0; setv('tn', 0, 0); };
    const taylor = (k, N, x) => { let s = 0; for (let i = 0; i <= N; i++) s += TS[k].term(i) * x ** i; return s; };
    // ---- slope fields
    let curves = [], cam = { s: 50 };
    $('.declr', el).onclick = () => { curves = []; };
    $('.de', el).onchange = () => { curves = []; msg(); };
    const cv = $('.fig canvas', el);
    cv.addEventListener('click', e => { if (view !== 2) return; const r = cv.getBoundingClientRect(), x = (e.clientX - r.left - r.width / 2) / cam.s, y = -(e.clientY - r.top - r.height / 2) / cam.s; curves.push({ x0: +x.toFixed(2), y0: +y.toFixed(2), k: $('.de', el).value });
      if ($('.de', el).value === 'logistic') { if (y > 0.05 && y < 0.95) flags.lo = 1; if (y > 1.05) flags.hi = 1; } STEM.markTried('advanced-calculus'); if (STEM.sound) STEM.sound.play('pop'); });
    $('.rec', el).onclick = () => {
      if (view === 0) { const { F, a, b, A, V } = areaVals(); log.add(['Area & volume', `${F.name}, x = ${a} to ${b}`, `area ${r4(A)}`, `volume ${r4(V)}`, '']); }
      else if (view === 1) { const k = $('.tf', el).value, N = g('tn'), x = g('tx'), ex = TS[k].f(x), ap = taylor(k, N, x); log.add(['Series', `${TS[k].name}, degree ${N}`, `x = ${x}`, `poly ${r4(ap)}`, `error ${Math.abs(ex - ap).toExponential(2)}`]); }
      else { const d = DE[$('.de', el).value]; log.add(['Slope field', d.name, `${curves.length} curves`, `h = ${g('eh')}`, '']); }
    };
    let lastMsg = '';
    function msg(t) {
      const m = t || (view === 0 ? '<p>The area is the sum of thin rectangles; the volume is the sum of thin discs, each with area π·y². Spin the shape to see the solid.</p>'
        : view === 1 ? '<p>Each new term bends the polynomial to match the curve further from x = 0. Near 0, a few terms are enough; far away you need many.</p>'
        : `<p>${E(DE[$('.de', el).value].why)}</p>`);
      if (m !== lastMsg) { $('.msg', el).innerHTML = m; lastMsg = m; }
    }
    msg();
    return { frame(dt) {
      mis.check({});
      const { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      const axes = (ox, oy, s, xr, yr) => { c.strokeStyle = T.mut; c.globalAlpha = .25; c.lineWidth = 1; for (let x = Math.ceil(xr[0]); x <= xr[1]; x++) { c.beginPath(); c.moveTo(ox + x * s, 0); c.lineTo(ox + x * s, h); c.stroke(); } for (let y = Math.ceil(yr[0]); y <= yr[1]; y++) { c.beginPath(); c.moveTo(0, oy - y * s); c.lineTo(w, oy - y * s); c.stroke(); } c.globalAlpha = 1; c.strokeStyle = T.ink; c.beginPath(); c.moveTo(0, oy); c.lineTo(w, oy); c.moveTo(ox, 0); c.lineTo(ox, h); c.stroke();
        c.fillStyle = T.mut; c.font = '11px system-ui'; c.textAlign = 'center'; for (let x = Math.ceil(xr[0]); x <= xr[1]; x++) if (x) c.fillText(x, ox + x * s, oy + 14); c.textAlign = 'right'; for (let y = Math.ceil(yr[0]); y <= yr[1]; y++) if (y) c.fillText(y, ox - 4, oy - y * s + 4); };
      const curve = (fn, ox, oy, s, x0, x1, col, wd = 2.5, dash) => { c.strokeStyle = col; c.lineWidth = wd; c.setLineDash(dash || []); c.beginPath(); let pen = false; for (let px = Math.max(0, ox + x0 * s); px <= Math.min(w, ox + x1 * s); px += 2) { const x = (px - ox) / s, y = fn(x); if (!isFinite(y) || Math.abs(y) > 1e3) { pen = false; continue; } const py = oy - y * s; pen ? c.lineTo(px, py) : c.moveTo(px, py); pen = true; } c.stroke(); c.setLineDash([]); };
      if (view === 0) {
        const { F, a, b, A, V } = areaVals(), lo = Math.min(a, b), hi = Math.max(a, b), spin = g('spin') * Math.PI / 180;
        $('.o-area', el).textContent = r4(A); $('.o-vol', el).textContent = r4(V);
        const exA = F.F(b) - F.F(a), exV = Math.PI * (F.G(b) - F.G(a));
        $('.o-steps', el).innerHTML = `<b>Area</b> = ∫<sub>${a}</sub><sup>${b}</sup> ${E(F.name.slice(4))} dx = [${E(F.Fs)}]<sub>${a}</sub><sup>${b}</sup> = <b>${r4(exA)}</b><br><b>Volume</b> = π∫<sub>${a}</sub><sup>${b}</sup> (${E(F.name.slice(4))})² dx = π∫ ${E(F.f2s)} dx = π[${E(F.Gs)}]<sub>${a}</sub><sup>${b}</sup> = <b>${r4(exV)}</b>`;
        const d = F.dom, s = clamp(Math.min(w / (d[1] - d[0] + 2), h / 5), 30, 120), ox = (1 - d[0]) * s * 0.9, oy = h * 0.55;
        axes(ox, oy, s, [d[0] - 1, (w - ox) / s], [-(h - oy) / s, oy / s]);
        // area
        c.fillStyle = 'rgba(61,111,230,.25)'; c.beginPath(); c.moveTo(ox + lo * s, oy); for (let x = lo; x <= hi + 1e-9; x += (hi - lo) / 120 || 1) c.lineTo(ox + x * s, oy - F.f(x) * s); c.lineTo(ox + hi * s, oy); c.fill();
        // solid of revolution: discs seen at an angle, opened by the spin slider
        if (spin > 0) { const n = 28; for (let i = 0; i <= n; i++) { const x = lo + (hi - lo) * i / n, r = Math.abs(F.f(x)) * s, px = ox + x * s; c.strokeStyle = `rgba(44,154,89,${.35 + .4 * (i % 4 === 0)})`; c.lineWidth = 1.2; c.beginPath(); c.ellipse(px, oy, Math.max(1, r * 0.28), r, 0, -Math.PI / 2, -Math.PI / 2 + spin); c.stroke(); }
          c.strokeStyle = '#2c9a59'; c.lineWidth = 2; c.beginPath(); for (let i = 0; i <= 60; i++) { const x = lo + (hi - lo) * i / 60, y = -F.f(x) * Math.cos(spin); i ? c.lineTo(ox + x * s, oy - y * s) : c.moveTo(ox + x * s, oy - y * s); } c.stroke(); }
        curve(F.f, ox, oy, s, d[0], (w - ox) / s, '#3d6fe6');
        c.fillStyle = T.ink; c.font = 'bold 14px system-ui'; c.textAlign = 'left'; c.fillText(F.name, 12, 22);
      } else if (view === 1) {
        const k = $('.tf', el).value, x0 = g('tx');
        if (playing) { playT += dt; if (playT > 0.7) { playT = 0; const nx = g('tn') + 1; setv('tn', nx, 0); if (STEM.sound) STEM.sound.play('pop'); if (nx >= 13) playing = false; } }
        const N = g('tn'), s = clamp(w / 16, 24, 70), ox = w / 2, oy = h / 2;
        axes(ox, oy, s, [-ox / s, ox / s], [-oy / s, oy / s]);
        curve(TS[k].f, ox, oy, s, -ox / s, ox / s, '#3d6fe6', 3);
        curve(x => taylor(k, N, x), ox, oy, s, -ox / s, ox / s, '#e5483a', 2.5, [6, 4]);
        const ex = TS[k].f(x0), ap = taylor(k, N, x0), err = Math.abs(ex - ap);
        c.strokeStyle = T.mut; c.setLineDash([3, 3]); c.beginPath(); c.moveTo(ox + x0 * s, 0); c.lineTo(ox + x0 * s, h); c.stroke(); c.setLineDash([]);
        $('.o-ex', el).textContent = r4(ex); $('.o-ap', el).textContent = Math.abs(ap) > 1e5 ? ap.toExponential(2) : r4(ap); $('.o-er', el).textContent = err < 1e-4 ? err.toExponential(1) : r4(err);
        const terms = []; for (let i = 0; i <= N; i++) { const t = TS[k].tex(i); if (t) terms.push(t); }
        $('.o-poly', el).innerHTML = `${TS[k].name} ≈ ${E(terms.join(' ').replace(/^\+ /, '').replace(/^− /, '−')) || '0'}`;
        if (k === 'sin' && Math.abs(x0 - 2) < 0.05 && err < 0.001 && N <= 9) flags.ser = 1;
        c.fillStyle = '#3d6fe6'; c.font = 'bold 13px system-ui'; c.textAlign = 'left'; c.fillText(`— ${TS[k].name}`, 12, 22); c.fillStyle = '#e5483a'; c.fillText(`- - polynomial, degree ${N}`, 12, 40);
      } else {
        const d = DE[$('.de', el).value], s = cam.s = clamp(Math.min(w, h) / 9, 30, 70), ox = w / 2, oy = h / 2, xr = ox / s, yr = oy / s;
        axes(ox, oy, s, [-xr, xr], [-yr, yr]);
        // direction field
        c.strokeStyle = T.mut; c.lineWidth = 1.3; const step = 0.5;
        for (let x = -Math.floor(xr / step) * step; x <= xr; x += step) for (let y = -Math.floor(yr / step) * step; y <= yr; y += step) { const m = d.f(x, y); if (!isFinite(m)) continue; const a = Math.atan(m), L = 0.18 * s; c.beginPath(); c.moveTo(ox + x * s - Math.cos(a) * L, oy - y * s + Math.sin(a) * L); c.lineTo(ox + x * s + Math.cos(a) * L, oy - y * s - Math.sin(a) * L); c.stroke(); }
        const hh = g('eh'), info = [];
        curves.filter(q => q.k === $('.de', el).value).forEach((q, i) => {
          // accurate curve (RK4, both directions)
          const rk = dir => { let x = q.x0, y = q.y0; const pts = [[x, y]], hs = 0.02 * dir; for (let n = 0; n < 900; n++) { const k1 = d.f(x, y), k2 = d.f(x + hs / 2, y + hs / 2 * k1), k3 = d.f(x + hs / 2, y + hs / 2 * k2), k4 = d.f(x + hs, y + hs * k3); const ny = y + hs / 6 * (k1 + 2 * k2 + 2 * k3 + k4); if (!isFinite(ny) || Math.abs(ny) > yr * 3) break; x += hs; y = ny; pts.push([x, y]); if (Math.abs(x) > xr) break; } return pts; };
          const pts = rk(-1).reverse().concat(rk(1)); c.strokeStyle = '#3d6fe6'; c.lineWidth = 2.5; c.beginPath(); pts.forEach((p, j) => j ? c.lineTo(ox + p[0] * s, oy - p[1] * s) : c.moveTo(ox + p[0] * s, oy - p[1] * s)); c.stroke();
          // Euler forward
          if ($('.oeu', el).checked) { let x = q.x0, y = q.y0; c.strokeStyle = '#e5483a'; c.fillStyle = '#e5483a'; c.lineWidth = 1.8; c.beginPath(); c.moveTo(ox + x * s, oy - y * s); for (let n = 0; n < 60 && x < xr; n++) { const m = d.f(x, y); if (!isFinite(m)) break; y += hh * m; x += hh; if (Math.abs(y) > yr * 3) break; c.lineTo(ox + x * s, oy - y * s); } c.stroke(); }
          c.fillStyle = T.ink; c.beginPath(); c.arc(ox + q.x0 * s, oy - q.y0 * s, 4, 0, 7); c.fill();
          if (i < 3 && d.exact) { const ex = d.exact(q.x0, q.y0); let x = q.x0, y = q.y0; for (let n = 0; n < Math.round(1 / hh); n++) { y += hh * d.f(x, y); x += hh; } info.push(`From (${q.x0}, ${q.y0}): at x = ${r4(q.x0 + 1)}, exact y = ${r4(ex(q.x0 + 1))}, Euler with h = ${hh} gives ${r4(y)}`); }
        });
        $('.o-de', el).innerHTML = info.length ? info.map(E).join('<br>') + '<br><small>Smaller steps make Euler’s method closer to the exact curve.</small>' : 'Click the graph to start a solution.';
        c.fillStyle = T.ink; c.font = 'bold 14px system-ui'; c.textAlign = 'left'; c.fillText(d.name, 12, 22); c.font = '12px system-ui'; c.fillStyle = '#3d6fe6'; c.fillText('— exact solution', 12, 40); c.fillStyle = '#e5483a'; c.fillText('— Euler steps', 12, 56);
      }
    } };
  } });
})();
