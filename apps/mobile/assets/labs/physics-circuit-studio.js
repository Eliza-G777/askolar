/* Physics → Electricity: the electronics bench (like a simple Proteus).
   Place parts on a grid, wire them, and the circuit is solved with nodal analysis (Kirchhoff's laws).
   Resistive circuits are solved straight away; once a capacitor, a coil, a signal generator or a
   transistor is on the board the bench steps through time (backward Euler) so charging, filtering and
   switching can be watched on the oscilloscope. Save it as a project. */
(() => {
const { $, clamp, fit, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
const PARTS = {
  wire: { name: 'Wire', key: 'W', unit: '' },
  battery: { name: 'Battery', key: 'B', unit: 'V', def: 6, min: 0.5, max: 24, label: 'Voltage', ref: 'V' },
  resistor: { name: 'Resistor', key: 'R', unit: 'Ω', def: 100, min: 1, max: 1000000, label: 'Resistance', ref: 'R' },
  pot: { name: 'Potentiometer', key: 'P', unit: 'Ω', def: 10000, min: 100, max: 1000000, label: 'Full resistance', ref: 'RV', wiper: true },
  bulb: { name: 'Bulb', key: 'L', unit: 'Ω', def: 20, min: 2, max: 500, label: 'Resistance', ref: 'RL' },
  led: { name: 'LED', key: 'D', unit: '', def: 0, ref: 'D' },
  diode: { name: 'Diode', key: 'J', unit: '', def: 0, ref: 'D' },
  cap: { name: 'Capacitor', key: 'C', unit: 'µF', def: 100, min: 0.001, max: 100000, label: 'Capacitance', ref: 'C', dyn: true },
  coil: { name: 'Coil', key: 'I', unit: 'mH', def: 100, min: 0.01, max: 10000, label: 'Inductance', ref: 'L', dyn: true },
  npn: { name: 'Transistor (NPN)', key: 'T', unit: '', def: 0, ref: 'Q', pins: 3 },
  gen: { name: 'Signal generator', key: 'G', unit: 'V', def: 5, min: 0.1, max: 24, label: 'Peak voltage', ref: 'V', dyn: true },
  switch: { name: 'Switch', key: 'S', unit: '', ref: 'SW' },
  ammeter: { name: 'Ammeter', key: 'A', unit: '', ref: 'A' },
  voltmeter: { name: 'Voltmeter', key: 'V', unit: '', ref: 'VM' }
};
const LED_VF = 2.0, LED_R = 15, LED_MAX = 0.03, DI_VF = 0.7, DI_R = 5;
const BETA = 120, VBE = 0.65, RBE = 25, VCE_SAT = 0.2;        // a small-signal NPN, about a BC547
const DYN = p => PARTS[p.t] && PARTS[p.t].dyn || p.t === 'npn';
const TEMPLATES = {
  series: [['battery', [2, 2], [2, 6], 6], ['wire', [2, 2], [6, 2]], ['bulb', [6, 2], [10, 2], 20], ['wire', [10, 2], [10, 6]], ['bulb', [10, 6], [6, 6], 20], ['switch', [6, 6], [2, 6], 0, true]],
  parallel: [['battery', [2, 2], [2, 8], 6], ['wire', [2, 2], [6, 2]], ['wire', [6, 2], [10, 2]], ['bulb', [6, 2], [6, 8], 20], ['bulb', [10, 2], [10, 8], 20], ['wire', [10, 8], [6, 8]], ['ammeter', [6, 8], [2, 8]]],
  led: [['battery', [2, 2], [2, 6], 9], ['resistor', [2, 2], [7, 2], 330], ['led', [7, 2], [11, 2]], ['wire', [11, 2], [11, 6]], ['wire', [11, 6], [2, 6]], ['voltmeter', [7, 2], [7, 6]], ['wire', [7, 6], [11, 6]]],
  divider: [['battery', [2, 2], [2, 8], 12], ['resistor', [2, 2], [8, 2], 1000], ['resistor', [8, 2], [8, 8], 2000], ['wire', [8, 8], [2, 8]], ['voltmeter', [8, 2], [12, 2]], ['wire', [12, 2], [12, 8]], ['wire', [12, 8], [8, 8]]],
  // --- benches for advanced work: each one is a real circuit a student can measure on the scope ---
  rc: [['battery', [2, 2], [2, 8], 9], ['switch', [2, 2], [6, 2], 0, true], ['resistor', [6, 2], [10, 2], 10000], ['cap', [10, 2], [10, 8], 100], ['wire', [10, 8], [2, 8]], ['voltmeter', [10, 2], [14, 2]], ['wire', [14, 2], [14, 8]], ['wire', [14, 8], [10, 8]]],
  filter: [['gen', [2, 2], [2, 8], 5], ['resistor', [2, 2], [7, 2], 1000], ['cap', [7, 2], [7, 8], 1], ['wire', [7, 8], [2, 8]], ['voltmeter', [7, 2], [11, 2]], ['wire', [11, 2], [11, 8]], ['wire', [11, 8], [7, 8]]],
  rectify: [['gen', [2, 2], [2, 8], 6], ['diode', [2, 2], [7, 2]], ['cap', [7, 2], [7, 8], 47], ['resistor', [11, 2], [11, 8], 1000], ['wire', [7, 2], [11, 2]], ['wire', [11, 8], [7, 8]], ['wire', [7, 8], [2, 8]], ['voltmeter', [11, 2], [15, 2]], ['wire', [15, 2], [15, 8]], ['wire', [15, 8], [11, 8]]],
  amp: [['battery', [2, 2], [2, 10], 9], ['wire', [2, 2], [6, 2]], ['wire', [6, 2], [12, 2]],
    ['resistor', [12, 2], [12, 5], 470], ['led', [12, 5], [12, 7]],
    { t: 'npn', a: [12, 7], b: [12, 10], g: [8, 8] }, ['wire', [12, 10], [2, 10]],
    ['pot', [6, 2], [6, 5], 100000], ['resistor', [6, 5], [6, 8], 10000], ['wire', [6, 8], [8, 8]]]
};
// How much a part lets through, and what it is worth right now
const resOf = c => c.t === 'pot' ? Math.max(1, c.v * clamp(c.frac == null ? 0.5 : c.frac, 0.001, 1)) : Math.max(1e-3, c.v);
const genV = (c, t) => { const f = Math.max(0.01, c.f || 100), ph = 2 * Math.PI * f * t, w = c.wave || 'sine';
  return c.v * (w === 'square' ? (Math.sin(ph) >= 0 ? 1 : -1) : w === 'tri' ? 2 / Math.PI * Math.asin(Math.sin(ph)) : Math.sin(ph)); };
const isSource = c => c.t === 'battery' || c.t === 'gen';
// Solve the circuit: Modified Nodal Analysis with sources as voltage rows, and companion models
// (backward Euler) for capacitors and coils. h = 0 solves the steady state: a capacitor is an open
// gap and a coil is a plain wire. LEDs, diodes and transistors are settled by repeated on/off tries.
function solve(parts, h, t) {
  const key = p => p[0] + ',' + p[1], ids = new Map(); const node = p => { const k = key(p); if (!ids.has(k)) ids.set(k, ids.size); return ids.get(k); };
  parts.forEach(c => { c.na = node(c.a); c.nb = node(c.b); if (c.g) c.ng = node(c.g); });
  const N = ids.size; if (!N) return { V: [], ok: true };
  const srcs = parts.filter(isSource); const ref = srcs.length ? srcs[0].nb : 0;
  parts.filter(c => c.t === 'led' || c.t === 'diode').forEach(c => { if (c.on2 == null) c.on2 = false; });
  parts.filter(c => c.t === 'npn').forEach(c => { if (c.state == null) c.state = 'off'; if (c.ib == null) c.ib = 0; });
  let V = new Array(N).fill(0), I = [];
  for (let iter = 0; iter < 30; iter++) {
    const M = N + srcs.length, A = Array.from({ length: M }, () => new Array(M + 1).fill(0));
    const G = (a, b, g) => { A[a][a] += g; A[b][b] += g; A[a][b] -= g; A[b][a] -= g; };
    const src = (a, b, i) => { A[a][M] += i; A[b][M] -= i; };   // a current source feeding node a from node b
    // A part made of a resistance R with a voltage step Vf behind it (a diode, a saturated transistor)
    // carries (Va - Vb - Vf)/R, so the step shows up on the right-hand side as a current Vf/R: src(a, b, Vf / R).
    for (let i = 0; i < N; i++) A[i][i] += 1e-9; // keep loose parts from breaking the maths
    parts.forEach(c => {
      if (c.t === 'wire' || c.t === 'ammeter' || (c.t === 'switch' && c.on)) G(c.na, c.nb, 1e3);
      else if (c.t === 'resistor' || c.t === 'bulb' || c.t === 'pot') G(c.na, c.nb, 1 / resOf(c));
      else if (c.t === 'voltmeter') G(c.na, c.nb, 1e-8);
      else if (c.t === 'cap') { if (!h) G(c.na, c.nb, 1e-11); else { const Gc = (c.v * 1e-6) / h; G(c.na, c.nb, Gc); src(c.na, c.nb, Gc * (c.vc || 0)); } }
      else if (c.t === 'coil') { if (!h) G(c.na, c.nb, 1e3); else { const Gl = h / (c.v * 1e-3); G(c.na, c.nb, Gl); src(c.na, c.nb, -(c.il || 0)); } }
      else if (c.t === 'led' || c.t === 'diode') { const vf = c.t === 'led' ? LED_VF : DI_VF, r = c.t === 'led' ? LED_R : DI_R;
        if (c.on2 && !c.burnt) { G(c.na, c.nb, 1 / r); src(c.na, c.nb, vf / r); } else G(c.na, c.nb, 1e-9); }
      else if (c.t === 'npn') {   // a = collector, b = emitter, g = base
        G(c.na, c.nb, 1e-8);                                            // a little leakage, so no node is ever loose
        if (c.state === 'off') { G(c.ng, c.nb, 1e-9); }
        else { G(c.ng, c.nb, 1 / RBE); src(c.ng, c.nb, VBE / RBE);      // base-emitter: a diode at 0.65 V with 25 Ω behind it
          if (c.state === 'sat') { G(c.na, c.nb, 1 / 8); src(c.na, c.nb, VCE_SAT / 8); }    // fully on: about 0.2 V across it
          else { const gm = BETA / RBE;   // active: the collector passes β times the base current, written straight into the matrix
            A[c.na][c.ng] += gm; A[c.na][c.nb] -= gm; A[c.na][M] += gm * VBE;
            A[c.nb][c.ng] -= gm; A[c.nb][c.nb] += gm; A[c.nb][M] -= gm * VBE; }
        } }
    });
    srcs.forEach((c, k) => { const r = N + k, emf = c.t === 'gen' ? genV(c, t || 0) : c.v;   // V(a) - V(b) = emf, with a little resistance inside
      A[c.na][r] += 1; A[c.nb][r] -= 1; A[r][c.na] += 1; A[r][c.nb] -= 1; A[r][r] -= c.t === 'gen' ? 0.5 : 0.05; A[r][M] = emf; });
    // ground
    for (let j = 0; j <= M; j++) A[ref][j] = 0; A[ref][ref] = 1; A[ref][M] = 0;
    // Gaussian elimination
    for (let col = 0; col < M; col++) { let piv = col; for (let r = col + 1; r < M; r++) if (Math.abs(A[r][col]) > Math.abs(A[piv][col])) piv = r;
      if (Math.abs(A[piv][col]) < 1e-15) continue; [A[col], A[piv]] = [A[piv], A[col]];
      for (let r = 0; r < M; r++) if (r !== col) { const f = A[r][col] / A[col][col]; if (f) for (let j = col; j <= M; j++) A[r][j] -= f * A[col][j]; } }
    const x = A.map((row, i) => Math.abs(row[i]) > 1e-15 ? row[M] / row[i] : 0); V = x.slice(0, N); I = x.slice(N);
    let changed = false;
    parts.filter(c => (c.t === 'led' || c.t === 'diode') && !c.burnt).forEach(c => { const vf = c.t === 'led' ? LED_VF : DI_VF, r = c.t === 'led' ? LED_R : DI_R;
      const vd = V[c.na] - V[c.nb], on = c.on2 ? (vd - vf) / r > -1e-6 : vd > vf; if (on !== c.on2) { c.on2 = on; changed = true; } });
    parts.filter(c => c.t === 'npn').forEach(c => { const vbe = V[c.ng] - V[c.nb], vce = V[c.na] - V[c.nb];
      let st = c.state; const ib = Math.max(0, (vbe - VBE) / RBE); c.ib = ib;
      if (st === 'off') { if (vbe > VBE + 0.005) st = 'act'; }
      else if (vbe < VBE - 0.005) st = 'off';
      else if (st === 'act') { if (vce < VCE_SAT) st = 'sat'; }
      else if ((vce - VCE_SAT) / 8 > BETA * ib * 1.02) st = 'act';     // the circuit wants more than β·Ib: it is not saturated after all
      if (st !== c.state) { c.state = st; changed = true; }
    });
    if (!changed) break;
  }
  parts.forEach(c => { const vd = V[c.na] - V[c.nb]; c.V = vd;
    c.I = c.t === 'wire' || c.t === 'ammeter' || (c.t === 'switch' && c.on) ? vd * 1e3
      : c.t === 'resistor' || c.t === 'bulb' || c.t === 'pot' ? vd / resOf(c)
      : c.t === 'led' || c.t === 'diode' ? (c.on2 && !c.burnt ? (vd - (c.t === 'led' ? LED_VF : DI_VF)) / (c.t === 'led' ? LED_R : DI_R) : 0)
      : c.t === 'cap' ? (h ? (c.v * 1e-6) / h * (vd - (c.vc || 0)) : 0)
      : c.t === 'coil' ? (h ? (c.il || 0) + h / (c.v * 1e-3) * vd : vd * 1e3)
      : c.t === 'npn' ? (c.state === 'off' ? vd * 1e-8 : c.state === 'sat' ? (vd - VCE_SAT) / 8 : BETA * Math.max(0, c.ib))
      : 0;
    c.P = Math.abs(c.V * c.I); });
  parts.filter(c => c.t === 'npn').forEach(c => { c.Vbe = V[c.ng] - V[c.nb]; c.Ib = Math.max(0, c.ib); });
  srcs.forEach((c, k) => { c.I = -(I[k] || 0); c.emf = c.t === 'gen' ? genV(c, t || 0) : c.v; c.P = c.emf * c.I; c.V = c.emf; });
  // keep the state of the energy stores for the next step
  if (h) parts.forEach(c => { if (c.t === 'cap') c.vc = V[c.na] - V[c.nb]; else if (c.t === 'coil') c.il = c.I; });
  return { V, ok: true };
}
SIMS.push({ id: 'circuit-studio', subject: 'physics', position: 10, title: 'Electronics bench: design and test a circuit', level: 'Grade 9–12',
  blurb: 'Design and test a real circuit: batteries and a signal generator, resistors and a potentiometer, capacitors, coils, diodes, LEDs, transistors, switches and meters. Wire them on the grid, watch every current and voltage, put a probe on the oscilloscope and export the netlist. Save it as a project.',
  mount(el) {
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ views: ['Bench', 'Oscilloscope'], aria: 'Circuit board: drag between dots to place the chosen part', tall: true, panel: `
      <div><b class="flabel">Parts</b><div class="ktool tools">${Object.entries(PARTS).map(([k, p]) => `<button type="button" class="btn ghost" data-t="${k}" title="Shortcut: ${p.key}">${p.name}</button>`).join('')}<span class="sep"></span><button type="button" class="btn ghost" data-t="select">Select / switch</button></div></div>
      <div><b class="flabel">Start from a circuit</b><div class="ktool tpl"><button type="button" class="btn ghost" data-k="series">Series bulbs</button><button type="button" class="btn ghost" data-k="parallel">Parallel bulbs</button><button type="button" class="btn ghost" data-k="led">LED + resistor</button><button type="button" class="btn ghost" data-k="divider">Voltage divider</button><span class="sep"></span><button type="button" class="btn ghost" data-k="rc">RC charging</button><button type="button" class="btn ghost" data-k="filter">RC low-pass filter</button><button type="button" class="btn ghost" data-k="rectify">Rectifier + smoothing</button><button type="button" class="btn ghost" data-k="amp">Transistor switch</button></div></div>
      <div class="out props"><p class="note">Choose a part, then drag on the board from one dot to another to place it. Click a part (Select tool) to change it. Click a switch to open or close it.</p></div>
      <div class="stats"><div class="stat"><small class="o-il">Total current from batteries</small><b class="o-i">0 A</b></div><div class="stat"><small>Total power</small><b class="o-p">0 W</b></div><div class="stat"><small>Bench clock</small><b class="o-t">steady</b></div></div>
      <div class="row timebar" style="align-items:end"><b class="flabel">Time</b><div class="ktool tbtn"><button type="button" class="btn ghost run">Pause</button><button type="button" class="btn ghost zero">Restart</button></div>
        <label style="display:grid;gap:3px;font-size:13px"><b>Speed</b><select class="speed"><option value="1">Real time</option><option value="0.1">10× slower</option><option value="0.01">100× slower</option><option value="0.001">1000× slower</option></select></label></div>
      <div class="row"><button type="button" class="btn ghost rec">Record meter readings</button><button type="button" class="btn ghost net">Netlist (SPICE)</button><button type="button" class="btn ghost bomcsv">Parts list (CSV)</button><button type="button" class="btn ghost clr">Clear board</button></div>` });
    let tool = 'wire', parts = [], sel = null, dragFrom = null, hover = null, flow = 0, nid = 1;
    let view = 0, running = true, simT = 0, speed = 0.01, trace = [], traceGap = 0, traceKey = '', iPk = 0;   // the oscilloscope's memory
    const dynamic = () => parts.some(DYN);
    kit.views(el, ['Bench', 'Oscilloscope'], v => { view = v; });
    const cv = $('.fig canvas', el), GRID = 40;
    // Z: the board is drawn smaller when the opened circuit is wider or taller than the drawing (a phone). Set when a circuit opens or the drawing changes size, never while building.
    let Z = 0, size = '', start = '';
    const sig = () => JSON.stringify(parts.map(p => [p.t, p.a, p.b, p.v, p.on, p.frac, p.f, p.wave]));   // a ready-made circuit earns no mission until the student changes it
    const zoom = (w, h) => { const far = i => Math.max(1, ...parts.flatMap(p => [p.a[i], p.b[i], p.g ? p.g[i] : 0])); return clamp(Math.min(w / ((far(0) + 1.4) * GRID), (h - 24) / ((far(1) + .7) * GRID)), .4, 1); };
    const setTool = t => { tool = t; el.querySelectorAll('.tools button').forEach(b => b.classList.toggle('on', b.dataset.t === t)); };
    el.querySelectorAll('.tools button').forEach(b => b.onclick = () => setTool(b.dataset.t)); setTool('wire');
    const mk = (t, a, b, v, on) => { const o = { id: nid++, t, a, b, v: v ?? PARTS[t].def ?? 0, on: on ?? true, burnt: false };
      if (PARTS[t].pins === 3) { const mx = Math.round((a[0] + b[0]) / 2), my = Math.round((a[1] + b[1]) / 2);   // the base lead: two squares out, at a right angle
        o.g = Math.abs(b[0] - a[0]) > Math.abs(b[1] - a[1]) ? [mx, my + 2] : [mx > 2 ? mx - 2 : mx + 2, my]; }
      if (PARTS[t].wiper) o.frac = 0.5;
      if (t === 'gen') { o.f = 100; o.wave = 'sine'; }
      return o; };
    const restart = () => { simT = 0; trace = []; iPk = 0; traceGap = 0; parts.forEach(p => { p.pk = null; p.mx = 0; p.vc = 0; p.il = 0; p.on2 = false; p.state = 'off'; p.ib = 0; }); };
    const load = list => { parts = (list || []).map(p => Array.isArray(p) ? mk(p[0], p[1], p[2], p[3], p[4]) : { ...mk(p.t, p.a, p.b, p.v, p.on), ...p, id: nid++, burnt: false, on2: false, state: 'off' });
      sel = null; Z = 0; start = sig(); restart(); running = true; speed = parts.some(p => p.t === 'gen') ? 0.01 : 1; $('.speed', el).value = String(speed); props(); runBtn(); };
    el.querySelectorAll('.tpl button').forEach(b => b.onclick = () => { load(TEMPLATES[b.dataset.k]); if (dynamic()) { view = 1; const t = el.querySelectorAll('.kviews button'); if (t[1]) t[1].click(); } });
    const runBtn = () => { const b = $('.run', el); if (b) b.textContent = running ? 'Pause' : 'Run'; $('.timebar', el).hidden = !dynamic(); };
    $('.run', el).onclick = () => { running = !running; runBtn(); };
    $('.zero', el).onclick = () => { restart(); running = true; runBtn(); };
    $('.speed', el).onchange = e => { speed = +e.target.value; };
    $('.clr', el).onclick = async () => { if (!parts.length || await STEM.ui.confirm('Remove every part from the board?', 'Clear')) load([]); };
    const log = kit.logger(el, ['Part', 'Value', 'Voltage (V)', 'Current (A)', 'Power (W)'], { name: 'circuit-readings' });
    $('.rec', el).onclick = () => { const ms = parts.filter(p => ['ammeter', 'voltmeter', 'bulb', 'resistor', 'led', 'battery'].includes(p.t)); if (!ms.length) { STEM.ui.toast('Add some parts first'); return; } ms.forEach(p => log.add([PARTS[p.t].name + ' #' + p.id, p.t === 'battery' ? p.v + ' V' : p.t === 'resistor' || p.t === 'bulb' ? p.v + ' Ω' : '', Math.abs(p.V).toFixed(3), Math.abs(p.I).toFixed(4), p.P.toFixed(3)])); };
    const valOf = p => p.t === 'battery' ? p.v + 'V' : p.t === 'gen' ? (p.wave === 'square' ? `PULSE(${-p.v} ${p.v} 0 1n 1n ${0.5 / p.f} ${1 / p.f})` : p.wave === 'tri' ? `PULSE(${-p.v} ${p.v} 0 ${0.5 / p.f} ${0.5 / p.f} 1n ${1 / p.f})` : `SIN(0 ${p.v} ${p.f})`) : p.t === 'cap' ? p.v + 'u' : p.t === 'coil' ? p.v + 'm'
      : p.t === 'pot' ? Math.round(resOf(p)) : p.t === 'resistor' || p.t === 'bulb' ? p.v : p.t === 'led' ? 'LEDRED' : p.t === 'diode' ? 'DSI' : p.t === 'npn' ? 'BC547' : '';
    const netlist = () => { const names = new Map(); let n = 0;
      const nd = pt => { const k = pt[0] + ',' + pt[1]; if (!names.has(k)) names.set(k, 'N' + (++n)); return names.get(k); };
      // wires, closed switches and ammeters join two dots into one node, so walk them first
      const same = new Map(), find = k => { let x = k; while (same.get(x) && same.get(x) !== x) x = same.get(x); return x; };
      const kk = pt => pt[0] + ',' + pt[1];
      parts.forEach(p => { if (p.t === 'wire' || p.t === 'ammeter' || (p.t === 'switch' && p.on)) { const a = find(kk(p.a)), b = find(kk(p.b)); same.set(a, b); same.set(b, b); } });
      const node = pt => { const r = find(kk(pt)); return nd(r.split(',').map(Number)); };
      const gnd = parts.find(isSource); const zero = gnd ? find(kk(gnd.b)) : null;
      const name = pt => (zero && find(kk(pt)) === zero) ? '0' : node(pt);
      const lines = ['* Askolar electronics bench — netlist', '* Nodes are the grid dots; 0 is the negative side of the first source.'];
      parts.filter(p => !['wire', 'ammeter', 'voltmeter'].includes(p.t)).forEach(p => {
        if (p.t === 'npn') lines.push(`Q${ref(p).slice(1)} ${name(p.a)} ${name(p.g)} ${name(p.b)} BC547`);
        else if (p.t === 'switch') lines.push(`* ${ref(p)} switch ${name(p.a)} ${name(p.b)} — ${p.on ? 'closed' : 'open'}`);
        else lines.push(`${ref(p)} ${name(p.a)} ${name(p.b)} ${valOf(p)}`); });
      parts.filter(p => p.t === 'voltmeter').forEach(p => lines.push(`* ${ref(p)} measures the voltage between ${name(p.a)} and ${name(p.b)}`));
      if (parts.some(p => p.t === 'led')) lines.push('.model LEDRED D(IS=1e-20 N=1.9 RS=5)');
      if (parts.some(p => p.t === 'diode')) lines.push('.model DSI D(IS=2.5n N=1.75 RS=0.6)');
      if (parts.some(p => p.t === 'npn')) lines.push('.model BC547 NPN(IS=1.8e-14 BF=120)');
      const gen = parts.find(p => p.t === 'gen');
      lines.push(!dynamic() ? '.op' : gen ? `.tran ${(1 / gen.f / 200).toExponential(2)} ${(4 / gen.f).toExponential(2)}` : '.tran 1m 5', '.end');
      return lines.join('\n'); };
    $('.net', el).onclick = () => { if (!parts.length) { STEM.ui.toast('Add some parts first'); return; } STEM.ui.download('circuit.cir', netlist(), 'text/plain'); };
    $('.bomcsv', el).onclick = () => { if (!parts.length) { STEM.ui.toast('Add some parts first'); return; }
      STEM.ui.download('parts-list.csv', [['Name', 'Part', 'Value', 'Voltage (V)', 'Current (mA)'],
        ...parts.filter(p => p.t !== 'wire').map(p => [ref(p), PARTS[p.t].name, String(valOf(p) || '').replace(/,/g, ' '), Math.abs(p.V || 0).toFixed(3), (Math.abs(p.I || 0) * 1000).toFixed(2)])]
        .map(r => r.join(',')).join('\n'), 'text/csv'); };
    const mis = kit.missions(el, [
      { id: 'bulb', title: 'Light a bulb', hint: 'A complete loop: battery → bulb → back to the battery.', check: () => parts.some(p => p.t === 'bulb' && p.P > 0.2) },
      { id: 'par', title: 'Two bulbs in parallel, equally bright', hint: 'Each bulb gets its own path between the same two points.', check: () => { const b = parts.filter(p => p.t === 'bulb' && p.P > 0.2); return b.length >= 2 && b.some((x, i) => b.some((y, j) => j > i && Math.abs(x.P - y.P) / Math.max(x.P, y.P) < 0.05 && Math.abs(Math.abs(x.V) - Math.abs(y.V)) < 0.05 && Math.abs(x.V) > 0.5 * Math.max(...parts.filter(q => q.t === 'battery').map(q => q.v)))); } },
      { id: 'led', title: 'Light an LED safely (5–25 mA)', hint: 'An LED needs a resistor in series, or it burns out. Current only flows one way through it.', check: () => parts.some(p => p.t === 'led' && !p.burnt && p.I > 0.005 && p.I < 0.025) },
      { id: 'rc', title: 'Charge a capacitor through a resistor and watch it on the scope', hint: 'Battery → switch → resistor → capacitor → back. Put the capacitor on the scope, press Restart and close the switch. After one RC it reaches 63% of the way.', check: () => parts.some(p => p.t === 'cap' && p.probe && Math.abs(p.vc || 0) > 0.5) && parts.some(p => p.t === 'resistor') },
      { id: 'filt', title: 'Make a filter that cuts a fast signal down to less than a third', hint: 'Signal generator → resistor → capacitor → back. Raise the frequency, or the resistance, and compare the peaks: select each part, or put it on the scope.', check: () => { const g = parts.find(p => p.t === 'gen'), c = parts.filter(p => p.t === 'cap'); return !!g && c.some(p => p.pk != null && g.pk > 0.5 && p.pk < g.pk / 3); } },
      { id: 'npn', title: 'Switch a load on with a transistor', hint: 'The transistor lets a small base current control a big collector current. Feed the base through a resistor from a potentiometer or a switch; put the LED or bulb in the collector.', check: () => parts.some(p => p.t === 'npn' && p.state === 'sat' && Math.abs(p.I) > 0.002 && Math.abs(p.Ib || 0) * 5 < Math.abs(p.I)) }
    ], 'circuit-studio');
    load(TEMPLATES.series);
    kit.projects(el, { kind: 'circuit', defaultTitle: 'My circuit',
      getData: () => ({ parts: parts.map(({ t, a, b, g, v, on, frac, f, wave, probe }) => ({ t, a, b, ...(g ? { g } : {}), v, on, ...(frac != null ? { frac } : {}), ...(f ? { f, wave } : {}), ...(probe ? { probe } : {}) })), speed }),
      setData: d => { load(d && d.parts ? d.parts : []); if (d && d.speed) { speed = d.speed; $('.speed', el).value = String(d.speed); } },
      describe: () => { const n = t => parts.filter(p => p.t === t).length, bits = [[n('battery'), 'battery'], [n('gen'), 'signal generator'], [n('resistor') + n('pot'), 'resistors'], [n('cap'), 'capacitors'], [n('coil'), 'coils'], [n('led') + n('diode'), 'diodes'], [n('npn'), 'transistors'], [n('bulb'), 'bulbs']].filter(([k]) => k > 0);
        return bits.map(([k, w]) => `${k} ${w}`).join(', ') + '.'; } });
    const short = p => { const v = p.t === 'pot' ? resOf(p) : p.v, u = PARTS[p.t].unit; return u === 'Ω' && v >= 1e6 ? +(v / 1e6).toFixed(2) + ' MΩ' : u === 'Ω' && v >= 1000 ? +(v / 1000).toFixed(2) + ' kΩ' : +(+v).toFixed(3) + ' ' + u; };
    // R1, C2, Q1 … the names an engineer would write on the schematic
    const ref = p => { const k = PARTS[p.t].ref || 'W'; return k + (parts.filter(q => (PARTS[q.t].ref || 'W') === k).indexOf(p) + 1); };
    // properties of the selected part
    function props() {
      const box = $('.props', el); if (!sel) { box.innerHTML = '<p class="note">Choose a part, then drag on the board from one dot to another to place it. Click a part (Select tool) to change it. Click a switch to open or close it.</p>'; return; }
      const P = PARTS[sel.t];
      box.innerHTML = `<div class="row between"><b>${P.name} ${ref(sel)}</b><span class="row tight"><button type="button" class="btn ghost sm scope">${sel.probe ? 'Off the scope' : 'On the scope'}</button><button type="button" class="btn ghost sm flip">Flip direction</button><button type="button" class="btn ghost sm del">Delete</button></span></div>
        ${P.unit ? `<label><b>${P.label || 'Value'} (${P.unit})</b><input type="number" class="pv" min="${P.min}" max="${P.max}" step="any" value="${sel.v}"></label>` : ''}
        ${P.wiper ? `<label><b>Wiper: ${Math.round((sel.frac == null ? .5 : sel.frac) * 100)}% — ${Math.round(resOf(sel))} Ω</b><input type="range" class="pf" min="1" max="100" value="${Math.round((sel.frac == null ? .5 : sel.frac) * 100)}"></label>` : ''}
        ${sel.t === 'gen' ? `<div class="grid2"><label><b>Frequency (Hz)</b><input type="number" class="pf2" min="0.1" max="100000" step="any" value="${sel.f || 100}"></label>
          <label><b>Shape</b><select class="pw"><option value="sine" ${sel.wave !== 'square' && sel.wave !== 'tri' ? 'selected' : ''}>Sine</option><option value="square" ${sel.wave === 'square' ? 'selected' : ''}>Square</option><option value="tri" ${sel.wave === 'tri' ? 'selected' : ''}>Triangle</option></select></label></div>` : ''}
        ${sel.t === 'switch' ? `<button type="button" class="btn sm tog">${sel.on ? 'Open the switch' : 'Close the switch'}</button>` : ''}
        ${sel.t === 'led' && sel.burnt ? '<button type="button" class="btn sm fix">Replace the burnt LED</button>' : ''}
        ${sel.t === 'npn' ? '<p class="note">Collector at the top, emitter at the bottom, base on the short lead. It needs only a small base current: with β ≈ 120 a base current of 0.1 mA lets about 12 mA through the collector. Feed the base through a resistor.</p>' : ''}
        ${sel.t === 'cap' ? '<p class="note">A capacitor blocks a steady voltage and passes a changing one. With a resistor it charges in RC seconds: 10 kΩ × 100 µF = 1 second.</p>' : ''}
        ${sel.t === 'coil' ? '<p class="note">A coil resists a change of current: it is a plain wire to a steady voltage and a brake to a fast one.</p>' : ''}
        <p class="note live"></p>`;
      const pv = $('.pv', box); if (pv) pv.onchange = () => { sel.v = clamp(+pv.value || P.def, P.min, P.max); pv.value = sel.v; if (DYN(sel)) restart(); };
      const pf = $('.pf', box); if (pf) pf.oninput = () => { sel.frac = clamp(+pf.value / 100, 0.01, 1); $('b', pf.parentNode).textContent = `Wiper: ${pf.value}% — ${Math.round(resOf(sel))} Ω`; };
      const pf2 = $('.pf2', box); if (pf2) pf2.onchange = () => { sel.f = clamp(+pf2.value || 100, 0.1, 100000); pf2.value = sel.f; restart(); };
      const pw = $('.pw', box); if (pw) pw.onchange = () => { sel.wave = pw.value; restart(); };
      $('.scope', box).onclick = () => { sel.probe = !sel.probe; trace = []; props(); };
      $('.flip', box).onclick = () => { [sel.a, sel.b] = [sel.b, sel.a]; sel.on2 = false; restart(); };
      $('.del', box).onclick = () => { parts = parts.filter(p => p !== sel); sel = null; props(); runBtn(); };
      const tg = $('.tog', box); if (tg) tg.onclick = () => { sel.on = !sel.on; props(); };
      const fx = $('.fix', box); if (fx) fx.onclick = () => { sel.burnt = false; sel.on2 = false; props(); };
    }
    // mouse: snap to grid dots
    const snap = e => { const r = cv.getBoundingClientRect(); return [Math.round((e.clientX - r.left) / GRID / (Z || 1)), Math.round((e.clientY - r.top) / GRID / (Z || 1))]; };
    const segDist = (p, a, b) => { const ax = a[0] * GRID, ay = a[1] * GRID, bx = b[0] * GRID, by = b[1] * GRID, dx = bx - ax, dy = by - ay, t = clamp(((p[0] - ax) * dx + (p[1] - ay) * dy) / (dx * dx + dy * dy || 1), 0, 1); return Math.hypot(p[0] - ax - t * dx, p[1] - ay - t * dy); };
    const pick = e => { const r = cv.getBoundingClientRect(), p = [(e.clientX - r.left) / (Z || 1), (e.clientY - r.top) / (Z || 1)]; let best = null, bd = 9 / (Z || 1); parts.forEach(c => { const d = Math.min(segDist(p, c.a, c.b), c.g ? segDist(p, c.g, [(c.a[0] + c.b[0]) / 2, (c.a[1] + c.b[1]) / 2]) : 1e9); if (d < bd) { bd = d; best = c; } }); return best; };
    cv.addEventListener('pointerdown', e => { e.preventDefault(); if (tool === 'select') { const c = pick(e); if (c && c.t === 'switch' && c === sel) c.on = !c.on; sel = c; props(); return; } dragFrom = snap(e); hover = dragFrom; cv.setPointerCapture(e.pointerId); });
    cv.addEventListener('pointermove', e => { hover = snap(e); });
    cv.addEventListener('pointerup', e => { if (!dragFrom) return; const to = snap(e);
      if (to[0] !== dragFrom[0] || to[1] !== dragFrom[1]) { const c = mk(tool, dragFrom, to); parts.push(c); if (DYN(c)) { restart(); if (c.t === 'gen') { speed = 0.01; $('.speed', el).value = '0.01'; } } if (tool !== 'wire') { sel = c; props(); } runBtn(); STEM.markTried('circuit-studio'); }
      else { const c = pick(e); if (c) { sel = c; if (c.t === 'switch') c.on = !c.on; props(); } }
      dragFrom = null; });
    cv.addEventListener('pointerleave', () => { hover = null; });
    el.addEventListener('keydown', e => { if (e.target.closest('input,textarea,select')) return; const k = Object.entries(PARTS).find(([, p]) => p.key === e.key.toUpperCase()); if (k) setTool(k[0]); if ((e.key === 'Delete' || e.key === 'Backspace') && sel) { parts = parts.filter(p => p !== sel); sel = null; props(); runBtn(); } });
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
      else if (p.t === 'led') { lead(0, mid - 10); lead(mid + 10, len); const on = p.on2 && !p.burnt && p.I > 0.001; if (on) { c.fillStyle = `rgba(229,72,58,${clamp(p.I / LED_MAX, .3, 1)})`; c.beginPath(); c.arc(mid, 0, 20, 0, 7); c.fill(); }
        c.fillStyle = p.burnt ? '#555' : on ? '#e5483a' : T.bg; c.beginPath(); c.moveTo(mid - 10, -11); c.lineTo(mid - 10, 11); c.lineTo(mid + 10, 0); c.closePath(); c.fill(); c.stroke(); c.beginPath(); c.moveTo(mid + 10, -11); c.lineTo(mid + 10, 11); c.stroke();
        c.lineWidth = 1.5; c.beginPath(); c.moveTo(mid + 2, -14); c.lineTo(mid + 10, -22); c.moveTo(mid + 8, -12); c.lineTo(mid + 16, -20); c.stroke(); }
      else if (p.t === 'cap') { lead(0, mid - 5); lead(mid + 5, len); c.lineWidth = 3; c.beginPath(); c.moveTo(mid - 5, -13); c.lineTo(mid - 5, 13); c.moveTo(mid + 5, -13); c.lineTo(mid + 5, 13); c.stroke(); }
      else if (p.t === 'coil') { lead(0, mid - 21); lead(mid + 21, len); c.beginPath(); for (let k = 0; k < 4; k++) c.arc(mid - 15 + k * 10, 0, 5, Math.PI, 0); c.stroke(); }
      else if (p.t === 'diode') { lead(0, mid - 9); lead(mid + 9, len); c.fillStyle = T.ink; c.beginPath(); c.moveTo(mid - 9, -10); c.lineTo(mid - 9, 10); c.lineTo(mid + 9, 0); c.closePath(); c.fill(); c.beginPath(); c.moveTo(mid + 9, -10); c.lineTo(mid + 9, 10); c.stroke(); c.fillStyle = T.bg; }
      else if (p.t === 'pot') { lead(0, mid - 20); lead(mid + 20, len); c.beginPath(); c.rect(mid - 20, -8, 40, 16); c.fill(); c.stroke();
        const f = clamp(p.frac == null ? .5 : p.frac, 0, 1); c.beginPath(); c.moveTo(mid - 20 + 40 * f, -20); c.lineTo(mid - 20 + 40 * f, -9); c.stroke(); c.beginPath(); c.moveTo(mid - 20 + 40 * f - 4, -20); c.lineTo(mid - 20 + 40 * f + 4, -20); c.lineTo(mid - 20 + 40 * f, -13); c.closePath(); c.fillStyle = T.ink; c.fill(); c.fillStyle = T.bg; }
      else if (p.t === 'gen') { lead(0, mid - s); lead(mid + s, len); c.beginPath(); c.arc(mid, 0, s, 0, 7); c.fill(); c.stroke();
        c.beginPath(); if ((p.wave || 'sine') === 'square') { c.moveTo(mid - 8, 5); c.lineTo(mid - 8, -5); c.lineTo(mid, -5); c.lineTo(mid, 5); c.lineTo(mid + 8, 5); c.lineTo(mid + 8, -5); }
        else for (let k = -8; k <= 8; k++) c.lineTo(mid + k, -5 * Math.sin(k / 8 * Math.PI)); c.lineWidth = 2; c.stroke(); }
      else if (p.t === 'npn') { lead(0, mid - 13); lead(mid + 13, len);     // collector down to the bar, emitter up from it
        c.lineWidth = 3; c.beginPath(); c.moveTo(mid, -13); c.lineTo(mid, 13); c.stroke(); c.lineWidth = 2.5;
        c.beginPath(); c.arc(mid + 2, 0, 20, 0, 7); c.stroke(); }
      else if (p.t === 'switch') { lead(0, mid - 14); lead(mid + 14, len); c.fillStyle = T.ink; c.beginPath(); c.arc(mid - 14, 0, 3.5, 0, 7); c.arc(mid + 14, 0, 3.5, 0, 7); c.fill(); c.beginPath(); c.moveTo(mid - 14, 0); c.lineTo(mid + 13, p.on ? 0 : -14); c.stroke(); }
      else if (p.t === 'ammeter' || p.t === 'voltmeter') { lead(0, mid - s); lead(mid + s, len); c.beginPath(); c.arc(mid, 0, s, 0, 7); c.fill(); c.stroke(); c.save(); c.translate(mid, 0); c.rotate(-ang); c.fillStyle = T.ink; c.font = 'bold 13px system-ui'; c.textAlign = 'center'; c.fillText(p.t === 'ammeter' ? 'A' : 'V', 0, 5); c.restore(); }
      c.restore();
    };
    // The oscilloscope: the probed parts' voltages against time, as a bench scope would show them.
    const CHC = ['#f2b705', '#45c4f5', '#7CFC9a', '#ff7ad9'];
    const scope = (c, W, H) => {
      c.fillStyle = '#0b1220'; c.fillRect(0, 0, W, H);
      const ch = CH(), pad = 44, gw = W - pad - 14, gh = H - 56;
      c.strokeStyle = 'rgba(255,255,255,.13)'; c.lineWidth = 1;
      for (let k = 0; k <= 10; k++) { const x = pad + gw * k / 10; c.beginPath(); c.moveTo(x, 18); c.lineTo(x, 18 + gh); c.stroke(); }
      for (let k = 0; k <= 8; k++) { const y = 18 + gh * k / 8; c.beginPath(); c.moveTo(pad, y); c.lineTo(pad + gw, y); c.stroke(); }
      c.font = '12px system-ui'; c.textAlign = 'left';
      if (!ch.length || trace.length < 2) { c.fillStyle = '#9fb3c8'; c.textAlign = 'center';
        c.fillText(dynamic() ? 'Select a part and press “On the scope”, or add a voltmeter.' : 'The scope shows a circuit that changes: add a capacitor, a coil, a signal generator or a transistor.', W / 2, H / 2); c.textAlign = 'left'; return; }
      const t0 = trace[0][0], t1 = trace[trace.length - 1][0], span = Math.max(1e-6, t1 - t0);
      let top = 0.1; trace.forEach(r => r.slice(1).forEach(v => { top = Math.max(top, Math.abs(v)); }));
      top *= 1.15;
      const X = t => pad + gw * (t - t0) / span, Y = v => 18 + gh / 2 - v / top * (gh / 2);
      c.strokeStyle = 'rgba(255,255,255,.4)'; c.beginPath(); c.moveTo(pad, Y(0)); c.lineTo(pad + gw, Y(0)); c.stroke();
      c.fillStyle = '#9fb3c8'; c.textAlign = 'right';
      [top, top / 2, 0, -top / 2, -top].forEach(v => c.fillText(v.toFixed(v === 0 ? 0 : 1) + (ch.every(p => p.t === 'ammeter') ? ' mA' : ch.some(p => p.t === 'ammeter') ? '' : ' V'), pad - 6, Y(v) + 4));
      [0, .25, .5, .75, 1].forEach(f => { const t = t0 + span * f; c.textAlign = f === 0 ? 'left' : f === 1 ? 'right' : 'center';
        c.fillText(t < 1 ? (t * 1000).toFixed(t * 1000 < 10 ? 2 : 1) + ' ms' : t.toFixed(2) + ' s', X(t), H - 16); });
      if (trace[0].length === ch.length + 1) ch.forEach((p, i) => { c.strokeStyle = CHC[i % 4]; c.lineWidth = 2; c.beginPath();
        trace.forEach((r, k) => { const v = r[i + 1] || 0; k ? c.lineTo(X(r[0]), Y(v)) : c.moveTo(X(r[0]), Y(v)); }); c.stroke(); });
      c.textAlign = 'left'; c.font = 'bold 12px system-ui';     // one line per channel, down the top-left corner
      ch.forEach((p, i) => { const y = 34 + i * 17, lab = `${ref(p)} ${PARTS[p.t].name.toLowerCase()} · ${chVal(p).toFixed(2)} ${chUnit(p)}${p.pk && p.t !== 'ammeter' ? ` (peak ${p.pk.toFixed(2)})` : ''}`;
        c.fillStyle = 'rgba(11,18,32,.82)'; c.fillRect(pad + 6, y - 11, c.measureText(lab).width + 18, 15);
        c.fillStyle = CHC[i % 4]; c.fillRect(pad + 10, y - 7, 8, 8); c.fillText(lab, pad + 22, y); });
      c.fillStyle = '#9fb3c8'; c.font = '12px system-ui'; c.textAlign = 'right';
      c.fillText(`${running ? '▶ running' : '❚❚ paused'} · ${(span * 1000).toFixed(span < 0.01 ? 2 : 1)} ms on the screen`, W - 14, 13);
      c.textAlign = 'left';
    };
    let fx = [], shortOn = false; // sparks and smoke
    const burst = (x, y, n, smoke) => { for (let k = 0; k < n; k++) { const a = Math.random() * 6.28, v = 40 + Math.random() * 120; fx.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - (smoke ? 30 : 0), life: smoke ? 1.6 : .45, t: 0, smoke: !!smoke && k % 2 === 0 }); } };
    const CH = () => { const probes = parts.filter(p => p.probe); return (probes.length ? probes : parts.filter(p => p.t === 'voltmeter' || p.t === 'gen')).slice(0, 4); };
    const slowest = () => { const g = parts.filter(p => p.t === 'gen').map(p => p.f || 100); return g.length ? Math.min(...g) : 0; };
    const chVal = p => p.t === 'ammeter' ? p.I * 1000 : p.V, chUnit = p => p.t === 'ammeter' ? 'mA' : 'V';
    const sample = () => { const ch = CH(), key = ch.map(p => p.id).join(); if (key !== traceKey) { traceKey = key; trace = []; traceGap = 0; } if (!ch.length) return;
      const f = slowest(), last = trace.length ? trace[trace.length - 1][0] : -1; if (f) traceGap = 1 / (f * 100);
      if (simT - last < traceGap * 0.999) return; trace.push([simT, ...ch.map(chVal)]);
      if (f) { while (trace.length && trace[0][0] < simT - 4 / f) trace.shift(); }
      else if (trace.length > 1500) { trace = trace.filter((r, i) => i % 2 === 0); traceGap = Math.max(traceGap * 2, 2 * (trace[1][0] - trace[0][0]) / 2); } };
    // the biggest voltage in each full cycle, once the first cycle (the start-up) is over
    let cyc = 0;
    const peaks = () => { const f = slowest(); if (!f) return; const k = Math.floor(simT * f);
      if (k !== cyc) { cyc = k; parts.forEach(p => { p.pk = k >= 2 ? p.mx || 0 : null; p.mx = 0; }); } parts.forEach(p => { p.mx = Math.max(p.mx || 0, Math.abs(p.V || 0)); }); };
    return { frame(dt) {
      // ---- solve: steady state for a plain resistive circuit, or step through time for the rest
      if (!dynamic()) { solve(parts, 0, 0); if (simT) { simT = 0; trace = []; } }
      else {
        const fast = Math.max(...parts.filter(p => p.t === 'gen').map(p => p.f || 100), 0);
        const h = clamp(fast ? 1 / (fast * 200) : 2e-4, 2e-7, 2e-3);       // at least 200 steps in a cycle
        if (running) { const want = Math.min(dt, 0.05) * speed, steps = clamp(Math.round(want / h), 1, 600);
          for (let k = 0; k < steps; k++) { simT += h; solve(parts, h, simT); sample(); peaks(); } }
        else if (parts.some(p => p.V == null)) solve(parts, 0, simT);   // paused: everything stays exactly as it was
      }
      // safety: short circuits and burnt LEDs
      let warn = null;
      parts.filter(p => p.t === 'led' && !p.burnt && p.I > LED_MAX).forEach(p => { p.burnt = true; p.on2 = false; if (sel === p) props(); burst((p.a[0] + p.b[0]) / 2 * GRID, (p.a[1] + p.b[1]) / 2 * GRID, 26, true); if (STEM.sound) STEM.sound.play('spark', 300); });
      { const sh = parts.some(p => p.t === 'battery' && Math.abs(p.I) > 5); if (sh && !shortOn) { parts.filter(p => p.t === 'battery').forEach(p => burst((p.a[0] + p.b[0]) / 2 * GRID, (p.a[1] + p.b[1]) / 2 * GRID, 18, true)); if (STEM.sound) STEM.sound.play('spark', 300); } shortOn = sh; if (sh && Math.random() < dt * 6) parts.filter(p => p.t === 'battery').forEach(p => burst((p.a[0] + p.b[0]) / 2 * GRID, (p.a[1] + p.b[1]) / 2 * GRID, 2, true)); }
      if (parts.some(p => p.t === 'battery' && Math.abs(p.I) > 5)) warn = '<b>Short circuit!</b> Current goes straight back to the battery with almost no resistance. A real battery gets hot and can catch fire. Add a bulb or resistor to the loop.';
      else if (parts.some(p => p.t === 'led' && p.burnt)) warn = '<b>LED burnt out!</b> More than 30 mA flowed through it. Put a resistor in series (try 330 Ω with a 9 V battery), then select the LED and press “Replace”.';
      else if (parts.some(p => p.t === 'ammeter' && parts.filter(q => q.t === 'battery').length && Math.abs(p.I) > 5)) warn = '<b>Ammeter in parallel!</b> An ammeter has almost no resistance: connect it in series, in line with the part.';
      kit.warn(el, warn); if (mis.done.size < 6 && sig() !== start) mis.check({});
      const bats = parts.filter(isSource);
      const inow = bats.reduce((s, p) => s + Math.abs(p.I), 0); iPk = Math.max(inow, iPk * 0.994);
      $('.o-i', el).textContent = inow.toFixed(3) + ' A';
      { const l = parts.some(p => p.t === 'gen') ? `Current now (peak ${iPk.toFixed(3)} A)` : 'Total current from batteries', b = $('.o-il', el); if (b.textContent !== l) b.textContent = l; }
      $('.o-p', el).textContent = bats.reduce((s, p) => s + Math.abs(p.P), 0).toFixed(2) + ' W';
      $('.o-t', el).textContent = !dynamic() ? 'steady' : simT < 1 ? (simT * 1000).toFixed(1) + ' ms' : simT.toFixed(2) + ' s';
      if (sel && sel.V != null) { const l = $('.props .live', el); if (l) l.textContent =
        sel.t === 'battery' ? `Gives ${Math.abs(sel.I).toFixed(3)} A, ${Math.abs(sel.P).toFixed(2)} W`
        : sel.t === 'gen' ? `${sel.pk ? `Peak ${sel.pk.toFixed(2)} V · now` : 'Now'} ${sel.emf.toFixed(2)} V, giving ${(Math.abs(sel.I) * 1000).toFixed(1)} mA`
        : sel.t === 'switch' ? (sel.on ? 'Closed: current can flow' : 'Open: no current')
        : sel.t === 'npn' ? `${sel.state === 'off' ? 'Off' : sel.state === 'sat' ? 'Fully on (saturated)' : 'On (active)'} · base ${(Math.abs(sel.Ib || 0) * 1000).toFixed(3)} mA, collector ${(Math.abs(sel.I) * 1000).toFixed(2)} mA, ${Math.abs(sel.V).toFixed(2)} V across it`
        : sel.t === 'cap' ? `${sel.pk ? `Peak ${sel.pk.toFixed(2)} V · now ` : 'Charged to '}${Math.abs(sel.V).toFixed(2)} V · ${(Math.abs(sel.I) * 1000).toFixed(2)} mA flowing in · holding ${(0.5 * sel.v * 1e-6 * sel.V * sel.V * 1000).toFixed(3)} mJ`
        : sel.t === 'coil' ? `${(Math.abs(sel.I) * 1000).toFixed(2)} mA through it · ${Math.abs(sel.V).toFixed(2)} V across it`
        : `Voltage across it ${Math.abs(sel.V).toFixed(2)} V · current ${(Math.abs(sel.I) * 1000).toFixed(1)} mA · power ${sel.P.toFixed(3)} W`; }
      // ---- the oscilloscope
      if (view === 1) { const { c, w: W, h: H } = fit(cv); scope(c, W, H); return; }
      // draw board
      const { c, w: W, h: H } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, W, H);
      if (!dragFrom && (!Z || size !== W + 'x' + H)) { Z = zoom(W, H); size = W + 'x' + H; cv.dataset.zoom = Z.toFixed(4); }
      const w = W / Z, h = H / Z; c.save(); c.scale(Z, Z);
      c.fillStyle = T.mut; c.globalAlpha = .35; for (let x = GRID; x < w; x += GRID) for (let y = GRID; y < h; y += GRID) { c.beginPath(); c.arc(x, y, 1.6, 0, 7); c.fill(); } c.globalAlpha = 1;
      flow += dt;
      parts.forEach(p => { const x1 = p.a[0] * GRID, y1 = p.a[1] * GRID, x2 = p.b[0] * GRID, y2 = p.b[1] * GRID; symbol(c, x1, y1, x2, y2, p);
        if (p.g) { const gx = p.g[0] * GRID, gy = p.g[1] * GRID, mx = (x1 + x2) / 2, my = (y1 + y2) / 2;   // the base lead and its dot
          c.strokeStyle = p === sel ? '#3d6fe6' : T.ink; c.lineWidth = 2.5; c.beginPath(); c.moveTo(gx, gy); c.lineTo(mx, my); c.stroke();
          c.fillStyle = p.state === 'off' ? T.mut : '#3d9a4a'; c.beginPath(); c.arc(gx, gy, 4, 0, 7); c.fill(); }
        if (p.probe) { const mx = (x1 + x2) / 2, my = (y1 + y2) / 2; c.strokeStyle = '#e07a1f'; c.lineWidth = 2; c.setLineDash([3, 3]); c.beginPath(); c.arc(mx, my, 22, 0, 7); c.stroke(); c.setLineDash([]); }
        // moving charges (conventional current, + to −)
        const I = p.t === 'battery' ? -p.I : p.I; if (Math.abs(I) > 1e-4 && p.t !== 'voltmeter') { const len = Math.hypot(x2 - x1, y2 - y1), sp = clamp(Math.abs(I) * 120, 10, 160), n = Math.max(1, Math.floor(len / 16)); c.fillStyle = '#f2b705';
          for (let k = 0; k < n; k++) { let f = ((k / n) + (flow * sp / len) % 1 + 1) % 1; if (I < 0) f = 1 - f; c.beginPath(); c.arc(x1 + (x2 - x1) * f, y1 + (y2 - y1) * f, 2.6, 0, 7); c.fill(); } }
        // meter readings
        if (p.t === 'ammeter' || p.t === 'voltmeter' || p === sel) { const mx = (x1 + x2) / 2, my = (y1 + y2) / 2, txt = p.t === 'voltmeter' ? Math.abs(p.V).toFixed(2) + ' V' : p.t === 'ammeter' ? (Math.abs(p.I) * 1000).toFixed(1) + ' mA' : PARTS[p.t].unit ? short(p) : '';
          if (txt) { c.font = 'bold 12px system-ui'; const tw = c.measureText(txt).width + 10; c.fillStyle = p.t === 'voltmeter' || p.t === 'ammeter' ? '#0f172a' : T.bg; c.fillRect(mx - tw / 2, my + 18, tw, 18); c.fillStyle = p.t === 'voltmeter' || p.t === 'ammeter' ? '#7CFC9a' : T.ink; c.textAlign = 'center'; c.fillText(txt, mx, my + 31); } }
        else if (PARTS[p.t].unit) { const mx = (x1 + x2) / 2, my = (y1 + y2) / 2; c.font = `${11 / Z}px system-ui`; c.fillStyle = T.mut; c.textAlign = y1 === y2 ? 'center' : 'left'; c.fillText(short(p), mx + (y1 === y2 ? 0 : p.t === 'pot' ? 32 : 20), my + (y1 === y2 ? (p.t === 'pot' ? 38 : 28) : 4)); }
      });
      // sparks (yellow) and smoke (grey) from a burnt LED or a short circuit
      fx = fx.filter(q => { q.t += dt; if (q.t > q.life) return false; q.x += q.vx * dt; q.y += q.vy * dt; const k = q.t / q.life;
        if (q.smoke) { q.vx *= .96; q.vy = q.vy * .96 - 20 * dt; c.fillStyle = `rgba(110,110,120,${.35 * (1 - k)})`; c.beginPath(); c.arc(q.x, q.y, 6 + 18 * k, 0, 7); c.fill(); }
        else { q.vy += 300 * dt; c.fillStyle = `rgba(255,${180 + Math.random() * 60 | 0},40,${1 - k})`; c.beginPath(); c.arc(q.x, q.y, 2.2, 0, 7); c.fill(); } return true; });
      // placing preview
      if (dragFrom && hover) { c.strokeStyle = '#3d6fe6'; c.setLineDash([5, 4]); c.lineWidth = 2; c.beginPath(); c.moveTo(dragFrom[0] * GRID, dragFrom[1] * GRID); c.lineTo(hover[0] * GRID, hover[1] * GRID); c.stroke(); c.setLineDash([]); }
      if (hover) { c.strokeStyle = '#3d6fe6'; c.lineWidth = 2; c.beginPath(); c.arc(hover[0] * GRID, hover[1] * GRID, 6, 0, 7); c.stroke(); }
      c.restore();
      c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText(`Tool: ${tool === 'select' ? 'Select / switch' : PARTS[tool].name}. Drag from dot to dot.  ● = current flow (+ to −)${parts.some(p => p.probe) ? '.  ⃝ dashed = on the scope' : ''}`, 10, H - 10);
    } };
  } });
})();
