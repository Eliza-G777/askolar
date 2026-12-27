/* Physics: machines, from a plank on a stone to an engine.
   1. Lever: force × arm on one side against weight × arm on the other.   2. Pulleys: n ropes share the weight; every wheel passes on 95% of the pull,
      so pull = weight / (0.95 + 0.95² + … + 0.95ⁿ), and the rope has to be pulled n times as far.
   3. Gears: teeth that pass per second are equal, so speed 2 = speed 1 × teeth 1 / teeth 2, and the turning force changes the other way.
   4. Four-stroke engine: the piston's place follows from the crank and the rod, the pressure from the ideal Otto cycle (γ = 1.4),
      whose efficiency is 1 − 1 / r^0.4. */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const TAU = Math.PI * 2, RAD = Math.PI / 180, G = 9.8, mod = (a, n) => ((a % n) + n) % n, sig = v => Math.abs(v) >= 100 ? Math.round(v).toLocaleString('en') : Math.abs(v) >= 10 ? (+v.toFixed(1)).toString() : (+v.toFixed(2)).toString();
// ---------- the physics
const PLANK = 4, lever = (kg, arm) => ({ need: kg * G * arm / (PLANK - arm), gain: (PLANK - arm) / arm });
const PASS = .95, pull = (kg, n) => { let s = 0; for (let i = 1; i <= n; i++) s += PASS ** i; return kg * G / s; };
const ROD = 3.2, VD = 500, HEAT = 1800;                                    // rod in crank lengths, cm³ swept, K added by burning
const stroke = d => { const a = d * RAD, s = Math.sin(a); return (1 - Math.cos(a) + ROD - Math.sqrt(ROD * ROD - s * s)) / 2; };   // 0 at the top, 1 at the bottom
const otto = r => { const vc = VD / (r - 1), v1 = vc + VD, t2 = 300 * r ** .4, p2 = r ** 1.4, p3 = p2 * (t2 + HEAT) / t2, eff = 1 - r ** -.4, m = 1e5 * v1 * 1e-6 / (287 * 300); return { vc, v1, p2, p3, eff, work: eff * m * 718 * HEAT }; };
const engine = (d, r) => { const o = otto(r), v = o.vc + VD * stroke(d), q = Math.floor(mod(d, 720) / 180), p = q === 1 ? (o.v1 / v) ** 1.4 : q === 2 ? o.p3 * (o.vc / v) ** 1.4 : 1; return { ...o, v, p, q }; };
const STROKES = ['Intake', 'Compression', 'Power', 'Exhaust'], KNOCK = 11;
const SAY = ['The inlet valve is open. The piston goes down and sucks in air and fuel.', 'Both valves are shut. The piston squeezes the gas: it gets hot and pushes back.', 'The spark has lit the gas. This is the only stroke that pushes: it has to carry the other three.', 'The outlet valve is open. The piston pushes the burnt gas out, and it all starts again.'];

