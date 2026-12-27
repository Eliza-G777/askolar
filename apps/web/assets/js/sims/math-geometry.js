/* Mathematics: geometry with your hands.
   1. Triangle: pull the corners; the angles always make a half turn (the corners are torn off and laid side by side), with the sine and
      cosine rules, and the four centres.   2. Pythagoras: four copies of the triangle slide inside one square, so c² turns into a² + b².
   3. Circle: the circle theorems, with points that slide round the circle.   4. Height: measure something too tall to climb with an angle.
   Every number on the picture is worked out from where the points are, never typed in. */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const DEG = Math.PI / 180, TAU = Math.PI * 2, r = (v, d = 1) => (+v).toFixed(d), dist = (p, q) => Math.hypot(p[0] - q[0], p[1] - q[1]);
const angle = (p, a, b) => { const u = [a[0] - p[0], a[1] - p[1]], v = [b[0] - p[0], b[1] - p[1]]; return Math.atan2(Math.abs(u[0] * v[1] - u[1] * v[0]), u[0] * v[0] + u[1] * v[1]) / DEG; };   // at p, 0 to 180
const mid = (p, q) => [(p[0] + q[0]) / 2, (p[1] + q[1]) / 2], norm = a => ((a % 360) + 360) % 360;
const COL = { a: '#c0473a', b: '#2f7d4f', c: '#35558a', gold: '#d79a1e' }, DARK = { a: '#ff9d92', b: '#7fd6a0', c: '#9dbcf5', gold: '#f2c14e' };
const THEOREMS = {
  centre: ['Angle at the centre', 'The angle at the centre is twice the angle at the circle, when both look at the same arc AB.'],
  semi: ['Angle in a semicircle', 'When AB goes through the centre, the angle at P is a right angle, wherever P is.'],
  same: ['Angles in the same segment', 'P and Q look at the same arc AB from the same side, so their angles are equal.'],
  cyclic: ['Four points on a circle', 'Opposite angles of a four-sided shape on a circle add up to 180°.'],
  tangent: ['Tangent', 'A tangent touches the circle once, and makes a right angle with the radius there.']
};
const THINGS = { stele: ['King Ezana’s stele at Aksum', 21], flag: ['The school flagpole', 9], tree: ['An old warka tree', 14] };
const EYE = 1.6;
SIMS.push({ id: 'geometry-hands', subject: 'math', position: 4, title: 'Geometry by hand: triangles, circles and heights', level: 'Grade 9–10',
  blurb: 'Tear the corners off a triangle and see why they make 180°. Watch c² turn into a² + b², slide points round a circle to find its rules, then measure the stele at Aksum without climbing it.',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['Triangle', 'Pythagoras', 'Circle', 'Height'], aria: 'A drawing with points you can move: a triangle, the squares on its sides, a circle, or a tall object. The sliders beside it move the same points.', panel: `
      <div class="p0 kgrp">${slider('tb', 'Side AB', 3, 12, .1, 9, ' cm')}${slider('tx', 'Corner C: across', -2, 14, .1, 3, ' cm')}${slider('ty', 'Corner C: up', .5, 9, .1, 6, ' cm')}
        <label><b>Show inside the triangle</b><select class="extra"><option value="">Nothing</option><option value="med">Medians: the balance point</option><option value="bis">Angle bisectors: the circle inside</option><option value="per">Middle lines of the sides: the circle outside</option><option value="alt">Heights</option></select></label>
        <div class="row"><button type="button" class="btn y tear">Tear off the corners</button></div></div>
      <div class="p1 kgrp" hidden>${slider('sa', 'Side a', 1, 8, .5, 3, ' cm')}${slider('sb', 'Side b', 1, 8, .5, 5, ' cm')}${slider('pt', 'Slide the triangles', 0, 100, 1, 0, '%')}<div class="row"><button type="button" class="btn y prove">Show me why</button></div></div>
      <div class="p2 kgrp" hidden><label><b>Theorem</b><select class="th">${Object.entries(THEOREMS).map(([k, v]) => `<option value="${k}">${v[0]}</option>`).join('')}</select></label>
        ${slider('ca', 'Point A', 0, 360, 1, 205, '°')}<div class="wb">${slider('cb', 'Point B', 0, 360, 1, 325, '°')}</div><div class="wp">${slider('cp', 'Point P', 0, 360, 1, 80, '°')}</div><div class="wq" hidden>${slider('cq', 'Point Q', 0, 360, 1, 130, '°')}</div></div>
      <div class="p3 kgrp" hidden><label><b>What to measure</b><select class="thing">${Object.entries(THINGS).map(([k, v]) => `<option value="${k}">${v[0]}</option>`).join('')}</select></label>
        ${slider('hd', 'How far away you stand', 5, 45, .5, 30, ' m')}${slider('ha', 'Angle you look up', 2, 80, .1, 15, '°')}
        <form class="guess row"><label><b>Its height in metres</b><input class="ans" inputmode="decimal" autocomplete="off" maxlength="6"></label><button class="btn y">Check</button></form></div>
      <div class="stats"><div class="stat"><small class="l1"></small><b class="o1"></b></div><div class="stat"><small class="l2"></small><b class="o2"></b></div><div class="stat"><small class="l3"></small><b class="o3"></b></div></div>
      <div class="mathbox eq"></div><div class="out msg" aria-live="polite"></div>
      <div class="row"><button type="button" class="btn ghost rec">Record</button></div>` });
    const g = k => +$('.' + k, el).value, put = (k, t) => { const e = $('.' + k, el); if (e.textContent !== t) e.textContent = t; }, html = (k, t) => { const e = $('.' + k, el); if (e.__t !== t) { e.__t = t; e.innerHTML = t; } };
    const UNIT = { tb: ' cm', tx: ' cm', ty: ' cm', sa: ' cm', sb: ' cm', pt: '%', ca: '°', cb: '°', cp: '°', cq: '°', hd: ' m', ha: '°' };
    Object.keys(UNIT).forEach(k => $('.' + k, el).addEventListener('input', () => { put(k + 'v', String(+g(k).toFixed(1)).replace('-', '−') + UNIT[k]); STEM.markTried('geometry-hands'); if (k !== 'pt') flags.dirty = true; }));
    const cv = $('.fig canvas', el), log = kit.logger(el, ['Part', 'What I set', 'First', 'Second', 'Third'], { name: 'geometry' }), flags = { seen: {} };
    let view = 0, tear = 0, tearing = 0, prove = 0, geo = {}, solved = false, told = '';
    const VIEWS = ['Triangle', 'Pythagoras', 'Circle', 'Height'], HANDLES = ['A', 'B', 'C', 'P', 'Q', 'legA', 'legB', 'sight', 'me'];
    kit.views(el, VIEWS, v => { view = v; [0, 1, 2, 3].forEach(i => { $('.p' + i, el).hidden = i !== v; }); HANDLES.forEach(k => hand.off(k)); });
    const theorem = () => $('.th', el).value;
    $('.th', el).onchange = () => { const k = theorem(); $('.wb', el).hidden = k === 'semi' || k === 'tangent'; $('.wp', el).hidden = k === 'tangent'; $('.wq', el).hidden = k !== 'same' && k !== 'cyclic'; HANDLES.forEach(n => hand.off(n)); if (k === 'cyclic') { kit.put(el, 'cp', 100); kit.put(el, 'cq', 265); } if (k === 'same') { kit.put(el, 'cp', 80); kit.put(el, 'cq', 130); } };
    $('.thing', el).onchange = () => { solved = false; told = ''; $('.ans', el).value = ''; };
    $('.tear', el).onclick = () => { tearing = tear > .5 ? -1 : 1; if (kit.calm) tear = tearing > 0 ? 1 : 0; };
    $('.prove', el).onclick = () => { prove = g('pt') > 50 ? -1 : 1; if (kit.calm) { kit.put(el, 'pt', prove > 0 ? 100 : 0); prove = 0; } };
    const height = () => THINGS[$('.thing', el).value][1];
    $('.guess', el).onsubmit = e => { e.preventDefault(); const v = parseFloat($('.ans', el).value.replace(',', '.')), H = height(); if (!isFinite(v)) { told = 'Write a number of metres first.'; return; }
      const mine = EYE + g('hd') * Math.tan(g('ha') * DEG); solved = Math.abs(v - H) <= H * .03; if (solved) flags.height = 1;
      told = solved ? `Yes, ${H} m. You measured it from ${g('hd')} m away with one angle.` : Math.abs(v - (H - EYE)) <= H * .03 ? `Nearly: you measured from your eye. Add the ${EYE} m from the ground to your eye.` : Math.abs(mine - H) > H * .03 ? 'Not yet. First point the line exactly at the top, then work it out.' : 'The line is right, but the sum is not. Multiply the distance by the tangent of the angle, then add the height of your eye.'; };
    const onCircle = k => ({ move(x, y) { kit.put(el, k, Math.round(norm(Math.atan2(geo.oy - y, x - geo.ox) / DEG))); } });
    const hand = kit.grab(cv, {
      C: { move(x, y) { if (view !== 0) return; kit.put(el, 'tx', (x - geo.ox) / geo.s); kit.put(el, 'ty', (geo.oy - y) / geo.s); } },
      B: { move(x, y) { if (view === 0) kit.put(el, 'tb', (x - geo.ox) / geo.s); else onCircle('cb').move(x, y); } }, A: onCircle('ca'), P: onCircle('cp'), Q: onCircle('cq'),
      legA: { move(x) { kit.put(el, 'sa', (x - geo.ox) / geo.s); } }, legB: { move(x, y) { kit.put(el, 'sb', (geo.oy - y) / geo.s); } },
      sight: { move(x, y) { kit.put(el, 'ha', Math.atan2(geo.ey - y, x - geo.ex) / DEG); } }, me: { move(x) { kit.put(el, 'hd', (geo.tx - x) / geo.s); } }
    });
    let S = ['', '', '', ''];
    $('.rec', el).onclick = () => log.add([VIEWS[view], ...S]);
    const mis = kit.missions(el, [
      { id: 'tear', title: 'Tear the corners off two different triangles', hint: 'Triangle: pull corner C somewhere else and tear again. Do they always make a straight line?', check: s => s.torn >= 2 },
      { id: 'right', title: 'Make the circle outside a triangle have its centre on a side', hint: 'Show the middle lines of the sides. What is special about the biggest angle then?', check: s => s.right },
      { id: 'triple', title: 'Find whole numbers for all three sides of a right-angled triangle', hint: 'Pythagoras: a² + b² must be a square number.', check: s => s.triple },
      { id: 'height', title: 'Measure a height with an angle', hint: 'Height: point the line at the top, then use tan and do not forget your own eye.', check: s => s.height }
    ], 'geometry-hands');

    // ---------- drawing
    const light = () => { const m = /(\d+)\D+(\d+)\D+(\d+)/.exec(T.bg); return !m || +m[1] + +m[2] + +m[3] > 380; };
    const text = (c, s, x, y, col = T.ink, size = 13, al = 'center', wt = 600) => { c.font = `${wt} ${size}px system-ui,sans-serif`; c.textAlign = al; c.lineWidth = 4; c.lineJoin = 'round'; c.strokeStyle = T.card; c.strokeText(s, x, y); c.fillStyle = col; c.fillText(s, x, y); };
    const poly = (c, pts, fill, stroke, lw = 2) => { c.beginPath(); pts.forEach(([x, y], i) => i ? c.lineTo(x, y) : c.moveTo(x, y)); c.closePath(); if (fill) { c.fillStyle = fill; c.fill(); } if (stroke) { c.strokeStyle = stroke; c.lineWidth = lw; c.stroke(); } };
    const seg = (c, p, q, col, lw = 2, dash = []) => { c.setLineDash(dash); c.strokeStyle = col; c.lineWidth = lw; c.beginPath(); c.moveTo(...p); c.lineTo(...q); c.stroke(); c.setLineDash([]); };
    const dot = (c, p, col, R = 5) => { c.beginPath(); c.arc(p[0], p[1], R, 0, TAU); c.fillStyle = col; c.fill(); c.strokeStyle = '#fff'; c.lineWidth = 1.5; c.stroke(); };
    const tint = (hex, a) => hex + Math.round(a * 255).toString(16).padStart(2, '0');
    // the wedge at p between the directions of a and b, drawn the short way (or the long way round)
    const wedge = (c, p, a, b, R, col, big) => { let s = Math.atan2(a[1] - p[1], a[0] - p[0]), e = Math.atan2(b[1] - p[1], b[0] - p[0]), d = ((e - s) % TAU + TAU) % TAU, back = d > Math.PI; if (big) back = !back; const deg = angle(p, a, b); if (!big && Math.abs(deg - 90) < .05) { const u = [Math.cos(s), Math.sin(s)], v = [Math.cos(e), Math.sin(e)], k = R * .55; poly(c, [p, [p[0] + u[0] * k, p[1] + u[1] * k], [p[0] + (u[0] + v[0]) * k, p[1] + (u[1] + v[1]) * k], [p[0] + v[0] * k, p[1] + v[1] * k]], tint(col, .22), col, 1.8); return; }
      c.beginPath(); c.moveTo(...p); c.arc(p[0], p[1], R, s, e, back); c.closePath(); c.fillStyle = tint(col, .25); c.fill(); c.strokeStyle = col; c.lineWidth = 1.8; c.stroke(); };
    const between = (p, a, b, R, big) => { const u = Math.atan2(a[1] - p[1], a[0] - p[0]), v = Math.atan2(b[1] - p[1], b[0] - p[0]); let x = Math.cos(u) + Math.cos(v), y = Math.sin(u) + Math.sin(v), n = Math.hypot(x, y); if (n < .02) { x = -Math.sin(u); y = Math.cos(u); n = 1; } const k = big ? -1 : 1; return [p[0] + k * x / n * R, p[1] + k * y / n * R + 4]; };

    function triangle(c, w, h, dt, K) {
      const s = Math.min((w - 70) / 16.5, (h - 118) / 9.6), ox = (w - 12 * s) / 2, oy = h - 84; geo = { s, ox, oy };
      const b = g('tb'), P = (x, y) => [ox + x * s, oy - y * s], A = P(0, 0), B = P(b, 0), C = P(g('tx'), g('ty')), G = { A: [0, 0], B: [b, 0], C: [g('tx'), g('ty')] };
      const la = dist(G.B, G.C), lb = dist(G.A, G.C), lc = b, an = { A: angle(G.A, G.B, G.C), B: angle(G.B, G.A, G.C), C: angle(G.C, G.A, G.B) }, area = b * G.C[1] / 2, ex = $('.extra', el).value;
      if (tearing && dt) { tear = clamp(tear + tearing * dt / 1.6, 0, 1); if (tear === 1 || tear === 0) { if (tear === 1) { const key = [an.A, an.B].map(v => Math.round(v / 8)).join(); flags.seen[key] = 1; } tearing = 0; } } else if (tear === 1 && kit.calm) flags.seen[[an.A, an.B].map(v => Math.round(v / 8)).join()] = 1;
      if (flags.dirty) { flags.dirty = false; if (tear === 1 && !tearing) { flags.seen[[an.A, an.B].map(v => Math.round(v / 8)).join()] = 1; } }
      $('.tear', el).textContent = tear > .5 ? 'Put them back' : 'Tear off the corners';
      poly(c, [A, B, C], tint(K.c, .1), T.ink, 2.5); const R = Math.min(34, s * 1.5);
      if (ex) c.save(); let rightC = false;
      if (ex === 'med') { [[A, mid(B, C)], [B, mid(A, C)], [C, mid(A, B)]].forEach(([p, q]) => { seg(c, p, q, K.gold); dot(c, q, K.gold, 3); }); dot(c, [(A[0] + B[0] + C[0]) / 3, (A[1] + B[1] + C[1]) / 3], K.a, 6); }
      if (ex === 'bis') { const q = la + lb + lc, I = [(la * G.A[0] + lb * G.B[0] + lc * G.C[0]) / q, (la * G.A[1] + lb * G.B[1] + lc * G.C[1]) / q], ri = 2 * area / q; [A, B, C].forEach(p => seg(c, p, P(...I), K.gold, 1.6, [5, 4])); c.beginPath(); c.arc(...P(...I), ri * s, 0, TAU); c.fillStyle = tint(K.gold, .15); c.fill(); c.strokeStyle = K.gold; c.lineWidth = 2; c.stroke(); dot(c, P(...I), K.a, 5); }
      if (ex === 'per') { const [x, y] = G.C, oy2 = (x * x + y * y - b * x) / (2 * y), O = [b / 2, oy2], ro = Math.hypot(...O); [[A, B], [B, C], [A, C]].forEach(([p, q]) => { seg(c, mid(p, q), P(...O), K.gold, 1.6, [5, 4]); dot(c, mid(p, q), K.gold, 3); }); c.beginPath(); c.arc(...P(...O), ro * s, 0, TAU); c.strokeStyle = K.gold; c.lineWidth = 2; c.stroke(); dot(c, P(...O), K.a, 5); rightC = Math.abs(Math.max(an.A, an.B, an.C) - 90) < .8; }
      if (ex === 'alt') { const foot = (p, q, m) => { const d = [q[0] - p[0], q[1] - p[1]], t = ((m[0] - p[0]) * d[0] + (m[1] - p[1]) * d[1]) / (d[0] ** 2 + d[1] ** 2); return [p[0] + t * d[0], p[1] + t * d[1]]; }; [[A, B, C], [B, C, A], [A, C, B]].forEach(([p, q, m]) => { const f = foot(p, q, m); seg(c, p, f, T.mut, 1, [3, 4]); seg(c, m, f, K.gold, 1.8); dot(c, f, K.gold, 3); }); }
      if (ex) c.restore();
      // the corners: at home, on their way, or side by side on a straight line below
      const e = tear < .5 ? 2 * tear * tear : 1 - (2 - 2 * tear) ** 2 / 2, base = [ox + 6 * s, h - 18]; let turn = Math.PI;
      if (tear > 0) seg(c, [base[0] - 90, base[1]], [base[0] + 90, base[1]], T.mut, 1.5);
      [['A', A, B, C, K.a], ['C', C, A, B, K.gold], ['B', B, C, A, K.b]].forEach(([n, p, q, m, col]) => {
        const rad = an[n] * DEG, u = Math.atan2(q[1] - p[1], q[0] - p[0]), v = Math.atan2(m[1] - p[1], m[0] - p[0]), cw = ((v - u) % TAU + TAU) % TAU <= Math.PI, from = cw ? u : v, to = turn; turn += rad;
        let d = ((to - from) % TAU + TAU) % TAU; if (d > Math.PI) d -= TAU; const at = [p[0] + (base[0] - p[0]) * e, p[1] + (base[1] - p[1]) * e], st = from + d * e, R1 = R + (46 - R) * e;
        if (tear === 0) wedge(c, p, q, m, R, col); else { c.beginPath(); c.moveTo(...at); c.arc(at[0], at[1], R1, st, st + rad); c.closePath(); c.fillStyle = tint(col, .45); c.fill(); c.strokeStyle = col; c.lineWidth = 2; c.stroke(); }
        const L = tear === 0 ? between(p, q, m, R + 17) : [at[0] + Math.cos(st + rad / 2) * (R1 + 17), at[1] + Math.sin(st + rad / 2) * (R1 + 15) + 4]; text(c, `${r(an[n])}°`, ...L, col); });
      text(c, 'A', A[0] - 16, A[1] + 6, T.ink, 15); text(c, 'B', B[0] + 32, B[1] + 6, T.ink, 15); text(c, 'C', C[0], C[1] - 26, T.ink, 15);
      const side = (p, q, t, o) => { const m = mid(p, q); text(c, t, m[0] + o[0], m[1] + o[1], T.mut, 12); }; side(A, B, `c = ${r(lc)}`, [0, 20]); side(B, C, `a = ${r(la)}`, [24, -4]); side(A, C, `b = ${r(lb)}`, [-24, -4]);
      hand.at('C', ...C, 9); hand.at('B', ...B, 9);
      const ks = [['A', la], ['B', lb], ['C', lc]].map(([n, l]) => l / Math.sin(an[n] * DEG));
      put('l1', 'A + B + C'); put('o1', '180°'); put('l2', 'Area'); put('o2', `${r(area)} cm²`); put('l3', 'Kind'); const top = Math.max(an.A, an.B, an.C), eq2 = [la, lb, lc].map(v => v.toFixed(1)), same = new Set(eq2).size; put('o3', `${Math.abs(top - 90) < .05 ? 'Right-angled' : top > 90 ? 'Obtuse' : 'Acute'}${same === 1 ? ', equilateral' : same === 2 ? ', isosceles' : ''}`);
      html('eq', `Angles: ${r(an.A)}° + ${r(an.B)}° + ${r(an.C)}° = <b>180°</b><br>Sine rule: a ÷ sin A = b ÷ sin B = c ÷ sin C = <b>${r(ks[0], 2)}</b><br>Cosine rule: c² = a² + b² − 2ab cos C = <b>${r(la * la + lb * lb - 2 * la * lb * Math.cos(an.C * DEG), 1)}</b>`);
      html('msg', `<p>${tear === 1 ? 'Laid side by side, the three corners make a straight line: half a turn, 180°. Pull C somewhere else: the line stays straight.' : ex === 'med' ? 'Cut this triangle from card and it balances on the red point. It cuts each median 2 to 1.' : ex === 'bis' ? 'Every point on a bisector is equally far from two sides, so where they meet a circle just touches all three.' : ex === 'per' ? (rightC ? 'The centre lies on the longest side, and the opposite angle is a right angle.' : 'The red point is equally far from A, B and C: a well there would be fair to three villages.') : ex === 'alt' ? 'The heights meet in one point too, sometimes outside the triangle.' : 'Pull corner C or B. The angles change, the sum does not.'}</p>`);
      S = [`AB ${r(lc)}, C (${r(G.C[0])}, ${r(G.C[1])})`, `${r(an.A)}°`, `${r(an.B)}°`, `${r(an.C)}°`]; return { right: rightC };
    }

    function pythagoras(c, w, h, dt, K) {
      const a = g('sa'), b = g('sb'), cc = Math.hypot(a, b), big = a + b; if (prove && dt) { const v = g('pt') + prove * dt * 45; kit.put(el, 'pt', v); if (v >= 100 || v <= 0) prove = 0; } const t = g('pt') / 100, e = t * t * (3 - 2 * t); $('.prove', el).textContent = t > .5 ? 'Slide them back' : 'Show me why';
      // left: the triangle to pull; right: the square of side a + b
      const wide = w > h * 1.1, box = wide ? Math.min(w * (w > 520 ? .5 : .4), h - 60) : Math.min(w - 60, h * .56), q = box / big, bx = wide ? w - box - 28 : (w - box) / 2, by = wide ? (h + box) / 2 : h - 16, s = Math.min((wide ? w - box - (w > 520 ? 110 : 88) : w * .6) / 8.5, (wide ? h - 90 : h * .3) / 8.5), ox = wide ? 44 : w * .28, oy = wide ? h * .5 + 4 * s : h * .33; geo = { s, ox, oy };
      const O = [ox, oy], A = [ox + a * s, oy], B = [ox, oy - b * s]; poly(c, [O, A, B], tint(K.c, .25), T.ink, 2.5); wedge(c, O, A, B, 22, T.mut); text(c, `a = ${a}`, ox + a * s / 2, oy + 20, K.a); text(c, `b = ${b}`, ox - 8, oy - b * s / 2, K.b, 13, 'right'); text(c, `c = ${r(cc, 2)}`, ox + a * s / 2 + 12, oy - b * s / 2 - 8, K.c, 13, 'left'); hand.at('legA', ...A, 9); hand.at('legB', ...B, 9);
      const M = (x, y) => [bx + x * q, by - y * q], tri = (pts, dx, dy) => poly(c, pts.map(([x, y]) => M(x + dx * e, y + dy * e)), tint(K.c, .34), T.ink, 1.6);
      poly(c, [M(0, 0), M(big, 0), M(big, big), M(0, big)], T.bg, T.ink, 2);
      if (e < 1) { c.globalAlpha = 1 - e; poly(c, [M(a, 0), M(big, a), M(b, big), M(0, b)], tint(K.gold, .4), K.gold); c.globalAlpha = 1; }
      if (e > 0) { c.globalAlpha = e; poly(c, [M(a, 0), M(big, 0), M(big, b), M(a, b)], tint(K.b, .35), K.b); poly(c, [M(0, b), M(a, b), M(a, big), M(0, big)], tint(K.a, .35), K.a); c.globalAlpha = 1; }
      tri([[0, 0], [a, 0], [0, b]], 0, 0); tri([[a, 0], [big, 0], [big, a]], 0, b); tri([[big, a], [big, big], [b, big]], -b, -a); tri([[b, big], [0, big], [0, b]], a, 0);
      if (e < .05) text(c, 'c²', ...M(big / 2, big / 2 - .1), T.ink, 20, 'center', 700); if (e > .95) { text(c, 'b²', ...M(a + b / 2, b / 2 - .1), T.ink, 18, 'center', 700); text(c, 'a²', ...M(a / 2, b + a / 2 - .1), T.ink, 18, 'center', 700); }
      const whole = Number.isInteger(a) && Number.isInteger(b) && Math.abs(cc - Math.round(cc)) < 1e-9;
      put('l1', 'a² + b²'); put('o1', r(a * a + b * b, 2).replace(/\.?0+$/, '')); put('l2', 'c²'); put('o2', r(cc * cc, 2).replace(/\.?0+$/, '')); put('l3', 'c'); put('o3', whole ? String(Math.round(cc)) : r(cc, 2));
      html('eq', `${a}² + ${b}² = ${+(a * a).toFixed(2)} + ${+(b * b).toFixed(2)} = <b>${+(a * a + b * b).toFixed(2)}</b><br>c = √${+(a * a + b * b).toFixed(2)} = <b>${whole ? Math.round(cc) : r(cc, 2)}</b>`);
      html('msg', `<p>${whole ? `${Math.min(a, b)}, ${Math.max(a, b)}, ${Math.round(cc)}: all whole numbers. Builders tie knots in a rope at these lengths to make a perfect corner.` : e > .95 ? 'The big square and the four triangles are the same as before, so what is left must be the same too: a² + b² = c².' : e > .05 ? 'The triangles only slide. Nothing is added and nothing is taken away.' : 'Four copies of your triangle stand in a square. What they leave free is a tilted square on side c.'}</p>`);
      S = [`a ${a}, b ${b}`, `a² + b² = ${+(a * a + b * b).toFixed(2)}`, `c = ${r(cc, 2)}`, whole ? 'whole numbers' : '']; return { triple: whole };
    }

    function circle(c, w, h, dt, K) {
      const k = theorem(), R = Math.min(w, h) / 2 - 52, ox = w / 2, oy = h / 2 + 4, O = [ox, oy]; geo = { ox, oy }; const at = d => [ox + Math.cos(d * DEG) * R, oy - Math.sin(d * DEG) * R], out = (d, m = 20) => [ox + Math.cos(d * DEG) * (R + m), oy - Math.sin(d * DEG) * (R + m) + 5];
      const da = g('ca'), db = k === 'semi' ? norm(da + 180) : g('cb'), dp = g('cp'), dq = g('cq'), A = at(da), B = at(db), P = at(dp), Q = at(dq), arc = norm(db - da), inside = d => norm(d - da) < arc, name = (n, d, key) => { text(c, n, ...out(d, 31), T.ink, 15); if (key) hand.at(n, ...at(d), 9); };
      c.beginPath(); c.arc(ox, oy, R, 0, TAU); c.fillStyle = tint(K.c, .06); c.fill(); c.strokeStyle = T.ink; c.lineWidth = 2.5; c.stroke();
      let one = '', two = '', res = '', la = '', lb = '', good = true, note = THEOREMS[k][1];
      const bad = Math.min(arc, 360 - arc) < 6 || (k !== 'tangent' && Math.min(...[da, db].map(d => Math.min(norm(dp - d), norm(d - dp)))) < 3) || ((k === 'same' || k === 'cyclic') && [da, db, dp].some(d => Math.min(norm(dq - d), norm(d - dq)) < 3));
      if (k === 'tangent') { const u = [Math.sin(da * DEG), Math.cos(da * DEG)], L = R * .95, p = [A[0] - u[0] * L, A[1] - u[1] * L], q = [A[0] + u[0] * L, A[1] + u[1] * L]; seg(c, p, q, K.a, 2.5); seg(c, O, A, K.c, 2.5); wedge(c, A, O, q, 30, K.gold); dot(c, O, T.ink, 4); name('A', da, 1); la = 'Radius and tangent'; one = '90°'; lb = 'Touches the circle'; two = 'once'; res = '90°'; note = 'Turn A round the circle: the right angle stays. It is why mud flies straight off a turning wheel.'; }
      else if (k === 'centre' || k === 'semi') { const far = inside(dp), ap = angle(P, A, B), central = far ? 360 - arc : arc, reflex = central > 180; seg(c, P, A, K.a, 2.5); seg(c, P, B, K.a, 2.5); seg(c, O, A, K.c, 2.5); seg(c, O, B, K.c, 2.5); wedge(c, P, A, B, 34, K.a); if (k === 'centre') { wedge(c, O, A, B, 26, K.c, reflex); text(c, `${r(central)}°`, ...between(O, A, B, 44, reflex), K.c); } text(c, `${r(ap)}°`, ...between(P, A, B, 54), K.a); dot(c, O, T.ink, 4); name('A', da, 1); name('B', db, k === 'centre'); name('P', dp, 1); la = 'At the circle, P'; one = `${r(ap)}°`; lb = 'At the centre'; two = `${r(central)}°`; res = k === 'semi' ? 'a right angle' : `${r(central)} = 2 × ${r(ap)}`; good = Math.abs(central - 2 * ap) < .2; if (k === 'centre' && reflex) note += ' Here the arc is more than half the circle, so the angle at the centre is more than 180°.'; }
      else if (k === 'same') { const ap = angle(P, A, B), aq = angle(Q, A, B), sameSide = inside(dp) === inside(dq); [[P, K.a, ap], [Q, K.b, aq]].forEach(([p, col, v]) => { seg(c, p, A, col, 2.3); seg(c, p, B, col, 2.3); wedge(c, p, A, B, 32, col); text(c, `${r(v)}°`, ...between(p, A, B, 52), col); }); seg(c, A, B, T.mut, 1.6, [5, 4]); name('A', da, 1); name('B', db, 1); name('P', dp, 1); name('Q', dq, 1); la = 'Angle at P'; one = `${r(ap)}°`; lb = 'Angle at Q'; two = `${r(aq)}°`; res = sameSide ? 'equal' : 'add up to 180°'; good = sameSide ? Math.abs(ap - aq) < .2 : Math.abs(ap + aq - 180) < .2; if (!sameSide) note = 'Now P and Q stand on opposite sides of AB. Their angles are no longer equal: they add up to 180°.'; }
      else { const ring = [['A', da, A], ['B', db, B], ['P', dp, P], ['Q', dq, Q]].sort((x, y) => x[1] - y[1]), v = ring.map((p, i) => angle(p[2], ring[(i + 3) % 4][2], ring[(i + 1) % 4][2])); poly(c, ring.map(p => p[2]), tint(K.gold, .12), T.ink, 2.4); ring.forEach((p, i) => { const col = i % 2 ? K.b : K.a; wedge(c, p[2], ring[(i + 3) % 4][2], ring[(i + 1) % 4][2], 28, col); text(c, `${r(v[i])}°`, ...between(p[2], ring[(i + 3) % 4][2], ring[(i + 1) % 4][2], 46), col); name(p[0], p[1], 1); }); la = `${ring[0][0]} + ${ring[2][0]}`; one = `${r(v[0] + v[2])}°`; lb = `${ring[1][0]} + ${ring[3][0]}`; two = `${r(v[1] + v[3])}°`; res = '180° each'; good = Math.abs(v[0] + v[2] - 180) < .2; }
      if (bad) note = 'Two points are almost on top of each other. Pull them apart to see the rule.';
      put('l1', la); put('o1', one); put('l2', lb); put('o2', two); put('l3', 'So'); put('o3', bad ? '–' : res); html('eq', `<b>${THEOREMS[k][0]}.</b> ${THEOREMS[k][1]}`); html('msg', `<p>${note}</p>`); S = [THEOREMS[k][0], `${la} ${one}`, `${lb} ${two}`, res]; return { rule: good };
    }

    function heights(c, w, h, dt, K) {
      const kind = $('.thing', el).value, H = height(), d = g('hd'), a = g('ha'), gy = h - 46, s = Math.min((w - 84) / 47, (gy - 34) / 24), tx = w - 46, mx = tx - d * s, ey = gy - EYE * s; geo = { s, tx, ex: mx, ey };
      const sky = c.createLinearGradient(0, 0, 0, gy); sky.addColorStop(0, '#a9cdee'); sky.addColorStop(1, '#eef4f8'); c.fillStyle = sky; c.fillRect(0, 0, w, h); c.fillStyle = '#c9d6c4'; c.beginPath(); c.moveTo(0, gy); for (let x = 0; x <= w + 10; x += 10) c.lineTo(x, gy - h * .1 - Math.sin(x / w * 7) * h * .035 - Math.sin(x / w * 3 + 2) * h * .04); c.lineTo(w, gy); c.fill(); c.fillStyle = '#c8a878'; c.fillRect(0, gy, w, h - gy);
      const top = gy - H * s;
      if (kind === 'stele') { const bw = Math.max(9, 2.7 * s) / 2, tw = bw * .72, q = c.createLinearGradient(tx - bw, 0, tx + bw, 0); q.addColorStop(0, '#a9a297'); q.addColorStop(1, '#7d776d'); c.fillStyle = q; c.beginPath(); c.moveTo(tx - bw, gy); c.lineTo(tx - tw, top + tw); c.quadraticCurveTo(tx - tw, top, tx, top); c.quadraticCurveTo(tx + tw, top, tx + tw, top + tw); c.lineTo(tx + bw, gy); c.fill(); c.strokeStyle = '#5f594f'; c.lineWidth = 1; for (let i = 1; i < 10; i++) { const y = gy + (top - gy) * i / 10.5, z = bw + (tw - bw) * i / 10.5; c.beginPath(); c.moveTo(tx - z * .8, y); c.lineTo(tx + z * .8, y); c.stroke(); c.fillStyle = '#5f594f'; c.fillRect(tx - z * .5, y + 3, z * .35, 4); c.fillRect(tx + z * .15, y + 3, z * .35, 4); } }
      else if (kind === 'flag') { seg(c, [tx, gy], [tx, top], '#6b7280', 4); [['#2f7d4f', 0], ['#e3b341', 1], ['#c0473a', 2]].forEach(([col, i]) => { c.fillStyle = col; c.fillRect(tx + 2, top + 2 + i * 7, 32, 7); }); }
      else { seg(c, [tx, gy], [tx, top + H * s * .4], '#6b4a2c', Math.max(6, s)); c.fillStyle = '#4f7d4a'; [[0, .22, .26], [-.24, .36, .2], [.2, .38, .18]].forEach(([x, y, R]) => { c.beginPath(); c.arc(tx + x * H * s, top + (y + .04) * H * s, R * H * s, 0, TAU); c.fill(); }); }
      // the student, the line of sight and the angle
      const D = '#23304a'; c.fillStyle = D; c.beginPath(); c.arc(mx, ey, Math.max(4, .28 * s), 0, TAU); c.fill(); seg(c, [mx, ey], [mx, gy - .7 * s], D, Math.max(3, .3 * s)); seg(c, [mx, gy - .75 * s], [mx - .35 * s, gy], D, 2.5); seg(c, [mx, gy - .75 * s], [mx + .35 * s, gy], D, 2.5);
      const hit = EYE + d * Math.tan(a * DEG), ok = Math.abs(hit - H) < .3, end = [tx, gy - hit * s], far = end[1] < 14 ? [mx + (ey - 14) / Math.tan(a * DEG), 14] : end; seg(c, [mx, ey], [tx, ey], '#59657a', 1.6, [6, 5]); seg(c, [mx, ey], far, ok ? '#2f7d4f' : '#c0473a', 2.6); if (ok) dot(c, end, '#2f7d4f', 6); seg(c, [mx, gy + 12], [tx, gy + 12], '#4a3a22', 1.5); c.font = '600 13px system-ui'; c.textAlign = 'center'; c.fillStyle = '#33260f'; c.fillText(`${d} m`, (mx + tx) / 2, gy + 30);
      const L = Math.min(58, d * s * .4), ax = [mx + L, ey]; c.beginPath(); c.moveTo(mx, ey); c.arc(mx, ey, L * .8, 0, -a * DEG, true); c.closePath(); c.fillStyle = 'rgba(215,154,30,.3)'; c.fill(); c.fillStyle = '#23304a'; c.textAlign = 'left'; c.fillText(`${r(a)}°`, ax[0] + 4, ey - L * .28);
      const hq = Math.min(1, 120 / Math.hypot(far[0] - mx, far[1] - ey)), hx = mx + (far[0] - mx) * hq, hy = ey + (far[1] - ey) * hq; hand.at('sight', hx, hy, 9); dot(c, [hx, hy], '#d79a1e', 7); hand.at('me', mx, gy - .5 * s, 11, true);
      put('l1', 'Distance'); put('o1', `${d} m`); put('l2', 'Angle'); put('o2', `${r(a)}°`); put('l3', 'tan of the angle'); put('o3', r(Math.tan(a * DEG), 3));
      html('eq', `tan(angle) = (height above your eye) ÷ distance<br>height = distance × tan(angle) + ${EYE} m`); html('msg', `<p>${told && (solved || ok || /Write|First/.test(told)) ? told : ok ? 'The line touches the top. Now work out the height and write it down.' : hit > H ? 'You are looking over the top. Bring the line down.' : 'Lift the line until it touches the very top.'}</p>`);
      S = [`${THINGS[kind][0]}, ${d} m`, `${r(a)}°`, `tan ${r(Math.tan(a * DEG), 3)}`, solved ? `${H} m` : '']; return {};
    }
    return { frame(dt) {
      const { c, w, h } = fit(cv), d = Math.min(.05, dt || 0); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      const s = [triangle, pythagoras, circle, heights][view](c, w, h, d, light() ? COL : DARK); hand.draw(c);
      mis.check({ ...s, torn: Object.keys(flags.seen).length, height: flags.height });
    } };
  } });
})();
