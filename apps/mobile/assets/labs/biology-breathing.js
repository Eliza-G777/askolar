/* Biology: breathing and gas exchange. A living chest: ribs, lungs, airways and diaphragm, with a trace of the lung volume.
   Take hold of the diaphragm to breathe by hand. The second view goes down to one air sac, where the blood picks up oxygen.
   The numbers are a simple model of a healthy adult (alveolar gas equation, Severinghaus oxygen curve); real people differ. */
(() => {
const { $, clamp, lerp, fit, slider, SIMS, T, kit } = STEM;
const RV = 1200, TLC = 5800;   // the least and the most air the lungs hold, in mL
const LUNGS = {
  ok: { name: 'Healthy lungs', tv: 1, rate: 1, frc: 2400, gap: .5, pace: 12, wide: 1, col: ['#f0a19b', '#d9736e'] },
  asthma: { name: 'Asthma attack', tv: .6, rate: 1.35, frc: 2900, gap: 1.8, pace: 3.4, wide: .4, col: ['#efa39f', '#cf6d72'], note: 'The muscle round the small airways tightens, so less air gets through. Breathing out is the hardest part. An inhaler relaxes that muscle.' },
  smoke: { name: 'Damaged by smoking (emphysema)', tv: .8, rate: 1.25, frc: 3400, gap: 3, pace: 6, wide: .8, col: ['#c9a59f', '#94706c'], note: 'The walls between the air sacs have broken down. There is less surface for oxygen to cross, and it does not grow back.' }
};
const PLACES = [['Sea level', 0], ['Addis Ababa', 2355], ['Ras Dashen', 4550]];
// pressure of the air, of the oxygen in the air sacs (kPa), and how full of oxygen the blood gets (%)
const air = alt => 101.3 * Math.pow(1 - 2.25577e-5 * alt, 5.2559);
const sacO2 = alt => .21 * (air(alt) - 6.3) - 5.3 * Math.pow(air(alt) / 101.3, .8) / .8;
const blood = (alt, gap) => { const p = Math.max(1, sacO2(alt) * (1 - gap / 13.3) * 7.5); return 100 / (23400 / (p * p * p + 150 * p) + 1); };
const along = (pts, f) => { let s = clamp(f, 0, 1) * (pts.length - 1), i = Math.min(pts.length - 2, Math.floor(s)); s -= i; return [lerp(pts[i][0], pts[i + 1][0], s), lerp(pts[i][1], pts[i + 1][1], s)]; };
SIMS.push({ id: 'breathing-lab', subject: 'biology', position: 1, title: 'Breathing and gas exchange', level: 'Grade 9–12',
  blurb: 'Pull the diaphragm down yourself and feel how the chest draws air in. Then run, climb to Addis Ababa and Ras Dashen, or see what asthma and smoking do, and follow the oxygen into the blood.',
  mount(el) {
    el.innerHTML = kit.shell({ views: ['The chest', 'One air sac'], aria: 'A breathing chest with lungs, ribs and diaphragm', panel: `
      <div class="stats"><div class="stat"><small>Breaths per minute</small><b class="o-r"></b></div><div class="stat"><small>Air in one breath</small><b class="o-t"></b></div><div class="stat"><small>Air per minute</small><b class="o-m"></b></div><div class="stat"><small>Oxygen in the blood</small><b class="o-s"></b></div></div>
      <div class="out phase"><p class="eq"></p><p></p></div>
      ${slider('act', 'How hard the body is working', 0, 100, 1, 0, '%')}
      ${slider('alt', 'Height above the sea', 0, 4600, 5, 0, ' m')}
      <div class="row tight pl">${PLACES.map(([n, a]) => `<button type="button" class="btn ghost sm" data-alt="${a}">${n}</button>`).join('')}</div>
      <label><b>Lungs</b><select class="lungs">${Object.entries(LUNGS).map(([k, v]) => `<option value="${k}">${v.name}</option>`).join('')}</select></label>
      <p class="note ill" hidden></p>
      <div class="row"><button type="button" class="btn y deep">Deepest breath</button><button type="button" class="btn ghost rec">Record this</button></div>
      <label class="check"><input type="checkbox" class="lbl" checked> Show labels</label>
      <p class="note">A model of an average adult. Real people differ.</p>` });
    const g = k => +$('.' + k, el).value, L = () => LUNGS[$('.lungs', el).value], cv = $('.fig canvas', el);
    let view = 0, t = 0, ph = 0, v = 2400, flow = 0, trace = [], deep = 0, geo = { S: 1, cy: 0 }, was = '', biggest = 0, seen = new Set(), low = TLC, high = RV;
    const rate = () => (14 + 26 * g('act') / 100) * L().rate * (1 + .25 * g('alt') / 4500), tidal = () => (500 + 1900 * Math.pow(g('act') / 100, .8)) * L().tv, sat = () => blood(g('alt'), L().gap);
    const full = () => clamp((v - RV) / (TLC - RV), 0, 1);
    const puffs = Array.from({ length: 46 }, (_, i) => ({ f: i / 46, s: i % 2 ? 1 : -1, j: (i * 7 % 11) / 11 - .5 }));
    const gas = Array.from({ length: 60 }, () => ({ x: Math.random() * 2 - 1, y: Math.random() * 2 - 1, a: Math.random() * 7 })), cross = [];
    const log = kit.logger(el, ['Height (m)', 'Work (%)', 'Lungs', 'Breaths per minute', 'Air in one breath (mL)', 'Air per minute (L)', 'Oxygen in the blood (%)'], { name: 'breathing' });
    const mis = kit.missions(el, [
      { id: 'hand', title: 'Breathe in by hand', hint: 'Pull the diaphragm right down.', check: () => hand.held === 'dia' && full() > .85 },
      { id: 'deep', title: 'Measure the deepest breath these lungs can take', hint: 'Watch the trace from top to bottom.', check: () => biggest > 4000 },
      { id: 'run', title: 'Work hard enough to breathe 60 litres a minute', check: () => rate() * tidal() / 1000 >= 60 },
      { id: 'climb', title: 'Read the blood oxygen in Addis Ababa and on Ras Dashen', check: () => seen.has('2355') && seen.has('4550') },
      { id: 'gas', title: 'Watch blood pick up oxygen in one air sac', hint: 'Open the second view.', check: () => view === 1 && t > 3 }
    ], 'breathing-lab');
    const hand = kit.grab(cv, { dia: { down() { deep = 0; low = high = v; STEM.markTried('breathing-lab'); }, move(x, y) { const f = clamp(((y - geo.cy) / geo.S - 46) / 58, 0, 1); v = RV + f * (TLC - RV); low = Math.min(low, v); high = Math.max(high, v); }, up() { biggest = Math.max(biggest, high - low); const a = clamp(1 - 2 * (v - L().frc) / Math.max(1, tidal()), -1, 1); ph = 2 * Math.PI - Math.acos(a); } } }, 'Pull this down');
    kit.views(el, ['The chest', 'One air sac'], x => { view = x; t = 0; });
    ['act', 'alt'].forEach(k => $('.' + k, el).oninput = () => { $('.' + k + 'v', el).textContent = k === 'act' ? g(k) + '%' : g(k) + ' m'; seen.add(String(g('alt'))); STEM.markTried('breathing-lab'); });
    el.querySelectorAll('[data-alt]').forEach(b => b.onclick = () => { kit.put(el, 'alt', b.dataset.alt); $('.altv', el).textContent = g('alt') + ' m'; });
    $('.lungs', el).onchange = () => { const n = L().note; $('.ill', el).hidden = !n; $('.ill', el).textContent = n || ''; };
    $('.deep', el).onclick = () => { deep = .001; low = high = v; STEM.markTried('breathing-lab'); };
    $('.rec', el).onclick = () => log.add([g('alt'), g('act'), L().name, Math.round(rate()), Math.round(tidal() / 10) * 10, (rate() * tidal() / 1000).toFixed(1), sat().toFixed(1)]);

    const chest = (c, w, h, dt) => {
      const f = full(), top = h * .7, S = Math.min(w / 330, top / 330), cx = w / 2, cy = top * .53, X = x => cx + x * S, Y = y => cy + y * S; geo = { S, cy };
      const path = pts => { c.beginPath(); c.moveTo(X(pts[0][0]), Y(pts[0][1])); for (let i = 1; i + 2 < pts.length; i += 3) c.bezierCurveTo(X(pts[i][0]), Y(pts[i][1]), X(pts[i + 1][0]), Y(pts[i + 1][1]), X(pts[i + 2][0]), Y(pts[i + 2][1])); };
      // the body
      path([[-27, -172], [-27, -132], [-62, -126], [-116, -112], [-152, -100], [-158, -62], [-152, 0], [-148, 60], [-140, 110], [-138, 152], [-60, 156], [60, 156], [138, 152], [140, 110], [148, 60], [152, 0], [158, -62], [152, -100], [116, -112], [62, -126], [27, -132], [27, -172]]);
      c.fillStyle = '#b07a52'; c.fill(); c.strokeStyle = '#7d5232'; c.lineWidth = 2 * S; c.stroke();
      const wide = 104 + 14 * f, mid = 46 + 58 * f, ctl = (mid - 30.5) / .75;
      path([[-20, -128], [-70, -124], [-wide - 8, -90], [-wide - 4, 0], [-wide - 4, 60], [-wide, 100], [-wide + 2, 124], [-60, 132], [60, 132], [wide - 2, 124], [wide, 100], [wide + 4, 60], [wide + 4, 0], [wide + 8, -90], [70, -124], [20, -128]]); c.fillStyle = '#5b2f2c'; c.fill();
      // the heart sits between the lungs, a little to the person's left
      const beat = 1 - .05 * Math.max(0, Math.sin(t * (1.15 + g('act') / 70) * 2 * Math.PI)) ** 3, hx = 9, hy = lerp(4, 16, f), H = (x, y) => [hx + (x - hx) * beat, hy + (y - hy) * beat];
      path([H(-14, hy - 46), H(-30, hy - 30), H(-26, hy + 6), H(4, hy + 34), H(20, hy + 50), H(44, hy + 34), H(42, hy + 2), H(40, hy - 30), H(18, hy - 50), H(-14, hy - 46)]); c.fillStyle = '#a8322d'; c.fill(); c.strokeStyle = '#741d1c'; c.lineWidth = 1.5 * S; c.stroke();
      // the lungs, resting on the dome of the diaphragm
      const [c1, c2] = L().col, sick = $('.lungs', el).value, base = y => lerp(118, y, .82);
      const airway = (x, y, a, len, d) => { const x2 = x + Math.cos(a) * len, y2 = y + Math.sin(a) * len; c.lineWidth = (d * 1.9 + .8) * S * (d < 3 ? L().wide : 1); c.beginPath(); c.moveTo(X(x), Y(y)); c.lineTo(X(x2), Y(y2)); c.stroke(); if (d > 0) { airway(x2, y2, a - .42, len * .72, d - 1); airway(x2, y2, a + .46, len * .7, d - 1); } };
      [-1, 1].forEach(s => {
        const o = wide - 6, b = base(mid), n = s > 0 ? 34 : 16; path([[s * 26, -112], [s * 62, -122], [s * (o - 6), -78], [s * o, -8], [s * (o + 2), 40], [s * (o - 2), 86], [s * (o - 6), 112], [s * (o - 30), b + 14], [s * 46, mid - 6], [s * n, mid - 10], [s * (n + 4), 0], [s * 14, -40], [s * 18, -74], [s * 18, -96], [s * 20, -108], [s * 26, -112]]);
        const G = c.createLinearGradient(X(0), Y(-110), X(s * o), Y(100)); G.addColorStop(0, c1); G.addColorStop(1, c2); c.fillStyle = G; c.fill(); c.strokeStyle = '#8d4340'; c.lineWidth = 1.6 * S; c.stroke();
        if (sick === 'smoke') { c.save(); c.clip(); c.fillStyle = 'rgba(52,40,40,.42)'; for (let i = 0; i < 26; i++) { c.beginPath(); c.arc(X(s * (24 + (i * 37 % 78))), Y(-96 + (i * 53 % 190)), (2 + i % 4 * 1.5) * S, 0, 7); c.fill(); } c.restore(); }
        c.save(); c.clip(); c.strokeStyle = 'rgba(255,246,240,.85)'; c.lineCap = 'round'; airway(s * 15, -66, Math.PI / 2 - s * .72, 34 + 5 * f, 4); c.restore();
      });
      // windpipe with its rings
      c.strokeStyle = '#f7ece2'; c.lineWidth = 15 * S; c.lineCap = 'butt'; c.beginPath(); c.moveTo(X(0), Y(-172)); c.lineTo(X(0), Y(-86)); c.stroke(); c.lineWidth = 8 * S; [-1, 1].forEach(s => { c.beginPath(); c.moveTo(X(0), Y(-90)); c.lineTo(X(s * 17), Y(-64)); c.stroke(); });
      c.strokeStyle = '#c9a994'; c.lineWidth = 2 * S; for (let y = -164; y < -90; y += 10) { c.beginPath(); c.moveTo(X(-7), Y(y)); c.lineTo(X(7), Y(y)); c.stroke(); }
      // the ribs swing up and out
      c.lineCap = 'round'; for (let i = 0; i < 7; i++) { const y = -94 + i * 27 - 7 * f, r = (70 + 40 * Math.sin((i + 1.4) / 8 * Math.PI)) * (1 + .1 * f); [-1, 1].forEach(s => { c.strokeStyle = 'rgba(255,250,238,.5)'; c.lineWidth = 6.5 * S; c.beginPath(); c.moveTo(X(s * r * .42), Y(y + 17)); c.quadraticCurveTo(X(s * r * .95), Y(y + 26), X(s * r), Y(y - 2)); c.stroke(); }); }
      // the diaphragm
      c.strokeStyle = '#c2473c'; c.lineWidth = 10 * S; c.beginPath(); c.moveTo(X(-wide + 1), Y(122)); c.bezierCurveTo(X(-70), Y(ctl), X(70), Y(ctl), X(wide - 1), Y(122)); c.stroke(); c.strokeStyle = 'rgba(255,220,205,.55)'; c.lineWidth = 2 * S; c.beginPath(); c.moveTo(X(-wide + 4), Y(119)); c.bezierCurveTo(X(-70), Y(ctl - 3), X(70), Y(ctl - 3), X(wide - 4), Y(119)); c.stroke();
      c.fillStyle = '#fff'; c.beginPath(); c.arc(X(0), Y(mid), 8 * S, 0, 7); c.fill(); c.fillStyle = '#c2473c'; c.beginPath(); c.moveTo(X(-4), Y(mid - 1)); c.lineTo(X(4), Y(mid - 1)); c.lineTo(X(0), Y(mid + 5)); c.fill(); hand.at('dia', X(0), Y(mid), 9 * S);
      // the air itself: blue on the way in, orange (more carbon dioxide) on the way out
      const go = clamp(flow / 1400, -1.4, 1.4); c.fillStyle = flow >= 0 ? '#2b62d9' : '#e08a1e';
      if (Math.abs(flow) > 25) puffs.forEach(p => { p.f += go * dt * 1.1; if (p.f > 1) p.f -= 1; if (p.f < 0) p.f += 1; const q = along([[p.j * 60, -196], [p.j * 9, -168], [p.j * 9, -92], [p.s * 18, -62], [p.s * (36 + p.j * 26), -26], [p.s * (52 + p.j * 60), 14 + p.j * 70]], p.f); c.globalAlpha = Math.min(1, 4 * Math.min(p.f, 1 - p.f)); c.beginPath(); c.arc(X(q[0]), Y(q[1]), 2.7 * S, 0, 7); c.fill(); }); c.globalAlpha = 1;
      if ($('.lbl', el).checked) { const fs = Math.max(12, 12.5 * S); c.font = `600 ${fs}px system-ui,sans-serif`; c.textBaseline = 'middle';
        [['Windpipe', 14, -146, 74, -154], ['Lung', -58, -40, -172, -56], ['Ribs', 98, -34, 172, -56], ['Diaphragm', 56, lerp(122, mid, .76), 172, 70]].forEach(([n, x, y, lx, ly]) => { const wd = c.measureText(n).width, L0 = clamp(X(lx) - (lx < 0 ? wd : 0), 6, w - wd - 6); c.strokeStyle = T.ink; c.lineWidth = 1; c.beginPath(); c.moveTo(X(x), Y(y)); c.lineTo(lx < 0 ? L0 + wd : L0, Y(ly)); c.stroke(); c.fillStyle = T.bg; c.globalAlpha = .9; c.fillRect(L0 - 5, Y(ly) - fs * .75, wd + 10, fs * 1.5); c.globalAlpha = 1; c.fillStyle = T.ink; c.textAlign = 'left'; c.fillText(n, L0, Y(ly)); }); }
      // the trace of the lung volume
      const x0 = 40, x1 = w - 12, y1 = h - 12, y0 = top + 26, Q = q => y1 - (q - 0) / 6000 * (y1 - y0); c.lineWidth = 1; c.textBaseline = 'middle'; c.textAlign = 'right'; c.font = '12px system-ui,sans-serif';
      [0, 2, 4, 6].forEach(k => { c.strokeStyle = T.mut; c.globalAlpha = .3; c.beginPath(); c.moveTo(x0, Q(k * 1000)); c.lineTo(x1, Q(k * 1000)); c.stroke(); c.globalAlpha = 1; c.fillStyle = T.mut; c.fillText(k, x0 - 7, Q(k * 1000)); });
      c.textAlign = 'left'; c.fillStyle = T.ink; c.font = '600 12px system-ui,sans-serif'; c.fillText('Air in the lungs (litres)', x0, y0 - 13);
      c.strokeStyle = '#2b62d9'; c.lineWidth = 2.4; c.beginPath(); trace.forEach((p, i) => { const X1 = x1 - (t0 - p[0]) / 20 * (x1 - x0); i ? c.lineTo(X1, Q(p[1])) : c.moveTo(X1, Q(p[1])); }); c.stroke(); c.fillStyle = '#2b62d9'; c.beginPath(); c.arc(x1, Q(v), 4.5, 0, 7); c.fill();
    };

    const sac = (c, w, h, dt) => {
      hand.off('dia'); const f = full(), smoke = $('.lungs', el).value === 'smoke', R = Math.min(w * .3, h * .3) * (.93 + .16 * f) * (smoke ? 1.12 : 1), cx = w * .5, cy = h * .44, gap = R * .22, S = sat() / 100, o2 = sacO2(g('alt')), pts = a => [cx + Math.cos(a), cy + Math.sin(a)];
      c.fillStyle = 'rgba(226,120,110,.12)'; c.fillRect(0, 0, w, h);
      // the capillary wraps round the air sac
      const A0 = Math.PI * 1.13, A1 = -Math.PI * .13, arc = r => { c.beginPath(); c.arc(cx, cy, r, A0, A1 + 0, true); }; c.lineCap = 'butt';
      const G = c.createLinearGradient(cx - R, 0, cx + R, 0); G.addColorStop(0, '#8f86c9'); G.addColorStop(1, `rgb(${Math.round(lerp(150, 236, S))},${Math.round(lerp(120, 112, S))},${Math.round(lerp(190, 104, S))})`); c.strokeStyle = G; c.lineWidth = gap * 1.75; arc(R + gap); c.stroke();
      // the bronchiole and the sac
      c.strokeStyle = '#e9a7a0'; c.lineWidth = 6; c.fillStyle = T.bg; c.beginPath(); c.moveTo(cx - R * .16, cy - R * 1.5); c.lineTo(cx - R * .16, cy - R * .96); c.moveTo(cx + R * .16, cy - R * 1.5); c.lineTo(cx + R * .16, cy - R * .96); c.stroke();
      c.beginPath(); if (smoke) c.arc(cx, cy, R, -Math.PI / 2 + .17, Math.PI * 1.5 - .17); else { const n = 7; for (let i = 0; i < n; i++) { const a0 = -Math.PI / 2 + .17 + i * (2 * Math.PI - .34) / n, a1 = -Math.PI / 2 + .17 + (i + 1) * (2 * Math.PI - .34) / n, p0 = [cx + Math.cos(a0) * R, cy + Math.sin(a0) * R], am = (a0 + a1) / 2, p1 = [cx + Math.cos(a1) * R, cy + Math.sin(a1) * R]; if (!i) c.moveTo(...p0); c.quadraticCurveTo(cx + Math.cos(am) * R * 1.2, cy + Math.sin(am) * R * 1.2, ...p1); } }
      c.fill(); c.stroke();
      // gases inside: as many oxygen dots as the pressure in the sac allows
      const n = Math.round(clamp(o2 * 3.1, 6, 42)); gas.forEach((p, i) => { p.a += (Math.random() - .5) * dt * 9; p.x += Math.cos(p.a) * dt * .5; p.y += Math.sin(p.a) * dt * .5; const m = Math.hypot(p.x, p.y); if (m > .86) { p.x *= .86 / m; p.y *= .86 / m; p.a = Math.atan2(-p.y, -p.x) + (Math.random() - .5); } const co = i >= 42; if (!co && i >= n) return; if (co && i > 52) return; c.fillStyle = co ? '#e08a1e' : '#2b62d9'; c.beginPath(); c.arc(cx + p.x * R, cy + p.y * R, co ? 4.6 : 4, 0, 7); c.fill(); });
      // crossing the wall
      const rnd = dt * (o2 * (1 - L().gap / 13.3)) * (smoke ? .5 : .85); if (Math.random() < rnd) cross.push({ o: 1, a: lerp(A0, A1, .12 + Math.random() * .7) - 0, t: 0 }); if (Math.random() < dt * 6) cross.push({ o: 0, a: lerp(A0, A1, .1 + Math.random() * .7), t: 0 });
      for (let i = cross.length - 1; i >= 0; i--) { const q = cross[i]; q.t += dt * .8; if (q.t > 1) { cross.splice(i, 1); continue; } const r = lerp(R * .8, R + gap, q.o ? q.t : 1 - q.t); c.fillStyle = q.o ? '#2b62d9' : '#e08a1e'; c.beginPath(); c.arc(cx + Math.cos(q.a) * r, cy + Math.sin(q.a) * r, q.o ? 4.2 : 4.6, 0, 7); c.fill(); c.strokeStyle = '#fff'; c.lineWidth = 1.4; c.stroke(); }
      // red blood cells, brighter as they load
      for (let i = 0; i < 9; i++) { const u = (t * .085 * (1 + g('act') / 60) + i / 9) % 1, a = lerp(A0, A1, u), load = clamp(u * 1.6, 0, 1) * S, x = cx + Math.cos(a) * (R + gap), y = cy + Math.sin(a) * (R + gap); c.save(); c.translate(x, y); c.rotate(a + Math.PI / 2); c.fillStyle = `rgb(${Math.round(lerp(112, 222, load))},${Math.round(lerp(44, 44, load))},${Math.round(lerp(88, 40, load))})`; c.beginPath(); c.ellipse(0, 0, gap * .62, gap * .4, 0, 0, 7); c.fill(); c.fillStyle = 'rgba(255,255,255,.22)'; c.beginPath(); c.ellipse(0, 0, gap * .28, gap * .15, 0, 0, 7); c.fill(); c.restore(); }
      c.font = '600 13px system-ui,sans-serif'; c.textBaseline = 'middle'; const tag = (s, x, y, al = 'center') => { const wd = c.measureText(s).width, L0 = clamp(al === 'left' ? x : al === 'right' ? x - wd : x - wd / 2, 8, w - wd - 8); c.fillStyle = T.bg; c.globalAlpha = .9; c.fillRect(L0 - 5, y - 10, wd + 10, 20); c.globalAlpha = 1; c.fillStyle = T.ink; c.textAlign = 'left'; c.fillText(s, L0, y); };
      if ($('.lbl', el).checked) { tag('Blood from the body', cx - R * 1.05, cy + R * .05 - gap * 2.4 - R * .2, 'right'); tag('Blood to the heart', cx + R * 1.05, cy + R * .05 - gap * 2.4 - R * .2, 'left'); tag('Air in and out', cx, cy - R * 1.36); }
      [['#2b62d9', `Oxygen: ${o2.toFixed(1)} kPa in the air sac`], ['#e08a1e', 'Carbon dioxide leaving the blood']].forEach(([col, s], i) => { c.fillStyle = col; c.beginPath(); c.arc(20, h - 40 + i * 22, 5, 0, 7); c.fill(); c.fillStyle = T.ink; c.textAlign = 'left'; c.fillText(s, 32, h - 40 + i * 22); });
    };

    let t0 = 0; for (let s = -20; s < 0; s += .1) trace.push([s, 2400 + 250 * (1 - Math.cos(s * 14 / 60 * 2 * Math.PI))]);
    return { frame(dt) {
      dt = Math.min(dt, .1); t += dt; t0 += dt; const before = v, P = L();
      if (hand.held !== 'dia') {
        let to; if (deep) { deep += dt; to = deep < 2.6 ? TLC : RV; if (deep > 6.2) { deep = 0; ph = 0; } low = Math.min(low, v); high = Math.max(high, v); if (deep > 5.8) biggest = Math.max(biggest, high - low); v += (to - v) * Math.min(1, dt * (deep < 2.6 ? 2.6 : 1.9) * (P.pace < 5 ? .6 : 1)); }
        else { ph += dt * rate() / 60 * 2 * Math.PI; to = P.frc + tidal() * (1 - Math.cos(ph)) / 2; v += (Math.min(to, TLC) - v) * Math.min(1, dt * P.pace); }
      }
      flow = lerp(flow, (v - before) / Math.max(dt, .001), .35); trace.push([t0, v]); while (trace.length && t0 - trace[0][0] > 20) trace.shift();
      const { c, w, h } = fit(cv); c.clearRect(0, 0, w, h); (view ? sac : chest)(c, w, h, dt); hand.draw(c);
      $('.o-r', el).textContent = hand.held ? 'by hand' : Math.round(rate()); $('.o-t', el).textContent = Math.round(tidal() / 10) * 10 + ' mL'; $('.o-m', el).textContent = (rate() * tidal() / 1000).toFixed(1) + ' L'; $('.o-s', el).textContent = Math.round(sat()) + '%';
      const now = flow > 40 ? 'in' : flow < -40 ? 'out' : was || 'in'; if (now !== was) { was = now; const [a, b] = el.querySelectorAll('.phase p'); a.textContent = now === 'in' ? 'Breathing in' : 'Breathing out';
        b.textContent = now === 'in' ? 'The diaphragm tightens and moves down, and the ribs swing up and out. The chest gets bigger, so the pressure inside drops below the air outside. Air flows in.' : 'The diaphragm relaxes and rises, and the ribs fall. The chest gets smaller, so the pressure inside rises above the air outside. Air flows out.'; if (STEM.sound && now === 'in' && !hand.held) STEM.sound.play('whoosh', 900); }
      mis.check({});
    } };
  } });
})();
