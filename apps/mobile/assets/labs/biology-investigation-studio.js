/* Biology → the investigation studio: design an experiment, run it, and analyse what comes out.
   The student chooses a living system, picks the one thing to change, decides what to hold still, how many
   levels to test and how many times to repeat each one. The studio runs the experiment on a real model of
   the biology, with the variation a real organism gives, and then does the work a scientist does next:
   means, spread, error bars, a line of best fit and a t-test. Save the design as a project. */
(() => {
const { $, clamp, fit, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;

/* ---------- the biology ---------- */
// Each system says what can be changed, what is measured, and how the one depends on the others.
// Every model here is the one a textbook draws: saturation, an optimum with denaturing, water potential, logistic growth.
const bell = (x, mid, width) => Math.exp(-(((x - mid) / width) ** 2));
const SYSTEMS = {
  enzyme: {
    name: 'Catalase breaking down hydrogen peroxide',
    about: 'Liver catalase breaks hydrogen peroxide into water and oxygen. The oxygen is collected in a gas syringe.',
    top: 20, dv: { name: 'Oxygen given off', unit: 'cm³/min' }, noise: 0.09,
    vars: {
      sub: { name: 'Hydrogen peroxide', unit: '%', min: 0, max: 10, step: 0.5, def: 3 },
      temp: { name: 'Temperature', unit: '°C', min: 0, max: 80, step: 1, def: 25 },
      ph: { name: 'pH', unit: '', min: 3, max: 11, step: 0.5, def: 7 },
      enz: { name: 'Catalase', unit: '%', min: 0, max: 5, step: 0.25, def: 1 }
    },
    rate: v => 14 * (v.sub / (2 + v.sub)) * (2 ** ((v.temp - 25) / 10)) / (1 + Math.exp((v.temp - 45) / 2.5)) * bell(v.ph, 7, 2.2) * v.enz
  },
  photo: {
    name: 'Photosynthesis in pondweed',
    about: 'A piece of pondweed in water gives off bubbles of oxygen. The bubbles are counted for a minute.',
    top: 40, dv: { name: 'Bubbles of oxygen', unit: 'per minute' }, noise: 0.13,
    vars: {
      light: { name: 'Light intensity', unit: '%', min: 0, max: 100, step: 5, def: 50 },
      co2: { name: 'Carbon dioxide', unit: '%', min: 0, max: 1, step: 0.05, def: 0.1 },
      temp: { name: 'Temperature', unit: '°C', min: 5, max: 45, step: 1, def: 20 }
    },
    rate: v => 70 * (v.light / (v.light + 22)) * (v.co2 / (v.co2 + 0.04)) * (2 ** ((v.temp - 20) / 10)) / (1 + Math.exp((v.temp - 34) / 2))
  },
  osmosis: {
    name: 'Potato chips in sugar solution',
    about: 'Chips of potato are weighed, left in sucrose solution, dried and weighed again. Water moves by osmosis, down the water potential gradient.',
    top: 0, dv: { name: 'Change in mass', unit: '%' }, noise: 0.08, absNoise: 1.1,
    vars: {
      conc: { name: 'Sucrose', unit: 'mol/dm³', min: 0, max: 1, step: 0.05, def: 0.3 },
      time: { name: 'Time left in it', unit: 'min', min: 10, max: 180, step: 10, def: 60 },
      temp: { name: 'Temperature', unit: '°C', min: 5, max: 40, step: 1, def: 20 }
    },
    // The potato's own solution is about 0.35 mol/dm³: below that the chip takes water in, above it the chip loses water.
    rate: v => 26 * (0.35 - v.conc) / 0.35 * (1 - Math.exp(-v.time / 45 * (1 + (v.temp - 20) / 60)))
  },
  growth: {
    name: 'A population of bacteria',
    about: 'Bacteria are grown in broth and counted. They multiply fast at first, then slow as food runs out: logistic growth.',
    top: 20, dv: { name: 'Population', unit: 'million per cm³' }, noise: 0.16,
    vars: {
      time: { name: 'Time', unit: 'hours', min: 0, max: 24, step: 1, def: 8 },
      temp: { name: 'Temperature', unit: '°C', min: 5, max: 55, step: 1, def: 30 },
      food: { name: 'Nutrient in the broth', unit: '%', min: 10, max: 100, step: 5, def: 60 }
    },
    rate: v => { const K = 0.9 * v.food, r = 0.55 * (2 ** ((v.temp - 30) / 10)) / (1 + Math.exp((v.temp - 41) / 1.6)), N0 = 0.4;
      return K / (1 + (K - N0) / N0 * Math.exp(-r * v.time)); }
  },
  transpiration: {
    name: 'Water loss from a leafy shoot',
    about: 'A cut shoot draws water up a capillary tube (a potometer). How fast the bubble moves shows how fast the plant loses water.',
    top: 2, dv: { name: 'Water taken up', unit: 'cm³/hour' }, noise: 0.11,
    vars: {
      wind: { name: 'Wind', unit: 'm/s', min: 0, max: 5, step: 0.25, def: 0 },
      humid: { name: 'Humidity', unit: '%', min: 10, max: 95, step: 5, def: 50 },
      temp: { name: 'Temperature', unit: '°C', min: 10, max: 40, step: 1, def: 20 },
      light: { name: 'Light', unit: '%', min: 0, max: 100, step: 5, def: 50 }
    },
    rate: v => 1.4 * (1 + 0.45 * v.wind) * ((100 - v.humid) / 50) * Math.exp((v.temp - 20) / 16) * (0.25 + 0.75 * v.light / (v.light + 15))
  }
};

/* ---------- the student's own experiment: real readings, typed in or pasted ---------- */
// Each idea can be done at school or at home with simple things. The readings are left empty: they have to be measured.
const IDEAS = {
  seeds: { t: 'Does salt stop seeds sprouting?', x: ['Salt in the water', 'g/litre'], y: ['Seeds sprouted', 'out of 10'], held: 'same kind of seed, same amount of water, same warm place, 5 days', rows: ['0', '2', '4', '6', '8'],
    how: 'Put 10 bean or wheat seeds on wet paper in a dish. Make 3 dishes for each strength of salt water. Keep them covered. After 5 days count how many have sprouted in each dish.' },
  potato: { t: 'Potato pieces in sugar water', x: ['Sugar in the water', 'g/100 cm³'], y: ['Change in mass', '%'], held: 'pieces cut to the same size from one potato, 1 hour, room temperature', rows: ['0', '5', '10', '20', '30'],
    how: 'Cut equal pieces of potato, dry them and weigh each one. Leave 3 pieces in each strength for an hour, dry and weigh again. Change in mass (%) = (after − before) ÷ before × 100.' },
  yeast: { t: 'What warmth does yeast like best?', x: ['Water temperature', '°C'], y: ['Height of the foam', 'mm'], held: '1 teaspoon of yeast, 1 teaspoon of sugar, 50 cm³ of water, same size glass, 15 minutes', rows: ['10', '20', '30', '40', '50', '60'],
    how: 'Mix yeast, sugar and water of the chosen temperature in a tall glass, and stand it in a bowl of water at the same temperature. After 15 minutes measure how high the foam has risen. Do each one 3 times.' },
  compost: { t: 'Does compost help plants grow?', x: ['Soil', ''], y: ['Height after 3 weeks', 'cm'], held: 'same seeds, same pots, same water each day, same place in the sun', rows: ['Soil only', 'Soil with compost'],
    how: 'Plant 5 or more pots with plain soil and 5 or more with compost mixed in. Water them all the same. After 3 weeks measure the height of every plant. Type every plant, not only the average.' },
  pulse: { t: 'How fast does your pulse settle?', x: ['Time after exercise', 'minutes'], y: ['Pulse', 'beats/min'], held: 'same step exercise for 1 minute, sitting down afterwards, same people', rows: ['0', '1', '2', '3', '4', '5'],
    how: 'Ask healthy volunteers to step up and down for 1 minute, then sit. Count the pulse for 15 seconds at the start of each minute and multiply by 4. Anyone who feels unwell stops. Do not write names, only the numbers.' }
};
const words = (v, n, d = '') => typeof v === 'string' ? v.slice(0, n) : d;
const goodOwn = o => { o = o && typeof o === 'object' ? o : {}; const pair = (v, a) => Array.isArray(v) ? [words(v[0], 60, a), words(v[1], 24)] : [a, ''];
  const rows = (Array.isArray(o.rows) ? o.rows : []).slice(0, 30).map(r => Array.isArray(r) ? [words(r[0], 40), words(r[1], 300)] : ['', '']); while (rows.length < 3) rows.push(['', '']);
  return { x: pair(o.x, 'What I changed'), y: pair(o.y, 'What I measured'), held: words(o.held, 300), how: words(o.how, 800), rows }; };
const readings = t => String(t).split(/[\s,;]+/).filter(v => v !== '').map(Number).filter(isFinite).slice(0, 60);

/* ---------- statistics ---------- */
const rng = seed => { let a = seed >>> 0; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; };
const gauss = r => { const u = Math.max(1e-9, r()), v = r(); return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v); };
const mean = a => a.reduce((s, x) => s + x, 0) / (a.length || 1);
const sd = a => { if (a.length < 2) return 0; const m = mean(a); return Math.sqrt(a.reduce((s, x) => s + (x - m) ** 2, 0) / (a.length - 1)); };
// t for a 95% interval, by degrees of freedom
const T95 = [0, 12.71, 4.303, 3.182, 2.776, 2.571, 2.447, 2.365, 2.306, 2.262, 2.228, 2.201, 2.179, 2.160, 2.145, 2.131, 2.120, 2.110, 2.101, 2.093, 2.086, 2.080, 2.074, 2.069, 2.064, 2.060, 2.056, 2.052, 2.048, 2.045, 2.042];
const t95 = df => df < 1 ? 0 : df <= 30 ? T95[df] : df <= 60 ? 2.000 : 1.96;
// The regularised incomplete beta function, so a t value can be turned into a p value
function betacf(a, b, x) {
  const FPMIN = 1e-30; let qab = a + b, qap = a + 1, qam = a - 1, c = 1, d = 1 - qab * x / qap;
  if (Math.abs(d) < FPMIN) d = FPMIN; d = 1 / d; let h = d;
  for (let m = 1; m <= 200; m++) {
    const m2 = 2 * m; let aa = m * (b - m) * x / ((qam + m2) * (a + m2));
    d = 1 + aa * d; if (Math.abs(d) < FPMIN) d = FPMIN; c = 1 + aa / c; if (Math.abs(c) < FPMIN) c = FPMIN;
    d = 1 / d; h *= d * c; aa = -(a + m) * (qab + m) * x / ((a + m2) * (qap + m2));
    d = 1 + aa * d; if (Math.abs(d) < FPMIN) d = FPMIN; c = 1 + aa / c; if (Math.abs(c) < FPMIN) c = FPMIN;
    d = 1 / d; const del = d * c; h *= del; if (Math.abs(del - 1) < 3e-9) break;
  }
  return h;
}
const gammaln = x => { const g = [76.18009172947146, -86.50532032941677, 24.01409824083091, -1.231739572450155, 0.1208650973866179e-2, -0.5395239384953e-5];
  let y = x, tmp = x + 5.5; tmp -= (x + 0.5) * Math.log(tmp); let ser = 1.000000000190015;
  for (let j = 0; j < 6; j++) ser += g[j] / ++y; return -tmp + Math.log(2.5066282746310005 * ser / x); };
function betai(a, b, x) {
  if (x <= 0) return 0; if (x >= 1) return 1;
  const bt = Math.exp(gammaln(a + b) - gammaln(a) - gammaln(b) + a * Math.log(x) + b * Math.log(1 - x));
  return x < (a + 1) / (a + b + 2) ? bt * betacf(a, b, x) / a : 1 - bt * betacf(b, a, 1 - x) / b;
}
const pFromT = (t, df) => df > 0 ? betai(df / 2, 0.5, df / (df + t * t)) : 1;
// Welch's t-test: two groups that need not have the same spread or the same number of readings
function ttest(A, B) {
  if (A.length < 2 || B.length < 2) return null;
  const vA = sd(A) ** 2 / A.length, vB = sd(B) ** 2 / B.length;
  if (vA + vB <= 0) return null;
  const t = (mean(A) - mean(B)) / Math.sqrt(vA + vB);
  const df = (vA + vB) ** 2 / (vA ** 2 / (A.length - 1) + vB ** 2 / (B.length - 1));
  return { t, df, p: pFromT(Math.abs(t), df) };
}
// A straight line through the points, and how well it fits
function fitLine(xs, ys) {
  const n = xs.length; if (n < 3) return null;
  const mx = mean(xs), my = mean(ys);
  let sxy = 0, sxx = 0, syy = 0;
  for (let i = 0; i < n; i++) { sxy += (xs[i] - mx) * (ys[i] - my); sxx += (xs[i] - mx) ** 2; syy += (ys[i] - my) ** 2; }
  if (sxx <= 0 || syy <= 0) return null;
  const m = sxy / sxx, r = sxy / Math.sqrt(sxx * syy);
  return { m, b: my - m * mx, r, r2: r * r };
}
STEM.labStats = { ttest, fitLine, mean, sd };   // used by the tests
const low = s => s === 'pH' ? s : s.toLowerCase(), cap1 = s => s.charAt(0).toUpperCase() + s.slice(1), listed = a => a.length < 2 ? a.join('') : a.slice(0, -1).join(', ') + ' and ' + a[a.length - 1];
// Round numbers for an axis that covers a to b: [from, to, how many steps]
const nice = (a, b) => { const raw = (b - a) / 5 || 1, p = 10 ** Math.floor(Math.log10(raw)), st = [1, 2, 5, 10].find(k => k * p >= raw * 0.999) * p, lo = Math.floor(a / st + 1e-9) * st, hi = Math.ceil(b / st - 1e-9) * st; return [lo, hi, Math.round((hi - lo) / st)]; };
const sf = (v, n = 3) => !isFinite(v) ? '–' : (+v.toPrecision(n)).toString();

SIMS.push({ id: 'bio-studio', subject: 'biology', position: 1, title: 'Investigation studio: design an experiment and analyse it', level: 'Grade 10–12',
  blurb: 'Work the way a biologist does. Choose a living system, pick the one thing you will change and what you will hold still, decide how many levels and how many repeats, then run it. The studio gives you raw data with the variation life really has, means with error bars, a line of best fit and a t-test that says whether a difference is real. Save the design and download the data for your project.',
  mount(el) {
    const S0 = 'enzyme';
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ views: ['Graph', 'Raw data'], aria: 'Graph of the investigation: the mean of each level with its 95% confidence interval', tall: true, panel: `
      <label><b>The system you are investigating</b><select class="sys">${Object.entries(SYSTEMS).map(([k, s]) => `<option value="${k}">${E(s.name)}</option>`).join('')}<option value="own">My own experiment: I have real readings</option></select></label>
      <p class="note about"></p>
      <div class="ownpart" style="display:none"></div><div class="simpart" style="display:grid;gap:12px">
      <label><b>The one thing you change (independent variable)</b><select class="iv"></select></label>
      <div class="grid3"><label><b>From</b><input type="number" class="lo" step="any"></label><label><b>To</b><input type="number" class="hi" step="any"></label><label><b>How many levels</b><input type="number" class="lv" min="2" max="12" value="6"></label></div>
      <label><b>Repeats at each level: <span class="repn">3</span></b><input type="range" class="reps" min="1" max="10" value="3"></label>
      <div><b class="flabel">Held the same every time (controlled variables)</b><div class="ctrls grid2"></div></div></div>
      <label><b>My prediction, and why</b><textarea class="guess" rows="2" maxlength="400" placeholder="I think … because …"></textarea></label>
      <div class="row"><button type="button" class="btn y run simonly">Run the investigation</button><button type="button" class="btn ghost keep simonly">Keep this run to compare</button><button type="button" class="btn ghost rawcsv">Raw data (CSV)</button></div>
      <div class="stats"><div class="stat"><small>Readings taken</small><b class="o-n">0</b></div><div class="stat"><small>Biggest mean</small><b class="o-max">–</b></div><div class="stat"><small>Spread (largest SD)</small><b class="o-sd">–</b></div></div>
      <label class="check simonly"><input type="checkbox" class="truth"> Show the relationship the model really has</label>`,
      extra: `<div class="rboard"><div class="out analysis"></div><div class="out writeup"></div></div>` });

    let sys = S0, iv = 'sub', lo = 0, hi = 10, lv = 6, reps = 3, fixed = {}, data = null, kept = null, guess = '', pair = [0, -1], view = 0, seed = (Math.random() * 1e9) | 0, truth = false, own = goodOwn(null);
    kit.views(el, ['Graph', 'Raw data'], v => { view = v; });
    const S = () => sys === 'own' ? { name: `${own.y[0]} against ${own.x[0]}`, vars: {}, own: true } : SYSTEMS[sys];
    const others = () => Object.keys(S().vars).filter(k => k !== iv);

    const resetFor = k => { sys = k; if (k === 'own') { iv = 'x'; fixed = {}; return; } const vs = S().vars; iv = Object.keys(vs)[0];
      fixed = {}; Object.entries(vs).forEach(([n, v]) => fixed[n] = v.def); setRange(); };
    const setRange = () => { const v = S().vars[iv]; lo = v.min; hi = v.max; };

    // Reads the table of real readings. Levels that are all numbers go on a number line; anything else is a set of groups.
    const readOwn = () => {
      const got = own.rows.map(([l, r]) => ({ label: l.trim(), ys: readings(r) })).filter(r => r.label && r.ys.length), all = {};
      got.forEach(r => { const k = r.label.toLowerCase(); if (all[k]) all[k].ys.push(...r.ys); else all[k] = r; });
      let L = Object.values(all); const groups = L.some(r => !isFinite(+r.label.replace(',', '.'))); L = L.map((r, i) => ({ x: groups ? i : +r.label.replace(',', '.'), label: r.label, ys: r.ys })); if (!groups) L.sort((a, b) => a.x - b.x);
      pair = [0, -1]; kept = null; const ns = L.map(l => l.ys.length);
      data = L.length < 2 ? null : { sys: 'own', iv: 'x', own: true, groups, levels: L, reps: Math.min(...ns), most: Math.max(...ns), fixed: {}, dv: { name: own.y[0] || 'What I measured', unit: own.y[1] }, ivName: own.x[0] || 'What I changed', ivUnit: groups ? '' : own.x[1] };
      analyse();
    };
    const ownPanel = () => { const box = $('.ownpart', el), sig = () => { readOwn(); };
      box.innerHTML = `<label><b>Start from an idea you can really do</b><select class="idea"><option value="">My own idea</option>${Object.entries(IDEAS).map(([k, i]) => `<option value="${k}">${E(i.t)}</option>`).join('')}</select></label>
        <label><b>How I do it</b><textarea class="ohow" rows="4" maxlength="800" placeholder="What I use and what I do, step by step">${E(own.how)}</textarea></label>
        <div class="grid2"><label><b>I change</b><input class="ox" maxlength="60" value="${E(own.x[0])}"></label><label><b>Unit</b><input class="oxu" maxlength="24" value="${E(own.x[1])}"></label>
        <label><b>I measure</b><input class="oy" maxlength="60" value="${E(own.y[0])}"></label><label><b>Unit</b><input class="oyu" maxlength="24" value="${E(own.y[1])}"></label></div>
        <label><b>I keep the same</b><input class="oheld" maxlength="300" value="${E(own.held)}"></label>
        <div><b class="flabel">My readings</b><p class="note" style="margin:2px 0 6px">One line for each level or group. Put a space between the readings. You can paste from a spreadsheet: levels in the first column.</p>
        ${own.rows.map(([l, r], i) => `<div style="display:grid;grid-template-columns:minmax(0,2fr) minmax(0,3fr);gap:6px;margin-bottom:6px"><input data-i="${i}" data-c="0" maxlength="40" value="${E(l)}" aria-label="Level or group ${i + 1}" placeholder="Level"><input data-i="${i}" data-c="1" maxlength="300" value="${E(r)}" aria-label="Readings for line ${i + 1}" placeholder="Readings" inputmode="text"></div>`).join('')}
        <div class="row tight"><button type="button" class="btn ghost sm oadd">Add a line</button><button type="button" class="btn ghost sm oclr">Clear the readings</button></div></div>`;
      $('.idea', box).onchange = e => { const i = IDEAS[e.target.value]; if (!i) return; if (own.rows.some(r => r[1].trim())) { STEM.ui.toast('Clear your readings first, so they are not lost'); e.target.value = ''; return; } own = goodOwn({ ...i, rows: i.rows.map(l => [l, '']) }); ownPanel(); readOwn(); };
      [['ohow', v => own.how = v], ['ox', v => own.x[0] = v], ['oxu', v => own.x[1] = v], ['oy', v => own.y[0] = v], ['oyu', v => own.y[1] = v], ['oheld', v => own.held = v]].forEach(([c, f]) => $('.' + c, box).oninput = e => { f(e.target.value); sig(); });
      box.querySelectorAll('[data-i]').forEach(i => { i.oninput = () => { own.rows[+i.dataset.i][+i.dataset.c] = i.value; sig(); };
        i.onpaste = e => { const t = (e.clipboardData && e.clipboardData.getData('text')) || ''; if (!/\n/.test(t.trim())) return; e.preventDefault(); const at = +i.dataset.i;
          t.trim().split(/\r?\n/).slice(0, 30).forEach((line, k) => { const p = line.includes('\t') ? line.split('\t') : line.split(/[,;]/); if (at + k < 30) own.rows[at + k] = [p[0].trim().slice(0, 40), p.slice(1).join(' ').trim().slice(0, 300)]; }); ownPanel(); sig(); }; });
      $('.oadd', box).onclick = () => { if (own.rows.length < 30) { own.rows.push(['', '']); ownPanel(); $(`[data-i="${own.rows.length - 1}"]`, box).focus(); } };
      $('.oclr', box).onclick = () => { own.rows = own.rows.map(r => [r[0], '']); ownPanel(); sig(); }; };
    const drawPanel = () => {
      const isOwn = sys === 'own'; $('.sys', el).value = sys; $('.simpart', el).style.display = isOwn ? 'none' : 'grid'; $('.ownpart', el).style.display = isOwn ? 'grid' : 'none'; $('.ownpart', el).style.gap = '12px'; el.querySelectorAll('.simonly').forEach(b => b.style.display = isOwn ? 'none' : '');
      if (isOwn) { $('.about', el).textContent = 'Do a real experiment, type in what you measured, and the studio draws the graph, finds the averages and tests whether the difference is real.'; ownPanel(); return; }
      const s = S(), vs = s.vars;
      $('.about', el).textContent = s.about;
      $('.iv', el).innerHTML = Object.entries(vs).map(([k, v]) => `<option value="${k}" ${k === iv ? 'selected' : ''}>${E(v.name)}${v.unit ? ` (${E(v.unit)})` : ''}</option>`).join('');
      $('.lo', el).value = lo; $('.hi', el).value = hi; $('.lv', el).value = lv; $('.reps', el).value = reps; $('.repn', el).textContent = reps;
      $('.ctrls', el).innerHTML = others().map(k => { const v = vs[k];
        return `<label><b>${E(v.name)}${v.unit ? ` (${E(v.unit)})` : ''}: <span class="cv" data-k="${k}">${fixed[k]}</span></b><input type="range" class="cs" data-k="${k}" min="${v.min}" max="${v.max}" step="${v.step}" value="${fixed[k]}"></label>`; }).join('')
        || '<p class="note">Nothing else to hold still in this system.</p>';
      el.querySelectorAll('.cs').forEach(i => i.oninput = () => { fixed[i.dataset.k] = +i.value; $(`.cv[data-k="${i.dataset.k}"]`, el).textContent = i.value; });
    };

    const run = keep => {
      const s = S(), vs = s.vars, n = clamp(Math.round(lv), 2, 12), rp = clamp(Math.round(reps), 1, 10);
      if (!(hi > lo)) { STEM.ui.toast('“To” must be bigger than “From”', 'bad'); return; }
      if (!keep) seed = (Math.random() * 1e9) | 0;
      const r = rng(seed), levels = [];
      for (let i = 0; i < n; i++) {
        const x = lo + (hi - lo) * (n === 1 ? 0 : i / (n - 1)), v = { ...fixed, [iv]: x }, truthY = s.rate(v), ys = [];
        for (let k = 0; k < rp; k++) {
          // Living things vary: part of the variation grows with the reading, part is the measuring itself
          let y = truthY * (1 + s.noise * gauss(r)) + 0.02 * s.top * gauss(r) + (s.absNoise || 0) * gauss(r);
          if (sys !== 'osmosis') y = Math.max(0, y);   // nothing here can run backwards, but a chip can lose mass
          ys.push(+y.toFixed(2));
        }
        levels.push({ x: +x.toFixed(4), ys, truth: truthY });
      }
      pair = [0, -1]; data = { sys, iv, levels, reps: rp, fixed: { ...fixed }, dv: s.dv, ivName: vs[iv].name, ivUnit: vs[iv].unit, when: new Date().toISOString().slice(0, 16).replace('T', ' ') };
      levels.forEach(L => log.add([vs[iv].name + (vs[iv].unit ? ' ' + vs[iv].unit : ''), L.x, L.ys.length, sf(mean(L.ys)), sf(sd(L.ys))]));
      STEM.markTried('bio-studio'); analyse();
    };

    const log = kit.logger(el, ['Variable changed', 'Level', 'Repeats', 'Mean', 'SD'], { name: 'investigation-means' });

    let memo = null;
    const stats = () => {
      if (!data) return null; if (memo && memo.of === data && memo.a === pair[0] && memo.b === pair[1]) return memo;
      const L = data.levels, xs = [], ys = [];
      L.forEach(l => l.ys.forEach(y => { xs.push(l.x); ys.push(y); }));
      const line = data.groups ? null : fitLine(xs, ys);
      const rows = L.map(l => { const m = mean(l.ys), s = sd(l.ys), se = s / Math.sqrt(l.ys.length), ci = t95(l.ys.length - 1) * se;
        return { x: l.x, label: l.label, n: l.ys.length, m, s, se, ci, truth: l.truth }; });
      const best = rows.reduce((a, b) => b.m > a.m ? b : a, rows[0]);
      const A = L[clamp(pair[0], 0, L.length - 1)], B = L[pair[1] < 0 ? L.length - 1 : clamp(pair[1], 0, L.length - 1)], tt = A === B ? null : ttest(A.ys, B.ys);
      // An optimum is only claimed when the top is really above both ends, not when the scatter puts it in the middle
      const i = rows.indexOf(best), below = k => { const t = ttest(L[i].ys, L[k].ys); return !!t && t.p < 0.05; };
      const peak = !data.groups && i > 0 && i < L.length - 1 && below(0) && below(L.length - 1);
      return memo = { of: data, a: pair[0], b: pair[1], rows, line, best, tt, A, B, peak, n: xs.length };
    };

    const analyse = () => {
      const st = stats(), box = $('.analysis', el), wr = $('.writeup', el);
      if (!st) { box.innerHTML = sys === 'own' ? '<p class="note">Type your readings for two levels or more, and the results appear here.</p>' : '<p class="note">Design your investigation above, then press “Run the investigation”.</p>'; wr.innerHTML = ''; $('.o-n', el).textContent = 0; $('.o-max', el).textContent = $('.o-sd', el).textContent = '–'; return; }
      const many = data.own && data.most !== data.reps ? `${data.reps} to ${data.most}` : data.reps;
      $('.o-n', el).textContent = st.n;
      $('.o-max', el).textContent = `${sf(st.best.m)} ${data.dv.unit}`;
      $('.o-sd', el).textContent = sf(Math.max(...st.rows.map(r => r.s)));
      const ends = !st.peak, unit = data.ivUnit ? ' ' + data.ivUnit : '', at = r => data.groups ? r.label : sf(r.x, 4) + unit, opt = sel => data.levels.map((l, i) => `<option value="${i}" ${l === sel ? 'selected' : ''}>${E(at(l))}</option>`).join('');
      box.innerHTML = `<div class="row between"><h4 style="margin:0">Results: ${E(data.dv.name)} against ${E(data.ivName)}</h4><span class="note">${st.n} readings · ${many} repeat${many === 1 ? '' : 's'} at each of ${st.rows.length} levels</span></div>
        <div class="scroll"><table class="ktable"><thead><tr><th>${E(data.ivName)}${data.ivUnit ? ` (${E(data.ivUnit)})` : ''}</th><th>n</th><th>Mean</th><th>SD</th><th>Standard error</th><th>95% interval</th></tr></thead><tbody>
        ${st.rows.map(r => `<tr><td>${data.groups ? E(r.label) : sf(r.x, 4)}</td><td>${r.n}</td><td><b>${sf(r.m)}</b></td><td>${sf(r.s)}</td><td>${sf(r.se)}</td><td>${r.n > 1 ? `${sf(r.m - r.ci)} to ${sf(r.m + r.ci)}` : '–'}</td></tr>`).join('')}</tbody></table></div>
        <div class="grid2" style="margin-top:10px">
          <div><b>Is there a trend?</b><p class="note">${st.line ? `A straight line through every reading gives <b>y = ${sf(st.line.m)}x ${st.line.b < 0 ? '−' : '+'} ${sf(Math.abs(st.line.b))}</b>, with r = ${sf(st.line.r)} and r² = ${sf(st.line.r2)}. ${st.line.r2 > 0.9 ? 'Close to a straight line.' : st.line.r2 > 0.5 ? 'A trend, but not a straight one: look at the shape on the graph.' : 'Hardly a straight line at all — the relationship is a curve, or the variation is swamping it.'}` : data.groups ? 'These are separate groups, not steps along a scale, so there is no line to draw. Compare the averages and use the test beside this.' : 'Too few points for a line of best fit.'}</p></div>
          <div><b>Is the difference real?</b><div class="row tight" style="align-items:center"><span>Compare</span><select class="ta" aria-label="First level">${opt(st.A)}</select><span>with</span><select class="tb" aria-label="Second level">${opt(st.B)}</select></div><p class="note">${st.tt ? `Welch's t-test: t = ${sf(Math.abs(st.tt.t))}, ${sf(st.tt.df, 3)} degrees of freedom, <b>p = ${st.tt.p < 0.0001 ? '< 0.0001' : sf(st.tt.p, 2)}</b>. ${st.tt.p < 0.05 ? 'Less than 0.05: a difference this big would be unlikely by chance alone, so it is taken as real.' : 'More than 0.05: this could easily happen by chance. More repeats' + (data.groups ? '' : ', or a wider range,') + ' would help.'}` : data.reps < 2 ? 'A t-test needs at least two repeats at each level.' : 'Choose two different levels whose readings vary.'}</p></div>
        </div>`;
      ['ta', 'tb'].forEach((k, i) => $('.' + k, box).onchange = e => { pair = [data.levels.indexOf(st.A), data.levels.indexOf(st.B)]; pair[i] = +e.target.value; analyse(); $('.' + k, el).focus(); });
      const first = st.rows[0], end = st.rows[st.rows.length - 1], tEnds = ttest(data.levels[0].ys, data.levels[data.levels.length - 1].ys), dir = !tEnds || tEnds.p >= 0.05 ? 0 : end.m - first.m;
      wr.innerHTML = `<h4 style="margin:0 0 6px">What you can write in your report</h4>${guess ? `<p><b>My prediction:</b> ${E(guess)}</p>` : ''}
        ${data.groups ? `<p>The highest average ${E(low(data.dv.name))} was ${sf(st.best.m)} ${E(data.dv.unit)} (${E(st.best.label)}); the lowest was ${sf(Math.min(...st.rows.map(r => r.m)))} ${E(data.dv.unit)} (${E(st.rows.reduce((a, b) => b.m < a.m ? b : a).label)}). ${st.tt ? `Between ${E(st.A.label)} and ${E(st.B.label)} the difference ${st.tt.p < 0.05 ? 'is bigger than chance would easily give' : 'could be chance'} (t-test, p = ${st.tt.p < 0.0001 ? '< 0.0001' : sf(st.tt.p, 2)}).` : ''}` : `<p>As ${E(low(data.ivName))} went from ${sf(st.rows[0].x, 4)}${data.ivUnit ? ' ' + E(data.ivUnit) : ''} to ${sf(st.rows[st.rows.length - 1].x, 4)}${data.ivUnit ? ' ' + E(data.ivUnit) : ''}, ${E(data.dv.name.toLowerCase())} ${ends ? (dir > 0 ? 'rose' : dir < 0 ? 'fell' : 'did not change by more than the scatter') : `rose to a highest value of ${sf(st.best.m)} ${E(data.dv.unit)} at ${sf(st.best.x, 4)}${data.ivUnit ? ' ' + E(data.ivUnit) : ''} and then fell`}.`}
        ${data.own && own.held.trim() ? `Kept the same: ${E(own.held.trim())}.` : ''}
        ${others().length ? `${E(cap1(listed(others().map(k => low(S().vars[k].name)))))} ${others().length > 1 ? 'were' : 'was'} held the same throughout (${E(others().map(k => `${low(S().vars[k].name)} ${data.fixed[k]}${S().vars[k].unit ? ' ' + S().vars[k].unit : ''}`).join('; '))}), so the change can be put down to ${E(low(data.ivName))}.` : ''}
        Each ${data.groups ? 'group had' : 'level was repeated'} ${many} ${data.groups ? 'reading' : 'time'}${many === 1 ? '' : 's'}; ${data.reps < 2 ? 'one reading cannot show how much the result varies, so there are no error bars' : `the error bars on the graph are 95% confidence intervals${data.reps < 3 ? ', and with so few repeats they are wide' : ''}`}.</p>
        ${st.peak ? `<p class="note">${data.iv === 'temp' ? 'An optimum with temperature is what enzymes give: particles move faster as it warms, until the enzymes lose their shape.' : data.iv === 'ph' ? 'An optimum with pH is what enzymes give: away from it the charges that hold the active site in shape are disturbed.' : 'Can you say what pulls the result down on each side?'}</p>` : ''}`;
    };

    const mis = kit.missions(el, [
      { id: 'design', title: 'Run a proper investigation: 5 levels or more, 3 repeats or more', hint: 'Few levels make the shape a guess; one reading each makes the spread unknowable.', check: () => !!data && data.levels.length >= 5 && data.reps >= 3 },
      { id: 'sig', title: 'Show a difference that is real (p < 0.05)', hint: 'Spread your levels wider apart, or take more repeats, until the t-test gives p below 0.05.', check: () => { const s = stats(); return !!(s && s.tt && s.tt.p < 0.05); } },
      { id: 'peak', title: 'Find an optimum: a level where the rate is highest, with a fall on both sides', hint: 'Temperature and pH both have an optimum. Investigate one of them across its whole range.', check: () => { const s = stats(); return !!s && s.rows.length >= 5 && s.peak; } },
      { id: 'real', title: 'Do a real experiment: type in at least 6 readings of your own', hint: 'Choose “My own experiment” at the top. Pick an idea you can do at home or at school, do it, and type in what you measured.', check: () => !!data && !!data.own && data.levels.reduce((n, l) => n + l.ys.length, 0) >= 6 },
      { id: 'reps', title: 'Show why repeats matter: run the same design with 1 repeat and with 5 or more', hint: 'Run it, read the 95% interval, then raise the repeats and run again. The interval narrows.', check: () => seenReps.has(1) && [...seenReps].some(r => r >= 5) }
    ], 'bio-studio');
    const seenReps = new Set(), keepBtn = () => { $('.keep', el).textContent = kept ? 'Take the kept run away' : 'Keep this run to compare'; };
    resetFor(S0); drawPanel(); analyse();   // before the project part, which may open a saved design straight away

    kit.projects(el, { kind: 'lab', defaultTitle: 'My investigation',
      getData: () => ({ sys, iv, lo, hi, lv, reps, fixed, seed, truth, guess, ran: !!data, ...(sys === 'own' ? { own } : {}) }),
      setData: d => { own = goodOwn(null); if (d && d.sys === 'own') { resetFor('own'); { const i = typeof d.start === 'string' && Object.hasOwn(IDEAS, d.start) && IDEAS[d.start]; own = goodOwn(i ? { ...i, rows: i.rows.map(l => [l, '']) } : d.own); } guess = words(d.guess, 400); $('.guess', el).value = guess; keepBtn(); drawPanel(); readOwn(); }
        else if (d && d.sys && Object.hasOwn(SYSTEMS, d.sys)) { sys = d.sys; iv = Object.hasOwn(SYSTEMS[sys].vars, d.iv) ? d.iv : Object.keys(SYSTEMS[sys].vars)[0];
          lo = +d.lo; hi = +d.hi; lv = +d.lv || 6; reps = +d.reps || 3; fixed = {}; Object.entries(SYSTEMS[sys].vars).forEach(([k, v]) => { const x = +(d.fixed || {})[k]; fixed[k] = isFinite(x) ? clamp(x, v.min, v.max) : v.def; }); { const v = SYSTEMS[sys].vars[iv]; if (!isFinite(lo)) lo = v.min; if (!isFinite(hi)) hi = v.max; } lv = clamp(Math.round(lv), 2, 12); reps = clamp(Math.round(reps), 1, 10); seed = +d.seed || seed; truth = !!d.truth; guess = String(d.guess || ''); kept = null; keepBtn(); $('.guess', el).value = guess;
          drawPanel(); $('.truth', el).checked = truth; if (d.ran === false) { data = null; analyse(); } else run(true); }
        else { resetFor(S0); data = kept = null; guess = ''; $('.guess', el).value = ''; keepBtn(); drawPanel(); analyse(); } },
      describe: () => data && data.own ? `Real readings: ${low(data.dv.name)} against ${low(data.ivName)}, ${data.levels.reduce((n, l) => n + l.ys.length, 0)} readings in ${data.levels.length} ${data.groups ? 'groups' : 'levels'}.` : data ? `${SYSTEMS[data.sys].name}: ${data.dv.name.toLowerCase()} against ${low(data.ivName)}, ${data.levels.length} levels × ${data.reps} repeats.` : 'A design not yet run.' });

    $('.sys', el).onchange = e => { resetFor(e.target.value); data = kept = null; keepBtn(); drawPanel(); sys === 'own' ? readOwn() : analyse(); STEM.markTried('bio-studio'); };
    $('.iv', el).onchange = e => { iv = e.target.value; data = kept = null; keepBtn(); analyse(); fixed[iv] = S().vars[iv].def; setRange(); drawPanel(); };
    ['lo', 'hi', 'lv'].forEach(k => $('.' + k, el).onchange = () => { lo = +$('.lo', el).value; hi = +$('.hi', el).value; lv = clamp(Math.round(+$('.lv', el).value || 6), 2, 12); $('.lv', el).value = lv; });
    $('.reps', el).oninput = e => { reps = +e.target.value; $('.repn', el).textContent = reps; };
    $('.run', el).onclick = () => { seenReps.add(clamp(Math.round(reps), 1, 10)); run(false); };
    $('.keep', el).onclick = () => { if (kept) kept = null; else if (data) { kept = data; STEM.ui.toast('Kept in orange. Change one controlled variable and run again.'); } else { STEM.ui.toast('Run it once first'); return; } keepBtn(); };
    $('.guess', el).oninput = e => { guess = e.target.value.trim(); }; $('.guess', el).onchange = () => analyse();
    $('.truth', el).onchange = e => { truth = e.target.checked; };
    $('.rawcsv', el).onclick = () => { if (!data) { STEM.ui.toast(sys === 'own' ? 'Type your readings first' : 'Run the investigation first'); return; }
      const cell = v => typeof v === 'number' ? v : '"' + String(v).replace(/^[=+\-@]/, "'$&").replace(/"/g, '""') + '"';
      const head = ['Repeat', `${data.ivName}${data.ivUnit ? ' (' + data.ivUnit + ')' : ''}`, `${data.dv.name} (${data.dv.unit})`, ...Object.keys(data.fixed).filter(k => k !== data.iv).map(k => `held: ${SYSTEMS[data.sys].vars[k].name}`)];
      const held = Object.keys(data.fixed).filter(k => k !== data.iv).map(k => data.fixed[k]);
      const rows = [];
      data.levels.forEach(L => L.ys.forEach((y, i) => rows.push([i + 1, data.groups ? L.label : L.x, y, ...held])));
      STEM.ui.download('raw-data.csv', [head, ...rows].map(r => r.map(data.own ? cell : v => v).join(',')).join('\n'), 'text/csv'); };

    // the workbench: the design on the right, and Run always in reach
    { const q = c => $(c, el), row = q('.run').parentNode; kit.bench(el, { run: [q('.run')], more: [q('.keep'), q('.rawcsv')] }); row.remove(); }
    return { frame() {
      mis.check({});
      const cv = $('.fig canvas', el), { c, w, h } = fit(cv);
      c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      const st = stats();
      if (!st) { c.fillStyle = T.mut; c.font = '15px system-ui'; c.textAlign = 'center';
        const lines = ['']; (sys === 'own' ? 'Type your readings, and the graph appears here.' : 'Design your investigation, then press “Run the investigation”.').split(' ').forEach(x => {
          const k = lines.length - 1, t = (lines[k] + ' ' + x).trim(); if (lines[k] && c.measureText(t).width > w - 32) lines.push(x); else lines[k] = t; });
        lines.forEach((t, i) => c.fillText(t, w / 2, h / 2 + (i - (lines.length - 1) / 2) * 21)); return; }
      if (view === 1) {   // the raw readings, every one of them
        c.fillStyle = T.ink; c.font = 'bold 14px system-ui'; c.textAlign = 'left';
        c.fillText(`Every reading: ${data.dv.name} (${data.dv.unit})`, 14, 24);
        c.font = '12px system-ui'; const colW = Math.min(150, (w - 40) / Math.max(1, data.levels.length));
        data.levels.forEach((L, i) => { const x = 20 + i * colW;
          c.fillStyle = T.mut; c.fillText(data.groups ? L.label.slice(0, 18) : `${sf(L.x, 4)}${data.ivUnit ? ' ' + data.ivUnit : ''}`, x, 46);
          c.fillStyle = T.ink; L.ys.forEach((y, k) => { if (46 + 18 * (k + 1) < h - 28) c.fillText(sf(y), x, 46 + 18 * (k + 1)); });
          c.fillStyle = '#3d6fe6'; c.fillText(`x̄ ${sf(mean(L.ys))}`, x, Math.min(h - 10, 46 + 18 * (L.ys.length + 1.4)));
        });
        return;
      }
      // the graph: each level's mean with its 95% interval, every reading behind it
      const pad = 54, bot = 46, x0 = pad, y0 = 18, pw = w - pad - 20, ph = h - y0 - bot;
      const all = st.rows.flatMap(r => [r.m - r.ci, r.m + r.ci]).concat(data.levels.flatMap(L => L.ys), kept ? kept.levels.map(l => mean(l.ys)) : []);
      let ymin = Math.min(0, ...all), ymax = Math.max(...all, 0.001);
      if (sys !== 'osmosis' && !(data.own && data.levels.some(L => L.ys.some(y => y < 0)))) ymin = 0;   // an interval may reach below zero; the axis need not
      const xs = st.rows.map(r => r.x), xmin = Math.min(...xs), xmax = Math.max(...xs), ax = data.groups ? [-0.6, xmax + 0.6, 1] : nice(xmin, xmax), ay = nice(ymin, ymax);
      const series = data.groups ? [] : [{ pts: st.rows.map(r => [r.x, r.m]), color: '#3d6fe6', width: 2 }];
      if (truth) { const pts = []; const s = S();
        for (let i = 0; i <= 80; i++) { const x = xmin + (xmax - xmin) * i / 80; pts.push([x, s.rate({ ...data.fixed, [data.iv]: x })]); }
        series.push({ pts, color: T.mut, width: 2, dash: [5, 4] }); }
      if (kept) series.push({ pts: kept.levels.map(l => [l.x, mean(l.ys)]), color: '#d9822b', width: 2 });
      const { X, Y } = kit.plot(c, x0, y0, pw, ph, { xr: ax, yr: ay, xticks: ax[2], yticks: ay[2],
        xl: `${data.ivName}${data.ivUnit ? ' (' + data.ivUnit + ')' : ''}`, yl: `${data.dv.name} (${data.dv.unit})`, series });
      if (data.groups) { c.fillStyle = T.card; c.fillRect(x0 - 12, y0 + ph + 2, pw + 32, 13); const bw = Math.min(90, pw / (xmax + 1.2) * .6); c.font = '11px system-ui'; c.textAlign = 'center';
        st.rows.forEach(r => { const yz = Y(Math.max(ay[0], 0)); c.fillStyle = 'rgba(61,111,230,.22)'; c.fillRect(X(r.x) - bw / 2, Math.min(yz, Y(r.m)), bw, Math.abs(yz - Y(r.m))); c.fillStyle = T.ink; const max = Math.floor(pw / (xmax + 1.2) / 6); c.fillText(r.label.length > max ? r.label.slice(0, max - 1) + '…' : r.label, X(r.x), y0 + ph + 13); }); }
      c.save(); c.beginPath(); c.rect(x0 - 7, y0, pw + 14, ph + 5); c.clip();
      data.levels.forEach(L => L.ys.forEach(y => { c.fillStyle = 'rgba(61,111,230,.28)'; c.beginPath(); c.arc(X(L.x), Y(y), 2.6, 0, 7); c.fill(); }));
      st.rows.forEach(r => { c.strokeStyle = '#3d6fe6'; c.lineWidth = 1.6;
        if (r.ci > 0) { const cap = 5; c.beginPath(); c.moveTo(X(r.x), Y(r.m - r.ci)); c.lineTo(X(r.x), Y(r.m + r.ci));
          c.moveTo(X(r.x) - cap, Y(r.m - r.ci)); c.lineTo(X(r.x) + cap, Y(r.m - r.ci));
          c.moveTo(X(r.x) - cap, Y(r.m + r.ci)); c.lineTo(X(r.x) + cap, Y(r.m + r.ci)); c.stroke(); }
        c.fillStyle = '#3d6fe6'; c.beginPath(); c.arc(X(r.x), Y(r.m), 4.2, 0, 7); c.fill(); });
      c.restore();
      c.fillStyle = T.mut; c.font = '11.5px system-ui'; c.textAlign = 'left';
      c.fillText(`● mean and 95% interval · faint dots: readings${kept ? ' · orange: the kept run' : ''}${truth ? ' · dashed: the model' : ''}`, 14, h - 6);
    } };
  } });
})();
