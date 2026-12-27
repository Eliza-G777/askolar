/* Physics: where electricity comes from.
   1. Magnet and coil: push the magnet by hand. Flux through the coil Φ(x) = B·A / (1 + (x/a)²)^1.5, voltage = −N·ΔΦ/Δt (Faraday),
      and with the circuit closed the current pushes back on the magnet (Lenz).
   2. A generator at a small dam: the water's power ρ·g·Q·H·η turns a coil; the speed settles where the lamps use exactly that power,
      (N·B·A·ω)² / 2R = P. Peak voltage N·B·A·ω, frequency ω / 2π.
   3. The power line: I = P / V, power lost in the wires I²R. Why electricity travels at a high voltage. */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const TAU = Math.PI * 2, r = (v, d = 2) => +(+v).toFixed(d), sig = v => v === 0 ? '0' : Math.abs(v) >= 100 ? String(Math.round(v)) : Math.abs(v) >= 10 ? v.toFixed(1) : v.toFixed(2);
const minus = s => String(s).replace('-', '−');
// ---------- the physics, in SI units
const AREA = 1e-3, REACH = 4;                                           // coil 10 cm², field fades over about 4 cm
const flux = (B, x) => B * AREA / Math.pow(1 + (x / REACH) ** 2, 1.5);
const BULB = 4, coilR = n => n * .01, FULL = .25;                        // ohms, ohms, watts for full brightness
const GEN = { B: .3, A: .02, eff: .6 }, LAMP = 4840;                     // one 10 W, 220 V lamp is 220²/10 = 4840 Ω
const water = (q, H) => 1000 * 9.8 * (q / 1000) * H * GEN.eff;
const generator = (q, H, n, lamps) => { const P = water(q, H), R = LAMP / lamps, k = n * GEN.B * GEN.A, w = Math.sqrt(2 * R * P) / k; return { P, R, w, hz: w / TAU, peak: k * w, rms: k * w / Math.SQRT2 }; };
const OHM_KM = .05;
const line = (mw, kv, km) => { const P = mw * 1e6, I = P / (kv * 1e3), R = OHM_KM * km, lost = I * I * R; return { I, R, lost: lost / 1e6, part: lost / P }; };