SIMS.push({ id: 'machines-lab', subject: 'physics', position: 13, title: 'Machine workshop: lever, pulleys, gears and engine', level: 'Grade 9–12',
  blurb: 'Lift a rock with a plank, haul a sack of teff up to the loft, crank gears with your hand, then turn an engine through its four strokes and watch the pressure.',
  mount(el) {
    const VIEWS = ['Lever', 'Pulleys', 'Gears', 'Engine'];
    el.innerHTML = kit.shell({ views: VIEWS, aria: 'A machine you can move: a lever, pulleys, gears or an engine. The sliders beside it move the same parts.', panel: `
      <div class="p0 kgrp">${slider('lm', 'Mass of the rock', 20, 400, 10, 200, ' kg')}${slider('ld', 'Rock to pivot', .3, 3, .05, 1.5, ' m')}${slider('lf', 'Your push', 0, 800, 5, 0, ' N')}</div>
      <div class="p1 kgrp" hidden>${slider('wm', 'Mass of the sack', 10, 150, 5, 100, ' kg')}${slider('wn', 'Ropes that hold it', 1, 6, 1, 1)}${slider('wl', 'Rope you have pulled', 0, 18, .1, 0, ' m')}</div>
      <div class="p2 kgrp" hidden>${slider('ga', 'Teeth on your wheel', 8, 40, 1, 12)}${slider('gb', 'Teeth on the last wheel', 8, 40, 1, 24)}${slider('gt', 'Turn of the handle', 0, 360, 1, 0, '°')}${slider('gr', 'Turns each minute', 2, 40, 1, 10)}
        <label class="check"><input type="checkbox" class="idle"> Put a wheel in between</label><div class="row"><button type="button" class="btn y spin">Turn it for me</button></div></div>
      <div class="p3 kgrp" hidden>${slider('ec', 'Turn of the crank', 0, 720, 1, 40, '°')}${slider('er', 'Compression ratio', 5, 14, .1, 8, ' : 1')}${slider('es', 'Turns each minute', 5, 90, 5, 20)}<div class="row"><button type="button" class="btn y go">Start the engine</button></div></div>
      <div class="stats"><div class="stat"><small class="l1"></small><b class="o1"></b></div><div class="stat"><small class="l2"></small><b class="o2"></b></div><div class="stat"><small class="l3"></small><b class="o3"></b></div></div>
      <div class="mathbox eq"></div><div class="out msg" aria-live="polite"></div>
      <div class="row"><button type="button" class="btn ghost rec">Record</button></div>` });
    const g = k => +$('.' + k, el).value, put = (k, t) => { const e = $('.' + k, el); if (e.textContent !== t) e.textContent = t; }, html = (k, t) => { const e = $('.' + k, el); if (e.__t !== t) { e.__t = t; e.innerHTML = t; } };
    const UNIT = { lm: ' kg', ld: ' m', lf: ' N', wm: ' kg', wn: '', wl: ' m', ga: '', gb: '', gt: '°', gr: '', ec: '°', er: ' : 1', es: '' };
    const show = k => put(k + 'v', +g(k).toFixed(2) + UNIT[k]);
    let view = 0, geo = {}, tilt = -1, turn = 0, crank = 40, spin = false, go = false, S = ['', '', '', ''], own = false, sparks = 0;
    // the slider shows one turn, the wheel remembers all of them
    const follow = (now, to, n) => now + mod(to - now + n / 2, n) - n / 2, quiet = (k, v) => { $('.' + k, el).value = v; show(k); };
    Object.keys(UNIT).forEach(k => $('.' + k, el).addEventListener('input', () => { show(k); STEM.markTried('machines-lab'); if (k === 'gt' && !own) turn = follow(turn, g('gt'), 360); if (k === 'ec' && !own) crank = follow(crank, g('ec'), 720); }));
    const steer = (k, v) => { own = true; kit.put(el, k, v); own = false; };
    const cv = $('.fig canvas', el), log = kit.logger(el, ['Machine', 'Settings', 'First', 'Second', 'Third'], { name: 'machines' });
    kit.views(el, VIEWS, v => { view = v; [0, 1, 2, 3].forEach(i => { $('.p' + i, el).hidden = i !== v; }); ['pivot', 'push', 'rope', 'handle', 'pin'].forEach(k => hand.off(k)); });
    $('.spin', el).onclick = () => { spin = !spin; $('.spin', el).textContent = spin ? 'Stop' : 'Turn it for me'; };
    $('.go', el).onclick = () => { go = !go; $('.go', el).textContent = go ? 'Stop the engine' : 'Start the engine'; };
    $('.rec', el).onclick = () => log.add([VIEWS[view], ...S]);
    const mis = kit.missions(el, [
      { id: 'lever', title: 'Lift a rock of 300 kg with a push below 300 N', hint: 'Lever: 300 kg weighs 2,940 N. Which arm should be short, and which long?', check: s => s.lever },
      { id: 'pulley', title: 'Raise 100 kg by 2 m with a pull below 250 N', hint: 'Pulleys: more ropes share the weight, but look at how much rope you must pull.', check: s => s.pulley },
      { id: 'gears', title: 'Make the last wheel turn 3 times as fast, the same way round', hint: 'Gears: two wheels that touch turn opposite ways. What does a third one change?', check: s => s.gears },
      { id: 'engine', title: 'Reach 60% ideal efficiency without knocking, then turn past the spark', hint: 'Engine: squeeze harder, but not so hard that petrol lights itself.', check: s => s.engine }
    ], 'machines-lab');
    const hand = kit.grab(cv, {
      pivot: { move(x) { kit.put(el, 'ld', (x - geo.x0) / geo.s); } }, push: { move(x, y) { kit.put(el, 'lf', (geo.ey - y) / geo.fs); } },
      rope: { move(x, y) { kit.put(el, 'wl', clamp((y - geo.ry) / geo.rs, 0, 1) * geo.most); } },
      handle: { down() { if (spin) $('.spin', el).click(); }, move(x, y) { turn = follow(turn, Math.atan2(y - geo.cy, x - geo.cx) / RAD, 360); steer('gt', Math.round(mod(turn, 360))); } },
      pin: { down() { if (go) $('.go', el).click(); }, move(x, y) { crank = follow(crank, follow(crank, Math.atan2(x - geo.cx, geo.cy - y) / RAD, 360), 720); steer('ec', Math.round(mod(crank, 720))); } }
    });

    // ---------- drawing
    const rect = (c, x, y, w, h, rad, fill, stroke, lw = 1.5) => { c.beginPath(); c.roundRect(x, y, w, h, rad); if (fill) { c.fillStyle = fill; c.fill(); } if (stroke) { c.strokeStyle = stroke; c.lineWidth = lw; c.stroke(); } };
    const line = (c, pts, col, lw, dash = []) => { c.setLineDash(dash); c.strokeStyle = col; c.lineWidth = lw; c.lineJoin = c.lineCap = 'round'; c.beginPath(); pts.forEach(([x, y], i) => i ? c.lineTo(x, y) : c.moveTo(x, y)); c.stroke(); c.setLineDash([]); };
    const disc = (c, x, y, R, fill, stroke, lw = 2) => { c.beginPath(); c.arc(x, y, Math.max(0, R), 0, TAU); if (fill) { c.fillStyle = fill; c.fill(); } if (stroke) { c.strokeStyle = stroke; c.lineWidth = lw; c.stroke(); } };
    const text = (c, s, x, y, col = T.ink, size = 13, al = 'center', wt = 600, halo = true) => { c.font = `${wt} ${size}px system-ui,sans-serif`; c.textAlign = al; if (halo) { c.lineWidth = 4; c.lineJoin = 'round'; c.strokeStyle = T.card; c.strokeText(s, x, y); } c.fillStyle = col; c.fillText(s, x, y); };
    const arrow = (c, x, y0, y1, col, lw = 5) => { const d = Math.sign(y1 - y0) || 1; line(c, [[x, y0], [x, y1 - d * 4]], col, lw); c.beginPath(); c.moveTo(x, y1); c.lineTo(x - 9, y1 - d * 13); c.lineTo(x + 9, y1 - d * 13); c.closePath(); c.fillStyle = col; c.fill(); };
    const light = () => { const m = /(\d+)\D+(\d+)\D+(\d+)/.exec(T.bg); return !m || +m[1] + +m[2] + +m[3] > 380; };
    const pull3 = () => light() ? '#2f7d4f' : '#7fd6a0', weigh = () => light() ? '#b23a2e' : '#ff9d92', WOOD = '#a9753f', WOOD2 = '#7d5229', STEEL = '#8593aa', DARK = '#3b475e';
    const floor = (c, w, h, y) => { c.fillStyle = light() ? '#d9cdb8' : '#3a332a'; c.fillRect(0, y, w, h - y); line(c, [[0, y], [w, y]], light() ? '#a8977a' : '#6a5d4a', 2); };
    const sack = (c, x, y, R) => { c.beginPath(); c.moveTo(x - R * .35, y); c.bezierCurveTo(x - R * 1.5, y + R * .7, x - R * 1.1, y + R * 2, x, y + R * 2); c.bezierCurveTo(x + R * 1.1, y + R * 2, x + R * 1.5, y + R * .7, x + R * .35, y); c.closePath(); c.fillStyle = '#d8bf8e'; c.fill(); c.strokeStyle = '#8d7443'; c.lineWidth = 2; c.stroke(); line(c, [[x - R * .4, y + 3], [x + R * .4, y + 3]], '#7d5229', 4); };

    function leverView(c, w, h, dt) {
      const kg = g('lm'), arm = g('ld'), F = g('lf'), W = kg * G, L = lever(kg, arm), net = F * (PLANK - arm) - W * arm, near = Math.abs(net) < W * arm * .015, s = Math.min((w - 70) / 4.3, h * .7), x0 = (w - PLANK * s) / 2, gy = h - 34, py = gy - .66 * s, fs = h * .34 / 800;
      if (!near && dt) tilt = clamp(tilt + Math.sign(net) * dt * clamp(Math.abs(net) / (W * arm) * 5, .5, 3), -1, 1);
      const a = tilt * 9 * RAD, px = x0 + arm * s, P = (d, up = 0) => [px + d * s * Math.cos(a) + up * Math.sin(a), py + d * s * Math.sin(a) - up * Math.cos(a)], rock = P(-arm), end = P(PLANK - arm), R = 13 + Math.cbrt(kg) * s * .034;
      floor(c, w, h, gy); const rest = py + arm * s * Math.sin(9 * RAD) + 7; for (let y = rest, k = 0; y < gy - 1; y += 11, k++) rect(c, x0 - 22 + (k % 2) * 4, y, 40, Math.min(11, gy - y), 1, '#b06a4c', '#7f452e', 1);
      c.beginPath(); c.moveTo(px, py + 5); c.lineTo(px - 24, gy); c.lineTo(px + 24, gy); c.closePath(); c.fillStyle = STEEL; c.fill(); c.strokeStyle = DARK; c.lineWidth = 2; c.stroke();
      line(c, [P(-arm - .06), P(PLANK - arm + .06)], WOOD2, 15); line(c, [P(-arm - .06, 1.5), P(PLANK - arm + .06, 1.5)], WOOD, 10);
      const top = P(-arm, 7); c.save(); c.translate(...top); c.rotate(a); c.beginPath(); [[-1, 0], [-1.15, -.7], [-.6, -1.45], [.2, -1.6], [.95, -1.1], [1.1, -.35], [.85, 0]].forEach(([x, y], i) => i ? c.lineTo(x * R, y * R) : c.moveTo(x * R, y * R)); c.closePath(); c.fillStyle = '#8f8a83'; c.fill(); c.strokeStyle = '#5f5a53'; c.lineWidth = 2; c.stroke(); c.fillStyle = 'rgba(255,255,255,.16)'; c.beginPath(); c.moveTo(-.6 * R, -1.45 * R); c.lineTo(.2 * R, -1.6 * R); c.lineTo(-.1 * R, -.8 * R); c.lineTo(-.9 * R, -.6 * R); c.fill(); text(c, `${kg} kg`, 0, -R * .5, '#fff', 13, 'center', 700, false); c.restore();
      // the two arms, and the two forces
      const ay = gy - 10; line(c, [[rock[0], ay], [px - 28, ay]], weigh(), 2, [5, 4]); line(c, [[px + 28, ay], [end[0], ay]], pull3(), 2, [5, 4]); text(c, `${sig(arm)} m`, (rock[0] + px) / 2, gy + 20, weigh()); text(c, `${sig(PLANK - arm)} m`, (px + end[0]) / 2, gy + 20, pull3());
      const ty = end[1] - 12; geo = { x0, s, ey: ty - 16, fs }; const hy = ty - 16 - F * fs; arrow(c, end[0], hy, ty, pull3(), 7); text(c, `${F} N`, end[0] - 32, Math.min(hy + 5, ty - 14), pull3(), 14, 'right', 700);
      hand.at('push', end[0], hy, 11); hand.at('pivot', px, gy - .22 * s, 12);
      const up = tilt > .97; put('l1', 'Push you need'); put('o1', `${sig(L.need)} N`); put('l2', 'The lever multiplies by'); put('o2', `${sig(L.gain)}`); put('l3', 'Weight of the rock'); put('o3', `${sig(W)} N`);
      html('eq', `push × ${sig(PLANK - arm)} m = ${sig(W)} N × ${sig(arm)} m<br>push = <b>${sig(L.need)} N</b>`);
      html('msg', `<p>${near ? 'Balanced: both sides turn equally hard, so the plank stays where it is.' : up ? `The rock is up. Your end went down ${sig(L.gain)} times as far as the rock went up: what you save in force, you pay in distance.` : F < 5 ? 'Pull the green arrow upwards to push harder. Then move the pivot and try again.' : 'Not enough yet. Push harder, or bring the pivot closer to the rock.'}</p>`);
      S = [`${kg} kg, ${sig(arm)} m from the pivot`, `needs ${sig(L.need)} N`, `×${sig(L.gain)}`, up ? 'lifted' : 'not lifted']; return { lever: up && kg >= 300 && F < 300 };
    }

    function pulleyView(c, w, h) {
      const kg = g('wm'), n = g('wn'), most = 3 * n, L = Math.min(g('wl'), most), high = L / n, F = pull(kg, n), W = kg * G, sp = clamp(w * .07, 24, 46), R = sp / 2, gy = h - 30, by = 30, top = by + 34 + R, sr = 12 + Math.cbrt(kg) * 3.2, span = gy - top - R * 2 - sr * 2 - 44, low = top + R + 24 + span * (1 - high / 3), xh = w * .5 + sp * n * .5 + (w < 480 ? 10 : 40), X = i => xh - i * sp;
      floor(c, w, h, gy); rect(c, w * .08, by - 14, w * .84, 16, 3, WOOD, WOOD2); [w * .1, w * .88].forEach(x => rect(c, x, by, 12, gy - by, 0, WOOD, WOOD2));
      const metre = span / 3; for (let m = 0; m <= 3; m++) { const y = low + (high - m) * metre + R + 20 + sr * 2; line(c, [[w * .1 + 14, y], [w * .1 + 26, y]], T.mut, 2); text(c, `${m} m`, w * .1 + 32, y + 4, T.mut, 11, 'left'); }
      const col = '#c9a45c', edge = '#7a5d24', cx = (X(1) + X(n)) / 2, rope = (pts) => { line(c, pts, edge, 5); line(c, pts, col, 3); };
      const frame = (a, b, y, up) => { rect(c, Math.min(X(a), X(b)) - R * .25, y - 5, Math.abs(X(a) - X(b)) + R * .5, 10, 4, DARK); };
      // the ropes that hold the sack, then the one in your hand
      for (let i = 1; i <= n; i++) rope([[X(i), i === n && n % 2 === 0 ? by + 2 : top], [X(i), i === n && n % 2 ? low + R + 6 : low]]);
      const ry = top + R + 20, rs = gy - 26 - ry, hy = ry + rs * (L / most); geo = { ry, rs, most }; rope([[xh, top], [xh, hy + 14]]); for (let k = 0; k < Math.min(6, Math.floor(L / 2)); k++) { c.beginPath(); c.ellipse(xh + 6, gy - 4 - k * 4, 20, 5, 0, 0, TAU); c.strokeStyle = edge; c.lineWidth = 4; c.stroke(); c.strokeStyle = col; c.lineWidth = 2.4; c.stroke(); }
      const wheel = (a, y, up, way) => { const x = (X(a) + X(a + 1)) / 2; c.beginPath(); c.arc(x, y, R, up ? Math.PI : 0, up ? 0 : Math.PI); c.strokeStyle = edge; c.lineWidth = 5; c.stroke(); c.strokeStyle = col; c.lineWidth = 3; c.stroke(); disc(c, x, y, R - 3, STEEL, DARK, 1.5); const q = way * (L * (n - a) / n) * 6; for (let k = 0; k < 3; k++) line(c, [[x + Math.cos(q + k * TAU / 3) * 4, y + Math.sin(q + k * TAU / 3) * 4], [x + Math.cos(q + k * TAU / 3) * (R - 7), y + Math.sin(q + k * TAU / 3) * (R - 7)]], '#dfe5ef', 2.5); disc(c, x, y, 3.5, DARK); return x; };
      for (let i = 0; i <= n - 1; i += 2) { const x = (X(i) + X(i + 1)) / 2; line(c, [[x, by], [x, top]], DARK, 5); wheel(i, top, true, 1); }
      for (let i = 1; i <= n - 1; i += 2) { wheel(i, low, false, -1); const x = (X(i) + X(i + 1)) / 2; line(c, [[x, low], [x, low + R + 8]], DARK, 4); }
      line(c, [[Math.min(X(1), X(n)) - 4, low + R + 8], [Math.max(X(1), X(n)) + 4, low + R + 8]], DARK, 6); line(c, [[cx, low + R + 8], [cx, low + R + 22]], DARK, 4); sack(c, cx, low + R + 20, sr); text(c, `${kg} kg`, cx, low + R + 26 + sr, '#4b3a15', 13, 'center', 700, false);
      arrow(c, xh + 26, hy - 8, hy + 40, pull3(), 6); text(c, `${sig(F)} N`, xh + 40, hy + 18, pull3(), 14, 'left', 700); hand.at('rope', xh, hy, 12);
      const eff = kg * G * high / (F * L || 1); put('l1', 'Pull you need'); put('o1', `${sig(F)} N`); put('l2', 'Sack has risen'); put('o2', `${sig(high)} m`); put('l3', 'Rope pulled'); put('o3', `${sig(L)} m`);
      html('eq', `weight ${sig(W)} N shared by ${n} rope${n > 1 ? 's' : ''}: ${sig(W / n)} N each<br>with rubbing in the wheels: <b>${sig(F)} N</b>${L ? `<br>work: you ${sig(F * L)} J, the sack ${sig(W * high)} J, so ${Math.round(eff * 100)}% is useful` : ''}`);
      html('msg', `<p>${n === 1 ? 'One rope over one wheel saves no force. It only lets you pull downwards, with your own weight to help.' : high >= 3 ? `At the top. You pulled ${sig(L)} m of rope to raise the sack ${sig(high)} m.` : `${n} ropes hold the sack, so each carries a part. To raise it 1 m, every one of them must get 1 m shorter: you pull ${n} m.`}</p>`);
      S = [`${kg} kg, ${n} ropes`, `pull ${sig(F)} N`, `risen ${sig(high)} m`, `rope ${sig(L)} m`]; return { pulley: kg >= 100 && high >= 2 && F < 250 };
    }

    const IDLE = 16;
    const gear = (c, x, y, z, m, a, fill, edge) => { const R = m * z / 2, p = TAU / z, ro = R + m * .95, ri = R - m * 1.15, at = (q, rad) => [x + Math.cos(q) * rad, y + Math.sin(q) * rad]; c.beginPath(); for (let i = 0; i < z; i++) { const q = a + i * p; [[-.28, ri], [-.235, R], [-.12, ro], [.12, ro], [.235, R], [.28, ri]].forEach(([k, rad], j) => { const v = at(q + k * p, rad); i || j ? c.lineTo(...v) : c.moveTo(...v); }); } c.closePath(); c.fillStyle = fill; c.fill(); c.strokeStyle = edge; c.lineWidth = 1.4; c.stroke();
      const hub = Math.max(5, R * .18); if (R > 46) for (let k = 0; k < 5; k++) { const q = a + k * TAU / 5 + .3; c.beginPath(); c.arc(...at(q, (ri + hub) / 2), (ri - hub) * .3, 0, TAU); c.fillStyle = T.card; c.fill(); c.strokeStyle = edge; c.stroke(); }
      disc(c, x, y, hub, DARK); disc(c, ...at(a, ri - m * 1.1), Math.max(3, m * .55), '#c0392b'); };
    function gearView(c, w, h, dt) {
      const z1 = g('ga'), z2 = g('gb'), mid = $('.idle', el).checked, zs = mid ? [z1, IDLE, z2] : [z1, z2], sum = zs.reduce((a, b) => a + b, 0), m = Math.min((w - 34) / (sum + 2.4), (h - 92) / (Math.max(...zs) + 2.4), 15), y = h / 2 - 8, ratio = z1 / z2;
      if (spin && dt) { turn += g('gr') * 6 * dt; quiet('gt', Math.round(mod(turn, 360))); } let x = (w - sum * m) / 2, a = turn * RAD; const P = Math.PI * m, cols = mid ? ['#d8aa4e', '#aab5c6', '#7f9cc9'] : ['#d8aa4e', '#7f9cc9'], edges = mid ? ['#7a5a18', '#56627a', '#34507f'] : ['#7a5a18', '#34507f'];
      let last = null; zs.forEach((z, i) => { const R = m * z / 2; x += R; if (last) a = Math.PI - (last.R * last.a + P / 2) / R; gear(c, x, y, z, m, a, cols[i], edges[i]); text(c, `${z} teeth`, x, y + R + m + 20, T.ink, 13); last = { R, a, x }; if (!i) { geo = { cx: x, cy: y }; const hr = R * .62, hx = x + Math.cos(turn * RAD) * hr, hy = y + Math.sin(turn * RAD) * hr; line(c, [[x, y], [hx, hy]], DARK, 9); disc(c, hx, hy, 9, '#c0392b', '#fff'); hand.at('handle', hx, hy, 14); } x += R; });
      const same = mid, rounds = turn / 360; put('l1', 'Last wheel turns'); put('o1', `${sig(ratio)} × as fast`); put('l2', 'Its turning force'); put('o2', `${sig(1 / ratio)} × yours`); put('l3', 'Direction'); put('o3', same ? 'The same way' : 'The other way');
      html('eq', `speed = yours × ${z1} ÷ ${z2} = <b>${sig(ratio)}</b><br>${sig(Math.abs(rounds))} turns of yours, ${sig(Math.abs(rounds * ratio))} of the last wheel`);
      html('msg', `<p>${mid ? `The wheel in between has ${IDLE} teeth. It changes the direction, not the speed: every tooth that comes in on one side goes out on the other.` : ratio > 1.02 ? 'Faster, but with less turning force: like the high gear of a bicycle on a flat road.' : ratio < .98 ? 'Slower, but with more turning force: like the low gear of a bicycle on a hill.' : 'Equal wheels: the same speed and force, turning the other way.'}</p>`);
      S = [`${z1} and ${z2} teeth${mid ? ', one between' : ''}`, `speed ×${sig(ratio)}`, `force ×${sig(1 / ratio)}`, same ? 'same way' : 'other way']; return { gears: mid && Math.abs(ratio - 3) < .001 && Math.abs(turn) >= 30 };
    }

    function engineView(c, w, h, dt) {
      const r = g('er'); let was = mod(crank, 720); if (go && dt) { crank += g('es') * 6 * dt; quiet('ec', Math.round(mod(crank, 720))); }
      const d = mod(crank, 720), E = engine(d, r), knock = r > KNOCK, a = d * RAD; if (dt && (d >= 360 && d < 400) && !(was >= 360 && was < 400)) sparks = .22; sparks = Math.max(0, sparks - dt);
      // the engine on the left (or on top), its pressure and volume beside it
      const wide = w > 460, ew = wide ? w * .5 : w * .52, cr = Math.min((h - 78) / 6.45, ew * .2), bore = cr * 2.05, cx = ew * .5, cy = h - cr * 1.35 - 14, topDead = cy - cr * (1 + ROD), head = topDead - cr * .62, gap = clamp(cr * 2 / (r - 1), 4, cr), roof = head - gap;
      const py = head + cr * 2 * stroke(d), pin = [cx + Math.sin(a) * cr, cy - Math.cos(a) * cr], wrist = [cx, topDead + cr * 2 * stroke(d)]; geo = { cx, cy };
      const hot = E.q === 2 ? clamp(E.p / E.p3, 0, 1) : 0, gas = E.q === 0 ? '#9fc4ea' : E.q === 1 ? `rgb(${Math.round(159 + 60 * E.p / E.p2)},${Math.round(196 - 40 * E.p / E.p2)},${Math.round(234 - 110 * E.p / E.p2)})` : E.q === 2 ? `rgb(255,${Math.round(170 - 60 * hot)},${Math.round(90 - 40 * hot)})` : '#b9b2ab';
      rect(c, cx - bore / 2 - 12, roof - 12, bore + 24, cy - cr * 1.25 - roof + 12, 6, light() ? '#c6cedb' : '#46536b', DARK, 2); c.beginPath(); c.arc(cx, cy, cr * 1.42, 0, TAU); c.fillStyle = light() ? '#c6cedb' : '#46536b'; c.fill(); c.strokeStyle = DARK; c.lineWidth = 2; c.stroke(); c.fillStyle = light() ? '#eef1f6' : '#1d2636'; c.fillRect(cx - bore / 2, roof, bore, cy - roof); disc(c, cx, cy, cr * 1.28, light() ? '#eef1f6' : '#1d2636');
      c.fillStyle = gas; c.fillRect(cx - bore / 2, roof, bore, py - roof); const many = 26; c.fillStyle = E.q === 2 ? '#fff0b8' : E.q === 3 ? '#77706a' : '#3f6fa8'; for (let i = 0; i < many; i++) { const t = performance.now() / 1000 * (E.q === 2 ? 3 : 1), ux = .5 + .46 * Math.sin(i * 2.4 + t * (1 + i % 3 * .4)), uy = .5 + .46 * Math.cos(i * 1.7 + t * (1.2 + i % 4 * .3)); if (E.q === 0 && i / many > stroke(d) + .1 || E.q === 3 && i / many > 1 - stroke(d % 180 + 180) && i / many > stroke(d) + .1) continue; c.beginPath(); c.arc(cx - bore / 2 + 4 + (bore - 8) * ux, roof + 3 + Math.max(0, py - roof - 6) * uy, 2, 0, TAU); c.fill(); }
      if (sparks > 0) { c.save(); c.globalAlpha = sparks / .22; disc(c, cx, roof + gap * .5, bore * .45, '#fff3b0'); c.restore(); }
      // valves, pipes and the plug
      [[-1, E.q === 0, '#5d9bd8', 'air and fuel'], [1, E.q === 3, '#8d857d', 'burnt gas']].forEach(([k, open, col]) => { const x = cx + k * bore * .29, lift = open ? Math.min(8, gap * .8) : 0; line(c, [[x + k * bore * .55, roof - 24], [x, roof - 24], [x, roof - 8]], DARK, 15); line(c, [[x + k * bore * .55, roof - 24], [x, roof - 24], [x, roof - 8]], open ? col : (light() ? '#e2e7ef' : '#2b3650'), 10); line(c, [[x, roof - 42 + lift], [x, roof - 1 + lift]], '#59657a', 3); line(c, [[x - bore * .15, roof + lift], [x + bore * .15, roof + lift]], '#59657a', 4.5); });
      rect(c, cx - 4, roof - 34, 8, 30, 2, '#f4f6fa', DARK); line(c, [[cx, roof - 4], [cx, roof + 3]], '#d79a1e', 3);
      // piston, rod and crank
      rect(c, cx - bore / 2 + 1.5, py, bore - 3, cr * 1.05, 4, '#aab5c6', DARK, 2); [.16, .32].forEach(q => line(c, [[cx - bore / 2 + 3, py + cr * q], [cx + bore / 2 - 3, py + cr * q]], DARK, 2)); disc(c, cx, cy, cr * .42, STEEL, DARK); const back = [cx - Math.sin(a) * cr * .75, cy + Math.cos(a) * cr * .75]; line(c, [back, pin], DARK, cr * .42); line(c, [back, pin], STEEL, cr * .42 - 4); const wr = [cx, py + cr * .62]; line(c, [wr, pin], DARK, cr * .3); line(c, [wr, pin], '#d3dae5', cr * .3 - 4); disc(c, ...wr, 5, DARK); disc(c, cx, cy, 6, DARK); disc(c, ...pin, 8, '#c0392b', '#fff'); hand.at('pin', ...pin, 13);
      if (E.q === 2 && d < 530) arrow(c, cx, py - Math.min(8, gap), py + cr * .9, '#fff', 4);
      // pressure against volume
      const gx = ew + (wide ? 38 : 26), gw = w - gx - 14, gh = wide ? h * .58 : h * .5, gy = 34, V = v => gx + gw * (v / 650), Y = p => gy + gh - gh * Math.min(1, p / 105), cur = (f, a0, a1) => { const pts = []; for (let i = 0; i <= 40; i++) { const e = engine(f(a0 + (a1 - a0) * i / 40), r); pts.push([V(e.v), Y(e.p)]); } return pts; };
      const up = cur(q => q, 180, 359.9), dn = cur(q => q, 360, 539.9); c.beginPath(); [...up, ...dn].forEach(([x, y], i) => i ? c.lineTo(x, y) : c.moveTo(x, y)); c.closePath(); c.fillStyle = 'rgba(215,154,30,.2)'; c.fill(); line(c, [[gx, gy], [gx, gy + gh], [gx + gw, gy + gh]], T.mut, 1.5); line(c, up, light() ? '#35558a' : '#9dbcf5', 2.4); line(c, dn, weigh(), 2.4); disc(c, V(E.v), Y(E.p), 6, '#d79a1e', '#fff'); text(c, 'Pressure', gx, gy - 12, T.mut, 11.5, 'left'); text(c, 'Volume', gx + gw, gy + gh + 17, T.mut, 11.5, 'right'); if (gw > 110) text(c, 'work', V(E.vc + 110), Y(E.p3 * .15), T.ink, 12);
      const bw = gw / 4, yb = gy + gh + 34; STROKES.forEach((s, i) => { rect(c, gx + i * bw + 1, yb, bw - 2, 8, 2, i === E.q ? '#d79a1e' : light() ? '#d5dbe6' : '#36425a'); }); text(c, STROKES[E.q], gx, yb + 28, T.ink, 15, 'left', 700);
      put('l1', 'Pressure in the cylinder'); put('o1', `${sig(E.p)} bar`); put('l2', 'Ideal efficiency'); put('o2', `${(E.eff * 100).toFixed(1)}%`); put('l3', 'Work each cycle'); put('o3', knock ? '–' : `${Math.round(E.work)} J`);
      kit.warn(el, knock ? 'Knocking: squeezed this hard, petrol lights itself before the spark and hammers the piston.' : ''); html('eq', `efficiency = 1 − 1 ÷ r<sup>0.4</sup> = 1 − 1 ÷ ${sig(r)}<sup>0.4</sup> = <b>${(E.eff * 100).toFixed(1)}%</b><br>one cycle = 4 strokes = 2 turns`); html('msg', `<p><b>${STROKES[E.q]}.</b> ${SAY[E.q]}</p>`);
      S = [`ratio ${sig(r)} : 1, ${Math.round(d)}°`, `${sig(E.p)} bar`, `${(E.eff * 100).toFixed(1)}% ideal`, STROKES[E.q]]; return { engine: !knock && E.eff >= .6 && E.q === 2 };
    }
    return { frame(dt) {
      const { c, w, h } = fit(cv), d = Math.min(.05, dt || 0); c.fillStyle = T.card; c.fillRect(0, 0, w, h); if (view !== 3) kit.warn(el, '');
      mis.check([leverView, pulleyView, gearView, engineView][view](c, w, h, d)); hand.draw(c);
    }, test: { lever, pull, engine, otto, stroke } };
  } });
})();
