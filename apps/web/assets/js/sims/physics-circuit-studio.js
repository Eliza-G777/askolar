/* Physics → Electricity: circuit designer studio (like a simple Proteus).
   Place parts on a grid, wire them, and the circuit is solved with nodal analysis (Kirchhoff's laws):
   currents, voltages and power for every part, live. Save it as a project. */
(() => {
const { $, clamp, fit, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
const PARTS = {
  wire: { name: 'Wire', key: 'W', unit: '' },
  battery: { name: 'Battery', key: 'B', unit: 'V', def: 6, min: 0.5, max: 24 },
  resistor: { name: 'Resistor', key: 'R', unit: 'Ω', def: 100, min: 1, max: 100000 },
  bulb: { name: 'Bulb', key: 'L', unit: 'Ω', def: 20, min: 2, max: 500 },
  led: { name: 'LED', key: 'D', unit: '', def: 0 },
  switch: { name: 'Switch', key: 'S', unit: '' },
  ammeter: { name: 'Ammeter', key: 'A', unit: '' },
  voltmeter: { name: 'Voltmeter', key: 'V', unit: '' }
};
const LED_VF = 2.0, LED_R = 15, LED_MAX = 0.03;
const TEMPLATES = {
  series: [['battery', [2, 2], [2, 6], 6], ['wire', [2, 2], [6, 2]], ['bulb', [6, 2], [10, 2], 20], ['wire', [10, 2], [10, 6]], ['bulb', [10, 6], [6, 6], 20], ['switch', [6, 6], [2, 6], 0, true]],
  parallel: [['battery', [2, 2], [2, 8], 6], ['wire', [2, 2], [6, 2]], ['wire', [6, 2], [10, 2]], ['bulb', [6, 2], [6, 8], 20], ['bulb', [10, 2], [10, 8], 20], ['wire', [10, 8], [6, 8]], ['ammeter', [6, 8], [2, 8]]],
  led: [['battery', [2, 2], [2, 6], 9], ['resistor', [2, 2], [7, 2], 330], ['led', [7, 2], [11, 2]], ['wire', [11, 2], [11, 6]], ['wire', [11, 6], [2, 6]], ['voltmeter', [7, 2], [7, 6]], ['wire', [7, 6], [11, 6]]],
  divider: [['battery', [2, 2], [2, 8], 12], ['resistor', [2, 2], [8, 2], 1000], ['resistor', [8, 2], [8, 8], 2000], ['wire', [8, 8], [2, 8]], ['voltmeter', [8, 2], [12, 2]], ['wire', [12, 2], [12, 8]], ['wire', [12, 8], [8, 8]]]
};
// Solve the circuit: Modified Nodal Analysis with batteries as voltage sources; LEDs by repeated on/off checks
function solve(parts) {
  const key = p => p[0] + ',' + p[1], ids = new Map(); const node = p => { const k = key(p); if (!ids.has(k)) ids.set(k, ids.size); return ids.get(k); };
  parts.forEach(c => { c.na = node(c.a); c.nb = node(c.b); });
  const N = ids.size; if (!N) return { V: [], ok: true };
  const bats = parts.filter(c => c.t === 'battery'); const ref = bats.length ? bats[0].nb : 0;
  parts.filter(c => c.t === 'led').forEach(c => { if (c.ledOn == null) c.ledOn = false; });
  let V = new Array(N).fill(0), I = [];
  for (let iter = 0; iter < 25; iter++) {
    const M = N + bats.length, A = Array.from({ length: M }, () => new Array(M + 1).fill(0));
    const G = (a, b, g) => { A[a][a] += g; A[b][b] += g; A[a][b] -= g; A[b][a] -= g; };
    for (let i = 0; i < N; i++) A[i][i] += 1e-9; // keep loose parts from breaking the maths
    parts.forEach(c => {
      if (c.t === 'wire' || c.t === 'ammeter' || (c.t === 'switch' && c.on)) G(c.na, c.nb, 1e3);
      else if (c.t === 'resistor' || c.t === 'bulb') G(c.na, c.nb, 1 / Math.max(1e-3, c.v));
      else if (c.t === 'voltmeter') G(c.na, c.nb, 1e-8);
      else if (c.t === 'led') { if (c.ledOn && !c.burnt) { G(c.na, c.nb, 1 / LED_R); const i0 = LED_VF / LED_R; A[c.na][M] += i0; A[c.nb][M] -= i0; } else G(c.na, c.nb, 1e-9); }
    });
    bats.forEach((c, k) => { const r = N + k; // V(a) - V(b) = emf, with 0.05 Ω inside the battery
      A[c.na][r] += 1; A[c.nb][r] -= 1; A[r][c.na] += 1; A[r][c.nb] -= 1; A[r][r] -= 0.05; A[r][M] = c.v; });
    // ground
    for (let j = 0; j <= M; j++) A[ref][j] = 0; A[ref][ref] = 1; A[ref][M] = 0;
    // Gaussian elimination
    for (let col = 0; col < M; col++) { let piv = col; for (let r = col + 1; r < M; r++) if (Math.abs(A[r][col]) > Math.abs(A[piv][col])) piv = r;
      if (Math.abs(A[piv][col]) < 1e-15) continue; [A[col], A[piv]] = [A[piv], A[col]];
      for (let r = 0; r < M; r++) if (r !== col) { const f = A[r][col] / A[col][col]; if (f) for (let j = col; j <= M; j++) A[r][j] -= f * A[col][j]; } }
    const x = A.map((row, i) => Math.abs(row[i]) > 1e-15 ? row[M] / row[i] : 0); V = x.slice(0, N); I = x.slice(N);
    let changed = false;
    parts.filter(c => c.t === 'led' && !c.burnt).forEach(c => { const vd = V[c.na] - V[c.nb], on = c.ledOn ? (vd - LED_VF) / LED_R > -1e-6 : vd > LED_VF; if (on !== c.ledOn) { c.ledOn = on; changed = true; } });
    if (!changed) break;
  }
  parts.forEach(c => { const vd = V[c.na] - V[c.nb]; c.V = vd;
    c.I = c.t === 'wire' || c.t === 'ammeter' || (c.t === 'switch' && c.on) ? vd * 1e3 : c.t === 'resistor' || c.t === 'bulb' ? vd / c.v : c.t === 'led' ? (c.ledOn && !c.burnt ? (vd - LED_VF) / LED_R : 0) : c.t === 'voltmeter' ? 0 : 0;
    c.P = Math.abs(c.V * c.I); });
  bats.forEach((c, k) => { c.I = -(I[k] || 0); c.P = c.v * c.I; c.V = c.v; });
  return { V, ok: true };
}
SIMS.push({ id: 'circuit-studio', subject: 'physics', position: 10, title: 'Circuit designer studio', level: 'Grade 9–12',
  blurb: 'Design your own circuit like an engineer: place batteries, resistors, bulbs, LEDs, switches and meters on a breadboard grid, wire them, and see every current and voltage. Save it as a project.',
  mount(el) {
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ aria: 'Circuit board: drag between dots to place the chosen part', tall: true, panel: `
      <div><b class="flabel">Parts</b><div class="ktool tools">${Object.entries(PARTS).map(([k, p]) => `<button type="button" class="btn ghost" data-t="${k}" title="Shortcut: ${p.key}">${p.name}</button>`).join('')}<span class="sep"></span><button type="button" class="btn ghost" data-t="select">Select / switch</button></div></div>
      <div><b class="flabel">Start from a template</b><div class="ktool tpl"><button type="button" class="btn ghost" data-k="series">Series bulbs</button><button type="button" class="btn ghost" data-k="parallel">Parallel bulbs</button><button type="button" class="btn ghost" data-k="led">LED + resistor</button><button type="button" class="btn ghost" data-k="divider">Voltage divider</button></div></div>
      <div class="out props"><p class="note">Choose a part, then drag on the board from one dot to another to place it. Click a part (Select tool) to change it. Click a switch to open or close it.</p></div>
      <div class="stats"><div class="stat"><small>Total current from batteries</small><b class="o-i">0 A</b></div><div class="stat"><small>Total power</small><b class="o-p">0 W</b></div></div>
      <div class="row"><button type="button" class="btn ghost rec">Record meter readings</button><button type="button" class="btn ghost clr">Clear board</button></div>` });
    let tool = 'wire', parts = [], sel = null, dragFrom = null, hover = null, flow = 0, nid = 1;
    const cv = $('.fig canvas', el), GRID = 40;
    // Z: the board is drawn smaller when the opened circuit is wider or taller than the drawing (a phone). Set when a circuit opens or the drawing changes size, never while building.
    let Z = 0, size = '', start = '';
    const sig = () => JSON.stringify(parts.map(p => [p.t, p.a, p.b, p.v, p.on]));   // a ready-made circuit earns no mission until the student changes it
    const zoom = (w, h) => { const far = i => Math.max(1, ...parts.flatMap(p => [p.a[i], p.b[i]])); return clamp(Math.min(w / ((far(0) + 1.4) * GRID), (h - 24) / ((far(1) + .7) * GRID)), .4, 1); };
    const setTool = t => { tool = t; el.querySelectorAll('.tools button').forEach(b => b.classList.toggle('on', b.dataset.t === t)); };
    el.querySelectorAll('.tools button').forEach(b => b.onclick = () => setTool(b.dataset.t)); setTool('wire');
    const mk = (t, a, b, v, on) => ({ id: nid++, t, a, b, v: v ?? PARTS[t].def ?? 0, on: on ?? true, burnt: false });
    const load = list => { parts = (list || []).map(p => Array.isArray(p) ? mk(p[0], p[1], p[2], p[3], p[4]) : { ...mk(p.t, p.a, p.b, p.v, p.on), ...p, id: nid++, burnt: false, ledOn: null }); sel = null; Z = 0; start = sig(); props(); };
    el.querySelectorAll('.tpl button').forEach(b => b.onclick = () => load(TEMPLATES[b.dataset.k]));
    $('.clr', el).onclick = async () => { if (!parts.length || await STEM.ui.confirm('Remove every part from the board?', 'Clear')) load([]); };
    const log = kit.logger(el, ['Part', 'Value', 'Voltage (V)', 'Current (A)', 'Power (W)'], { name: 'circuit-readings' });
    $('.rec', el).onclick = () => { const ms = parts.filter(p => ['ammeter', 'voltmeter', 'bulb', 'resistor', 'led', 'battery'].includes(p.t)); if (!ms.length) { STEM.ui.toast('Add some parts first'); return; } ms.forEach(p => log.add([PARTS[p.t].name + ' #' + p.id, p.t === 'battery' ? p.v + ' V' : p.t === 'resistor' || p.t === 'bulb' ? p.v + ' Ω' : '', Math.abs(p.V).toFixed(3), Math.abs(p.I).toFixed(4), p.P.toFixed(3)])); };
    const mis = kit.missions(el, [
      { id: 'bulb', title: 'Light a bulb', hint: 'A complete loop: battery → bulb → back to the battery.', check: () => parts.some(p => p.t === 'bulb' && p.P > 0.2) },
      { id: 'par', title: 'Two bulbs in parallel, equally bright', hint: 'Each bulb gets its own path between the same two points.', check: () => { const b = parts.filter(p => p.t === 'bulb' && p.P > 0.2); return b.length >= 2 && b.some((x, i) => b.some((y, j) => j > i && Math.abs(x.P - y.P) / Math.max(x.P, y.P) < 0.05 && Math.abs(Math.abs(x.V) - Math.abs(y.V)) < 0.05 && Math.abs(x.V) > 0.5 * Math.max(...parts.filter(q => q.t === 'battery').map(q => q.v)))); } },
      { id: 'led', title: 'Light an LED safely (5–25 mA)', hint: 'An LED needs a resistor in series, or it burns out. Current only flows one way through it.', check: () => parts.some(p => p.t === 'led' && !p.burnt && p.I > 0.005 && p.I < 0.025) }
    ], 'circuit-studio');
    load(TEMPLATES.series);
    kit.projects(el, { kind: 'circuit', defaultTitle: 'My circuit', getData: () => ({ parts: parts.map(({ t, a, b, v, on }) => ({ t, a, b, v, on })) }), setData: d => load(d && d.parts ? d.parts : []),
      describe: () => `${parts.filter(p => p.t === 'battery').length} battery, ${parts.filter(p => p.t === 'bulb').length} bulbs, ${parts.filter(p => p.t === 'resistor').length} resistors, ${parts.filter(p => p.t === 'led').length} LEDs.` });
    // properties of the selected part
    function props() {
      const box = $('.props', el); if (!sel) { box.innerHTML = '<p class="note">Choose a part, then drag on the board from one dot to another to place it. Click a part (Select tool) to change it. Click a switch to open or close it.</p>'; return; }
      const P = PARTS[sel.t];
      box.innerHTML = `<div class="row between"><b>${P.name} #${sel.id}</b><span class="row tight"><button type="button" class="btn ghost sm flip">Flip direction</button><button type="button" class="btn ghost sm del">Delete</button></span></div>
        ${P.unit ? `<label><b>${sel.t === 'battery' ? 'Voltage' : 'Resistance'} (${P.unit})</b><input type="number" class="pv" min="${P.min}" max="${P.max}" step="any" value="${sel.v}"></label>` : ''}
        ${sel.t === 'switch' ? `<button type="button" class="btn sm tog">${sel.on ? 'Open the switch' : 'Close the switch'}</button>` : ''}
        ${sel.t === 'led' && sel.burnt ? '<button type="button" class="btn sm fix">Replace the burnt LED</button>' : ''}
        <p class="note live"></p>`;
      const pv = $('.pv', box); if (pv) pv.onchange = () => { sel.v = clamp(+pv.value || P.def, P.min, P.max); pv.value = sel.v; };
      $('.flip', box).onclick = () => { [sel.a, sel.b] = [sel.b, sel.a]; sel.ledOn = null; };
      $('.del', box).onclick = () => { parts = parts.filter(p => p !== sel); sel = null; props(); };
      const tg = $('.tog', box); if (tg) tg.onclick = () => { sel.on = !sel.on; props(); };
      const fx = $('.fix', box); if (fx) fx.onclick = () => { sel.burnt = false; sel.ledOn = null; props(); };
    }
    // mouse: snap to grid dots
    const snap = e => { const r = cv.getBoundingClientRect(); return [Math.round((e.clientX - r.left) / GRID / (Z || 1)), Math.round((e.clientY - r.top) / GRID / (Z || 1))]; };
    const segDist = (p, a, b) => { const ax = a[0] * GRID, ay = a[1] * GRID, bx = b[0] * GRID, by = b[1] * GRID, dx = bx - ax, dy = by - ay, t = clamp(((p[0] - ax) * dx + (p[1] - ay) * dy) / (dx * dx + dy * dy || 1), 0, 1); return Math.hypot(p[0] - ax - t * dx, p[1] - ay - t * dy); };
    const pick = e => { const r = cv.getBoundingClientRect(), p = [(e.clientX - r.left) / (Z || 1), (e.clientY - r.top) / (Z || 1)]; let best = null, bd = 9 / (Z || 1); parts.forEach(c => { const d = segDist(p, c.a, c.b); if (d < bd) { bd = d; best = c; } }); return best; };
    cv.addEventListener('pointerdown', e => { e.preventDefault(); if (tool === 'select') { const c = pick(e); if (c && c.t === 'switch' && c === sel) c.on = !c.on; sel = c; props(); return; } dragFrom = snap(e); hover = dragFrom; cv.setPointerCapture(e.pointerId); });
    cv.addEventListener('pointermove', e => { hover = snap(e); });
    cv.addEventListener('pointerup', e => { if (!dragFrom) return; const to = snap(e);
      if (to[0] !== dragFrom[0] || to[1] !== dragFrom[1]) { const c = mk(tool, dragFrom, to); parts.push(c); if (tool !== 'wire') { sel = c; props(); } STEM.markTried('circuit-studio'); }
      else { const c = pick(e); if (c) { sel = c; if (c.t === 'switch') c.on = !c.on; props(); } }
      dragFrom = null; });
    cv.addEventListener('pointerleave', () => { hover = null; });
    el.addEventListener('keydown', e => { if (e.target.closest('input,textarea,select')) return; const k = Object.entries(PARTS).find(([, p]) => p.key === e.key.toUpperCase()); if (k) setTool(k[0]); if ((e.key === 'Delete' || e.key === 'Backspace') && sel) { parts = parts.filter(p => p !== sel); sel = null; props(); } });
    cv.tabIndex = 0;
    const symbol = (c, x1, y1, x2, y2, p) => {
      const len = Math.hypot(x2 - x1, y2 - y1), ang = Math.atan2(y2 - y1, x2 - x1), mid = len / 2, s = 14;
      c.save(); c.translate(x1, y1); c.rotate(ang);
      const lead = (from, to) => { c.beginPath(); c.moveTo(from, 0); c.lineTo(to, 0); c.stroke(); };
      c.lineWidth = 2.5; c.strokeStyle = p === sel ? '#3d6fe6' : T.ink; c.fillStyle = T.bg;
      if (p.t === 'wire') lead(0, len);
      else if (p.t === 'battery') { lead(0, mid - 5); lead(mid + 5, len); c.lineWidth = 3; c.beginPath(); c.moveTo(mid - 5, -16); c.lineTo(mid - 5, 16); c.stroke(); c.lineWidth = 6; c.beginPath(); c.moveTo(mid + 5, -9); c.lineTo(mid + 5, 9); c.stroke(); c.lineWidth = 1; c.fillStyle = T.ink; c.font = '12px system-ui'; c.save(); c.translate(mid - 14, -18); c.rotate(-ang); c.fillText('+', 0, 0); c.restore(); }
      else if (p.t === 'resistor') { lead(0, mid - 20); lead(mid + 20, len); c.beginPath(); c.rect(mid - 20, -8, 40, 16); c.fill(); c.stroke(); }
      else if (p.t === 'bulb') { lead(0, mid - s); lead(mid + s, len); const glow = clamp(p.P / 1.8, 0, 1); if (glow > .02) { const gr = c.createRadialGradient(mid, 0, 2, mid, 0, s * 3); gr.addColorStop(0, `rgba(255,220,80,${.9 * glow})`); gr.addColorStop(1, 'rgba(255,220,80,0)'); c.fillStyle = gr; c.beginPath(); c.arc(mid, 0, s * 3, 0, 7); c.fill(); }
        c.fillStyle = glow > .02 ? `rgb(255,${Math.round(240 - 40 * glow)},${Math.round(150 - 100 * glow)})` : T.bg; c.beginPath(); c.arc(mid, 0, s, 0, 7); c.fill(); c.stroke(); c.beginPath(); c.moveTo(mid - 10, -10); c.lineTo(mid + 10, 10); c.moveTo(mid + 10, -10); c.lineTo(mid - 10, 10); c.stroke(); }
      else if (p.t === 'led') { lead(0, mid - 10); lead(mid + 10, len); const on = p.ledOn && !p.burnt && p.I > 0.001; if (on) { c.fillStyle = `rgba(229,72,58,${clamp(p.I / LED_MAX, .3, 1)})`; c.beginPath(); c.arc(mid, 0, 20, 0, 7); c.fill(); }
        c.fillStyle = p.burnt ? '#555' : on ? '#e5483a' : T.bg; c.beginPath(); c.moveTo(mid - 10, -11); c.lineTo(mid - 10, 11); c.lineTo(mid + 10, 0); c.closePath(); c.fill(); c.stroke(); c.beginPath(); c.moveTo(mid + 10, -11); c.lineTo(mid + 10, 11); c.stroke();
        c.lineWidth = 1.5; c.beginPath(); c.moveTo(mid + 2, -14); c.lineTo(mid + 10, -22); c.moveTo(mid + 8, -12); c.lineTo(mid + 16, -20); c.stroke(); }
      else if (p.t === 'switch') { lead(0, mid - 14); lead(mid + 14, len); c.fillStyle = T.ink; c.beginPath(); c.arc(mid - 14, 0, 3.5, 0, 7); c.arc(mid + 14, 0, 3.5, 0, 7); c.fill(); c.beginPath(); c.moveTo(mid - 14, 0); c.lineTo(mid + 13, p.on ? 0 : -14); c.stroke(); }
      else if (p.t === 'ammeter' || p.t === 'voltmeter') { lead(0, mid - s); lead(mid + s, len); c.beginPath(); c.arc(mid, 0, s, 0, 7); c.fill(); c.stroke(); c.save(); c.translate(mid, 0); c.rotate(-ang); c.fillStyle = T.ink; c.font = 'bold 13px system-ui'; c.textAlign = 'center'; c.fillText(p.t === 'ammeter' ? 'A' : 'V', 0, 5); c.restore(); }
      c.restore();
    };
    let fx = [], shortOn = false; // sparks and smoke
    const burst = (x, y, n, smoke) => { for (let k = 0; k < n; k++) { const a = Math.random() * 6.28, v = 40 + Math.random() * 120; fx.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - (smoke ? 30 : 0), life: smoke ? 1.6 : .45, t: 0, smoke: !!smoke && k % 2 === 0 }); } };
    return { frame(dt) {
      solve(parts);
      // safety: short circuits and burnt LEDs
      let warn = null;
      parts.filter(p => p.t === 'led' && !p.burnt && p.I > LED_MAX).forEach(p => { p.burnt = true; p.ledOn = false; if (sel === p) props(); burst((p.a[0] + p.b[0]) / 2 * GRID, (p.a[1] + p.b[1]) / 2 * GRID, 26, true); if (STEM.sound) STEM.sound.play('spark', 300); });
      { const sh = parts.some(p => p.t === 'battery' && Math.abs(p.I) > 5); if (sh && !shortOn) { parts.filter(p => p.t === 'battery').forEach(p => burst((p.a[0] + p.b[0]) / 2 * GRID, (p.a[1] + p.b[1]) / 2 * GRID, 18, true)); if (STEM.sound) STEM.sound.play('spark', 300); } shortOn = sh; if (sh && Math.random() < dt * 6) parts.filter(p => p.t === 'battery').forEach(p => burst((p.a[0] + p.b[0]) / 2 * GRID, (p.a[1] + p.b[1]) / 2 * GRID, 2, true)); }
      if (parts.some(p => p.t === 'battery' && Math.abs(p.I) > 5)) warn = '<b>Short circuit!</b> Current goes straight back to the battery with almost no resistance. A real battery gets hot and can catch fire. Add a bulb or resistor to the loop.';
      else if (parts.some(p => p.t === 'led' && p.burnt)) warn = '<b>LED burnt out!</b> More than 30 mA flowed through it. Put a resistor in series (try 330 Ω with a 9 V battery), then select the LED and press “Replace”.';
      else if (parts.some(p => p.t === 'ammeter' && parts.filter(q => q.t === 'battery').length && Math.abs(p.I) > 5)) warn = '<b>Ammeter in parallel!</b> An ammeter has almost no resistance: connect it in series, in line with the part.';
      kit.warn(el, warn); if (mis.done.size < 3 && sig() !== start) mis.check({});
      const bats = parts.filter(p => p.t === 'battery');
      $('.o-i', el).textContent = bats.reduce((s, p) => s + Math.abs(p.I), 0).toFixed(3) + ' A'; $('.o-p', el).textContent = bats.reduce((s, p) => s + Math.abs(p.P), 0).toFixed(2) + ' W';
      if (sel) { const l = $('.props .live', el); if (l) l.textContent = sel.t === 'battery' ? `Gives ${Math.abs(sel.I).toFixed(3)} A, ${Math.abs(sel.P).toFixed(2)} W` : sel.t === 'switch' ? (sel.on ? 'Closed: current can flow' : 'Open: no current') : `Voltage across it ${Math.abs(sel.V).toFixed(2)} V · current ${(Math.abs(sel.I) * 1000).toFixed(1)} mA · power ${sel.P.toFixed(3)} W`; }
      // draw board
      const { c, w: W, h: H } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, W, H);
      if (!dragFrom && (!Z || size !== W + 'x' + H)) { Z = zoom(W, H); size = W + 'x' + H; cv.dataset.zoom = Z.toFixed(4); }
      const w = W / Z, h = H / Z; c.save(); c.scale(Z, Z);
      c.fillStyle = T.mut; c.globalAlpha = .35; for (let x = GRID; x < w; x += GRID) for (let y = GRID; y < h; y += GRID) { c.beginPath(); c.arc(x, y, 1.6, 0, 7); c.fill(); } c.globalAlpha = 1;
      flow += dt;
      parts.forEach(p => { const x1 = p.a[0] * GRID, y1 = p.a[1] * GRID, x2 = p.b[0] * GRID, y2 = p.b[1] * GRID; symbol(c, x1, y1, x2, y2, p);
        // moving charges (conventional current, + to −)
        const I = p.t === 'battery' ? -p.I : p.I; if (Math.abs(I) > 1e-4 && p.t !== 'voltmeter') { const len = Math.hypot(x2 - x1, y2 - y1), sp = clamp(Math.abs(I) * 120, 10, 160), n = Math.max(1, Math.floor(len / 16)); c.fillStyle = '#f2b705';
          for (let k = 0; k < n; k++) { let f = ((k / n) + (flow * sp / len) % 1 + 1) % 1; if (I < 0) f = 1 - f; c.beginPath(); c.arc(x1 + (x2 - x1) * f, y1 + (y2 - y1) * f, 2.6, 0, 7); c.fill(); } }
        // meter readings
        if (p.t === 'ammeter' || p.t === 'voltmeter' || p === sel) { const mx = (x1 + x2) / 2, my = (y1 + y2) / 2, txt = p.t === 'voltmeter' ? Math.abs(p.V).toFixed(2) + ' V' : p.t === 'ammeter' ? (Math.abs(p.I) * 1000).toFixed(1) + ' mA' : p.t === 'battery' ? p.v + ' V' : p.t === 'resistor' || p.t === 'bulb' ? p.v + ' Ω' : '';
          if (txt) { c.font = 'bold 12px system-ui'; const tw = c.measureText(txt).width + 10; c.fillStyle = p.t === 'voltmeter' || p.t === 'ammeter' ? '#0f172a' : T.bg; c.fillRect(mx - tw / 2, my + 18, tw, 18); c.fillStyle = p.t === 'voltmeter' || p.t === 'ammeter' ? '#7CFC9a' : T.ink; c.textAlign = 'center'; c.fillText(txt, mx, my + 31); } }
        else if (p.t === 'battery' || p.t === 'resistor' || p.t === 'bulb') { const mx = (x1 + x2) / 2, my = (y1 + y2) / 2; c.font = `${11 / Z}px system-ui`; c.fillStyle = T.mut; c.textAlign = 'center'; c.fillText(p.t === 'battery' ? p.v + ' V' : p.v + ' Ω', mx + (y1 === y2 ? 0 : 26), my + (y1 === y2 ? 26 : 4)); }
      });
      // sparks (yellow) and smoke (grey) from a burnt LED or a short circuit
      fx = fx.filter(q => { q.t += dt; if (q.t > q.life) return false; q.x += q.vx * dt; q.y += q.vy * dt; const k = q.t / q.life;
        if (q.smoke) { q.vx *= .96; q.vy = q.vy * .96 - 20 * dt; c.fillStyle = `rgba(110,110,120,${.35 * (1 - k)})`; c.beginPath(); c.arc(q.x, q.y, 6 + 18 * k, 0, 7); c.fill(); }
        else { q.vy += 300 * dt; c.fillStyle = `rgba(255,${180 + Math.random() * 60 | 0},40,${1 - k})`; c.beginPath(); c.arc(q.x, q.y, 2.2, 0, 7); c.fill(); } return true; });
      // placing preview
      if (dragFrom && hover) { c.strokeStyle = '#3d6fe6'; c.setLineDash([5, 4]); c.lineWidth = 2; c.beginPath(); c.moveTo(dragFrom[0] * GRID, dragFrom[1] * GRID); c.lineTo(hover[0] * GRID, hover[1] * GRID); c.stroke(); c.setLineDash([]); }
      if (hover) { c.strokeStyle = '#3d6fe6'; c.lineWidth = 2; c.beginPath(); c.arc(hover[0] * GRID, hover[1] * GRID, 6, 0, 7); c.stroke(); }
      c.restore();
      c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText(`Tool: ${tool === 'select' ? 'Select / switch' : PARTS[tool].name}. Drag from dot to dot.  ● = current flow (+ to −)`, 10, H - 10);
    } };
  } });
})();