const COPPER = '#b8692e', COPPER2 = '#e09a58', NORTH = '#c0392b', SOUTH = '#2f5fb3';
SIMS.push({ id: 'electricity-maker', subject: 'physics', position: 9, title: 'Make electricity: magnet, dam and power line', level: 'Grade 10–12',
  blurb: 'Push a magnet through a coil with your own hand and light a bulb. Then open the gate of a dam to give a village 220 volts, and send the power to a town without losing it on the way.',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['Magnet', 'Dam', 'Power line'], aria: 'A magnet, a coil and a bulb; a dam with a generator; a power line to a town. The sliders beside it move the same things.', panel: `
      <div class="p0 kgrp">${slider('mx', 'Magnet position', -16, 16, .1, -13, ' cm')}${slider('mn', 'Turns in the coil', 50, 1000, 50, 400)}${slider('mb', 'Strength of the magnet', .1, 1, .05, .5, ' T')}${slider('ms', 'Speed of the machine', 10, 200, 5, 80, ' cm/s')}
        <label class="check"><input type="checkbox" class="flip"> Turn the magnet round</label><label class="check"><input type="checkbox" class="shut" checked> Circuit closed</label>
        <div class="row"><button type="button" class="btn y pass">Send it through</button><button type="button" class="btn ghost shake">Shake it</button></div></div>
      <div class="p1 kgrp" hidden>${slider('gq', 'Water through the gate', 0, 40, .5, 4, ' L/s')}${slider('gh', 'Height of the water', 2, 20, .5, 6, ' m')}${slider('gn', 'Turns in the generator', 40, 400, 5, 100)}${slider('gl', 'Lamps switched on', 5, 60, 1, 20)}</div>
      <div class="p2 kgrp" hidden>${slider('lv', 'Voltage of the line', 11, 400, 1, 33, ' kV')}${slider('lp', 'Power sent', 10, 300, 5, 100, ' MW')}${slider('ld', 'Distance to the town', 10, 500, 10, 200, ' km')}</div>
      <div class="stats"><div class="stat"><small class="l1"></small><b class="o1"></b></div><div class="stat"><small class="l2"></small><b class="o2"></b></div><div class="stat"><small class="l3"></small><b class="o3"></b></div></div>
      <div class="mathbox eq"></div><div class="out msg" aria-live="polite"></div>
      <div class="row"><button type="button" class="btn y rec">Record</button></div>` });
    const g = k => +$('.' + k, el).value, on = k => $('.' + k, el).checked, put = (k, t) => { const e = $('.' + k, el); if (e.textContent !== t) e.textContent = t; };
    const UNIT = { mx: ' cm', mn: '', mb: ' T', ms: ' cm/s', gq: ' L/s', gh: ' m', gn: '', gl: '', lv: ' kV', lp: ' MW', ld: ' km' };
    Object.keys(UNIT).forEach(k => $('.' + k, el).addEventListener('input', () => { put(k + 'v', minus(r(g(k)) + UNIT[k])); STEM.markTried('electricity-maker'); if (k === 'mx' && !own) run = null; }));
    const cv = $('.fig canvas', el), log = kit.logger(el, ['Part', 'Settings', 'Voltage', 'Current or frequency', 'Power'], { name: 'electricity-maker' });
    let view = 0, own = false, X = g('mx'), was = X, emf = 0, best = 0, trace = [], tt = 0, still = 0, moved = false, run = null, needle = 0, ang = 0, drop = [], bright = 0, geo = {}, S = {};
    kit.views(el, ['Magnet', 'Dam', 'Power line'], v => { view = v; [0, 1, 2].forEach(i => { $('.p' + i, el).hidden = i !== v; }); trace = []; ['magnet', 'gate', 'volt'].forEach(k => hand.off(k)); });
    const mis = kit.missions(el, [
      { id: 'light', title: 'Light the bulb fully with your own hand', hint: 'Magnet: only a quick movement makes a voltage. More turns and a stronger magnet help.', check: s => s.glow >= 1 },
      { id: 'still', title: 'Show that a magnet lying still makes nothing', hint: 'Leave the strongest magnet you have inside the coil and look at the meter.', check: s => s.rest },
      { id: 'village', title: 'Give the village 220 V at 50 Hz', hint: 'Dam: the water sets how much power there is, the turns set the voltage for each turn of the wheel. Within 4% counts.', check: s => s.village },
      { id: 'line', title: 'Send 100 MW or more over 200 km and lose less than 2%', hint: 'Power line: what happens to the current when the voltage goes up?', check: s => s.line }
    ], 'electricity-maker');
    const msg = t => { if ($('.msg', el).__t !== t) { $('.msg', el).__t = t; $('.msg', el).innerHTML = `<p>${t}</p>`; } };
    const labels = (a, b, c) => { put('l1', a); put('l2', b); put('l3', c); };
    const eq = t => { const e = $('.eq', el); if (e.__t !== t) { e.__t = t; e.innerHTML = t; } };
    $('.pass', el).onclick = () => { run = { kind: 'pass', dir: X > 0 ? -1 : 1 }; best = 0; };
    $('.shake', el).onclick = () => { run = { kind: 'shake', t: 0 }; best = 0; };
    $('.rec', el).onclick = () => { if (view === 0) log.add(['Magnet and coil', `${g('mn')} turns, ${g('mb')} T`, `${sig(best)} V highest`, on('shut') ? `${sig(best / (BULB + coilR(g('mn'))) * 1000)} mA` : 'open circuit', '']);
      else if (view === 1) log.add(['Dam', `${g('gq')} L/s, ${g('gh')} m, ${g('gn')} turns, ${g('gl')} lamps`, `${sig(S.rms)} V`, `${sig(S.hz)} Hz`, `${sig(S.P)} W`]);
      else log.add(['Power line', `${g('lp')} MW, ${g('ld')} km`, `${g('lv')} kV`, `${sig(S.I)} A`, `${sig(Math.min(100, S.part * 100))}% lost`]); };
    const machine = v => { own = true; kit.put(el, 'mx', v); own = false; };   // the machine moves the slider too, but only a person stops it
    const hand = kit.grab(cv, {
      magnet: { down() { run = null; best = 0; }, move(x) { kit.put(el, 'mx', (x - geo.cx) / geo.s); } },
      gate: { move(x, y) { kit.put(el, 'gq', (geo.gy - y) / geo.gs); } },
      volt: { move(x, y) { kit.put(el, 'lv', 11 * Math.pow(400 / 11, clamp((geo.vy - y) / geo.vs, 0, 1))); } }
    }, 'Push this');

    // ---------- small drawing helpers
    const rect = (c, x, y, w, h, rad, fill, stroke, lw = 1.5) => { c.beginPath(); c.roundRect(x, y, w, h, rad); if (fill) { c.fillStyle = fill; c.fill(); } if (stroke) { c.strokeStyle = stroke; c.lineWidth = lw; c.stroke(); } };
    const path = (c, pts, col, lw) => { c.strokeStyle = col; c.lineWidth = lw; c.lineJoin = c.lineCap = 'round'; c.beginPath(); pts.forEach(([x, y], i) => i ? c.lineTo(x, y) : c.moveTo(x, y)); c.stroke(); };
    const text = (c, s, x, y, col = T.ink, size = 12, al = 'center', wt = 600) => { c.fillStyle = col; c.font = `${wt} ${size}px system-ui,sans-serif`; c.textAlign = al; c.fillText(s, x, y); };
    const glow = (c, x, y, rad, k, col = '255,214,92') => { if (k <= .01) return; const q = c.createRadialGradient(x, y, 0, x, y, rad); q.addColorStop(0, `rgba(${col},${.85 * k})`); q.addColorStop(1, `rgba(${col},0)`); c.fillStyle = q; c.beginPath(); c.arc(x, y, rad, 0, TAU); c.fill(); };
    const bulb = (c, x, y, R, k) => { glow(c, x, y, R * (2 + 3 * k), k); c.beginPath(); c.arc(x, y, R, 0, TAU); c.fillStyle = k > .02 ? `rgba(255,${Math.round(205 + 40 * k)},${Math.round(110 + 90 * k)},${.35 + .65 * k})` : 'rgba(210,222,240,.55)'; c.fill(); c.strokeStyle = '#6b7890'; c.lineWidth = 1.6; c.stroke();
      path(c, [[x - R * .4, y + R * .5], [x - R * .25, y - R * .15], [x, y + R * .15], [x + R * .25, y - R * .15], [x + R * .4, y + R * .5]], k > .02 ? '#fff3c4' : '#7a869c', 1.5); rect(c, x - R * .42, y + R * .9, R * .84, R * .62, 2, '#8b96a9', '#5d6880', 1); };
    // the voltage of the last seconds, as an oscilloscope shows it
    const scope = (c, x, y, w, h, top, name) => { rect(c, x, y, w, h, 8, '#101a2c', '#2c3b58'); c.save(); c.beginPath(); c.rect(x + 1, y + 1, w - 2, h - 2); c.clip(); c.strokeStyle = 'rgba(160,185,230,.18)'; c.lineWidth = 1; c.beginPath(); for (let i = 1; i < 8; i++) { c.moveTo(x + w * i / 8, y); c.lineTo(x + w * i / 8, y + h); } c.moveTo(x, y + h / 2); c.lineTo(x + w, y + h / 2); c.stroke();
      if (trace.length > 1) path(c, trace.map((v, i) => [x + w * i / (trace.length - 1), y + h / 2 - clamp(v / top, -1, 1) * h * .42]), '#f2c14e', 2); c.restore(); text(c, name, x + 8, y + 15, '#c7d5ef', 11, 'left'); text(c, `±${sig(top)} V`, x + w - 8, y + 15, '#c7d5ef', 11, 'right', 500); };

    // ---------- 1. magnet and coil
    function magnetView(c, w, h, dt) {
      const n = g('mn'), B = g('mb') * (on('flip') ? -1 : 1), R = BULB + coilR(n), shut = on('shut');
      if (run && dt) { if (run.kind === 'pass') { const x = g('mx') + run.dir * g('ms') * dt; machine(x); if (Math.abs(x) >= 16) run = null; } else { run.t += dt; machine(5 * Math.cos(run.t * g('ms') / 5)); if (run.t > 6) run = null; } }
      if (dt) { const a = Math.min(1, dt * 28); X += (g('mx') - X) * a; const now = -n * (flux(B, X) - flux(B, was)) / dt * 100 / 100; emf += (now - emf) * Math.min(1, dt * 40); if (Math.abs(emf) < 1e-4) emf = 0; }
      const v = dt ? (X - was) / dt : 0; was = X; best = Math.max(best, Math.abs(emf)); if (Math.abs(v) > 20) moved = true;
      const I = shut ? emf / R : 0, P = I * I * BULB; bright = Math.max(P / FULL, bright - dt * 3); needle += ((clamp(emf / 2, -1, 1)) - needle) * Math.min(1, dt * 14);
      still = Math.abs(X) < 2 && Math.abs(emf) < .003 ? still + dt : 0;
      if (dt) { trace.push(emf); if (trace.length > 240) trace.shift(); }
      const sh = clamp(h * .24, 56, 120), H = h - sh - 14, s = w / 44, cx = w * .5, cy = H * .62, ch = Math.min(H * .34, 92), cw = s * 9; geo = { cx, s };
      c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      // the wires, the bulb and the meter
      const by = Math.max(28, H * .15), R0 = clamp(H * .065, 11, 20), wire = shut ? COPPER : '#8b96a9', lx = cx - cw / 2 + 4, rx = cx + cw / 2 - 4, mx = cx + Math.min(w * .3, 150), bx = cx - Math.min(w * .3, 150);
      path(c, [[lx, cy - ch / 2], [lx, by + R0 * 1.3], [bx, by + R0 * 1.3]], wire, 3); path(c, [[rx, cy - ch / 2], [rx, by + R0 * 1.3], [mx, by + R0 * 1.3]], wire, 3);
      if (shut) path(c, [[bx, by - R0], [bx, 8], [mx, 8], [mx, by - R0]], wire, 3); else { path(c, [[bx, by - R0], [bx, 8], [cx - 18, 8]], wire, 3); path(c, [[cx + 18, 8], [mx, 8], [mx, by - R0]], wire, 3); path(c, [[cx - 18, 8], [cx + 12, 24]], '#5d6880', 3); }
      bulb(c, bx, by, R0, clamp(bright, 0, 1));
      const mr = R0 * 1.55; c.beginPath(); c.arc(mx, by + 2, mr, 0, TAU); c.fillStyle = '#fbfcff'; c.fill(); c.strokeStyle = '#4a5a78'; c.lineWidth = 2; c.stroke(); for (let i = -4; i <= 4; i++) { const a = -Math.PI / 2 + i * .26; path(c, [[mx + Math.cos(a) * mr * .74, by + 5 + Math.sin(a) * mr * .74], [mx + Math.cos(a) * mr * .9, by + 5 + Math.sin(a) * mr * .9]], '#4a5a78', 1); }
      { const a = -Math.PI / 2 + needle * 1.05; path(c, [[mx, by + mr * .45], [mx + Math.cos(a) * mr * .95, by + mr * .45 + Math.sin(a) * mr * .95]], NORTH, 2); }
      // the magnet's field, stronger where the lines are close
      const px = cx + X * s, ml = s * 11, mh = clamp(ch * .34, 18, 34), dir = on('flip') ? -1 : 1; c.save(); c.globalAlpha = .18 + .5 * g('mb'); c.setLineDash([5, 5]);
      for (let k = 1; k <= 4; k++) [-1, 1].forEach(q => { c.strokeStyle = T.mut; c.lineWidth = 1.2; c.beginPath(); c.moveTo(px + ml / 2, cy); c.bezierCurveTo(px + ml / 2 + k * s * 2.2, cy + q * k * mh * .85, px - ml / 2 - k * s * 2.2, cy + q * k * mh * .85, px - ml / 2, cy); c.stroke(); }); c.restore();
      // the coil: its back, then the magnet, then its front, so the magnet goes through it
      const loops = clamp(Math.round(n / 60), 4, 15), loop = (i, front) => { const x = cx - cw / 2 + cw * (i + .5) / loops; c.beginPath(); c.ellipse(x, cy, s * .75, ch / 2, 0, front ? -Math.PI / 2 : Math.PI / 2, front ? Math.PI / 2 : Math.PI * 1.5); c.strokeStyle = front ? COPPER2 : COPPER; c.lineWidth = front ? 3.6 : 3; c.stroke(); };
      for (let i = 0; i < loops; i++) loop(i, false);
      rect(c, px - ml / 2, cy - mh / 2, ml / 2, mh, [5, 0, 0, 5], dir > 0 ? SOUTH : NORTH); rect(c, px, cy - mh / 2, ml / 2, mh, [0, 5, 5, 0], dir > 0 ? NORTH : SOUTH); c.fillStyle = 'rgba(255,255,255,.22)'; c.fillRect(px - ml / 2 + 3, cy - mh / 2 + 3, ml - 6, mh * .22);
      text(c, dir > 0 ? 'S' : 'N', px - ml * .25, cy + 5, '#fff', 15); text(c, dir > 0 ? 'N' : 'S', px + ml * .25, cy + 5, '#fff', 15);
      for (let i = 0; i < loops; i++) loop(i, true);
      // the current, and the push back it gives the magnet
      if (Math.abs(I) > .004) { const q = Math.sign(I); for (let i = 0; i < loops; i += 2) { const x = cx - cw / 2 + cw * (i + .5) / loops, a = ((performance.now() / 260 * q + i * .5) % Math.PI + Math.PI) % Math.PI - Math.PI / 2; c.beginPath(); c.arc(x + Math.cos(a) * s * .75, cy + Math.sin(a) * ch / 2, 3, 0, TAU); c.fillStyle = '#fff3c4'; c.fill(); }
        if (Math.abs(v) > 4) { const F = clamp(emf * I / Math.abs(v / 100) * 60, .12, 1), d = -Math.sign(v), ax = px + d * (ml / 2 + 8), L = 18 + 46 * F; path(c, [[ax, cy], [ax + d * L, cy]], '#2f7d4f', 5); path(c, [[ax + d * (L - 9), cy - 8], [ax + d * L, cy], [ax + d * (L - 9), cy + 8]], '#2f7d4f', 5); text(c, 'push back', ax + d * L / 2, cy - 14, light() ? '#256640' : '#8ce6b0', 11); } }
      text(c, `${n} turns`, cx, cy + ch / 2 + 18, T.mut, 12); scope(c, 10, h - sh - 6, w - 20, sh, Math.max(1, Math.min(8, Math.ceil(best || 1))), 'Voltage over time'); hand.at('magnet', px, cy, 20);
      labels('Voltage now', 'Highest voltage', shut ? 'Power in the bulb' : 'Current'); put('o1', minus(sig(emf)) + ' V'); put('o2', sig(best) + ' V'); put('o3', shut ? `${Math.round(P * 1000)} mW` : '0 A');
      eq(`voltage = −N × change of flux ÷ time<br>flux in the coil now: <b>${minus(sig(flux(B, X) * 1e6))} µWb</b>, N = ${n}`);
      msg(!shut ? 'The circuit is open: there is still a voltage, but no current can flow, so the bulb stays dark and nothing pushes back on the magnet.' : Math.abs(v) < 2 ? (Math.abs(X) < 5 ? 'The magnet is inside the coil and lies still. The field is strong, but it does not change, so there is no voltage.' : 'Take the magnet and push it through the coil. Slowly first, then fast.') : 'The field in the coil is changing, so a voltage appears. It changes sign when the magnet goes in and when it comes out, and the current always pushes against your hand.');
      return { glow: bright, rest: moved && still > 1.5 };
    }

    // ---------- 2. dam and generator
    function damView(c, w, h, dt) {
      const q = g('gq'), H = g('gh'), n = g('gn'), lamps = g('gl'), G = S = generator(q, H, n, lamps), over = G.rms > 265, lit = over ? 0 : clamp((G.rms / 220) ** 2, 0, 1.25);
      ang += dt * clamp(G.w / 45, 0, 16); tt += dt; const sh = clamp(h * .22, 52, 110), gy = h - sh - 16;
      const sky = c.createLinearGradient(0, 0, 0, gy); sky.addColorStop(0, '#22345c'); sky.addColorStop(1, '#6d86ad'); c.fillStyle = sky; c.fillRect(0, 0, w, h);   // evening, so the lamps show
      c.fillStyle = '#3c5a52'; c.beginPath(); c.moveTo(0, gy); for (let x = 0; x <= w; x += 12) c.lineTo(x, gy * .6 - Math.sin(x / w * 5 + 1) * gy * .09 - Math.sin(x / w * 13) * gy * .03); c.lineTo(w, gy); c.fill();
      // the lake behind the wall, as high as the slider says
      const dx = w * .3, base = gy - 18, topY = gy * .16, lake = base - (base - topY - 16) * (H / 20), wall = clamp(w * .055, 16, 40);
      c.fillStyle = '#3d7fb8'; c.beginPath(); c.moveTo(0, base); c.lineTo(0, lake); for (let x = 0; x <= dx; x += 6) c.lineTo(x, lake + Math.sin(x / 14 + tt * 2) * 1.6); c.lineTo(dx, base); c.fill(); c.fillStyle = 'rgba(255,255,255,.16)'; c.fillRect(0, lake + 4, dx, 3);
      c.fillStyle = '#5b4c3c'; c.fillRect(0, base, w, h - base); c.fillStyle = '#c3c9d3'; c.beginPath(); c.moveTo(dx, topY); c.lineTo(dx + wall, topY); c.lineTo(dx + wall * 2.1, base); c.lineTo(dx, base); c.fill(); c.strokeStyle = '#8e98a8'; c.lineWidth = 1; for (let k = 1; k < 6; k++) { const y = topY + (base - topY) * k / 6; c.beginPath(); c.moveTo(dx, y); c.lineTo(dx + wall * (1 + 1.1 * k / 6), y); c.stroke(); }
      // gate, pipe and wheel
      const gate = q / 40, gx = dx + wall * .5, gs = (base - topY) * .5 / 40; geo = { gy: base - (base - topY) * .28, gs }; const hy = geo.gy - q * gs; path(c, [[gx, topY - 6], [gx, base - 12]], '#4a5568', 4); rect(c, gx - 9, hy - 9, 18, 18, 4, '#e3b341', '#6b4e00', 2); rect(c, gx - 5, base - 16 - gate * 12, 10, 16, 1, '#4a5568');
      const tx = w * .52, tr = clamp(gy * .12, 18, 44), ty = base - tr * .55; path(c, [[dx + 4, base - 10], [tx - tr * .6, base - 10]], '#6f7d92', 13); path(c, [[dx + 4, base - 10], [tx - tr * .6, base - 10]], q ? '#4f9bd6' : '#59657a', 9);
      if (q) { drop.push({ a: 0, x: 0 }); if (drop.length > 60) drop.shift(); c.fillStyle = '#d9efff'; drop.forEach((d, i) => { d.x += dt * (.4 + gate * 1.6); const u = (d.x + i * .13) % 1; c.globalAlpha = .7; c.beginPath(); c.arc(dx + 4 + (tx - tr * .6 - dx - 4) * u, base - 10 + Math.sin(i * 7) * 3, 1.6, 0, TAU); c.fill(); }); c.globalAlpha = 1; }
      c.save(); c.translate(tx, ty); c.beginPath(); c.arc(0, 0, tr, 0, TAU); c.fillStyle = '#26324a'; c.fill(); c.strokeStyle = '#94a3bd'; c.lineWidth = 3; c.stroke(); c.rotate(ang); for (let i = 0; i < 8; i++) { c.rotate(TAU / 8); c.fillStyle = '#c3cede'; c.beginPath(); c.moveTo(0, -3); c.quadraticCurveTo(tr * .5, -tr * .28, tr * .88, -tr * .05); c.quadraticCurveTo(tr * .5, tr * .02, 0, 4); c.fill(); } c.restore();
      // the generator, cut open: a coil turning between two poles
      const ax = tx, ay = ty - tr * 2.45, k = tr * 1.05; path(c, [[tx, ty - tr], [ax, ay + k * .7]], '#94a3bd', 5); rect(c, ax - k * 1.75, ay - k * .8, k * 3.5, k * 1.6, 8, 'rgba(16,26,44,.72)', '#94a3bd'); rect(c, ax - k * 1.6, ay - k * .6, k * .55, k * 1.2, 4, NORTH); rect(c, ax + k * 1.05, ay - k * .6, k * .55, k * 1.2, 4, SOUTH); text(c, 'N', ax - k * 1.33, ay + 5, '#fff', 13); text(c, 'S', ax + k * 1.33, ay + 5, '#fff', 13);
      const cw = Math.cos(ang) * k * .85; path(c, [[ax - cw, ay - k * .5], [ax + cw, ay - k * .5], [ax + cw, ay + k * .5], [ax - cw, ay + k * .5], [ax - cw, ay - k * .5]], COPPER2, 3.5);
      // the village
      const vx = w * .7, vw = w - vx - 8, cols = clamp(Math.floor(vw / 34), 3, 7), houses = Math.ceil(lamps / 5), hw = vw / cols; path(c, [[ax + k * 1.75, ay], [vx - 4, ay - 6], [vx + 6, base - 34 - Math.floor((houses - 1) / cols) * 34]], '#1b2438', 2);
      for (let i = 0; i < houses; i++) { const x = vx + (i % cols) * hw + 2, y = base - 4 - Math.floor(i / cols) * 34, a = hw - 7; rect(c, x, y - 18, a, 18, 1, '#8a6a4c', '#5c4530', 1); c.fillStyle = '#6b3f2c'; c.beginPath(); c.moveTo(x - 2, y - 18); c.lineTo(x + a / 2, y - 29); c.lineTo(x + a + 2, y - 18); c.fill(); const b = lit * (G.hz < 20 && q ? .6 + .4 * Math.sin(tt * 18) : 1); glow(c, x + a / 2, y - 9, 20, Math.min(1, b)); rect(c, x + a / 2 - 4, y - 13, 8, 8, 1, b > .03 ? `rgba(255,${200 + 40 * Math.min(1, b)},120,${.25 + .75 * Math.min(1, b)})` : '#2a2f3d'); }
      trace = Array.from({ length: 160 }, (_, i) => G.peak * Math.sin(TAU * G.hz * (i / 159) * .06)); scope(c, 10, h - sh - 6, w - 20, sh, Math.max(400, Math.ceil(G.peak / 100) * 100), 'Voltage, 0.06 seconds'); hand.at('gate', gx, hy, 14);
      labels('Voltage in the village', 'Frequency', 'Power from the water'); put('o1', sig(G.rms) + ' V'); put('o2', sig(G.hz) + ' Hz'); put('o3', Math.round(G.P) + ' W');
      eq(`water: P = ρ g Q H × 0.6 = <b>${Math.round(G.P)} W</b><br>highest voltage = N B A × 2πf = <b>${Math.round(G.peak)} V</b>, and ${Math.round(G.peak)} ÷ √2 = ${Math.round(G.rms)} V`);
      kit.warn(el, over ? 'Too much voltage: the lamps have burnt out. Let less water in, or switch more lamps on.' : '');
      const okV = Math.abs(G.rms / 220 - 1) <= .04, okF = Math.abs(G.hz / 50 - 1) <= .04;
      msg(!q ? 'The gate is shut: nothing turns. Pull it up.' : okV && okF ? 'Every lamp burns as it should: 220 volts, 50 times a second, the same as in a socket at home.' : okV ? `The voltage is right, but it swings ${Math.round(G.hz)} times a second instead of 50. ${G.hz > 50 ? 'More turns let the wheel go slower for the same voltage.' : 'Fewer turns let the wheel go faster for the same voltage.'}` : G.rms < 220 ? 'The lamps are dim: they ask for more power than the water gives. Open the gate, or raise the lake.' : 'The voltage is too high. The water gives more power than the lamps need.');
      return { village: okV && okF && q > 0 };
    }

    // ---------- 3. power line
    function lineView(c, w, h, dt) {
      const kv = g('lv'), mw = g('lp'), km = g('ld'), L = S = line(mw, kv, km), part = Math.min(1, L.part), fails = L.part >= .5, got = fails ? 0 : 1 - L.part; tt += dt;
      const gy = h * .8, sky = c.createLinearGradient(0, 0, 0, gy); sky.addColorStop(0, '#22345c'); sky.addColorStop(1, '#7d93b6'); c.fillStyle = sky; c.fillRect(0, 0, w, h); [['#48645f', .62, .05, 6], ['#3a544a', .72, .04, 9]].forEach(([col, y, a, f]) => { c.fillStyle = col; c.beginPath(); c.moveTo(0, h); for (let x = 0; x <= w + 10; x += 10) c.lineTo(x, h * y - Math.sin(x / w * f + f) * h * a); c.lineTo(w, h); c.fill(); }); c.fillStyle = '#5b4c3c'; c.fillRect(0, gy, w, h - gy);
      // the transformer: 11 kV on the left, as many turns more on the right as the voltage is higher
      const ratio = kv / 11, bx = 14, bw = clamp(w * .2, 78, 150), bh = clamp(h * .46, 90, 220), by = gy - bh, f = clamp(Math.log(ratio) / Math.log(400 / 11), 0, 1); rect(c, bx, by, bw, bh, 8, '#dfe5ee', '#66738c', 2); rect(c, bx + bw * .24, by + bh * .1, bw * .52, bh * .8, 4, null, '#59657a', bw * .1);
      const coil = (x, turns, col) => { for (let i = 0; i < turns; i++) { const y = by + bh * .24 + bh * .52 * (turns === 1 ? .5 : i / (turns - 1)); c.beginPath(); c.ellipse(x, y, bw * .13, 3, 0, 0, TAU); c.strokeStyle = col; c.lineWidth = 2.4; c.stroke(); } }; coil(bx + bw * .24, 4, COPPER); coil(bx + bw * .76, Math.round(4 + 14 * f), COPPER2); text(c, '11 kV', bx + bw * .24, by + bh * .98 - 4, '#33415c', 10.5); text(c, `${Math.round(kv)} kV`, bx + bw * .74, by + bh * .98 - 4, '#33415c', 10.5);
      geo = { vy: by + bh * .78, vs: bh * .56 }; const vy = geo.vy - f * geo.vs, hx = bx + bw + 14; path(c, [[hx, geo.vy], [hx, geo.vy - geo.vs]], 'rgba(255,255,255,.6)', 4); c.beginPath(); c.arc(hx, vy, 9, 0, TAU); c.fillStyle = '#e3b341'; c.fill(); c.strokeStyle = '#6b4e00'; c.lineWidth = 2; c.stroke();
      // pylons, and wires that glow as they waste power
      const x0 = bx + bw + 34, x1 = w - clamp(w * .2, 70, 170), np = clamp(Math.round(2 + km / 90), 2, w < 500 ? 4 : 7), top = gy - bh * 1.05, at = i => x0 + (x1 - x0) * (i + .5) / np, tw = 11;
      const hot = Math.min(1, part * 3), sag = (xa, ya, xb, yb) => { c.beginPath(); c.moveTo(xa, ya); c.quadraticCurveTo((xa + xb) / 2, Math.max(ya, yb) + 16 + hot * 22, xb, yb); c.stroke(); };
      for (let i = 0; i < np; i++) { const x = at(i); path(c, [[x - 9, gy + 6], [x - 3, top + 18], [x, top - 6], [x + 3, top + 18], [x + 9, gy + 6]], '#1f2a40', 2); path(c, [[x - tw, top + 10], [x + tw, top + 10]], '#1f2a40', 2.5); path(c, [[x - 7, gy - bh * .3], [x + 5, gy - bh * .55], [x - 4, gy - bh * .78]], '#1f2a40', 1.2); }
      [-tw, tw].forEach(d => { const pts = [[bx + bw, by + 14], ...Array.from({ length: np }, (_, i) => [at(i) + d, top + 12]), [x1 + 10, gy - bh * .5]]; for (let i = 1; i < pts.length; i++) { if (hot > .03) { c.strokeStyle = `rgba(255,${Math.round(120 - 60 * hot)},60,${.55 * hot})`; c.lineWidth = 8; sag(...pts[i - 1], ...pts[i]); } c.strokeStyle = hot > .5 ? '#ffb089' : '#141d30'; c.lineWidth = 1.8; sag(...pts[i - 1], ...pts[i]); } });
      if (dt && !fails) for (let i = 0; i < 6; i++) { const u = (tt * .22 + i / 6) % 1; glow(c, x0 + (x1 - x0) * u, top + 22, 9, .8 * (1 - part * u), '255,236,160'); }
      // the town
      const tw2 = w - x1 - 12, nb = clamp(Math.floor(tw2 / 22), 3, 7); for (let i = 0; i < nb; i++) { const bwid = tw2 / nb - 3, x = x1 + 12 + i * (bwid + 3), hh = bh * (.35 + .5 * Math.abs(Math.sin(i * 2.3 + 1))); rect(c, x, gy - hh, bwid, hh, 1, '#2a3550'); for (let y = gy - hh + 6; y < gy - 8; y += 11) for (let q = 0; q < 2; q++) { const litw = !fails && ((i * 7 + y * 3 + q * 5) % 10) / 10 < got * 1.05; c.fillStyle = litw ? `rgba(255,221,130,${.35 + .65 * got})` : '#1a2236'; c.fillRect(x + 3 + q * (bwid / 2 - 1), y, Math.max(3, bwid / 2 - 6), 5); } }
      // where the power goes
      const mx = 12, my = h - 34, mwid = w - 24; rect(c, mx, my, mwid, 20, 5, '#e3b341'); rect(c, mx + mwid * (fails ? 0 : 1 - part), my, mwid * (fails ? 1 : part), 20, 5, NORTH); text(c, fails ? 'The line cannot carry this' : `${sig(mw - L.lost)} MW reaches the town`, mx + 8, my + 14, fails ? '#fff' : '#2b1f00', 12, 'left', 700); if (part > .22 && !fails) text(c, `${sig(L.lost)} MW heats the wires`, mx + mwid - 8, my + 14, '#fff', 12, 'right', 700);
      hand.at('volt', hx, vy, 12); labels('Current in the line', 'Power lost', 'Reaches the town'); put('o1', Math.round(L.I).toLocaleString('en') + ' A'); put('o2', fails ? 'over half' : `${sig(L.lost)} MW (${sig(part * 100)}%)`); put('o3', fails ? '–' : sig(mw - L.lost) + ' MW');
      eq(`I = P ÷ V = ${mw} MW ÷ ${Math.round(kv)} kV = <b>${Math.round(L.I).toLocaleString('en')} A</b><br>lost = I² R, with R = ${r(L.R)} Ω${ratio > 1.05 ? `<br>the transformer has ${r(ratio, 1)} times as many turns on the line side` : ''}`);
      msg(fails ? 'More than half of the power would be lost, so this line does not work at all. Pull the voltage up.' : part > .1 ? 'So much current makes the wires hot, and hot wires hang lower. Double the voltage and the current halves; the loss becomes a quarter.' : part > .02 ? 'Better. The same power now needs less current. Real long lines go higher still.' : 'Hardly anything is lost. Near the town another transformer brings the voltage back down to 220 V for the houses.');
      return { line: mw >= 100 && km >= 200 && L.part < .02 };
    }
    const light = () => { const m = /(\d+)\D+(\d+)\D+(\d+)/.exec(T.bg); return !m || +m[1] + +m[2] + +m[3] > 380; };
    return { frame(dt) {
      const { c, w, h } = fit(cv), d = Math.min(.05, dt || 0); if (view !== 1) kit.warn(el, '');
      mis.check((view === 0 ? magnetView : view === 1 ? damView : lineView)(c, w, h, d)); hand.draw(c);
    }, test: { flux, generator, line } };
  } });
})();
