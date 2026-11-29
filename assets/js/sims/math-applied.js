/* Mathematics: applied maths and modelling.
   1. 3D Geometry & Surface Area Explorer: fold and unfold solids into their nets; surface area and volume step by step.
   2. Probability & Statistics Sandbox: coins, dice and spinners; live distributions; fit a line to real data.
   3. Vectors & Trigonometry Visualizer: add force vectors, see components, and make waves interfere. */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
const r2 = v => +(+v).toFixed(2);
const SOLIDS = {
  cube: { name: 'Cube', dims: ['a'], area: d => 6 * d.a ** 2, vol: d => d.a ** 3, aS: d => `6a² = 6 × ${d.a}²`, vS: d => `a³ = ${d.a}³` },
  cuboid: { name: 'Cuboid (box)', dims: ['l', 'w', 'h'], area: d => 2 * (d.l * d.w + d.l * d.h + d.w * d.h), vol: d => d.l * d.w * d.h, aS: d => `2(lw + lh + wh) = 2(${d.l}×${d.w} + ${d.l}×${d.h} + ${d.w}×${d.h})`, vS: d => `l × w × h = ${d.l} × ${d.w} × ${d.h}` },
  pyramid: { name: 'Square pyramid', dims: ['a', 'h'], area: d => d.a ** 2 + 2 * d.a * Math.hypot(d.a / 2, d.h), vol: d => d.a ** 2 * d.h / 3, aS: d => `a² + 4 × ½ × a × slant, slant = √((a/2)² + h²) = ${r2(Math.hypot(d.a / 2, d.h))}`, vS: d => `⅓ × a² × h = ⅓ × ${d.a}² × ${d.h}` },
  prism: { name: 'Triangular prism', dims: ['a', 'l'], area: d => 2 * (Math.sqrt(3) / 4 * d.a ** 2) + 3 * d.a * d.l, vol: d => Math.sqrt(3) / 4 * d.a ** 2 * d.l, aS: d => `2 × (√3/4)a² + 3 × a × l (equilateral ends)`, vS: d => `end area × length = (√3/4) × ${d.a}² × ${d.l}` },
  cylinder: { name: 'Cylinder', dims: ['r', 'h'], area: d => 2 * Math.PI * d.r ** 2 + 2 * Math.PI * d.r * d.h, vol: d => Math.PI * d.r ** 2 * d.h, aS: d => `2πr² + 2πrh = 2π×${d.r}² + 2π×${d.r}×${d.h}`, vS: d => `πr²h = π × ${d.r}² × ${d.h}` },
  cone: { name: 'Cone', dims: ['r', 'h'], area: d => Math.PI * d.r ** 2 + Math.PI * d.r * Math.hypot(d.r, d.h), vol: d => Math.PI * d.r ** 2 * d.h / 3, aS: d => `πr² + πrℓ, slant ℓ = √(r² + h²) = ${r2(Math.hypot(d.r, d.h))}`, vS: d => `⅓πr²h = ⅓ × π × ${d.r}² × ${d.h}` }
};
const DIMNAME = { a: 'Side a', l: 'Length l', w: 'Width w', h: 'Height h', r: 'Radius r' };
const DATASETS = {
  arm: { name: 'Height vs arm span (cm)', xl: 'Height (cm)', yl: 'Arm span (cm)', data: '150,148\n155,156\n158,157\n160,163\n163,161\n165,167\n168,166\n170,172\n172,171\n175,178\n178,176\n182,184' },
  study: { name: 'Study hours vs test score', xl: 'Hours of study', yl: 'Score (%)', data: '0,35\n1,42\n1,48\n2,50\n3,58\n3,55\n4,64\n5,66\n5,72\n6,74\n7,80\n8,83' },
  temp: { name: 'Altitude vs temperature', xl: 'Altitude (km)', yl: 'Temperature (°C)', data: '0.5,27\n1.0,24\n1.5,22\n2.0,19\n2.2,17\n2.5,16\n3.0,13\n3.5,10' }
};
SIMS.push({ id: 'applied-math', subject: 'math', position: 3, title: 'Applied maths: 3D shapes, chance and vectors', level: 'Grade 9–12',
  blurb: '3D Geometry & Surface Area Explorer (unfold solids into nets), Probability & Statistics Sandbox (dice, coins, live distributions and line fitting), and Vectors & Trigonometry Visualizer (forces and waves).',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['3D shapes and nets', 'Probability and statistics', 'Vectors and waves'], aria: 'Applied maths drawing', panel: `
      <div class="pv pv0">
        <label><b>Solid</b><select class="sol">${Object.entries(SOLIDS).map(([k, v]) => `<option value="${k}">${v.name}</option>`).join('')}</select></label>
        <div class="grid2 dims"></div>
        ${slider('fold', 'Unfold into a net', 0, 100, 1, 0, '%')}
        <div class="stats"><div class="stat"><small>Surface area</small><b class="o-sa">–</b></div><div class="stat"><small>Volume</small><b class="o-v">–</b></div></div>
        <div class="mathbox o-geo"></div>
        <div class="grid2"><label><b>Your surface area</b><input class="ans" inputmode="decimal"></label><div class="row" style="align-items:end"><button type="button" class="btn ghost sm chk">Check</button></div></div>
      </div>
      <div class="pv pv1" hidden>
        <div class="grid2"><label><b>Mode</b><select class="pm"><option value="trial">Chance experiments</option><option value="fit">Fit a line to data</option></select></label>
          <label class="ptw"><b>Experiment</b><select class="pe"><option value="coin">Toss a coin</option><option value="die">Roll a die</option><option value="two">Roll two dice (sum)</option><option value="spin">Spinner (red 1/2, blue 1/3, green 1/6)</option></select></label></div>
        <div class="row tight ptw"><button type="button" class="btn ghost sm" data-n="1">+1</button><button type="button" class="btn ghost sm" data-n="10">+10</button><button type="button" class="btn ghost sm" data-n="100">+100</button><button type="button" class="btn ghost sm" data-n="1000">+1000</button><button type="button" class="btn ghost sm pclr">Reset</button></div>
        <div class="fitw" hidden><label><b>Data set</b><select class="ds">${Object.entries(DATASETS).map(([k, v]) => `<option value="${k}">${v.name}</option>`).join('')}</select></label>
          <label><b>Data (x, y on each line). Type your own class data!</b><textarea class="dd" rows="6" spellcheck="false"></textarea></label></div>
        <div class="stats"><div class="stat"><small class="s1l">Trials</small><b class="o-n">0</b></div><div class="stat"><small class="s2l">Mean</small><b class="o-mean">–</b></div><div class="stat"><small class="s3l">Std. deviation</small><b class="o-sd">–</b></div></div>
        <div class="mathbox o-stat"></div>
      </div>
      <div class="pv pv2" hidden>
        <div class="grid2"><label><b>Tool</b><select class="vm"><option value="vec">Add two forces</option><option value="wave">Wave interference</option></select></label></div>
        <div class="vw">${slider('f1', 'Force 1 (N)', 0, 20, 0.5, 6, '')}${slider('a1', 'Angle 1', 0, 360, 1, 0, '°')}${slider('f2', 'Force 2 (N)', 0, 20, 0.5, 8, '')}${slider('a2', 'Angle 2', 0, 360, 1, 90, '°')}</div>
        <div class="ww" hidden>${slider('w1', 'Wave 1 frequency', 0.5, 4, 0.1, 1, '')}${slider('w2', 'Wave 2 frequency', 0.5, 4, 0.1, 1, '')}${slider('ph', 'Phase difference', 0, 360, 5, 0, '°')}${slider('am2', 'Wave 2 amplitude', 0, 2, 0.1, 1, '')}</div>
        <div class="stats"><div class="stat"><small class="v1l">Resultant</small><b class="o-r">–</b></div><div class="stat"><small class="v2l">Direction</small><b class="o-d">–</b></div></div>
        <div class="mathbox o-vec"></div>
      </div>
      <div class="row"><button type="button" class="btn y rec">Record</button></div>
      <div class="out msg" aria-live="polite"></div>` });
    const g = k => +$('.' + k, el).value, setv = (k, v, u = '') => { $('.' + k, el).value = v; const s = $('.' + k + 'v', el); if (s) s.textContent = (+v).toFixed(Number.isInteger(+$('.' + k, el).step) ? 0 : 1) + u; };
    let view = 0; kit.views(el, ['3D shapes and nets', 'Probability and statistics', 'Vectors and waves'], v => { view = v; el.querySelectorAll('.pv').forEach((p, i) => p.hidden = i !== v); });
    const log = kit.logger(el, ['Tool', 'Setting', 'Result 1', 'Result 2', 'Result 3'], { name: 'applied-maths' });
    const flags = {};
    const mis = kit.missions(el, [
      { id: 'sa', title: 'Find the surface area of a 3 × 4 × 5 cuboid', hint: 'Unfold it: the net has 3 pairs of rectangles. Type your answer and press Check.', check: () => flags.sa },
      { id: 'seven', title: 'Roll two dice 1000 times: is 7 the most common total?', hint: 'There are 6 ways to make 7 out of 36. Compare the bars with the dotted expected values.', check: () => flags.seven },
      { id: 'res', title: 'Make a resultant force of exactly 10 N pointing east (0°)', hint: 'Use components: the north–south parts must cancel. Tip: a 6 N and an 8 N force at right angles make 10 N.', check: () => flags.res }
    ], 'applied-math');
    ['f1', 'f2', 'w1', 'w2', 'am2'].forEach(k => $('.' + k, el).addEventListener('input', () => setv(k, g(k))));
    ['a1', 'a2', 'ph', 'fold'].forEach(k => $('.' + k, el).addEventListener('input', () => setv(k, g(k), k === 'fold' ? '%' : '°')));
    // ---- geometry
    const dimsDraw = () => { const S = SOLIDS[$('.sol', el).value]; $('.dims', el).innerHTML = S.dims.map(k => slider('d' + k, DIMNAME[k], 1, 10, 0.5, k === 'l' ? 5 : k === 'h' ? 4 : 3, ' cm')).join(''); S.dims.forEach(k => $('.d' + k, el).addEventListener('input', () => setv('d' + k, g('d' + k), ' cm'))); };
    $('.sol', el).onchange = dimsDraw; dimsDraw();
    const dims = () => Object.fromEntries(SOLIDS[$('.sol', el).value].dims.map(k => [k, g('d' + k)]));
    $('.chk', el).onclick = () => { const S = SOLIDS[$('.sol', el).value], d = dims(), v = parseFloat($('.ans', el).value), A = S.area(d); if (!isFinite(v)) return STEM.ui.toast('Type a number first');
      const ok = Math.abs(v - A) <= Math.max(0.05, A * 0.005); if (ok && $('.sol', el).value === 'cuboid' && [d.l, d.w, d.h].sort((a, b) => a - b).join() === '3,4,5') flags.sa = 1;
      $('.msg', el).innerHTML = ok ? `<p class="eq">✓ Correct: ${r2(A)} cm²</p>` : '<p class="eq">Not yet. Unfold the net and add up the area of every face.</p>'; if (STEM.sound) STEM.sound.play(ok ? 'ding' : 'click'); };
    // ---- probability
    let counts = {}, trials = 0, history = [];
    const OUT = { coin: ['Heads', 'Tails'], die: ['1', '2', '3', '4', '5', '6'], two: ['2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'], spin: ['Red', 'Blue', 'Green'] };
    const P = { coin: [.5, .5], die: Array(6).fill(1 / 6), two: [1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1].map(n => n / 36), spin: [1 / 2, 1 / 3, 1 / 6] };
    const once = k => { if (k === 'coin') return Math.random() < .5 ? 0 : 1; if (k === 'die') return Math.floor(Math.random() * 6); if (k === 'two') return Math.floor(Math.random() * 6) + Math.floor(Math.random() * 6); const r = Math.random(); return r < .5 ? 0 : r < 5 / 6 ? 1 : 2; };
    const resetP = () => { counts = {}; trials = 0; history = []; };
    $('.pe', el).onchange = resetP; $('.pclr', el).onclick = resetP;
    el.querySelectorAll('.pv1 [data-n]').forEach(b => b.onclick = () => { const k = $('.pe', el).value, n = +b.dataset.n; for (let i = 0; i < n; i++) { const o = once(k); counts[o] = (counts[o] || 0) + 1; trials++; if (trials % Math.max(1, Math.floor(trials / 200)) === 0) history.push([trials, (counts[k === 'two' ? 5 : 0] || 0) / trials]); }
      if (k === 'two' && trials >= 1000) { const mx = Math.max(...OUT.two.map((_, i) => counts[i] || 0)); if ((counts[5] || 0) === mx) flags.seven = 1; }
      STEM.markTried('applied-math'); if (STEM.sound) STEM.sound.play(n > 1 ? 'bubble' : 'click'); });
    const pm = () => $('.pm', el).value;
    $('.pm', el).onchange = () => { const fitM = pm() === 'fit'; el.querySelectorAll('.ptw').forEach(x => x.hidden = fitM); $('.fitw', el).hidden = !fitM; };
    $('.ds', el).onchange = () => { $('.dd', el).value = DATASETS[$('.ds', el).value].data; }; $('.dd', el).value = DATASETS.arm.data;
    const readData = () => $('.dd', el).value.split(/\n/).map(l => l.split(/[,;\t ]+/).map(Number)).filter(p => p.length >= 2 && isFinite(p[0]) && isFinite(p[1]));
    const fitLine = pts => { const n = pts.length; if (n < 2) return null; const mx = pts.reduce((s, p) => s + p[0], 0) / n, my = pts.reduce((s, p) => s + p[1], 0) / n; let sxy = 0, sxx = 0, syy = 0; pts.forEach(([x, y]) => { sxy += (x - mx) * (y - my); sxx += (x - mx) ** 2; syy += (y - my) ** 2; }); if (!sxx) return null; const m = sxy / sxx; return { m, b: my - m * mx, r: syy ? sxy / Math.sqrt(sxx * syy) : 1, mx, my, n }; };
    // ---- vectors
    $('.vm', el).onchange = () => { const w = $('.vm', el).value === 'wave'; $('.vw', el).hidden = w; $('.ww', el).hidden = !w; };
    $('.rec', el).onclick = () => {
      if (view === 0) { const S = SOLIDS[$('.sol', el).value], d = dims(); log.add(['3D shapes', `${S.name} ${Object.entries(d).map(([k, v]) => k + '=' + v).join(' ')}`, `SA ${r2(S.area(d))} cm²`, `V ${r2(S.vol(d))} cm³`, `SA:V ${r2(S.area(d) / S.vol(d))}`]); }
      else if (view === 1) { if (pm() === 'fit') { const L = fitLine(readData()); if (L) log.add(['Line fit', DATASETS[$('.ds', el).value].name, `y = ${r2(L.m)}x + ${r2(L.b)}`, `r = ${r2(L.r)}`, `n = ${L.n}`]); } else { const k = $('.pe', el).value; log.add(['Chance', k, `${trials} trials`, OUT[k].map((o, i) => `${o}:${counts[i] || 0}`).join(' '), '']); } }
      else { const R = vecs(); log.add(['Vectors', `${g('f1')} N at ${g('a1')}°, ${g('f2')} N at ${g('a2')}°`, `R = ${r2(R.m)} N`, `${r2(R.ang)}°`, '']); }
    };
    const vecs = () => { const a1 = g('a1') * Math.PI / 180, a2 = g('a2') * Math.PI / 180, x = g('f1') * Math.cos(a1) + g('f2') * Math.cos(a2), y = g('f1') * Math.sin(a1) + g('f2') * Math.sin(a2); return { x, y, m: Math.hypot(x, y), ang: ((Math.atan2(y, x) * 180 / Math.PI) + 360) % 360 }; };
    let t = 0;
    // Net drawing: faces are polygons in 2D net coordinates with a hinge; folding rotates each face about its hinge in 3D.
    const project = (p, w, h, s) => { const ya = -0.6, xa = 0.5, [x, y, z] = p, x1 = x * Math.cos(ya) - y * Math.sin(ya), y1 = x * Math.sin(ya) + y * Math.cos(ya), y2 = y1 * Math.cos(xa) - z * Math.sin(xa), z2 = y1 * Math.sin(xa) + z * Math.cos(xa); return [w / 2 + x1 * s, h * 0.58 - z2 * s, y2]; };
    const rot = (p, o, axis, ang) => { const v = [p[0] - o[0], p[1] - o[1], p[2] - o[2]], [ux, uy, uz] = axis, c = Math.cos(ang), s = Math.sin(ang), d = ux * v[0] + uy * v[1] + uz * v[2]; const cr = [uy * v[2] - uz * v[1], uz * v[0] - ux * v[2], ux * v[1] - uy * v[0]]; return [0, 1, 2].map(i => o[i] + v[i] * c + cr[i] * s + [ux, uy, uz][i] * d * (1 - c)); };
    function netFaces(k, d, f) { // f: 0 folded … 1 flat
      const A = Math.PI / 2 * (1 - f), F = [];
      if (k === 'cube' || k === 'cuboid') { const L = k === 'cube' ? d.a : d.l, W = k === 'cube' ? d.a : d.w, H = k === 'cube' ? d.a : d.h, x0 = -L / 2, y0 = -W / 2;
        F.push({ p: [[x0, y0, 0], [x0 + L, y0, 0], [x0 + L, y0 + W, 0], [x0, y0 + W, 0]], c: '#3d6fe6' });
        const side = (pts, o, ax, ang, col, child) => { let q = pts.map(p => rot(p, o, ax, ang)); F.push({ p: q, c: col }); if (child) { const [cp, co, cax] = child; const c2 = cp.map(p => rot(rot(p, co, cax, ang), o, ax, ang)); F.push({ p: c2, c: '#f2b705' }); } };
        side([[x0, y0, 0], [x0 + L, y0, 0], [x0 + L, y0 - H, 0], [x0, y0 - H, 0]], [x0, y0, 0], [1, 0, 0], -A, '#2c9a59', [[[x0, y0 - H, 0], [x0 + L, y0 - H, 0], [x0 + L, y0 - H - W, 0], [x0, y0 - H - W, 0]], [x0, y0 - H, 0], [1, 0, 0]]);
        side([[x0, y0 + W, 0], [x0 + L, y0 + W, 0], [x0 + L, y0 + W + H, 0], [x0, y0 + W + H, 0]], [x0, y0 + W, 0], [1, 0, 0], A, '#2c9a59');
        side([[x0, y0, 0], [x0, y0 + W, 0], [x0 - H, y0 + W, 0], [x0 - H, y0, 0]], [x0, y0, 0], [0, 1, 0], A, '#e5483a');
        side([[x0 + L, y0, 0], [x0 + L, y0 + W, 0], [x0 + L + H, y0 + W, 0], [x0 + L + H, y0, 0]], [x0 + L, y0, 0], [0, 1, 0], -A, '#e5483a'); }
      else if (k === 'pyramid') { const a = d.a, s = Math.hypot(a / 2, d.h), b = a / 2, tilt = Math.atan2(d.h, a / 2); const ang = (Math.PI - tilt) * (1 - f) ; F.push({ p: [[-b, -b, 0], [b, -b, 0], [b, b, 0], [-b, b, 0]], c: '#3d6fe6' });
        [[[-b, -b, 0], [b, -b, 0], [0, -b - s, 0], [1, 0, 0], -1], [[-b, b, 0], [b, b, 0], [0, b + s, 0], [1, 0, 0], 1], [[-b, -b, 0], [-b, b, 0], [-b - s, 0, 0], [0, 1, 0], 1], [[b, -b, 0], [b, b, 0], [b + s, 0, 0], [0, 1, 0], -1]].forEach(([p, q, r, ax, sg]) => F.push({ p: [p, q, r].map(v => rot(v, p, ax, sg * ang)), c: '#2c9a59' })); }
      else if (k === 'prism') { const a = d.a, L = d.l, ht = Math.sqrt(3) / 2 * a, x0 = -L / 2; F.push({ p: [[x0, -a / 2, 0], [x0 + L, -a / 2, 0], [x0 + L, a / 2, 0], [x0, a / 2, 0]], c: '#3d6fe6' });
        const ang = (Math.PI * 2 / 3) * (1 - f);
        const s1 = [[x0, a / 2, 0], [x0 + L, a / 2, 0], [x0 + L, a / 2 + a, 0], [x0, a / 2 + a, 0]].map(p => rot(p, [x0, a / 2, 0], [1, 0, 0], ang)); F.push({ p: s1, c: '#2c9a59' });
        const s2 = [[x0, -a / 2, 0], [x0 + L, -a / 2, 0], [x0 + L, -a / 2 - a, 0], [x0, -a / 2 - a, 0]].map(p => rot(p, [x0, -a / 2, 0], [1, 0, 0], -ang)); F.push({ p: s2, c: '#2c9a59' });
        const e1 = [[x0, -a / 2, 0], [x0, a / 2, 0], [x0 - ht, 0, 0]].map(p => rot(p, [x0, 0, 0], [0, 1, 0], Math.PI / 2 * (1 - f))); F.push({ p: e1, c: '#e5483a' });
        const e2 = [[x0 + L, -a / 2, 0], [x0 + L, a / 2, 0], [x0 + L + ht, 0, 0]].map(p => rot(p, [x0 + L, 0, 0], [0, 1, 0], -Math.PI / 2 * (1 - f))); F.push({ p: e2, c: '#e5483a' }); }
      return F;
    }
    return { frame(dt) {
      mis.check({}); t += dt;
      const cv = $('.fig canvas', el), { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      if (view === 0) {
        const k = $('.sol', el).value, S = SOLIDS[k], d = dims(), f = g('fold') / 100, A = S.area(d), V = S.vol(d);
        $('.o-sa', el).textContent = r2(A) + ' cm²'; $('.o-v', el).textContent = r2(V) + ' cm³';
        $('.o-geo', el).innerHTML = `<b>Surface area</b> = ${E(S.aS(d))} = <b>${r2(A)} cm²</b><br><b>Volume</b> = ${E(S.vS(d))} = <b>${r2(V)} cm³</b>`;
        const big = Math.max(...Object.values(d)), s = Math.min(w, h) / (big * 3.4);
        if (k === 'cylinder' || k === 'cone') {
          // nets of curved solids: shown flat, with the folded solid beside them
          const R = d.r * s, H = d.h * s, cx = w * .3, cy = h * .5;
          c.fillStyle = 'rgba(61,111,230,.25)'; c.strokeStyle = '#3d6fe6'; c.lineWidth = 2;
          if (k === 'cylinder') { const L = 2 * Math.PI * R * Math.max(.15, f); c.fillRect(cx - L / 2, cy - H / 2, L, H); c.strokeRect(cx - L / 2, cy - H / 2, L, H); [cy - H / 2 - R, cy + H / 2 + R].forEach(y => { c.beginPath(); c.arc(cx, y, R, 0, 7); c.fill(); c.stroke(); });
            c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'center'; c.fillText(`2πr = ${r2(2 * Math.PI * d.r)} cm`, cx, cy + 4); }
          else { const l = Math.hypot(d.r, d.h) * s, sweep = 2 * Math.PI * d.r / Math.hypot(d.r, d.h); c.beginPath(); c.moveTo(cx, cy - l / 2); c.arc(cx, cy - l / 2, l, Math.PI / 2 - sweep / 2, Math.PI / 2 + sweep / 2); c.closePath(); c.fill(); c.stroke(); c.beginPath(); c.arc(cx, cy + l / 2 + R, R, 0, 7); c.fill(); c.stroke(); }
          const sx = w * .74, sy = h * .62; c.strokeStyle = T.ink; c.lineWidth = 2; c.fillStyle = 'rgba(61,111,230,.18)';
          if (k === 'cylinder') { c.beginPath(); c.ellipse(sx, sy, R, R * .3, 0, 0, Math.PI); c.lineTo(sx - R, sy - H); c.ellipse(sx, sy - H, R, R * .3, 0, Math.PI, 0, true); c.closePath(); c.fill(); c.stroke(); c.beginPath(); c.ellipse(sx, sy - H, R, R * .3, 0, 0, 7); c.stroke(); }
          else { c.beginPath(); c.moveTo(sx - R, sy); c.lineTo(sx, sy - H); c.lineTo(sx + R, sy); c.ellipse(sx, sy, R, R * .3, 0, 0, Math.PI); c.fill(); c.stroke(); }
          c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'center'; c.fillText('Net (flat)', cx, 20); c.fillText('Solid', sx, 20);
        } else {
          const faces = netFaces(k, d, f).map(F => { const P = F.p.map(p => project(p, w, h, s)); return { P, c: F.c, z: P.reduce((q, p) => q + p[2], 0) / P.length }; }).sort((a, b) => b.z - a.z);
          faces.forEach(F => { c.beginPath(); F.P.forEach((p, i) => i ? c.lineTo(p[0], p[1]) : c.moveTo(p[0], p[1])); c.closePath(); c.fillStyle = F.c + '55'; c.fill(); c.strokeStyle = F.c; c.lineWidth = 2; c.stroke(); });
          c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText(f < .05 ? 'Folded solid. Move “Unfold into a net”.' : f > .95 ? `Flat net: ${faces.length} faces` : 'Unfolding…', 12, 22);
        }
      } else if (view === 1) {
        if (pm() === 'fit') {
          const pts = readData(), L = fitLine(pts), DS = DATASETS[$('.ds', el).value];
          $('.s1l', el).textContent = 'Points'; $('.s2l', el).textContent = 'Gradient'; $('.s3l', el).textContent = 'Correlation r';
          $('.o-n', el).textContent = pts.length; $('.o-mean', el).textContent = L ? r2(L.m) : '–'; $('.o-sd', el).textContent = L ? r2(L.r) : '–';
          $('.o-stat', el).innerHTML = L ? `Line of best fit: <b>y = ${r2(L.m)}x ${L.b < 0 ? '−' : '+'} ${r2(Math.abs(L.b))}</b><br>r = ${r2(L.r)}: ${Math.abs(L.r) > .9 ? 'very strong' : Math.abs(L.r) > .7 ? 'strong' : Math.abs(L.r) > .4 ? 'moderate' : 'weak'} ${L.r >= 0 ? 'positive' : 'negative'} correlation. Use the line to predict, but only inside the range of your data.` : 'Type at least two points.';
          if (pts.length) { const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]), px = [Math.min(...xs), Math.max(...xs)], py = [Math.min(...ys), Math.max(...ys)], pad = (a) => [a[0] - (a[1] - a[0]) * .1 - .5, a[1] + (a[1] - a[0]) * .1 + .5];
            const { X, Y } = kit.plot(c, 56, 20, w - 76, h - 64, { xr: pad(px), yr: pad(py), xl: DS.xl, yl: DS.yl, series: L ? [{ pts: [[pad(px)[0], L.m * pad(px)[0] + L.b], [pad(px)[1], L.m * pad(px)[1] + L.b]], color: '#e5483a', width: 2 }] : [], marks: pts.map(p => ({ x: p[0], y: p[1], color: '#3d6fe6' })) }); }
        } else {
          const k = $('.pe', el).value, outs = OUT[k], probs = P[k], fr = outs.map((_, i) => trials ? (counts[i] || 0) / trials : 0), vals = outs.map(o => k === 'coin' || k === 'spin' ? null : +o);
          $('.s1l', el).textContent = 'Trials'; $('.s2l', el).textContent = 'Mean'; $('.s3l', el).textContent = 'Std. deviation'; $('.o-n', el).textContent = trials;
          if (vals[0] != null && trials) { const mean = vals.reduce((s, v, i) => s + v * fr[i], 0), sd = Math.sqrt(vals.reduce((s, v, i) => s + (v - mean) ** 2 * fr[i], 0)); $('.o-mean', el).textContent = r2(mean); $('.o-sd', el).textContent = r2(sd); } else { $('.o-mean', el).textContent = '–'; $('.o-sd', el).textContent = '–'; }
          const exM = vals[0] != null ? vals.reduce((s, v, i) => s + v * probs[i], 0) : null;
          $('.o-stat', el).innerHTML = `Expected (theory): ${outs.map((o, i) => `${E(o)} ${(probs[i] * 100).toFixed(1)}%`).join(', ')}${exM != null ? `<br>Expected mean = ${r2(exM)}` : ''}<br><small>The more trials, the closer the bars get to the dotted lines (the law of large numbers).</small>`;
          const x0 = 50, y0 = 20, W = w - 70, Hh = h - 70, bw = W / outs.length, top = Math.max(.05, ...fr, ...probs) * 1.15;
          c.strokeStyle = T.mut; c.beginPath(); c.moveTo(x0, y0); c.lineTo(x0, y0 + Hh); c.lineTo(x0 + W, y0 + Hh); c.stroke();
          outs.forEach((o, i) => { const bh = fr[i] / top * Hh, x = x0 + i * bw + bw * .15; c.fillStyle = k === 'spin' ? ['#e5483a', '#3d6fe6', '#2c9a59'][i] : '#3d6fe6'; c.fillRect(x, y0 + Hh - bh, bw * .7, bh);
            const ey = y0 + Hh - probs[i] / top * Hh; c.strokeStyle = T.ink; c.setLineDash([4, 3]); c.beginPath(); c.moveTo(x - 4, ey); c.lineTo(x + bw * .7 + 4, ey); c.stroke(); c.setLineDash([]);
            c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'center'; c.fillText(o, x + bw * .35, y0 + Hh + 16); if (trials) { c.fillStyle = T.mut; c.fillText((fr[i] * 100).toFixed(1) + '%', x + bw * .35, y0 + Hh - bh - 4); } });
          c.fillStyle = T.mut; c.textAlign = 'left'; c.font = '12px system-ui'; c.fillText('Bars = your results · dashes = theory', x0 + 6, y0 + 12);
        }
      } else {
        if ($('.vm', el).value === 'vec') {
          const R = vecs(), s = Math.min(w, h) / 50, ox = w / 2, oy = h / 2, a1 = g('a1') * Math.PI / 180, a2 = g('a2') * Math.PI / 180, F1 = [g('f1') * Math.cos(a1), g('f1') * Math.sin(a1)], F2 = [g('f2') * Math.cos(a2), g('f2') * Math.sin(a2)];
          $('.v1l', el).textContent = 'Resultant'; $('.v2l', el).textContent = 'Direction';
          $('.o-r', el).textContent = r2(R.m) + ' N'; $('.o-d', el).textContent = r2(R.ang) + '°';
          $('.o-vec', el).innerHTML = `Components: x = ${g('f1')}cos${g('a1')}° + ${g('f2')}cos${g('a2')}° = <b>${r2(R.x)}</b>, y = ${g('f1')}sin${g('a1')}° + ${g('f2')}sin${g('a2')}° = <b>${r2(R.y)}</b><br>|R| = √(${r2(R.x)}² + ${r2(R.y)}²) = <b>${r2(R.m)} N</b>, angle = tan⁻¹(y/x) = <b>${r2(R.ang)}°</b>`;
          if (Math.abs(R.m - 10) < 0.2 && (R.ang < 1 || R.ang > 359)) flags.res = 1;
          c.strokeStyle = T.mut; c.globalAlpha = .12; for (let i = -25; i <= 25; i += 5) { c.beginPath(); c.moveTo(ox + i * s, 0); c.lineTo(ox + i * s, h); c.stroke(); c.beginPath(); c.moveTo(0, oy + i * s); c.lineTo(w, oy + i * s); c.stroke(); } c.globalAlpha = 1;
          const arrow = (x0, y0, x1, y1, col, lab, dash) => { c.strokeStyle = col; c.fillStyle = col; c.lineWidth = 3; c.setLineDash(dash ? [6, 4] : []); c.beginPath(); c.moveTo(x0, y0); c.lineTo(x1, y1); c.stroke(); c.setLineDash([]); const a = Math.atan2(y1 - y0, x1 - x0); c.beginPath(); c.moveTo(x1, y1); c.lineTo(x1 - 12 * Math.cos(a - .4), y1 - 12 * Math.sin(a - .4)); c.lineTo(x1 - 12 * Math.cos(a + .4), y1 - 12 * Math.sin(a + .4)); c.fill(); if (lab) { c.font = 'bold 13px system-ui'; c.textAlign = 'left'; c.fillText(lab, x1 + 6, y1 - 6); } };
          const P1 = [ox + F1[0] * s, oy - F1[1] * s], P2 = [ox + F2[0] * s, oy - F2[1] * s], PR = [ox + R.x * s, oy - R.y * s];
          arrow(P1[0], P1[1], PR[0], PR[1], '#2c9a59', '', true); arrow(P2[0], P2[1], PR[0], PR[1], '#3d6fe6', '', true);
          arrow(ox, oy, P1[0], P1[1], '#3d6fe6', `F₁ ${g('f1')} N`); arrow(ox, oy, P2[0], P2[1], '#2c9a59', `F₂ ${g('f2')} N`); arrow(ox, oy, PR[0], PR[1], '#e5483a', `R ${r2(R.m)} N`);
          c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText('N ↑   E →   (dashes: parallelogram rule)', 12, 20);
        } else {
          const f1 = g('w1'), f2 = g('w2'), ph = g('ph') * Math.PI / 180, A2 = g('am2'), oy = [h * .2, h * .45, h * .78], s = h * .09, k = 2 * Math.PI / (w / 3);
          $('.v1l', el).textContent = 'Biggest height'; $('.v2l', el).textContent = 'Type';
          let mx = 0; for (let x = 0; x < w; x += 4) mx = Math.max(mx, Math.abs(Math.sin(f1 * k * x - t * 3) + A2 * Math.sin(f2 * k * x - t * 3 + ph)));
          const cons = f1 === f2 && (g('ph') % 360 < 20 || g('ph') % 360 > 340), des = f1 === f2 && Math.abs(g('ph') - 180) < 20;
          $('.o-r', el).textContent = r2(mx); $('.o-d', el).textContent = f1 !== f2 ? 'Beats' : cons ? 'Constructive' : des ? 'Destructive' : 'Partial';
          $('.o-vec', el).innerHTML = `y = sin(${f1}x) + ${A2}·sin(${f2}x + ${g('ph')}°). In phase (0°) the waves add up; half a cycle apart (180°) they cancel. Different frequencies make “beats”.`;
          [[x => Math.sin(f1 * k * x - t * 3), '#3d6fe6', 'Wave 1'], [x => A2 * Math.sin(f2 * k * x - t * 3 + ph), '#2c9a59', 'Wave 2'], [x => Math.sin(f1 * k * x - t * 3) + A2 * Math.sin(f2 * k * x - t * 3 + ph), '#e5483a', 'Sum']].forEach(([fn, col, lab], i) => {
            c.strokeStyle = T.mut; c.globalAlpha = .3; c.beginPath(); c.moveTo(0, oy[i]); c.lineTo(w, oy[i]); c.stroke(); c.globalAlpha = 1;
            c.strokeStyle = col; c.lineWidth = 2.5; c.beginPath(); for (let x = 0; x <= w; x += 3) { const y = oy[i] - fn(x) * s * (i === 2 ? .8 : 1); x ? c.lineTo(x, y) : c.moveTo(x, y); } c.stroke(); c.fillStyle = col; c.font = 'bold 12px system-ui'; c.textAlign = 'left'; c.fillText(lab, 8, oy[i] - s * 1.3); });
        }
      }
    } };
  } });
})();
