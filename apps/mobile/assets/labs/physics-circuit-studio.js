/* Physics → Electricity: the electronics bench (like a simple Proteus).
   Place parts on a grid, wire them, and the circuit is solved with nodal analysis (Kirchhoff's laws).
   Resistive circuits are solved straight away; once a capacitor, a coil, a signal generator, a chip or a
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
  voltmeter: { name: 'Voltmeter', key: 'V', unit: '', ref: 'VM' },
  button: { name: 'Push button', key: 'N', unit: '', ref: 'SW' },
  ldr: { name: 'Light sensor', key: 'H', unit: '', ref: 'LDR' },
  therm: { name: 'Temperature sensor', key: 'K', unit: '', ref: 'TH' },
  buzzer: { name: 'Buzzer', key: 'Z', unit: '', ref: 'BZ' },
  motor: { name: 'Motor + fan', key: 'M', unit: '', ref: 'M', dyn: true },
  servo: { name: 'Servo', key: 'O', unit: '', ref: 'SV', dyn: true },
  relay: { name: 'Relay', key: 'Y', unit: '', ref: 'K', dyn: true },
  gate: { name: 'Logic gate', key: 'X', unit: '', ref: 'U', dyn: true },
  timer: { name: '555 timer', key: 'F', unit: '', ref: 'U', dyn: true },
  board: { name: 'Program board', key: 'U', unit: '', ref: 'U', dyn: true }
};
const SHELF = [['Power and wires', ['wire', 'battery', 'gen', 'switch', 'button']], ['Control', ['resistor', 'pot', 'cap', 'coil', 'diode', 'npn']], ['Sense', ['ldr', 'therm', 'ammeter', 'voltmeter']], ['Light, sound and movement', ['led', 'bulb', 'buzzer', 'motor', 'servo', 'relay']], ['Think', ['board', 'timer', 'gate']]];
const LED_R = 15, LED_MAX = 0.03, DI_VF = 0.7, DI_R = 5;
const BETA = 120, VBE = 0.65, RBE = 25, VCE_SAT = 0.2;        // a small-signal NPN, about a BC547
const DYN = p => PARTS[p.t] && PARTS[p.t].dyn || p.t === 'npn';
// ---------- parts that sense, move, sound and think: enough to make a gadget that does a job ----------
// A box part sits on the board by its top-left dot; q lists its pins from there, n their names.
const BOX = {
  gate: { w: 4, h: 4, q: [[0, 1], [0, 3], [4, 2], [2, 0], [2, 4]], n: ['A', 'B', 'OUT', '+', '−'] },
  timer: { w: 4, h: 4, q: [[0, 1], [0, 2], [0, 3], [4, 2], [2, 0], [2, 4]], n: ['DIS', 'THR', 'TRG', 'OUT', '+', '−'] },
  board: { w: 7, h: 4, q: [[1, 0], [2, 0], [3, 0], [4, 0], [5, 0], [6, 0], [1, 4], [2, 4], [4, 4], [5, 4]], n: ['2', '3', '4', '5', '6', '7', '5V', 'GND', 'A0', 'A1'] },
  servo: { w: 3, h: 2, q: [[0, 0], [0, 1], [0, 2]], n: ['S', '+', '−'] },
  relay: { w: 3, h: 2, q: [[0, 0], [0, 2], [3, 0], [3, 2]], n: ['coil', 'coil', 'in', 'out'] }
};
const place = p => { const B = BOX[p.t]; if (B) { p.b = [p.a[0] + B.w, p.a[1] + B.h]; p.qp = B.q.map(o => [p.a[0] + o[0], p.a[1] + o[1]]); } return p; };
const LEDC = { red: ['#e5483a', 2.0], yellow: ['#f2b705', 2.1], green: ['#2fae55', 2.2], blue: ['#3d6fe6', 3.0], white: ['#f4f6ff', 3.0] };
const ledOf = c => LEDC[c.col] || LEDC.red, vfOf = c => c.t === 'led' ? ledOf(c)[1] : DI_VF;
const GATES = { AND: (a, b) => a && b, OR: (a, b) => a || b, NOT: a => !a, NAND: (a, b) => !(a && b), NOR: (a, b) => !(a || b), XOR: (a, b) => a !== b };
const ohmsLDR = l => 1e6 * Math.pow(2e-4, clamp(l, 0, 100) / 100);                         // 1 MΩ in the dark, 200 Ω in bright light
const ohmsNTC = t => 10000 * Math.exp(3950 * (1 / (t + 273.15) - 1 / 298.15));             // a 10 kΩ thermistor, B = 3950
const MOT = { R: 8, ke: 0.03, b: 1.9e-5, J: 3.4e-5 };                                      // a small 6 V motor: about 1,500 turns a minute
const PIN_R = 40, PIN_MAX = 0.04;                                                           // a board pin: 5 V, 40 mA at most
// The board's program: a flat list of steps. Blocks that open (if, repeat) are closed by "end".
const OPS = { on: 'Turn on', off: 'Turn off', pwm: 'Set power', tone: 'Play a note', quiet: 'Stop the note', servo: 'Turn the servo', wait: 'Wait', show: 'Show on the screen', if: 'If', else: 'Otherwise', repeat: 'Repeat', end: 'End', set: 'Set the counter to', add: 'Add to the counter' };
const SRC = { A0: 'sensor A0', A1: 'sensor A1', b2: 'button on 2', b3: 'button on 3', b4: 'button on 4', b5: 'button on 5', b6: 'button on 6', b7: 'button on 7', count: 'the counter' };
const jumps = prog => { const st = [], to = {}; prog.forEach((s, i) => { if (s.o === 'if' || s.o === 'repeat') st.push(i); else if (s.o === 'else' && st.length && prog[st[st.length - 1]].o === 'if') { to[st.pop()] = i; st.push(i); } else if (s.o === 'end' && st.length) { const k = st.pop(); to[k] = i; if (prog[k].o === 'repeat') to[i] = k; } }); st.forEach(k => { to[k] = prog.length; }); return to; };
const fresh = c => { c.st = { pc: 0, until: 0, count: 0, text: '', lvl: [0, 0, 0, 0, 0, 0], out: [0, 0, 0, 0, 0, 0], tone: [0, 0, 0, 0, 0, 0], ang: [null, null, null, null, null, null], left: {}, seen: {}, turns: 0 };
  c.prog = Array.isArray(c.prog) ? c.prog : []; c.to = jumps(c.prog); c.pull = [2, 3, 4, 5, 6, 7].map(n => c.prog.some(s => s.o === 'if' && s.src === 'b' + n)); };
const readPin = (c, src, V) => { const g = V[c.qn[7]] || 0; if (src === 'A0' || src === 'A1') return clamp(Math.round((V[c.qn[src === 'A0' ? 8 : 9]] - g) / 5 * 1023), 0, 1023); if (src === 'count') return c.st.count; return V[c.qn[+src[1] - 2]] - g < 1.5 ? 1 : 0; };
function runBoard(c, V, t) {
  const s = c.st, P = c.prog; if (!P.length || t < s.until) return;
  for (let k = 0; k < 120; k++) {
    if (s.pc >= P.length) { s.pc = 0; s.turns++; return; }                                   // the program starts again, for ever
    const x = P[s.pc], i = (x.p || 2) - 2, n = +x.n || 0;
    if (x.o === 'on' || x.o === 'off') { s.out[i] = 1; s.lvl[i] = x.o === 'on' ? 1 : 0; s.tone[i] = 0; }
    else if (x.o === 'pwm') { s.out[i] = 1; s.lvl[i] = clamp(n, 0, 100) / 100; s.tone[i] = 0; }
    else if (x.o === 'tone') { s.out[i] = 1; s.lvl[i] = .5; s.tone[i] = clamp(n, 31, 5000); }
    else if (x.o === 'quiet') { s.out[i] = 1; s.lvl[i] = 0; s.tone[i] = 0; }
    else if (x.o === 'servo') { s.out[i] = 1; s.lvl[i] = .08; s.ang[i] = clamp(n, 0, 180); }
    else if (x.o === 'show') s.text = String(x.s || '').slice(0, 24) + (x.src && SRC[x.src] ? ' ' + readPin(c, x.src, V) : '');
    else if (x.o === 'set') s.count = n;
    else if (x.o === 'add') s.count += n;
    else if (x.o === 'wait') { s.until = t + clamp(n, 0.001, 3600); s.pc++; return; }
    else if (x.o === 'if') { const v = readPin(c, x.src || 'A0', V), yes = /^b/.test(x.src) ? (x.c === '<' ? !v : !!v) : x.c === '<' ? v < n : v > n; if (x.src !== 'count') s.seen[yes ? 'y' : 'n'] = 1; if (!yes) { s.pc = c.to[s.pc] + 1; continue; } }
    else if (x.o === 'else') { s.pc = (c.to[s.pc] == null ? P.length : c.to[s.pc]) + 1; continue; }
    else if (x.o === 'repeat') { s.left[s.pc] = clamp(Math.round(n), 1, 1000); }
    else if (x.o === 'end' && c.to[s.pc] != null) { const o = c.to[s.pc]; if (--s.left[o] > 0) { s.pc = o + 1; continue; } }
    s.pc++;
  }
}
// The same program as an Arduino sketch, so the gadget can be built for real
const sketch = c => { const P = c.prog || [], used = new Set(P.filter(s => ['on', 'off', 'pwm', 'tone', 'quiet'].includes(s.o)).map(s => s.p || 2)), sv = [...new Set(P.filter(s => s.o === 'servo').map(s => s.p || 2))], btn = [2, 3, 4, 5, 6, 7].filter(n => P.some(s => s.src === 'b' + n));
  const val = s => /^b/.test(s) ? `(digitalRead(${s[1]}) == LOW)` : s === 'count' ? 'counter' : `analogRead(${s || 'A0'})`, str = s => JSON.stringify(String(s || '')).replace(/[^\x20-\x7e]/g, '?'); let d = 1, rep = 0;
  const lines = P.map(s => { if (s.o === 'end' || s.o === 'else') d = Math.max(1, d - 1); const p = s.p || 2, n = +s.n || 0, tab = '  '.repeat(d);
    const t = s.o === 'on' ? `digitalWrite(${p}, HIGH);` : s.o === 'off' ? `digitalWrite(${p}, LOW);` : s.o === 'pwm' ? `analogWrite(${p}, ${Math.round(clamp(n, 0, 100) * 2.55)});` : s.o === 'tone' ? `tone(${p}, ${Math.round(n)});` : s.o === 'quiet' ? `noTone(${p});` : s.o === 'servo' ? `servo${p}.write(${Math.round(n)});`
      : s.o === 'wait' ? `delay(${Math.round(n * 1000)});` : s.o === 'show' ? `Serial.print(${str(s.s)});${s.src ? ` Serial.print(" "); Serial.print(${val(s.src)});` : ''} Serial.println();` : s.o === 'set' ? `counter = ${n};` : s.o === 'add' ? `counter += ${n};`
      : s.o === 'if' ? `if (${/^b/.test(s.src) ? (s.c === '<' ? '!' : '') + val(s.src) : `${val(s.src)} ${s.c === '<' ? '<' : '>'} ${n}`}) {` : s.o === 'else' ? '} else {' : s.o === 'repeat' ? (rep++, `for (int i${rep} = 0; i${rep} < ${Math.round(n)}; i${rep}++) {`) : '}';
    if (['if', 'else', 'repeat'].includes(s.o)) d++; return tab + t; });
  for (; d > 1; d--) lines.push('  '.repeat(d - 1) + '}');
  return ['// Made on the Supademy electronics bench. Works on an Arduino Uno: use the same pin numbers.', ...(sv.length ? ['#include <Servo.h>', ...sv.map(p => `Servo servo${p};`)] : []), 'float counter = 0;', '', 'void setup() {', '  Serial.begin(9600);',
    ...[...used].filter(p => !btn.includes(p)).sort().map(p => `  pinMode(${p}, OUTPUT);`), ...btn.map(p => `  pinMode(${p}, INPUT_PULLUP);   // a button from this pin to GND`), ...sv.map(p => `  servo${p}.attach(${p});`), '}', '', 'void loop() {', ...lines, '}', ''].join('\n'); };
// What a box part puts into the equations, using what it decided on the last step
function stampBox(c, G, src) { const q = c.qn;
  if (c.t === 'gate') { G(q[0], q[4], 1e-7); G(q[1], q[4], 1e-7); G(q[3], q[4], 1e-5); G(q[2], c.pw ? (c.gy ? q[3] : q[4]) : q[4], c.pw ? 1 / PIN_R : 1e-7); }
  else if (c.t === 'timer') { G(q[4], q[5], 1 / 15000); G(q[1], q[5], 1e-8); G(q[2], q[5], 1e-8); G(q[3], c.pw && c.tq ? q[4] : q[5], c.pw ? 1 / 15 : 1e-7); G(q[0], q[5], c.pw && !c.tq ? 1 / 15 : 1e-9); }
  else if (c.t === 'board') { const g = q[7]; G(q[6], g, 5); src(q[6], g, 25); G(q[8], g, 1e-7); G(q[9], g, 1e-7);
    for (let i = 0; i < 6; i++) if (c.st && c.st.out[i]) { G(q[i], g, 1 / PIN_R); src(q[i], g, 5 * c.st.lvl[i] / PIN_R); } else if (c.pull && c.pull[i]) G(q[i], q[6], 1 / 20000); else G(q[i], g, 1e-7); }
  else if (c.t === 'servo') { G(q[1], q[2], 1 / 200); G(q[0], q[2], 1e-7); }
  else if (c.t === 'relay') { G(q[0], q[1], 1 / 100); G(q[2], q[3], c.cl ? 1e3 : 1e-9); }
}
// ...and what it decides next, from the voltages it now sees (called once a step)
function thinkBox(c, V, t) { const v = c.qv = c.qn.map(i => V[i]);
  if (c.t === 'gate') { const s = v[3] - v[4]; c.pw = s > 2; const hi = x => v[x] - v[4] > s / 2; c.gy = c.pw && !!GATES[c.kind || 'AND'](hi(0), hi(1)); }
  else if (c.t === 'timer') { const s = v[4] - v[5]; c.pw = s > 3; if (v[2] - v[5] < s / 3) c.tq = true; else if (v[1] - v[5] > s * 2 / 3) c.tq = false; }
  else if (c.t === 'board') { if (!c.st) fresh(c); runBoard(c, V, t); c.over = c.st.out.some((o, i) => o && Math.abs(5 * c.st.lvl[i] - (v[i] - v[7])) / PIN_R > PIN_MAX) || (5 - (v[6] - v[7])) * 5 > .5; }
  else if (c.t === 'servo') c.pw = v[1] - v[2] > 4 && v[1] - v[2] < 7.5;
  else if (c.t === 'relay') { const s = Math.abs(v[0] - v[1]); c.cl = c.cl ? s > 1.5 : s > 3.5; }
}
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
    ['pot', [6, 2], [6, 5], 100000], ['resistor', [6, 5], [6, 8], 10000], ['wire', [6, 8], [8, 8]]],
  // --- gadgets: each one does a job, and is a place to start a project from ---
  night: [['battery', [2, 2], [2, 10], 9], ['wire', [2, 2], [6, 2]], ['wire', [6, 2], [12, 2]], ['resistor', [12, 2], [12, 4], 470], { t: 'led', a: [12, 4], b: [12, 6], col: 'white' }, { t: 'npn', a: [12, 6], b: [12, 8], g: [9, 7] }, ['wire', [12, 8], [12, 10]],
    ['resistor', [6, 2], [6, 7], 47000], ['wire', [6, 7], [9, 7]], ['ldr', [6, 7], [6, 10]], ['wire', [12, 10], [6, 10]], ['wire', [6, 10], [2, 10]]],
  blink: [['battery', [2, 2], [2, 10], 9], ['wire', [2, 2], [4, 2]], ['wire', [4, 2], [8, 2]], ['wire', [8, 2], [8, 4]], { t: 'timer', a: [6, 4] }, ['resistor', [4, 2], [4, 5], 10000], ['wire', [4, 5], [6, 5]], ['resistor', [4, 5], [4, 7], 47000], ['wire', [4, 7], [6, 7]], ['wire', [6, 6], [6, 7]], ['cap', [4, 7], [4, 10], 10],
    ['wire', [2, 10], [4, 10]], ['wire', [4, 10], [8, 10]], ['wire', [8, 8], [8, 10]], ['resistor', [10, 6], [13, 6], 470], { t: 'led', a: [13, 6], b: [13, 10], col: 'blue' }, ['wire', [13, 10], [8, 10]]],
  traffic: [{ t: 'board', a: [3, 6], prog: [{ o: 'on', p: 2 }, { o: 'show', s: 'Stop' }, { o: 'wait', n: 3 }, { o: 'on', p: 4 }, { o: 'wait', n: 1 }, { o: 'off', p: 2 }, { o: 'off', p: 4 }, { o: 'on', p: 6 }, { o: 'show', s: 'Go' }, { o: 'wait', n: 3 }, { o: 'off', p: 6 }, { o: 'on', p: 4 }, { o: 'show', s: 'Slow down' }, { o: 'wait', n: 1 }, { o: 'off', p: 4 }] },
    ['resistor', [4, 6], [4, 4], 220], { t: 'led', a: [4, 4], b: [4, 2], col: 'red' }, ['resistor', [6, 6], [6, 4], 220], { t: 'led', a: [6, 4], b: [6, 2], col: 'yellow' }, ['resistor', [8, 6], [8, 4], 220], { t: 'led', a: [8, 4], b: [8, 2], col: 'green' },
    ['wire', [4, 2], [6, 2]], ['wire', [6, 2], [8, 2]], ['wire', [8, 2], [11, 2]], ['wire', [11, 2], [11, 11]], ['wire', [11, 11], [5, 11]], ['wire', [5, 11], [5, 10]]],
  alarm: [{ t: 'board', a: [3, 4], prog: [{ o: 'show', s: 'Sensor', src: 'A0' }, { o: 'if', src: 'A0', c: '>', n: 650 }, { o: 'on', p: 2 }, { o: 'tone', p: 7, n: 880 }, { o: 'wait', n: 0.3 }, { o: 'off', p: 2 }, { o: 'quiet', p: 7 }, { o: 'wait', n: 0.3 }, { o: 'end' }, { o: 'wait', n: 0.1 }] },
    ['resistor', [4, 4], [4, 2], 220], { t: 'led', a: [4, 2], b: [7, 2], col: 'red' }, ['wire', [7, 2], [9, 2]], ['buzzer', [9, 4], [9, 2]], ['wire', [9, 2], [12, 2]], ['wire', [12, 2], [12, 10]], ['wire', [12, 10], [10, 10]], ['wire', [10, 10], [5, 10]], ['wire', [5, 10], [5, 8]],
    ['wire', [4, 8], [4, 11]], ['therm', [4, 11], [7, 11]], ['wire', [7, 11], [7, 8]], ['resistor', [7, 11], [10, 11], 10000], ['wire', [10, 11], [10, 10]]],
  gatebar: [{ t: 'board', a: [3, 4], prog: [{ o: 'if', src: 'b2', c: '>' }, { o: 'show', s: 'Open' }, { o: 'servo', p: 6, n: 90 }, { o: 'wait', n: 3 }, { o: 'else' }, { o: 'show', s: 'Press the button' }, { o: 'servo', p: 6, n: 0 }, { o: 'end' }] },
    ['button', [4, 4], [4, 1]], ['wire', [4, 1], [11, 1]], ['wire', [11, 1], [11, 10]], ['wire', [11, 10], [5, 10]], ['wire', [5, 10], [5, 8]], ['wire', [8, 4], [8, 2]], ['wire', [8, 2], [13, 2]], ['wire', [13, 2], [13, 4]], { t: 'servo', a: [13, 4] }, ['wire', [13, 5], [12, 5]], ['wire', [12, 5], [12, 11]], ['wire', [12, 11], [4, 11]], ['wire', [4, 11], [4, 8]], ['wire', [13, 6], [13, 10]], ['wire', [13, 10], [11, 10]]],
  fan: [['battery', [2, 2], [2, 10], 6], ['wire', [2, 2], [6, 2]], ['wire', [6, 2], [12, 2]], ['motor', [12, 2], [12, 6]], { t: 'npn', a: [12, 6], b: [12, 8], g: [9, 7] }, ['wire', [12, 8], [12, 10]], ['therm', [6, 2], [6, 7]], ['wire', [6, 7], [9, 7]], { t: 'pot', a: [6, 7], b: [6, 10], v: 1000, frac: .75 }, ['wire', [12, 10], [6, 10]], ['wire', [6, 10], [2, 10]]]
};
// How much a part lets through, and what it is worth right now
const resOf = c => c.t === 'ldr' ? ohmsLDR(c.lx == null ? 50 : c.lx) : c.t === 'therm' ? ohmsNTC(c.tc == null ? 20 : c.tc) : c.t === 'buzzer' ? 120 : c.t === 'pot' ? Math.max(1, c.v * clamp(c.frac == null ? 0.5 : c.frac, 0.001, 1)) : Math.max(1e-3, c.v);
const genV = (c, t) => { const f = Math.max(0.01, c.f || 100), ph = 2 * Math.PI * f * t, w = c.wave || 'sine';
  return c.v * (w === 'square' ? (Math.sin(ph) >= 0 ? 1 : -1) : w === 'tri' ? 2 / Math.PI * Math.asin(Math.sin(ph)) : Math.sin(ph)); };
const ohmic = c => ['resistor', 'bulb', 'pot', 'ldr', 'therm', 'buzzer'].includes(c.t), closed = c => c.t === 'wire' || c.t === 'ammeter' || (c.t === 'switch' && c.on) || (c.t === 'button' && c.down);
const isSource = c => c.t === 'battery' || c.t === 'gen';
// Solve the circuit: Modified Nodal Analysis with sources as voltage rows, and companion models
// (backward Euler) for capacitors and coils. h = 0 solves the steady state: a capacitor is an open
// gap and a coil is a plain wire. LEDs, diodes and transistors are settled by repeated on/off tries.
function solve(parts, h, t) {
  const key = p => p[0] + ',' + p[1], ids = new Map(); const node = p => { const k = key(p); if (!ids.has(k)) ids.set(k, ids.size); return ids.get(k); };
  const boxes = parts.filter(c => c.qp); boxes.forEach(c => { c.qn = c.qp.map(node); if (c.t === 'board' && !c.st) fresh(c); }); parts = parts.filter(c => !c.qp);
  parts.forEach(c => { c.na = node(c.a); c.nb = node(c.b); if (c.g) c.ng = node(c.g); });
  const N = ids.size; if (!N) return { V: [], ok: true };
  const srcs = parts.filter(isSource); const brd = boxes.find(c => c.t === 'board'), ref = srcs.length ? srcs[0].nb : brd ? brd.qn[7] : 0;
  parts.filter(c => c.t === 'led' || c.t === 'diode').forEach(c => { if (c.on2 == null) c.on2 = false; });
  parts.filter(c => c.t === 'npn').forEach(c => { if (c.state == null) c.state = 'off'; if (c.ib == null) c.ib = 0; });
  let V = new Array(N).fill(0), I = [];
  for (let iter = 0; iter < 30; iter++) {
    const M = N + srcs.length, A = Array.from({ length: M }, () => new Float64Array(M + 1));
    const G = (a, b, g) => { A[a][a] += g; A[b][b] += g; A[a][b] -= g; A[b][a] -= g; };
    const src = (a, b, i) => { A[a][M] += i; A[b][M] -= i; };   // a current source feeding node a from node b
    // A part made of a resistance R with a voltage step Vf behind it (a diode, a saturated transistor)
    // carries (Va - Vb - Vf)/R, so the step shows up on the right-hand side as a current Vf/R: src(a, b, Vf / R).
    for (let i = 0; i < N; i++) A[i][i] += 1e-9; // keep loose parts from breaking the maths
    boxes.forEach(c => stampBox(c, G, src));
    parts.forEach(c => {
      if (closed(c)) G(c.na, c.nb, 1e3);
      else if (ohmic(c)) G(c.na, c.nb, 1 / resOf(c));
      else if (c.t === 'motor') { G(c.na, c.nb, 1 / MOT.R); src(c.na, c.nb, MOT.ke * (c.w || 0) / MOT.R); }    // turning makes a voltage of its own, against the battery
      else if (c.t === 'voltmeter') G(c.na, c.nb, 1e-8);
      else if (c.t === 'cap') { if (!h) G(c.na, c.nb, 1e-11); else { const Gc = (c.v * 1e-6) / h; G(c.na, c.nb, Gc); src(c.na, c.nb, Gc * (c.vc || 0)); } }
      else if (c.t === 'coil') { if (!h) G(c.na, c.nb, 1e3); else { const Gl = h / (c.v * 1e-3); G(c.na, c.nb, Gl); src(c.na, c.nb, -(c.il || 0)); } }
      else if (c.t === 'led' || c.t === 'diode') { const vf = vfOf(c), r = c.t === 'led' ? LED_R : DI_R;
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
    // Gaussian elimination, then back from the last row
    for (let col = 0; col < M; col++) { let piv = col; for (let r = col + 1; r < M; r++) if (Math.abs(A[r][col]) > Math.abs(A[piv][col])) piv = r;
      if (Math.abs(A[piv][col]) < 1e-15) continue; const top = A[piv]; A[piv] = A[col]; A[col] = top;
      for (let r = col + 1; r < M; r++) { const row = A[r]; if (!row[col]) continue; const f = row[col] / top[col]; for (let j = col; j <= M; j++) if (top[j]) row[j] -= f * top[j]; } }
    const x = new Array(M).fill(0); for (let i = M - 1; i >= 0; i--) { const row = A[i]; if (Math.abs(row[i]) < 1e-15) continue; let s = row[M]; for (let j = i + 1; j < M; j++) if (row[j]) s -= row[j] * x[j]; x[i] = s / row[i]; } V = x.slice(0, N); I = x.slice(N);
    let changed = false;
    parts.filter(c => (c.t === 'led' || c.t === 'diode') && !c.burnt).forEach(c => { const vf = vfOf(c), r = c.t === 'led' ? LED_R : DI_R;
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
    c.I = closed(c) ? vd * 1e3
      : ohmic(c) ? vd / resOf(c) : c.t === 'motor' ? (vd - MOT.ke * (c.w || 0)) / MOT.R
      : c.t === 'led' || c.t === 'diode' ? (c.on2 && !c.burnt ? (vd - vfOf(c)) / (c.t === 'led' ? LED_R : DI_R) : 0)
      : c.t === 'cap' ? (h ? (c.v * 1e-6) / h * (vd - (c.vc || 0)) : 0)
      : c.t === 'coil' ? (h ? (c.il || 0) + h / (c.v * 1e-3) * vd : vd * 1e3)
      : c.t === 'npn' ? (c.state === 'off' ? vd * 1e-8 : c.state === 'sat' ? (vd - VCE_SAT) / 8 : BETA * Math.max(0, c.ib))
      : 0;
    c.P = Math.abs(c.V * c.I); });
  parts.filter(c => c.t === 'npn').forEach(c => { c.Vbe = V[c.ng] - V[c.nb]; c.Ib = Math.max(0, c.ib); });
  srcs.forEach((c, k) => { c.I = -(I[k] || 0); c.emf = c.t === 'gen' ? genV(c, t || 0) : c.v; c.P = c.emf * c.I; c.V = c.emf; });
  // keep the state of the energy stores for the next step
  if (h) parts.forEach(c => { if (c.t === 'cap') c.vc = V[c.na] - V[c.nb]; else if (c.t === 'coil') c.il = c.I; else if (c.t === 'motor') { c.w = (c.w || 0) + h * (MOT.ke * c.I - MOT.b * (c.w || 0)) / MOT.J; c.ang = (c.ang || 0) + c.w * h; } else if (c.t === 'buzzer') { const up = Math.abs(c.V) > 1; if (up !== c.up) { c.up = up; c.edges = (c.edges || 0) + 1; } } });
  boxes.forEach(c => { c.V = c.I = c.P = 0; if (h) thinkBox(c, V, t || 0); else c.qv = c.qn.map(i => V[i]); });
  return { V, ok: true };
}
SIMS.push({ id: 'circuit-studio', subject: 'physics', position: 10, title: 'Electronics bench: design and test a circuit', level: 'Grade 9–12',
  blurb: 'Design and test a real circuit: batteries and a signal generator, resistors and a potentiometer, capacitors, coils, diodes, LEDs, transistors, switches and meters. Wire them on the grid, watch every current and voltage, put a probe on the oscilloscope and export the netlist. Save it as a project.',
  mount(el) {
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ views: ['Bench', 'Oscilloscope'], aria: 'Circuit board: drag between dots to place the chosen part', tall: true, panel: `
      <div class="out props"><p class="note">Choose a part, then drag on the board from one dot to another to place it. Choose the Hand to press a button, flip a switch, move a part or change it.</p></div>
      <div class="world" hidden style="display:grid;gap:4px"><b class="flabel">The room around your gadget</b><label><b>Light: <span class="lxv">50</span>%</b><input type="range" class="lx" min="0" max="100" value="50"></label><label><b>Temperature: <span class="tcv">20</span> °C</b><input type="range" class="tc" min="-10" max="80" value="20"></label></div>
      <div><b class="flabel">Start from a gadget or a circuit</b><div class="tpl"><div class="ktool"><button type="button" class="btn ghost" data-k="night">Night light</button><button type="button" class="btn ghost" data-k="fan">Automatic fan</button><button type="button" class="btn ghost" data-k="blink">Flasher (555)</button><button type="button" class="btn ghost" data-k="traffic">Traffic light</button><button type="button" class="btn ghost" data-k="alarm">Heat alarm</button><button type="button" class="btn ghost" data-k="gatebar">Parking barrier</button></div><div class="ktool"><button type="button" class="btn ghost" data-k="series">Series bulbs</button><button type="button" class="btn ghost" data-k="parallel">Parallel bulbs</button><button type="button" class="btn ghost" data-k="led">LED + resistor</button><button type="button" class="btn ghost" data-k="divider">Voltage divider</button></div><div class="ktool"><button type="button" class="btn ghost" data-k="rc">RC charging</button><button type="button" class="btn ghost" data-k="filter">RC low-pass filter</button><button type="button" class="btn ghost" data-k="rectify">Rectifier + smoothing</button><button type="button" class="btn ghost" data-k="amp">Transistor switch</button></div></div></div>
      <div><div class="tools" style="display:grid;gap:8px"><button type="button" class="btn ghost" data-t="select">Hand: use, move, change</button>${SHELF.map(([h, l]) => `<div><b class="flabel">${h}</b><div class="ktool">${l.map(k => `<button type="button" class="btn ghost" data-t="${k}" title="Shortcut: ${PARTS[k].key}">${PARTS[k].name}</button>`).join('')}</div></div>`).join('')}</div></div>
      <div class="stats"><div class="stat"><small class="o-il">Total current from batteries</small><b class="o-i">0 A</b></div><div class="stat"><small>Total power</small><b class="o-p">0 W</b></div><div class="stat"><small>Bench clock</small><b class="o-t">steady</b></div></div>
      <div class="row timebar" style="align-items:end"><b class="flabel">Time</b><div class="ktool tbtn"><button type="button" class="btn ghost run">Pause</button><button type="button" class="btn ghost zero">Restart</button></div>
        <label style="display:grid;gap:3px;font-size:13px"><b>Speed</b><select class="speed"><option value="1">Real time</option><option value="0.1">10× slower</option><option value="0.01">100× slower</option><option value="0.001">1000× slower</option></select></label></div>
      <div class="row"><button type="button" class="btn ghost rec">Record meter readings</button><button type="button" class="btn ghost look">Show symbols</button><button type="button" class="btn ghost net">Netlist (SPICE)</button><button type="button" class="btn ghost bomcsv">Parts list (CSV)</button><button type="button" class="btn ghost clr">Clear board</button></div>` });
    let bench = null, tool = 'wire', parts = [], sel = null, dragFrom = null, hover = null, flow = 0, nid = 1;
    let view = 0, running = true, simT = 0, speed = 0.01, trace = [], traceGap = 0, traceKey = '', iPk = 0;   // the oscilloscope's memory
    const dynamic = () => parts.some(DYN);
    kit.views(el, ['Bench', 'Oscilloscope'], v => { view = v; });
    const cv = $('.fig canvas', el), GRID = 40;
    // Z: the board is drawn smaller when the opened circuit is wider or taller than the drawing (a phone). Set when a circuit opens or the drawing changes size, never while building.
    let Z = 0, size = '', start = '';
    const sig = () => JSON.stringify(parts.map(p => [p.t, p.a, p.b, p.v, p.on, p.frac, p.f, p.wave, p.prog, p.kind]));   // a ready-made circuit earns no mission until the student changes it
    const zoom = (w, h) => { const far = i => Math.max(1, ...parts.flatMap(p => [p.a[i], p.b[i], p.g ? p.g[i] : 0])); const at = (x, y) => Math.min(w / ((far(0) + x) * GRID), (h - 24) / ((far(1) + y) * GRID)), all = at(1.4, .7);   // a small circuit is drawn larger, with room left to build on
      return all < 1 ? Math.max(.4, all) : clamp(at(4, 1.6), 1, 1.5); };
    const setTool = t => { tool = t; el.querySelectorAll('.tools [data-t]').forEach(b => { const on = b.dataset.t === t; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on); if (on && bench) bench.show(b); }); };
    el.querySelectorAll('.tools [data-t]').forEach(b => b.onclick = () => setTool(b.dataset.t));
    let look = 'real'; const world = { light: 50, temp: 20 };
    const setWorld = () => { $('.lx', el).value = world.light; $('.tc', el).value = world.temp; $('.lxv', el).textContent = world.light; $('.tcv', el).textContent = world.temp; };
    $('.lx', el).oninput = e => { world.light = +e.target.value; setWorld(); }; $('.tc', el).oninput = e => { world.temp = +e.target.value; setWorld(); };
    $('.look', el).onclick = e => { look = look === 'real' ? 'symbol' : 'real'; e.target.textContent = look === 'real' ? 'Show symbols' : 'Show real parts'; };
    const out1 = ({ t, a, b, g, v, on, frac, f, wave, probe, col, kind, prog }) => ({ t, a: [...a], b: [...b], ...(g ? { g: [...g] } : {}), v, on, ...(frac != null ? { frac } : {}), ...(f ? { f, wave } : {}), ...(probe ? { probe } : {}), ...(col ? { col } : {}), ...(kind ? { kind } : {}), ...(prog ? { prog: prog.map(s => ({ ...s })) } : {}) });
    setTool('wire');
    const mk = (t, a, b, v, on) => { const o = { id: nid++, t, a, b: b || a, v: v ?? PARTS[t].def ?? 0, on: on ?? true, burnt: false };
      if (PARTS[t].pins === 3) { const mx = Math.round((a[0] + b[0]) / 2), my = Math.round((a[1] + b[1]) / 2);   // the base lead: two squares out, at a right angle
        o.g = Math.abs(b[0] - a[0]) > Math.abs(b[1] - a[1]) ? [mx, my + 2] : [mx > 2 ? mx - 2 : mx + 2, my]; }
      if (PARTS[t].wiper) o.frac = 0.5;
      if (t === 'gen') { o.f = 100; o.wave = 'sine'; }
      if (t === 'led') o.col = 'red'; if (t === 'gate') o.kind = 'AND'; if (t === 'board') o.prog = [];
      return place(o); };
    const restart = () => { simT = 0; trace = []; iPk = 0; traceGap = 0; parts.forEach(p => { p.pk = null; p.mx = 0; p.vc = 0; p.il = 0; p.on2 = false; p.state = 'off'; p.ib = 0; p.w = 0; p.ang = 0; p.turn = 0; p.cl = false; p.gy = false; p.tq = false; p.pw = false; p.hz = 0; p.edges = 0; p.down = false; p.bl = 0; if (p.t === 'board') fresh(p); }); };
    // a saved or shared project may hold anything: keep only what the bench knows
    const own = (o, k) => Object.prototype.hasOwnProperty.call(o, k);
    const tidy = p => { if (p.kind != null && !own(GATES, p.kind)) p.kind = 'AND'; if (p.col != null && !own(LEDC, p.col)) p.col = 'red';
      if (p.t === 'board') p.prog = (Array.isArray(p.prog) ? p.prog : []).filter(s => s && own(OPS, s.o)).slice(0, 80).map(s => ({ o: s.o, ...(s.p != null ? { p: clamp(Math.round(+s.p) || 2, 2, 7) } : {}), ...(s.n != null ? { n: +s.n || 0 } : {}), ...(s.s != null ? { s: String(s.s).slice(0, 24) } : {}), ...(s.src && own(SRC, s.src) ? { src: s.src } : {}), ...(s.c ? { c: s.c === '<' ? '<' : '>' } : {}) }));
      return place(p); };
    const load = list => { parts = (list || []).filter(p => { const q = Array.isArray(p) ? { t: p[0], a: p[1] } : p; return q && Object.prototype.hasOwnProperty.call(PARTS, q.t) && Array.isArray(q.a); }).map(p => Array.isArray(p) ? mk(p[0], p[1], p[2], p[3], p[4]) : { ...mk(p.t, p.a, p.b, p.v, p.on), ...p, id: nid++, burnt: false, on2: false, state: 'off' }).map(tidy);
      sel = null; Z = 0; start = sig(); restart(); running = true; speed = parts.some(p => p.t === 'gen') ? 0.01 : 1; $('.world', el).hidden = !parts.some(p => p.t === 'ldr' || p.t === 'therm'); $('.world', el).style.display = $('.world', el).hidden ? 'none' : 'grid'; $('.speed', el).value = String(speed); props(); runBtn(); };
    el.querySelectorAll('.tpl button').forEach(b => b.onclick = () => { load(TEMPLATES[b.dataset.k]); if (['rc', 'filter', 'rectify', 'amp'].includes(b.dataset.k)) { view = 1; const t = el.querySelectorAll('.kviews button'); if (t[1]) t[1].click(); } });
    const runBtn = () => { const b = $('.run', el); if (b) b.textContent = running ? 'Pause' : 'Run'; $('.timebar', el).hidden = !dynamic(); const w = $('.world', el); w.hidden = !parts.some(p => p.t === 'ldr' || p.t === 'therm'); w.style.display = w.hidden ? 'none' : 'grid'; };
    $('.run', el).onclick = () => { running = !running; runBtn(); };
    $('.zero', el).onclick = () => { restart(); running = true; runBtn(); };
    $('.speed', el).onchange = e => { speed = +e.target.value; };
    $('.clr', el).onclick = async () => { if (!parts.length || await STEM.ui.confirm('Remove every part from the board?', 'Clear')) load([]); };
    const log = kit.logger(el, ['Part', 'Value', 'Voltage (V)', 'Current (A)', 'Power (W)'], { name: 'circuit-readings' });
    $('.rec', el).onclick = () => { const ms = parts.filter(p => ['ammeter', 'voltmeter', 'bulb', 'resistor', 'led', 'battery', 'motor', 'ldr', 'therm', 'buzzer'].includes(p.t)); if (!ms.length) { STEM.ui.toast('Add some parts first'); return; } ms.forEach(p => log.add([PARTS[p.t].name + ' #' + p.id, p.t === 'battery' ? p.v + ' V' : p.t === 'resistor' || p.t === 'bulb' ? p.v + ' Ω' : '', Math.abs(p.V).toFixed(3), Math.abs(p.I).toFixed(4), p.P.toFixed(3)])); };
    const valOf = p => p.t === 'battery' ? p.v + 'V' : p.t === 'gen' ? (p.wave === 'square' ? `PULSE(${-p.v} ${p.v} 0 1n 1n ${0.5 / p.f} ${1 / p.f})` : p.wave === 'tri' ? `PULSE(${-p.v} ${p.v} 0 ${0.5 / p.f} ${0.5 / p.f} 1n ${1 / p.f})` : `SIN(0 ${p.v} ${p.f})`) : p.t === 'cap' ? p.v + 'u' : p.t === 'coil' ? p.v + 'm'
      : p.t === 'pot' ? Math.round(resOf(p)) : p.t === 'resistor' || p.t === 'bulb' ? p.v : p.t === 'led' ? 'LED' + (p.col || 'red').toUpperCase() : ohmic(p) ? Math.round(resOf(p)) : p.t === 'motor' ? 'MOTOR6V' : p.t === 'gate' ? p.kind : p.t === 'timer' ? 'NE555' : p.t === 'board' ? 'ARDUINO UNO' : p.t === 'servo' ? 'SG90' : p.t === 'relay' ? '5V RELAY' : p.t === 'diode' ? 'DSI' : p.t === 'npn' ? 'BC547' : '';
    const netlist = () => { const names = new Map(); let n = 0;
      const nd = pt => { const k = pt[0] + ',' + pt[1]; if (!names.has(k)) names.set(k, 'N' + (++n)); return names.get(k); };
      // wires, closed switches and ammeters join two dots into one node, so walk them first
      const same = new Map(), find = k => { let x = k; while (same.get(x) && same.get(x) !== x) x = same.get(x); return x; };
      const kk = pt => pt[0] + ',' + pt[1];
      parts.forEach(p => { if (closed(p)) { const a = find(kk(p.a)), b = find(kk(p.b)); same.set(a, b); same.set(b, b); } });
      const node = pt => { const r = find(kk(pt)); return nd(r.split(',').map(Number)); };
      const gnd = parts.find(isSource); const zero = gnd ? find(kk(gnd.b)) : null;
      const name = pt => (zero && find(kk(pt)) === zero) ? '0' : node(pt);
      const lines = ['* Supademy electronics bench — netlist', '* Nodes are the grid dots; 0 is the negative side of the first source.'];
      parts.filter(p => !['wire', 'ammeter', 'voltmeter'].includes(p.t)).forEach(p => {
        if (p.qp) lines.push(`* ${ref(p)} ${valOf(p)}: ${p.qp.map((k, i) => `${BOX[p.t].n[i]}=${name(k)}`).join(' ')}`);
        else if (p.t === 'motor') lines.push(`R${ref(p)} ${name(p.a)} ${name(p.b)} ${MOT.R}`);
        else if (ohmic(p) && !['resistor', 'pot', 'bulb'].includes(p.t)) lines.push(`R${ref(p)} ${name(p.a)} ${name(p.b)} ${valOf(p)}`);
        else if (p.t === 'button') lines.push(`* ${ref(p)} push button ${name(p.a)} ${name(p.b)}`);
        else if (p.t === 'npn') lines.push(`Q${ref(p).slice(1)} ${name(p.a)} ${name(p.g)} ${name(p.b)} BC547`);
        else if (p.t === 'switch') lines.push(`* ${ref(p)} switch ${name(p.a)} ${name(p.b)} — ${p.on ? 'closed' : 'open'}`);
        else lines.push(`${ref(p)} ${name(p.a)} ${name(p.b)} ${valOf(p)}`); });
      parts.filter(p => p.t === 'voltmeter').forEach(p => lines.push(`* ${ref(p)} measures the voltage between ${name(p.a)} and ${name(p.b)}`));
      new Set(parts.filter(p => p.t === 'led').map(p => p.col || 'red')).forEach(k => lines.push(`.model LED${k.toUpperCase()} D(IS=${LEDC[k][1] > 2.5 ? '1e-26' : '1e-20'} N=1.9 RS=5)`));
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
    const night = { key: '', dark: false, lit: false };
    const mis = kit.missions(el, [
      { id: 'bulb', title: 'Light a bulb', hint: 'A complete loop: battery → bulb → back to the battery.', check: () => parts.some(p => p.t === 'bulb' && p.P > 0.2) },
      { id: 'par', title: 'Two bulbs in parallel, equally bright', hint: 'Each bulb gets its own path between the same two points.', check: () => { const b = parts.filter(p => p.t === 'bulb' && p.P > 0.2); return b.length >= 2 && b.some((x, i) => b.some((y, j) => j > i && Math.abs(x.P - y.P) / Math.max(x.P, y.P) < 0.05 && Math.abs(Math.abs(x.V) - Math.abs(y.V)) < 0.05 && Math.abs(x.V) > 0.5 * Math.max(...parts.filter(q => q.t === 'battery').map(q => q.v)))); } },
      { id: 'led', title: 'Light an LED safely (5–25 mA)', hint: 'An LED needs a resistor in series, or it burns out. Current only flows one way through it.', check: () => parts.some(p => p.t === 'led' && !p.burnt && p.I > 0.005 && p.I < 0.025) },
      { id: 'rc', title: 'Charge a capacitor through a resistor and watch it on the scope', hint: 'Battery → switch → resistor → capacitor → back. Put the capacitor on the scope, press Restart and close the switch. After one RC it reaches 63% of the way.', check: () => parts.some(p => p.t === 'cap' && p.probe && Math.abs(p.vc || 0) > 0.5) && parts.some(p => p.t === 'resistor') },
      { id: 'filt', title: 'Make a filter that cuts a fast signal down to less than a third', hint: 'Signal generator → resistor → capacitor → back. Raise the frequency, or the resistance, and compare the peaks: select each part, or put it on the scope.', check: () => { const g = parts.find(p => p.t === 'gen'), c = parts.filter(p => p.t === 'cap'); return !!g && c.some(p => p.pk != null && g.pk > 0.5 && p.pk < g.pk / 3); } },
      { id: 'npn', title: 'Switch a load on with a transistor', hint: 'The transistor lets a small base current control a big collector current. Feed the base through a resistor from a potentiometer or a switch; put the LED or bulb in the collector.', check: () => parts.some(p => p.t === 'npn' && p.state === 'sat' && Math.abs(p.I) > 0.002 && Math.abs(p.Ib || 0) * 5 < Math.abs(p.I)) }
      ,{ id: 'night', title: 'Make a light that comes on by itself in the dark', hint: 'A light sensor and a resistor share the voltage; their middle point drives a transistor. Test it: move the room light to dark and to bright.', check: () => night.dark && night.lit },
      { id: 'blink', title: 'Make an LED blink on its own', hint: 'Use a 555 timer with a capacitor, or program the board: turn on, wait, turn off, wait.', check: () => parts.some(p => p.t === 'led' && p.bl >= 6) && !parts.some(p => p.t === 'gen') },
      { id: 'react', title: 'Program the board to react to a sensor or a button', hint: 'Use “If”, and test both answers: once when it is true and once when it is not.', check: () => parts.some(p => p.t === 'board' && p.st && p.st.seen.y && p.st.seen.n && p.st.out.some(Boolean)) }
    ], 'circuit-studio');
    load(TEMPLATES.series);
    kit.projects(el, { kind: 'circuit', defaultTitle: 'My circuit',
      getData: () => ({ parts: parts.map(out1), speed, world: { ...world } }),
      setData: d => { if (d && typeof d.start === 'string' && Object.hasOwn(TEMPLATES, d.start)) d = { parts: TEMPLATES[d.start] }; const w = (d && d.world) || {}; world.light = clamp(+w.light || (w.light === 0 ? 0 : 50), 0, 100); world.temp = clamp(w.temp == null ? 20 : +w.temp || 0, -10, 80); setWorld(); load(d && Array.isArray(d.parts) ? d.parts : []); if (parts.length) setTool('select'); if (d && d.speed) { speed = d.speed; $('.speed', el).value = String(d.speed); } },
      describe: () => { const n = t => parts.filter(p => p.t === t).length, bits = [[n('battery'), 'battery'], [n('gen'), 'signal generator'], [n('resistor') + n('pot'), 'resistors'], [n('cap'), 'capacitors'], [n('coil'), 'coils'], [n('led') + n('diode'), 'diodes'], [n('npn'), 'transistors'], [n('bulb'), 'bulbs'], [n('ldr') + n('therm'), 'sensors'], [n('motor') + n('servo'), 'motors'], [n('buzzer'), 'buzzer'], [n('timer') + n('gate'), 'chips'], [n('board'), 'programmed board']].filter(([k]) => k > 0);
        return !bits.length ? '' : bits.map(([k, w]) => `${k} ${w}`).join(', ') + '.'; } });
    const short = p => { const v = p.t === 'pot' ? resOf(p) : p.v, u = PARTS[p.t].unit; return u === 'Ω' && v >= 1e6 ? +(v / 1e6).toFixed(2) + ' MΩ' : u === 'Ω' && v >= 1000 ? +(v / 1000).toFixed(2) + ' kΩ' : +(+v).toFixed(3) + ' ' + u; };
    // R1, C2, Q1 … the names an engineer would write on the schematic
    const ref = p => { const k = PARTS[p.t].ref || 'W'; return k + (parts.filter(q => (PARTS[q.t].ref || 'W') === k).indexOf(p) + 1); };
    // properties of the selected part
    function props() {
      const box = $('.props', el); if (!sel) { box.innerHTML = '<p class="note">Choose a part, then drag on the board from one dot to another to place it. Choose the Hand to press a button, flip a switch, move a part or change it.</p>'; return; }
      const P = PARTS[sel.t];
      box.innerHTML = `<div class="row between"><b>${P.name} ${ref(sel)}</b><span class="row tight">${BOX[sel.t] ? '' : `<button type="button" class="btn ghost sm scope">${sel.probe ? 'Off the scope' : 'On the scope'}</button><button type="button" class="btn ghost sm flip">Flip direction</button>`}<button type="button" class="btn ghost sm del">Delete</button></span></div>
        ${P.unit ? `<label><b>${P.label || 'Value'} (${P.unit})</b><input type="number" class="pv" min="${P.min}" max="${P.max}" step="any" value="${sel.v}"></label>` : ''}
        ${P.wiper ? `<label><b>Wiper: ${Math.round((sel.frac == null ? .5 : sel.frac) * 100)}% — ${Math.round(resOf(sel))} Ω</b><input type="range" class="pf" min="1" max="100" value="${Math.round((sel.frac == null ? .5 : sel.frac) * 100)}"></label>` : ''}
        ${sel.t === 'gen' ? `<div class="grid2"><label><b>Frequency (Hz)</b><input type="number" class="pf2" min="0.1" max="100000" step="any" value="${sel.f || 100}"></label>
          <label><b>Shape</b><select class="pw"><option value="sine" ${sel.wave !== 'square' && sel.wave !== 'tri' ? 'selected' : ''}>Sine</option><option value="square" ${sel.wave === 'square' ? 'selected' : ''}>Square</option><option value="tri" ${sel.wave === 'tri' ? 'selected' : ''}>Triangle</option></select></label></div>` : ''}
        ${sel.t === 'switch' ? `<button type="button" class="btn sm tog">${sel.on ? 'Open the switch' : 'Close the switch'}</button>` : ''}
        ${sel.t === 'led' && sel.burnt ? '<button type="button" class="btn sm fix">Replace the burnt LED</button>' : ''}
        ${sel.t === 'led' ? `<label><b>Colour</b><select class="pcol">${Object.keys(LEDC).map(k => `<option value="${k}" ${k === (sel.col || 'red') ? 'selected' : ''}>${k[0].toUpperCase() + k.slice(1)} (needs ${LEDC[k][1]} V)</option>`).join('')}</select></label>` : ''}
        ${sel.t === 'gate' ? `<label><b>What it does</b><select class="pkind">${Object.keys(GATES).map(k => `<option ${k === sel.kind ? 'selected' : ''}>${k}</option>`).join('')}</select></label><table><thead><tr><th>A</th><th>B</th><th>OUT</th></tr></thead><tbody>${[[0, 0], [1, 0], [0, 1], [1, 1]].map(([a, b]) => `<tr><td>${a}</td><td>${sel.kind === 'NOT' ? '–' : b}</td><td>${+!!GATES[sel.kind](!!a, !!b)}</td></tr>`).join('')}</tbody></table><p class="note">Give the chip power: + and − to the battery. An input counts as 1 above half the supply. A loose input counts as 0.</p>` : ''}
        ${sel.t === 'timer' ? '<p class="note">OUT turns on when TRG falls below a third of the supply, and off when THR rises above two thirds. DIS drains the capacitor while OUT is off. As a flasher, one flash takes 0.7 × (R₁ + 2 × R₂) × C seconds.</p>' : ''}
        ${sel.t === 'relay' ? '<p class="note">A small current in the coil (about 5 V, 50 mA) closes a separate switch between “in” and “out”. Use it for a bigger load on its own battery.</p>' : ''}
        ${sel.t === 'servo' ? '<p class="note">Red wire to 5V, brown wire to GND, orange wire to a board pin. Then use “Turn the servo” in the program.</p>' : ''}
        ${sel.t === 'button' ? '<p class="note">Choose the Hand and hold the button down on the board.</p>' : ''}
        ${sel.t === 'ldr' || sel.t === 'therm' ? '<p class="note">Change the light and the temperature of the room with the sliders under “The room around your gadget”. With a resistor in series it gives a voltage that changes.</p>' : ''}
        <div class="progbox"></div>
        ${sel.t === 'npn' ? '<p class="note">Collector at the top, emitter at the bottom, base on the short lead. It needs only a small base current: with β ≈ 120 a base current of 0.1 mA lets about 12 mA through the collector. Feed the base through a resistor.</p>' : ''}
        ${sel.t === 'cap' ? '<p class="note">A capacitor blocks a steady voltage and passes a changing one. With a resistor it charges in RC seconds: 10 kΩ × 100 µF = 1 second.</p>' : ''}
        ${sel.t === 'coil' ? '<p class="note">A coil resists a change of current: it is a plain wire to a steady voltage and a brake to a fast one.</p>' : ''}
        <p class="note live"></p>`;
      if (sel.t === 'board') program($('.progbox', box));
      const pc = $('.pcol', box); if (pc) pc.onchange = () => { sel.col = pc.value; }; const pk = $('.pkind', box); if (pk) pk.onchange = () => { sel.kind = pk.value; props(); };
      const pv = $('.pv', box); if (pv) pv.onchange = () => { sel.v = clamp(+pv.value || P.def, P.min, P.max); pv.value = sel.v; if (DYN(sel)) restart(); };
      const pf = $('.pf', box); if (pf) pf.oninput = () => { sel.frac = clamp(+pf.value / 100, 0.01, 1); $('b', pf.parentNode).textContent = `Wiper: ${pf.value}% — ${Math.round(resOf(sel))} Ω`; };
      const pf2 = $('.pf2', box); if (pf2) pf2.onchange = () => { sel.f = clamp(+pf2.value || 100, 0.1, 100000); pf2.value = sel.f; restart(); };
      const pw = $('.pw', box); if (pw) pw.onchange = () => { sel.wave = pw.value; restart(); };
      if ($('.scope', box)) $('.scope', box).onclick = () => { sel.probe = !sel.probe; trace = []; props(); };
      if ($('.flip', box)) $('.flip', box).onclick = () => { [sel.a, sel.b] = [sel.b, sel.a]; sel.on2 = false; restart(); };
      $('.del', box).onclick = () => { parts = parts.filter(p => p !== sel); sel = null; props(); runBtn(); };
      const tg = $('.tog', box); if (tg) tg.onclick = () => { sel.on = !sel.on; props(); };
      const fx = $('.fix', box); if (fx) fx.onclick = () => { sel.burnt = false; sel.on2 = false; props(); };
    }
    // the program of a board, as rows a student can read out loud
    const num = (k, i, v, lo, hi, step = 'any') => `<input type="number" data-k="${k}" data-i="${i}" value="${E(v == null ? 0 : v)}" min="${lo}" max="${hi}" step="${step}" style="width:84px" aria-label="${k === 'n' ? 'Number' : k}">`;
    const pickOf = (k, i, list, v) => `<select data-k="${k}" data-i="${i}" style="width:auto;max-width:100%" aria-label="${k === 'p' ? 'Pin' : k === 'src' ? 'What to read' : 'Compare'}">${list.map(([a, b]) => `<option value="${a}" ${String(a) === String(v) ? 'selected' : ''}>${b}</option>`).join('')}</select>`;
    const pinSel = (s, i, only) => pickOf('p', i, (only || [2, 3, 4, 5, 6, 7]).map(n => [n, 'pin ' + n]), s.p || (only || [2])[0]), srcSel = (s, i, none) => pickOf('src', i, [...(none ? [['', 'nothing more']] : []), ...Object.entries(SRC)], s.src || (none ? '' : 'A0'));
    const stepRow = (s, i) => { const o = s.o, b = /^b/.test(s.src || '');
      return o === 'on' || o === 'off' || o === 'quiet' ? pinSel(s, i) : o === 'pwm' ? `${pinSel(s, i, [3, 5, 6])} to ${num('n', i, s.n, 0, 100)} %` : o === 'tone' ? `${pinSel(s, i)} at ${num('n', i, s.n, 31, 5000)} Hz` : o === 'servo' ? `${pinSel(s, i)} to ${num('n', i, s.n, 0, 180)}°` : o === 'wait' ? `${num('n', i, s.n, 0, 3600)} seconds`
        : o === 'show' ? `<input data-k="s" data-i="${i}" maxlength="24" value="${E(s.s || '')}" style="width:130px" aria-label="Words"> and ${srcSel(s, i, true)}` : o === 'if' ? `${srcSel(s, i)} ${b ? pickOf('c', i, [['>', 'is pressed'], ['<', 'is not pressed']], s.c || '>') : `${pickOf('c', i, [['>', 'is above'], ['<', 'is below']], s.c || '>')} ${num('n', i, s.n, -100000, 100000)}`}`
        : o === 'repeat' ? `${num('n', i, s.n, 1, 1000, 1)} times` : o === 'set' || o === 'add' ? num('n', i, s.n, -100000, 100000) : ''; };
    const NEW = { tone: { n: 440 }, pwm: { p: 3, n: 50 }, servo: { p: 6, n: 90 }, wait: { n: 0.5 }, show: { s: 'Hello' }, if: { src: 'A0', c: '>', n: 500 }, repeat: { n: 3 }, set: { n: 0 }, add: { n: 1 } };
    const program = box => { const B = sel, P = B.prog; let d = 0;
      box.innerHTML = `<b class="flabel">Program: it runs from top to bottom, then starts again</b><ol style="list-style:none;margin:6px 0;padding:0;display:grid;gap:5px">${P.map((s, i) => { if (s.o === 'end' || s.o === 'else') d = Math.max(0, d - 1); const r = `<li style="display:flex;flex-wrap:wrap;gap:6px;align-items:center;margin-left:${Math.min(d, 4) * 16}px;padding:5px 8px;border-left:4px solid ${['if', 'else', 'repeat', 'end'].includes(s.o) ? '#7a4fd6' : s.o === 'wait' ? '#e08a00' : '#2457c5'};background:var(--bg);border-radius:6px;font-size:14px"><b>${OPS[s.o]}</b> ${stepRow(s, i)}<span style="margin-left:auto;display:flex;gap:2px"><button type="button" class="btn ghost sm" data-up="${i}" aria-label="Move step ${i + 1} up">↑</button><button type="button" class="btn ghost sm" data-rm="${i}" aria-label="Remove step ${i + 1}">✕</button></span></li>`; if (['if', 'else', 'repeat'].includes(s.o)) d++; return r; }).join('') || '<li class="note">No steps yet. Add the first one below.</li>'}</ol>
        <div class="row"><select class="padd" style="width:auto" aria-label="Add a step"><option value="">+ Add a step…</option>${Object.entries(OPS).map(([k, n]) => `<option value="${k}">${n}</option>`).join('')}</select><button type="button" class="btn ghost sm pino">Arduino code</button><button type="button" class="btn ghost sm pagain">Start again</button></div>
        <p class="note">A sensor reads from 0 to 1023. Connect a button from its pin to GND. “If” and “Repeat” need an “End”. A pin gives 40 mA at most: drive a motor with a transistor or a relay.</p>`;
      const redo = () => { fresh(B); program(box); };
      box.querySelectorAll('[data-k]').forEach(f => f.onchange = () => { const s = P[+f.dataset.i], k = f.dataset.k; s[k] = k === 'n' ? (isFinite(+f.value) ? +f.value : 0) : k === 'p' ? +f.value : f.value; redo(); });
      box.querySelectorAll('[data-rm]').forEach(b => b.onclick = () => { P.splice(+b.dataset.rm, 1); redo(); });
      box.querySelectorAll('[data-up]').forEach(b => b.onclick = () => { const i = +b.dataset.up; if (i) { [P[i - 1], P[i]] = [P[i], P[i - 1]]; redo(); } });
      $('.padd', box).onchange = e => { if (!e.target.value || P.length >= 80) return; const o = e.target.value; P.push({ o, ...(['on', 'off', 'quiet', 'tone'].includes(o) ? { p: 2 } : {}), ...(NEW[o] || {}) }); if (o === 'if' || o === 'repeat') P.push({ o: 'end' }); redo(); };
      $('.pino', box).onclick = () => STEM.ui.download('gadget.ino', sketch(B), 'text/plain'); $('.pagain', box).onclick = () => { fresh(B); restart(); }; };
    // mouse: snap to grid dots
    const snap = e => { const r = cv.getBoundingClientRect(); return [Math.round((e.clientX - r.left) / GRID / (Z || 1)), Math.round((e.clientY - r.top) / GRID / (Z || 1))]; };
    const segDist = (p, a, b) => { const ax = a[0] * GRID, ay = a[1] * GRID, bx = b[0] * GRID, by = b[1] * GRID, dx = bx - ax, dy = by - ay, t = clamp(((p[0] - ax) * dx + (p[1] - ay) * dy) / (dx * dx + dy * dy || 1), 0, 1); return Math.hypot(p[0] - ax - t * dx, p[1] - ay - t * dy); };
    const pick = e => { const r = cv.getBoundingClientRect(), p = [(e.clientX - r.left) / (Z || 1), (e.clientY - r.top) / (Z || 1)]; let best = null, bd = (look === 'real' ? 13 : 9) / (Z || 1); parts.forEach(c => { if (c.qp) { if (!best && p[0] > c.a[0] * GRID - 6 && p[0] < c.b[0] * GRID + 6 && p[1] > c.a[1] * GRID + 6 && p[1] < c.b[1] * GRID - 6) best = c; return; } const d = Math.min(segDist(p, c.a, c.b), c.g ? segDist(p, c.g, [(c.a[0] + c.b[0]) / 2, (c.a[1] + c.b[1]) / 2]) : 1e9); if (d < bd) { bd = d; best = c; } }); return best; };
    cv.addEventListener('pointerdown', e => { e.preventDefault(); if (tool === 'select') { const c = pick(e); cv.setPointerCapture(e.pointerId); held = c ? { c, at: snap(e), moved: false } : null; if (c && c.t === 'button') { c.down = true; if (STEM.sound) STEM.sound.play('click'); } if (c !== sel) { sel = c; props(); } return; } dragFrom = snap(e); hover = dragFrom; cv.setPointerCapture(e.pointerId); });
    let held = null; const slide = (p, dx, dy) => { p.a = [p.a[0] + dx, p.a[1] + dy]; p.b = [p.b[0] + dx, p.b[1] + dy]; if (p.g) p.g = [p.g[0] + dx, p.g[1] + dy]; place(p); };
    cv.addEventListener('pointermove', e => { hover = snap(e); if (!held) return; const dx = hover[0] - held.at[0], dy = hover[1] - held.at[1], c = held.c; if (!dx && !dy) return;
      if ([c.a, c.b, ...(c.g ? [c.g] : [])].some(k => k[0] + dx < 1 || k[1] + dy < 1)) return; if (!held.moved) { held.moved = true; c.down = false; } slide(c, dx, dy); held.at = hover; });
    const letGo = () => { if (held) { if (held.c.t === 'button') held.c.down = false; if (!held.moved && held.c.t === 'switch') { held.c.on = !held.c.on; if (STEM.sound) STEM.sound.play('click'); props(); } } held = null; };
    cv.addEventListener('pointercancel', () => { letGo(); dragFrom = null; });
    cv.addEventListener('pointerup', e => { letGo(); if (!dragFrom) return; let to = snap(e); if (BOX[tool]) { dragFrom = [Math.max(1, to[0]), Math.max(1, to[1])]; to = [dragFrom[0] + BOX[tool].w, dragFrom[1] + BOX[tool].h]; }
      if (to[0] !== dragFrom[0] || to[1] !== dragFrom[1]) { const c = mk(tool, dragFrom, to); parts.push(c); if (DYN(c)) { restart(); if (c.t === 'gen') { speed = 0.01; $('.speed', el).value = '0.01'; } } if (tool !== 'wire') { sel = c; props(); } runBtn(); STEM.markTried('circuit-studio'); }
      else { const c = pick(e); if (c) { sel = c; if (c.t === 'switch') c.on = !c.on; props(); } }
      dragFrom = null; });
    cv.addEventListener('pointerleave', () => { hover = null; });
    el.addEventListener('keydown', e => { if (e.target.closest('input,textarea,select')) return; if (e.ctrlKey || e.metaKey || e.altKey) return; const k = Object.entries(PARTS).find(([, p]) => p.key === e.key.toUpperCase()); if (k) setTool(k[0]); if ((e.key === 'Delete' || e.key === 'Backspace') && sel) { parts = parts.filter(p => p !== sel); sel = null; props(); runBtn(); } });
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
      else if (p.t === 'button') { lead(0, mid - 14); lead(mid + 14, len); c.beginPath(); c.moveTo(mid - 14, p.down ? 0 : -9); c.lineTo(mid + 14, p.down ? 0 : -9); c.moveTo(mid, p.down ? 0 : -9); c.lineTo(mid, -18); c.stroke(); }
      else if (p.t === 'ldr' || p.t === 'therm') { lead(0, mid - 20); lead(mid + 20, len); c.beginPath(); c.rect(mid - 20, -8, 40, 16); c.fill(); c.stroke(); c.lineWidth = 1.6; c.beginPath(); if (p.t === 'ldr') { c.moveTo(mid - 14, -24); c.lineTo(mid - 6, -12); c.moveTo(mid, -24); c.lineTo(mid + 8, -12); } else { c.moveTo(mid - 16, 14); c.lineTo(mid + 16, -14); } c.stroke(); }
      else if (p.t === 'motor' || p.t === 'buzzer') { lead(0, mid - s); lead(mid + s, len); c.beginPath(); c.arc(mid, 0, s, 0, 7); c.fill(); c.stroke(); c.save(); c.translate(mid, 0); c.rotate(-ang); c.fillStyle = T.ink; c.font = 'bold 12px system-ui'; c.textAlign = 'center'; c.fillText(p.t === 'motor' ? 'M' : 'BZ', 0, 4); c.restore(); }
      else if (p.t === 'ammeter' || p.t === 'voltmeter') { lead(0, mid - s); lead(mid + s, len); c.beginPath(); c.arc(mid, 0, s, 0, 7); c.fill(); c.stroke(); c.save(); c.translate(mid, 0); c.rotate(-ang); c.fillStyle = T.ink; c.font = 'bold 13px system-ui'; c.textAlign = 'center'; c.fillText(p.t === 'ammeter' ? 'A' : 'V', 0, 5); c.restore(); }
      c.restore();
    };
    // ---------- the parts as they look in your hand ----------
    const BANDS = ['#1c1c1c', '#7a4322', '#d23327', '#ee7d1a', '#f4d21f', '#2f9a46', '#2b57c9', '#8a43b8', '#8b8f98', '#fafafa'], WIRES = ['#d9372b', '#2457c5', '#2c9a59', '#e08a00', '#7a4fd6', '#3b4252'];
    const real = (c, x1, y1, x2, y2, p) => {
      const len = Math.hypot(x2 - x1, y2 - y1), ang = Math.atan2(y2 - y1, x2 - x1), m = len / 2, hot = p === sel;
      c.save(); c.translate(x1, y1); c.rotate(ang); c.lineCap = 'round'; c.lineJoin = 'round';
      const rr = (x, y, w, h, r, fill, line) => { c.beginPath(); c.roundRect(x, y, w, h, r); if (fill) { c.fillStyle = fill; c.fill(); } if (line) { c.strokeStyle = line; c.lineWidth = 1.2; c.stroke(); } };
      const disc = (x, y, r, fill, line) => { c.beginPath(); c.arc(x, y, r, 0, 7); if (fill) { c.fillStyle = fill; c.fill(); } if (line) { c.strokeStyle = line; c.lineWidth = 1.2; c.stroke(); } };
      const legs = (a, b) => { [[0, a], [b, len]].forEach(([u, v]) => { if (v - u < 1) return; c.strokeStyle = '#8f99a8'; c.lineWidth = 3; c.beginPath(); c.moveTo(u, 0); c.lineTo(v, 0); c.stroke(); }); };
      const say = (t, x, y, col, size = 11, w = 700) => { c.save(); c.translate(x, y); c.rotate(-ang); c.fillStyle = col; c.font = `${w} ${size}px system-ui`; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillText(t, 0, 0); c.restore(); };
      const shine = (y0, y1, a, b, d) => { const g = c.createLinearGradient(0, y0, 0, y1); g.addColorStop(0, a); g.addColorStop(.35, b); g.addColorStop(1, d); return g; };
      if (hot && p.t !== 'wire') { c.strokeStyle = 'rgba(61,111,230,.35)'; c.lineWidth = 46; c.beginPath(); c.moveTo(Math.max(0, m - 22), 0); c.lineTo(Math.min(len, m + 22), 0); c.stroke(); }
      if (p.t === 'wire') { const col = WIRES[(p.a[0] * 7 + p.a[1] * 3 + p.b[0] * 5 + p.b[1]) % WIRES.length]; c.strokeStyle = hot ? '#8fb0ff' : 'rgba(0,0,0,.25)'; c.lineWidth = hot ? 11 : 7.5; c.beginPath(); c.moveTo(0, 0); c.lineTo(len, 0); c.stroke(); c.strokeStyle = col; c.lineWidth = 5.5; c.stroke(); c.strokeStyle = 'rgba(255,255,255,.35)'; c.lineWidth = 1.3; c.beginPath(); c.moveTo(3, -1.4); c.lineTo(len - 3, -1.4); c.stroke(); }
      else if (p.t === 'resistor') { legs(m - 19, m + 19); rr(m - 19, -8, 38, 16, 7, shine(-8, 8, '#f0dcb4', '#e3c793', '#b8955a')); let d = Math.max(1, p.v), k = Math.floor(Math.log10(d)) - 1, n = Math.round(d / 10 ** k); if (n > 99) { n = 10; k++; }
        [[-12, BANDS[Math.floor(n / 10)]], [-5, BANDS[n % 10]], [2, k < 0 ? '#c9a227' : BANDS[k]], [11, '#c9a227']].forEach(([x, col]) => { c.fillStyle = col; c.fillRect(m + x, -8, 4, 16); }); }
      else if (p.t === 'battery') { legs(m - 29, m + 29); rr(m - 27, -14, 54, 28, 4, shine(-14, 14, '#4b5262', '#2a2f3b', '#12151c')); rr(m - 27, -14, 17, 28, 4, shine(-14, 14, '#f0b05a', '#d98a2b', '#9a5a12')); rr(m - 31, -5, 4, 10, 1, '#c9ced8'); say('+', m - 18, 0, '#1b1b1b', 14); say(+(+p.v).toFixed(2) + ' V', m + 8, 0, '#fff', 11); }
      else if (p.t === 'bulb') { legs(m - 15, m + 15); const g = clamp(p.P / 1.8, 0, 1); if (g > .02) { const q = c.createRadialGradient(m, 0, 3, m, 0, 48); q.addColorStop(0, `rgba(255,221,95,${.95 * g})`); q.addColorStop(1, 'rgba(255,214,80,0)'); c.fillStyle = q; c.beginPath(); c.arc(m, 0, 48, 0, 7); c.fill(); }
        rr(m - 17, -6, 34, 12, 3, '#b98d3a', '#7d5c1d'); disc(m, 0, 14, g > .02 ? `rgba(255,${240 - 40 * g | 0},${190 - 110 * g | 0},.95)` : 'rgba(222,233,244,.92)', '#8794a6'); c.strokeStyle = g > .02 ? '#d96a00' : '#6b7280'; c.lineWidth = 1.8; c.beginPath(); c.moveTo(m - 7, 5); for (let i = 0; i <= 6; i++) c.lineTo(m - 5 + i * 1.7, i % 2 ? -5 : 1); c.lineTo(m + 7, 5); c.stroke(); disc(m - 5, -6, 2.4, 'rgba(255,255,255,.85)'); }
      else if (p.t === 'led') { legs(m - 10, m + 10); const [col] = ledOf(p), on = p.on2 && !p.burnt && p.I > 0.0004, k = clamp(Math.sqrt(p.I / .015), .25, 1); if (on) { const q = c.createRadialGradient(m, 0, 2, m, 0, 44), lit = p.col === 'white' ? '#ffd23c' : col; q.addColorStop(0, lit); q.addColorStop(1, lit + '00'); c.globalAlpha = k * .85; c.fillStyle = q; c.beginPath(); c.arc(m, 0, 44, 0, 7); c.fill(); c.globalAlpha = 1; }
        disc(m, 0, 13, '#fff'); c.globalAlpha = p.burnt ? 1 : on ? .55 + .45 * k : .42; disc(m, 0, 13, p.burnt ? '#3f4147' : col); c.globalAlpha = 1; disc(m, 0, 13, null, 'rgba(20,26,44,.55)'); c.strokeStyle = 'rgba(20,26,44,.75)'; c.lineWidth = 2.4; c.beginPath(); c.moveTo(m + 11.5, -6); c.lineTo(m + 11.5, 6); c.stroke(); disc(m - 4, -5, 3, 'rgba(255,255,255,.8)'); if (p.burnt) say('✕', m, 0, '#fff', 13); }
      else if (p.t === 'diode') { legs(m - 14, m + 14); rr(m - 14, -7, 28, 14, 3, shine(-7, 7, '#5a5f6b', '#2b2e36', '#111')); c.fillStyle = '#d8dce3'; c.fillRect(m + 6, -7, 4, 14); }
      else if (p.t === 'cap') { if (p.v >= 1) { legs(m - 13, m + 13); rr(m - 13, -15, 26, 30, 5, shine(-15, 15, '#5f7fd6', '#2f4da8', '#18295f')); c.fillStyle = '#cfd8f0'; c.fillRect(m + 5, -15, 6, 30); say('−', m + 8, 0, '#18295f', 11); } else { legs(m - 9, m + 9); disc(m, 0, 13, '#e39a3b', '#9c5f14'); } }
      else if (p.t === 'coil') { legs(m - 20, m + 20); rr(m - 20, -7, 40, 14, 4, '#5b6270'); c.strokeStyle = '#c9702b'; c.lineWidth = 4; for (let i = 0; i < 7; i++) { c.beginPath(); c.moveTo(m - 15 + i * 5, -9); c.lineTo(m - 15 + i * 5, 9); c.stroke(); } }
      else if (p.t === 'pot') { legs(m - 16, m + 16); disc(m, 0, 18, '#2f56b0', '#1b3470'); disc(m, 0, 12, '#e8ebf2', '#8b93a4'); const a = -2.3 + 4.6 * (p.frac == null ? .5 : p.frac); c.strokeStyle = '#1b2233'; c.lineWidth = 3; c.beginPath(); c.moveTo(m, 0); c.lineTo(m + Math.sin(a) * 10, -Math.cos(a) * 10); c.stroke(); }
      else if (p.t === 'gen') { legs(m - 24, m + 24); rr(m - 24, -17, 48, 34, 4, shine(-17, 17, '#f0f2f6', '#d3d8e2', '#aab1c0'), '#7f8899'); rr(m - 17, -12, 34, 24, 2, '#0b1220'); c.strokeStyle = '#7CFC9a'; c.lineWidth = 1.8; c.beginPath(); for (let i = -14; i <= 14; i++) { const s = Math.sin(i / 14 * Math.PI * 2), y = p.wave === 'square' ? (s >= 0 ? -7 : 7) : p.wave === 'tri' ? -4.5 * Math.asin(s) : -7 * s; c.lineTo(m + i, y); } c.stroke(); }
      else if (p.t === 'npn') { legs(m - 13, m + 13); c.fillStyle = '#22252d'; c.beginPath(); c.arc(m, 0, 16, -Math.PI / 2, Math.PI / 2); c.lineTo(m - 6, 16); c.lineTo(m - 6, -16); c.closePath(); c.fill(); c.strokeStyle = p.state === 'off' || !p.state ? '#555b68' : '#4fd06c'; c.lineWidth = 2; c.stroke(); say('NPN', m + 4, 0, '#e8ebf2', 9); }
      else if (p.t === 'switch') { legs(m - 17, m + 17); rr(m - 17, -10, 34, 20, 4, '#30343e'); rr(m - 13, -6, 26, 12, 3, p.on ? '#2c9a59' : '#7b8291'); rr(p.on ? m + 1 : m - 13, -7, 12, 14, 3, '#f4f6fa', '#9aa3b2'); }
      else if (p.t === 'button') { legs(m - 16, m + 16); rr(m - 16, -16, 32, 32, 4, '#c5cbd6', '#7f8899'); disc(m, 0, 10.5, p.down ? '#8f1f16' : '#dc3c2e', '#6d1710'); if (!p.down) disc(m - 3, -3, 3, 'rgba(255,255,255,.5)'); }
      else if (p.t === 'ldr') { legs(m - 13, m + 13); disc(m, 0, 15, '#e9d3a8', '#8c6b34'); c.strokeStyle = '#b5532a'; c.lineWidth = 2; c.beginPath(); for (let i = 0; i < 6; i++) { c.lineTo(m - 8, -7.5 + i * 3); c.lineTo(m + 8, -7.5 + i * 3); } c.stroke(); }
      else if (p.t === 'therm') { legs(m - 10, m + 10); disc(m, 0, 12, '#1f3f36', '#0d1f1a'); say(Math.round(p.tc == null ? 20 : p.tc) + '°', m, 0, '#d6fff1', 10); }
      else if (p.t === 'buzzer') { legs(m - 16, m + 16); disc(m, 0, 17, '#23262e', '#000'); disc(m, 0, 4, '#000'); say('+', m - 11, 0, '#fff', 10); if (p.hz) { c.strokeStyle = '#e08a00'; c.lineWidth = 2.2; for (let i = 0; i < 3; i++) { const r = 21 + ((flow * 26 + i * 8) % 24); c.globalAlpha = clamp(1 - (r - 21) / 24, 0, 1); c.beginPath(); c.arc(m, 0, r, 0, 7); c.stroke(); } c.globalAlpha = 1; } }
      else if (p.t === 'motor') { legs(m - 17, m + 17); disc(m, 0, 17, shine(-17, 17, '#f2f4f8', '#bcc4d1', '#8590a2'), '#5f6a7d'); const a = p.ang || 0, w = Math.abs(p.w || 0); c.save(); c.translate(m, 0); if (w > 40) { disc(0, 0, 30, 'rgba(61,111,230,.16)'); } c.rotate(a); c.fillStyle = w > 40 ? 'rgba(61,111,230,.45)' : '#3d6fe6'; for (let i = 0; i < 3; i++) { c.rotate(Math.PI * 2 / 3); c.beginPath(); c.ellipse(16, 0, 14, 5, .25, 0, 7); c.fill(); } disc(0, 0, 4.5, '#1b2233'); c.restore(); }
      else if (p.t === 'ammeter' || p.t === 'voltmeter') { legs(m - 20, m + 20); c.save(); c.translate(m, 0); c.rotate(-ang); rr(-20, -17, 40, 34, 5, p.t === 'ammeter' ? '#d9372b' : '#e6b312', '#4b3a06'); rr(-15, -12, 30, 14, 2, '#c7d6b8'); c.fillStyle = '#17210f'; c.font = '700 11px system-ui'; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillText(p.t === 'ammeter' ? 'A' : 'V', 0, -5); disc(0, 9, 4.5, '#1b2233'); c.restore(); }
      c.restore();
    };
    const boxPart = (c, p) => { const X = p.a[0] * GRID, Y = p.a[1] * GRID, B = BOX[p.t], w = B.w * GRID, h = B.h * GRID, q = p.qp.map(k => [k[0] * GRID, k[1] * GRID]);
      const rr = (x, y, ww, hh, r, fill, line) => { c.beginPath(); c.roundRect(x, y, ww, hh, r); c.fillStyle = fill; c.fill(); if (line) { c.strokeStyle = line; c.lineWidth = 1.5; c.stroke(); } }, say = (t, x, y, col, size = 11, w0 = 700, al = 'center') => { c.fillStyle = col; c.font = `${w0} ${size}px system-ui`; c.textAlign = al; c.textBaseline = 'middle'; c.fillText(t, x, y); };
      const leg = (a, b, hi) => { c.strokeStyle = hi ? '#4fd06c' : '#8f99a8'; c.lineWidth = 4; c.lineCap = 'round'; c.beginPath(); c.moveTo(...a); c.lineTo(...b); c.stroke(); };
      c.save(); if (p === sel) { c.strokeStyle = 'rgba(61,111,230,.55)'; c.lineWidth = 5; c.beginPath(); c.roundRect(X - 6, Y - 6, w + 12, h + 12, 12); c.stroke(); }
      if (p.t === 'gate' || p.t === 'timer') { const v = p.qv || [], lo = p.t === 'gate' ? 4 : 5, up = p.t === 'gate' ? 3 : 4, mid = (v[up] + v[lo]) / 2, cx = X + 2 * GRID, cy = Y + 2 * GRID;
        q.forEach((k, i) => leg(k, i === up || i === lo ? [k[0], k[1] + (i === up ? 28 : -28)] : [k[0] + (k[0] < cx ? 32 : -32), k[1]], p.pw && v[i] > mid)); rr(cx - 52, cy - 56, 104, 112, 6, '#262a33', '#0d0f14'); c.fillStyle = '#0d0f14'; c.beginPath(); c.arc(cx, cy - 56, 8, 0, Math.PI); c.fill();
        say(p.t === 'timer' ? '555' : p.kind || 'AND', cx, cy - 6, '#f0f3f8', 17); say(p.pw ? (p.t === 'timer' ? p.tq : p.gy) ? 'ON' : 'OFF' : 'no power', cx, cy + 14, p.pw ? ((p.t === 'timer' ? p.tq : p.gy) ? '#6fe88a' : '#9aa3b2') : '#ffb36b', 11);
        q.forEach((k, i) => { if (p.t === 'gate' && p.kind === 'NOT' && i === 1) return; say(B.n[i], i === up || i === lo ? k[0] + 12 : k[0] < cx ? k[0] + 48 : k[0] - 48, i === up ? cy - 44 : i === lo ? cy + 45 : k[1], '#cbd3e0', 10); }); }
      else if (p.t === 'board') { rr(X + 2, Y + 8, w - 4, h - 16, 9, '#0f7f86', '#07484c'); rr(X - 8, Y + 52, 34, 34, 3, '#c3cad5', '#7f8899'); say('USB', X + 9, Y + 69, '#3b4252', 9); rr(X + 42, Y + 44, w - 92, 40, 4, '#0a1626', '#053034'); const s = p.st || {}; say((s.text || (p.prog && p.prog.length ? 'running' : 'no program')).slice(0, 24), X + 42 + (w - 92) / 2, Y + 64, '#8ff0ff', 13, 600);
        rr(X + 82, Y + 94, 110, 22, 3, '#1b1f27'); say('PROGRAM BOARD', X + 137, Y + 105, '#aeb8c8', 9); const on = Math.floor(simT * 2) % 2 === 0 && running; c.fillStyle = on ? '#7CFC9a' : '#1f5a38'; c.beginPath(); c.arc(X + w - 26, Y + 104, 5, 0, 7); c.fill();
        q.forEach((k, i) => { const top = i < 6; rr(k[0] - 9, k[1] - (top ? 6 : 14), 18, 20, 2, '#1a1d24'); say(B.n[i], k[0], k[1] + (top ? 26 : -26), '#fff', 11); const lv = top && s.out && s.out[i] ? s.lvl[i] : 0; if (lv) { c.fillStyle = `rgba(255,214,80,${.35 + .65 * lv})`; c.beginPath(); c.arc(k[0], k[1] + 4, 5, 0, 7); c.fill(); } }); }
      else if (p.t === 'servo') { q.forEach((k, i) => { c.strokeStyle = ['#e08a00', '#d9372b', '#5a3a22'][i]; c.lineWidth = 5; c.lineCap = 'round'; c.beginPath(); c.moveTo(...k); c.lineTo(X + 34, Y + 30 + i * 10); c.stroke(); say(B.n[i], k[0] - 12, k[1], T.ink, 11); }); rr(X + 30, Y + 12, 84, 56, 6, '#2f63d8', '#173a8a');
        const cx = X + 72, cy = Y + 40, a = -Math.PI + (p.turn || 0) * Math.PI / 180; c.beginPath(); c.arc(cx, cy, 15, 0, 7); c.fillStyle = '#e9edf5'; c.fill(); c.strokeStyle = '#f7f9fc'; c.lineWidth = 11; c.beginPath(); c.moveTo(cx, cy); c.lineTo(cx + Math.cos(a) * 46, cy + Math.sin(a) * 46); c.stroke(); c.strokeStyle = '#7f8899'; c.lineWidth = 1.5; c.beginPath(); c.arc(cx, cy, 5, 0, 7); c.stroke(); say(Math.round(p.turn || 0) + '°', X + 100, Y + 58, '#fff', 10); }
      else { q.forEach(k => leg(k, [X + w / 2 + (k[0] < X + 60 ? -30 : 30), k[1] + (k[1] < Y + 40 ? 16 : -16)])); rr(X + 20, Y + 10, w - 40, h - 20, 6, '#2b62c4', '#163a7a'); say('RELAY', X + w / 2, Y + 32, '#fff', 11); say(p.cl ? 'closed' : 'open', X + w / 2, Y + 50, p.cl ? '#a6ffbf' : '#cbd8f2', 11); }
      q.forEach((k, i) => { if (p.t === 'gate' && p.kind === 'NOT' && i === 1) return; c.fillStyle = T.bg; c.strokeStyle = T.ink; c.lineWidth = 1.6; c.beginPath(); c.arc(k[0], k[1], 4, 0, 7); c.fill(); c.stroke(); });
      c.textBaseline = 'alphabetic'; c.restore(); };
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
    // which board pin talks to a servo or a buzzer: follow the wires (and small resistors) from dot to dot
    const signals = () => { const up = new Map(), k = q => q[0] + ',' + q[1], root = x => { while (up.get(x) && up.get(x) !== x) x = up.get(x); return x; }, join = (a, b) => { const x = root(a), y = root(b); up.set(x, y); up.set(y, y); };
      parts.forEach(p => { if (closed(p) || (p.t === 'resistor' && p.v <= 2200)) join(k(p.a), k(p.b)); });
      const from = new Map(); parts.filter(p => p.t === 'board' && p.st).forEach(p => p.st.out.forEach((o, i) => { if (o && (p.st.tone[i] || p.st.ang[i] != null)) from.set(root(k(p.qp[i])), [p.st.tone[i], p.st.ang[i]]); }));
      return q => from.get(root(k(q))) || null; };
    // the workbench: parts in drawers, each tile the part itself as the bench draws it
    { const q = c => $(c, el), tools = [...el.querySelectorAll('.tools [data-t]')], byT = k => tools.find(b => b.dataset.t === k), tiles = {}, groups = [...el.querySelectorAll('.tpl .ktool')], old = [q('.tpl').parentNode, q('.tools').parentNode];
      const tile = k => tiles[k] = Object.assign(document.createElement('canvas'), { width: 128, height: 76 });
      const paint = () => Object.entries(tiles).forEach(([k, t]) => { const c = t.getContext('2d'); c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, 128, 76);
        const big = BOX[k], p = mk(k, [2, 2], big ? [2 + big.w, 2 + big.h] : [5, 2]), was = sel, n0 = nid - 1; sel = null; Object.assign(p, { V: 0, I: 0, P: 0, lx: 50, tc: 20 });
        const w = big ? big.w * GRID : 78, h = big ? big.h * GRID : 44, z = Math.min(116 / w, 66 / h); c.scale(z, z);
        try { if (big) { c.translate(64 / z - (2 * GRID + w / 2), 38 / z - (2 * GRID + h / 2)); boxPart(c, p); } else { c.translate(64 / z - 39, 38 / z); real(c, 0, 0, 78, 0, p); } } catch (e) { console.error(e); } sel = was; nid = n0; });
      const row = q('.rec').parentNode;
      bench = kit.bench(el, { hand: byT('select'), shelf: SHELF.map(([h, l]) => [h, l.map(k => [byT(k), tile(k)])]), paint,
        start: { label: 'Start from…', groups: [['Gadgets', groups[0]], ['First circuits', groups[1]], ['Circuits that change with time', groups[2]]] },
        run: [q('.timebar')], more: [q('.look'), q('.rec'), q('.net'), q('.bomcsv'), q('.clr')],
        set: (d, put) => { const st0 = start, z = Z, t = tool, i = parts.indexOf(sel); put(d); start = st0; Z = z; setTool(t); sel = parts[i] || null; props(); } });
      // the tools' new home answers to the same names
      groups.forEach(g => g.classList.add('tpl')); old.forEach(x => x.remove()); row.remove(); }
    return { frame(dt) {
      parts.forEach(p => { p.lx = world.light; p.tc = world.temp; });
      const simWas = simT;
      // ---- solve: steady state for a plain resistive circuit, or step through time for the rest
      if (!dynamic()) { solve(parts, 0, 0); if (simT) { simT = 0; trace = []; } }
      else {
        const fast = Math.max(...parts.filter(p => p.t === 'gen').map(p => p.f || 100), 0);
        const caps = parts.filter(p => p.t === 'cap'), rs = parts.filter(p => p.t === 'resistor' || p.t === 'pot').map(resOf).sort((a, b) => a - b), chips = parts.some(p => p.qp || p.t === 'motor');
        // gadgets are stepped coarsely, unless a capacitor needs a finer clock
        const slow = !chips || parts.some(p => p.t === 'coil') ? 2e-4 : caps.length ? clamp(Math.min(...caps.map(p => p.v)) * 1e-6 * (rs[rs.length >> 1] || 1000) / 60, 2e-6, 2e-3) : 2e-3, h = clamp(fast ? 1 / (fast * 200) : slow, 2e-7, 2e-3), stop = performance.now() + 14;       // at least 200 steps in a cycle
        if (running) { const want = Math.min(dt, 0.05) * speed, steps = clamp(Math.round(want / h), 1, 600);
          for (let k = 0; k < steps && (k % 8 || performance.now() < stop); k++) { simT += h; solve(parts, h, simT); sample(); peaks(); parts.forEach(p => { if (p.t === 'led') { const lit = p.I > .001; if (lit !== p.was) { p.was = lit; p.bl = (p.bl || 0) + 1; } } }); } }
        else if (parts.some(p => p.V == null)) solve(parts, 0, simT);   // paused: everything stays exactly as it was
      }
      // sound and movement
      if (running && dynamic()) { const sig2 = signals(), ds = simT - simWas; let sing = 0;
        parts.forEach(p => { if (p.t === 'buzzer') { const s = sig2(p.a) || sig2(p.b), own1 = ds > 0 ? (p.edges || 0) / 2 / ds : 0; p.edges = 0; p.hz = Math.abs(p.V) < 1 && !(own1 > 30) ? 0 : s && s[0] ? s[0] : own1 > 30 ? own1 : Math.abs(p.V) > 2.5 ? 2300 : 0; sing = sing || p.hz; }
          else if (p.t === 'servo') { const s = sig2(p.qp[0]); if (p.pw && s && s[1] != null) p.turn = (p.turn || 0) + clamp(s[1] - (p.turn || 0), -300 * dt, 300 * dt); } });
        if (sing && STEM.sound && STEM.sound.beep) STEM.sound.beep(sing); }
      else parts.forEach(p => { if (p.t === 'buzzer') p.hz = !dynamic() && Math.abs(p.V) > 2.5 ? 2300 : 0; });
      { const key = JSON.stringify(parts.map(p => [p.t, p.a, p.b, p.v])), lamp = parts.some(p => p.t === 'led' ? p.I > .002 : p.t === 'bulb' && p.P > .05); if (night.key !== key) { night.key = key; night.dark = night.lit = false; }
        if (parts.some(p => p.t === 'ldr')) { if (world.light <= 20 && lamp) night.dark = true; if (world.light >= 80 && !lamp && parts.some(p => p.t === 'led' || p.t === 'bulb')) night.lit = true; } }
      // safety: short circuits and burnt LEDs
      let warn = null;
      parts.filter(p => p.t === 'led' && !p.burnt && p.I > LED_MAX).forEach(p => { p.burnt = true; p.on2 = false; if (sel === p) props(); burst((p.a[0] + p.b[0]) / 2 * GRID, (p.a[1] + p.b[1]) / 2 * GRID, 26, true); if (STEM.sound) STEM.sound.play('spark', 300); });
      { const sh = parts.some(p => p.t === 'battery' && Math.abs(p.I) > 5); if (sh && !shortOn) { parts.filter(p => p.t === 'battery').forEach(p => burst((p.a[0] + p.b[0]) / 2 * GRID, (p.a[1] + p.b[1]) / 2 * GRID, 18, true)); if (STEM.sound) STEM.sound.play('spark', 300); } shortOn = sh; if (sh && Math.random() < dt * 6) parts.filter(p => p.t === 'battery').forEach(p => burst((p.a[0] + p.b[0]) / 2 * GRID, (p.a[1] + p.b[1]) / 2 * GRID, 2, true)); }
      if (parts.some(p => p.t === 'battery' && Math.abs(p.I) > 5)) warn = '<b>Short circuit!</b> Current goes straight back to the battery with almost no resistance. A real battery gets hot and can catch fire. Add a bulb or resistor to the loop.';
      else if (parts.some(p => p.t === 'led' && p.burnt)) warn = '<b>LED burnt out!</b> More than 30 mA flowed through it. Put a resistor in series (try 330 Ω with a 9 V battery), then select the LED and press “Replace”.';
      else if (parts.some(p => p.t === 'ammeter' && parts.filter(q => q.t === 'battery').length && Math.abs(p.I) > 5)) warn = '<b>Ammeter in parallel!</b> An ammeter has almost no resistance: connect it in series, in line with the part.';
      else if (parts.some(p => p.t === 'board' && p.over)) warn = '<b>Too much current for the board!</b> A pin can give 40 mA and the 5V pin about 500 mA. Put a resistor (220 Ω) before an LED, and drive a motor with a transistor or a relay.';
      kit.warn(el, warn); if (mis.done.size < 9 && sig() !== start) mis.check({});
      const bats = parts.filter(isSource);
      const inow = bats.reduce((s, p) => s + Math.abs(p.I), 0); iPk = Math.max(inow, iPk * 0.994);
      $('.o-i', el).textContent = inow.toFixed(3) + ' A';
      { const l = parts.some(p => p.t === 'gen') ? `Current now (peak ${iPk.toFixed(3)} A)` : 'Total current from batteries', b = $('.o-il', el); if (b.textContent !== l) b.textContent = l; }
      $('.o-p', el).textContent = bats.reduce((s, p) => s + Math.abs(p.P), 0).toFixed(2) + ' W';
      $('.o-t', el).textContent = !dynamic() ? 'steady' : simT < 1 ? (simT * 1000).toFixed(1) + ' ms' : simT.toFixed(2) + ' s';
      if (sel && sel.V != null) { const l = $('.props .live', el); if (l) l.textContent =
        sel.t === 'battery' ? `Gives ${Math.abs(sel.I).toFixed(3)} A, ${Math.abs(sel.P).toFixed(2)} W`
        : sel.t === 'gen' ? `${sel.pk ? `Peak ${sel.pk.toFixed(2)} V · now` : 'Now'} ${sel.emf.toFixed(2)} V, giving ${(Math.abs(sel.I) * 1000).toFixed(1)} mA`
        : sel.qp ? BOX[sel.t].n.map((n, i) => `${n} ${((sel.qv || [])[i] - ((sel.qv || [])[sel.t === 'board' ? 7 : sel.t === 'servo' ? 2 : sel.t === 'relay' ? 1 : sel.qp.length - 1] || 0) || 0).toFixed(1).replace(/^-0\.0$/, '0.0')} V`).join(' · ')
        : sel.t === 'motor' ? `${Math.round(Math.abs(sel.w || 0) * 60 / 2 / Math.PI)} turns a minute · ${Math.abs(sel.V).toFixed(2)} V · ${(Math.abs(sel.I) * 1000).toFixed(0)} mA`
        : sel.t === 'ldr' || sel.t === 'therm' ? `${Math.round(resOf(sel)).toLocaleString()} Ω now · ${Math.abs(sel.V).toFixed(2)} V across it`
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
      [...parts].sort((p, q) => (q.t === 'wire') - (p.t === 'wire')).forEach(p => { if (p.qp) { boxPart(c, p); return; } const x1 = p.a[0] * GRID, y1 = p.a[1] * GRID, x2 = p.b[0] * GRID, y2 = p.b[1] * GRID; (look === 'real' ? real : symbol)(c, x1, y1, x2, y2, p);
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
      if (hover && BOX[tool]) { c.strokeStyle = '#3d6fe6'; c.setLineDash([5, 4]); c.lineWidth = 2; c.strokeRect(hover[0] * GRID, hover[1] * GRID, BOX[tool].w * GRID, BOX[tool].h * GRID); c.setLineDash([]); }
      if (hover) { c.strokeStyle = '#3d6fe6'; c.lineWidth = 2; c.beginPath(); c.arc(hover[0] * GRID, hover[1] * GRID, 6, 0, 7); c.stroke(); }
      c.restore();
      c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText(`${tool === 'select' ? 'Hand: press buttons, flip switches, drag parts.' : BOX[tool] ? `Tap to place: ${PARTS[tool].name}.` : `Tool: ${PARTS[tool].name}. Drag from dot to dot.`}  ● = current flow (+ to −)${parts.some(p => p.probe) ? '.  ⃝ dashed = on the scope' : ''}`, 10, H - 10);
    } };
  } });
})();
