/* Chemistry: hydrocarbon and reaction builder.
   Build a carbon chain (1–10 C) or a ring (3–8 C, cyclo-), or a carboxylic acid (–COOH on carbon 1), with one double or
   triple bond, branches (methyl, ethyl), halogens and OH groups.
   The IUPAC name, formulas and molar mass update live, and the reaction board lists what this molecule can do,
   with balanced equations, conditions and what you would see. */
(() => {
const { $, clamp, fit, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
const STEMS = ['', 'meth', 'eth', 'prop', 'but', 'pent', 'hex', 'hept', 'oct', 'non', 'dec'];
const MULT = ['', '', 'di', 'tri', 'tetra', 'penta', 'hexa'];
const GROUPS = { methyl: { name: 'methyl', C: 1, H: 3, label: 'CH₃' }, ethyl: { name: 'ethyl', C: 2, H: 5, label: 'CH₂CH₃' }, F: { name: 'fluoro', X: 'F', label: 'F' }, Cl: { name: 'chloro', X: 'Cl', label: 'Cl' }, Br: { name: 'bromo', X: 'Br', label: 'Br' }, I: { name: 'iodo', X: 'I', label: 'I' }, OH: { name: 'hydroxy', O: 1, H: 1, label: 'OH' } };
const MASS = { C: 12.011, H: 1.008, O: 15.999, F: 18.998, Cl: 35.45, Br: 79.904, I: 126.904,
  N: 14.007, Na: 22.990, Mg: 24.305, Al: 26.982, Si: 28.085, P: 30.974, S: 32.06, K: 39.098, Ca: 40.078, Cr: 51.996, Mn: 54.938, Fe: 55.845, Ni: 58.693, Cu: 63.546, Zn: 65.38, Ag: 107.868 };
const UNSUB = s => String(s).replace(/[₀₁₂₃₄₅₆₇₈₉]/g, d => '₀₁₂₃₄₅₆₇₈₉'.indexOf(d));
// Read a formula written the way the reaction board writes it (C₄H₁₀, CH₃COOH, NaHCO₃) into its atoms.
// Anything it does not understand — brackets, [O], a polymer's n — gives null, and the calculator stays shut.
function parseFormula(raw) {
  const t = UNSUB(String(raw)).trim();
  if (!t || /[()\[\]n·]/.test(t) || !/^[A-Z]/.test(t)) return null;
  const f = {}; let i = 0;
  while (i < t.length) {
    const m = /^([A-Z][a-z]?)(\d*)/.exec(t.slice(i)); if (!m) return null;
    if (!MASS[m[1]]) return null;
    f[m[1]] = (f[m[1]] || 0) + (m[2] ? +m[2] : 1); i += m[0].length;
  }
  return f;
}
const massOf = f => f ? Object.entries(f).reduce((s, [k, v]) => s + MASS[k] * v, 0) : 0;
// Read one side of an equation: "2 C₄H₁₀ + 13 O₂" → [{k, formula, f, M}]
const readSide = side => side.split('+').map(x => { const t = x.trim(); const m = /^(\d+)\s+(\S+)$/.exec(t);
  const k = m ? +m[1] : 1, formula = m ? m[2] : t, f = parseFormula(formula);
  return f ? { k, formula, f, M: massOf(f) } : null; });
// The whole equation, or null when any part of it is beyond the reader
function readEq(eq) {
  const parts = String(eq).split(/→|⇌/); if (parts.length !== 2) return null;
  const L = readSide(parts[0]), R = readSide(parts[1]);
  if (L.some(x => !x) || R.some(x => !x) || !L.length || !R.length) return null;
  const atoms = side => side.reduce((a, t) => { Object.entries(t.f).forEach(([k, v]) => a[k] = (a[k] || 0) + v * t.k); return a; }, {});
  const la = atoms(L), ra = atoms(R), keys = new Set([...Object.keys(la), ...Object.keys(ra)]);
  const balanced = [...keys].every(k => Math.abs((la[k] || 0) - (ra[k] || 0)) < 1e-9);
  return { L, R, balanced };
}
const GAS = new Set(['O2', 'H2', 'CO2', 'CO', 'Cl2', 'N2', 'CH4', 'NH3', 'HCl', 'HBr']);
const isGas = t => GAS.has(Object.entries(t.f).map(([k, v]) => k + (v > 1 ? v : '')).join(''));
const MOLVOL = 24;   // dm³ for one mole of any gas at room temperature and pressure
// How much of the mass you put in ends up in the product you want
const atomEconomy = q => { const inAll = q.L.reduce((s, t) => s + t.k * t.M, 0); return inAll > 0 ? 100 * q.R[0].k * q.R[0].M / inAll : null; };
const sf = (v, n = 3) => !isFinite(v) ? '–' : Math.abs(v) >= 1000 || (Math.abs(v) < 0.001 && v !== 0) ? v.toPrecision(n) : (+v.toPrecision(n)).toString();
// The whole lab calculation, written out the way a chemistry teacher wants to see it
function calcHTML(q, burn, gram, other, pct) {
  if (!(gram > 0)) return '<p class="note">Put in a mass to start with.</p>';
  const a = q.L[0], b = q.L[1] || null, want = q.R[0];
  const nA = gram / a.M;
  let limiting = a, nLim = nA, why = `only ${a.formula} is counted: there is plenty of everything else`;
  const rows = [[`Moles of ${a.formula}`, `${sf(gram)} g ÷ ${sf(a.M)} g/mol = <b>${sf(nA)} mol</b>`]];
  if (b) {
    const nBneed = nA / a.k * b.k, gasB = isGas(b);
    rows.push([`${b.formula} needed`, `${sf(nBneed)} mol = <b>${gasB ? sf(nBneed * MOLVOL) + ' dm³' : sf(nBneed * b.M) + ' g'}</b>${gasB ? ' at room temperature' : ''}`]);
    if (other != null && other > 0) { const nB = gasB ? other / MOLVOL : other / b.M;
      rows.push([`Moles of ${b.formula} you have`, `${sf(other)} ${gasB ? 'dm³ ÷ 24 dm³/mol' : 'g ÷ ' + sf(b.M) + ' g/mol'} = <b>${sf(nB)} mol</b>`]);
      if (nB / b.k < nA / a.k) { limiting = b; nLim = nB; why = `${b.formula} runs out first: ${sf(nB / b.k)} is less than ${sf(nA / a.k)}`; }
      else why = `${a.formula} runs out first: ${sf(nA / a.k)} is less than or equal to ${sf(nB / b.k)}`;
    }
  }
  const nWant = nLim / limiting.k * want.k, gWant = nWant * want.M, real = gWant * pct / 100, ae = atomEconomy(q);
  rows.push(['Limiting reagent', `<b>${limiting.formula}</b> — ${why}`]);
  rows.push([`Most ${want.formula} you could get`, `${sf(nWant)} mol × ${sf(want.M)} g/mol = <b>${sf(gWant)} g</b>${isGas(want) ? ` (${sf(nWant * MOLVOL)} dm³ of gas)` : ''}`]);
  rows.push([`At ${sf(pct)}% yield`, `<b>${sf(real)} g</b> of ${want.formula} in the flask`]);
  if (ae != null && !burn) rows.push(['Atom economy', `<b>${ae.toFixed(1)}%</b> of the mass of the reactants is the ${want.formula} you want; ${q.R.length > 1 ? 'the rest leaves as ' + q.R.slice(1).map(t => t.formula).join(' and ') : 'nothing is left over'}`]);
  return `<table class="ktable"><tbody>${rows.map(([k, v]) => `<tr><td style="white-space:normal">${k}</td><td style="white-space:normal">${v}</td></tr>`).join('')}</tbody></table>
    ${q.balanced ? '' : '<p class="note"><b>Careful:</b> this equation is not balanced atom for atom, so the amounts are only a guide.</p>'}`;
}
const SUB = s => String(s).replace(/\d/g, d => '₀₁₂₃₄₅₆₇₈₉'[d]);
const clone = m => JSON.parse(JSON.stringify(m));
// ---- analysis of a molecule {n, bond:{t:1|2|3,pos}, subs:[{pos,g}], ring?:true, acid?:true}
//   ring: the carbons make a ring (cyclo-), bond pos p joins carbon p and the next one round the ring.
//   acid: carbon 1 is a carboxylic acid group –COOH (it already has =O and –OH).
const ringNext = (m, i) => i % m.n + 1;
function analyse(m) {
  const errs = [], n = m.n, ring = !!m.ring && n >= 3, acid = !!m.acid && !ring, b = m.bond.t > 1 ? m.bond : null;
  if (m.ring && n < 3) errs.push('A ring needs at least 3 carbons.');
  if (ring && b && b.t === 3) errs.push('A triple bond does not fit in a small ring: the C≡C must be straight (180°).');
  if (ring && n > 8) errs.push('Rings here can have up to 8 carbons.');
  if (b && !ring && (n < 2 || b.pos < 1 || b.pos >= n)) errs.push('A double or triple bond needs two carbons next to each other.');
  const bonds = Array.from({ length: n + 1 }, (_, i) => i ? (ring ? 2 : (i > 1) + (i < n)) : 0);
  if (b) { const j = ring ? ringNext(m, b.pos) : b.pos + 1; bonds[b.pos] += b.t - 1; if (j <= n) bonds[j] += b.t - 1; }
  if (acid) bonds[1] += 3;
  m.subs.forEach(s => { if (s.pos >= 1 && s.pos <= n) bonds[s.pos]++; });
  for (let i = 1; i <= n; i++) if (bonds[i] > 4) errs.push(acid && i === 1 ? 'Carbon 1 is the –COOH group: it is already full (it has =O and –OH).' : `Carbon ${i} has ${bonds[i]} bonds, but carbon can only make 4.`);
  if (!ring) m.subs.forEach(s => { if ((s.g === 'methyl' && ((!acid && s.pos === 1) || s.pos === n)) || (s.g === 'ethyl' && ((!acid && s.pos <= 2) || s.pos >= n - 1))) errs.push(`A ${s.g} group on carbon ${s.pos} just makes the main chain longer. Make the chain longer instead.`); });
  const H = []; let cH = 0; for (let i = 1; i <= n; i++) { H[i] = Math.max(0, 4 - bonds[i]); cH += H[i]; }
  const f = { C: n, H: cH + (acid ? 1 : 0), O: acid ? 2 : 0, F: 0, Cl: 0, Br: 0, I: 0 };
  m.subs.forEach(s => { const g = GROUPS[s.g]; if (g.C) { f.C += g.C; f.H += g.H; } if (g.X) f[g.X]++; if (g.O) { f.O++; f.H++; } });
  const mass = Object.entries(f).reduce((s, [k, v]) => s + MASS[k] * v, 0);
  const formula = ['C', 'H', 'O', 'F', 'Cl', 'Br', 'I'].filter(k => f[k]).map(k => k + (f[k] > 1 ? SUB(f[k]) : '')).join('');
  const unit = i => { const subs = m.subs.filter(s => s.pos === i).map(s => `(${GROUPS[s.g].label})`).join(''); return 'C' + (H[i] ? 'H' + (H[i] > 1 ? SUB(H[i]) : '') : '') + subs; };
  const link = (i, j) => b && b.pos === i && (ring || j === i + 1) ? (b.t === 2 ? '=' : '≡') : '–';
  let condensed;
  if (acid) condensed = Array.from({ length: n - 1 }, (_, k) => { const i = n - k; return unit(i) + link(i - 1, i); }).join('') + (n === 1 ? 'HCOOH' : 'COOH');
  else if (ring) condensed = 'ring: ' + Array.from({ length: n }, (_, k) => unit(k + 1) + (k < n - 1 ? link(k + 1, k + 2) : '')).join('') + ` (C${n} joined back to C1${b && b.pos === n ? ' by a double bond' : ''})`;
  else condensed = Array.from({ length: n }, (_, k) => { const i = k + 1; return unit(i) + (i < n ? link(i, i + 1) : ''); }).join('');
  const hasOH = m.subs.some(s => s.g === 'OH'), hasX = m.subs.some(s => GROUPS[s.g].X);
  const family = acid ? 'carboxylic acid' : ring ? (hasOH ? 'cyclic alcohol' : hasX ? 'halogenated cycloalkane' : b ? 'cycloalkene' : 'cycloalkane')
    : hasOH ? 'alcohol' : hasX ? (b ? 'halogenated ' + (b.t === 2 ? 'alkene' : 'alkyne') : 'haloalkane') : b ? (b.t === 2 ? 'alkene' : 'alkyne') : 'alkane';
  return { errs, H, f, mass, formula, condensed, family, name: errs.length ? '–' : ring ? ringName(m) : acid ? acidName(m) : name(m) };
}
const prefixOf = (subs, noLoc) => { const by = {}; subs.forEach(s => (by[GROUPS[s.g].name] = by[GROUPS[s.g].name] || []).push(s.pos));
  return Object.keys(by).sort().map(k => `${noLoc ? '' : by[k].sort((x, y) => x - y).join(',') + '-'}${MULT[by[k].length]}${k}`).join('-'); };
const joinName = (pre, parent) => pre ? pre + (/^[a-z]/.test(parent) ? '' : '-') + parent : parent;
// Carboxylic acids: carbon 1 is always the –COOH carbon. –OH elsewhere is named "hydroxy".
function acidName(m) {
  const n = m.n, b = m.bond.t > 1 ? m.bond : null, stem = STEMS[n];
  const subs = m.subs.map(s => ({ ...s, g: s.g })); // OH is named as hydroxy here
  const pre = prefixOf(subs, false);
  const parent = n === 1 ? 'methanoic acid' : !b ? `${stem}anoic acid` : `${stem}-${b.pos}-${b.t === 2 ? 'en' : 'yn'}oic acid`;
  return joinName(pre, parent);
}
// Rings: try every starting carbon and both directions; keep the numbering IUPAC prefers.
function ringName(m) {
  const n = m.n, b = m.bond.t > 1 ? m.bond : null, stem = STEMS[n];
  let best = null, bestKey = null;
  for (let st = 1; st <= n; st++) for (const d of [1, -1]) {
    const L = p => ((d * (p - st)) % n + n) % n + 1;
    const subs = m.subs.map(s => ({ g: s.g, pos: L(s.pos) }));
    let bl = 0; if (b) { const x = L(b.pos), y = L(ringNext(m, b.pos)), lo = Math.min(x, y), hi = Math.max(x, y); bl = hi - lo === 1 ? lo : n; }
    const oh = subs.filter(s => s.g === 'OH').map(s => s.pos).sort((x, y) => x - y), other = subs.filter(s => s.g !== 'OH').map(s => s.pos).sort((x, y) => x - y);
    const alpha = subs.filter(s => s.g !== 'OH').sort((x, y) => GROUPS[x.g].name.localeCompare(GROUPS[y.g].name) || x.pos - y.pos).map(s => s.pos);
    const key = oh.length ? [...oh, 99, bl, 99, ...other, 99, ...alpha] : [bl, 99, ...other, 99, ...alpha];
    const i = bestKey ? key.findIndex((v, k) => v !== bestKey[k]) : -1;
    if (!bestKey || (i >= 0 && key[i] < bestKey[i])) { best = { subs, bl }; bestKey = key; }
  }
  const ohs = best.subs.filter(s => s.g === 'OH').map(s => s.pos).sort((x, y) => x - y), others = best.subs.filter(s => s.g !== 'OH');
  const single = others.length === 1 && !ohs.length && !b; // methylcyclohexane: only one place it can be
  const pre = prefixOf(others, single), ring = 'cyclo' + stem;
  let parent;
  if (!ohs.length) parent = ring + (b ? 'ene' : 'ane');
  else if (ohs.length === 1) parent = b ? `${ring}-${best.bl}-en-1-ol` : `${ring}anol`;
  else parent = `${ring}${b ? `-${best.bl}-ene` : 'ane'}-${ohs.join(',')}-${MULT[ohs.length]}ol`;
  return joinName(pre, parent);
}
function name(m) {
  const n = m.n, b = m.bond.t > 1 ? m.bond : null;
  const dir = rev => { const P = p => rev ? n + 1 - p : p; return { subs: m.subs.map(s => ({ g: s.g, pos: P(s.pos) })), bpos: b ? (rev ? n - b.pos : b.pos) : null }; };
  const key = d => { const oh = d.subs.filter(s => s.g === 'OH').map(s => s.pos).sort((x, y) => x - y), other = d.subs.filter(s => s.g !== 'OH').map(s => s.pos).sort((x, y) => x - y);
    const alpha = d.subs.filter(s => s.g !== 'OH').sort((x, y) => GROUPS[x.g].name.localeCompare(GROUPS[y.g].name) || x.pos - y.pos).map(s => s.pos); return [...oh, 99, d.bpos || 0, 99, ...other, 99, ...alpha]; };
  const A = dir(false), B = dir(true), ka = key(A), kb = key(B); let use = A; for (let i = 0; i < Math.max(ka.length, kb.length); i++) { if ((ka[i] ?? 0) !== (kb[i] ?? 0)) { use = (kb[i] ?? 0) < (ka[i] ?? 0) ? B : A; break; } }
  const by = {}; use.subs.filter(s => s.g !== 'OH').forEach(s => (by[GROUPS[s.g].name] = by[GROUPS[s.g].name] || []).push(s.pos));
  const noLoc = n === 1 || (n === 2 && m.subs.length === 1); // chloromethane, bromoethane: only one place it can be
  const pre = Object.keys(by).sort().map(k => `${noLoc ? '' : by[k].sort((x, y) => x - y).join(',') + '-'}${MULT[by[k].length]}${k}`).join('-');
  const ohs = use.subs.filter(s => s.g === 'OH').map(s => s.pos).sort((x, y) => x - y), stem = STEMS[n];
  const short = n <= 2 || (n === 3 && b && !ohs.length && !pre); // ethene, propene, ethyne, propyne need no locant
  let parent;
  if (!ohs.length) parent = !b ? stem + 'ane' : short ? stem + (b.t === 2 ? 'ene' : 'yne') : `${stem}-${use.bpos}-${b.t === 2 ? 'ene' : 'yne'}`;
  else { const loc = ohs.join(','), suf = `${MULT[ohs.length]}ol`, e = ohs.length > 1 ? 'e' : '';
    if (!b) parent = n <= 2 && ohs.length === 1 ? stem + 'anol' : `${stem}an${e}-${loc}-${suf}`; else parent = `${stem}-${use.bpos}-${b.t === 2 ? 'en' : 'yn'}${e}-${loc}-${suf}`; }
  return pre ? pre + (/^[a-z]/.test(parent) ? '' : '-') + parent : parent;
}
// ---- balanced equations
const gcd = (a, b) => b ? gcd(b, a % b) : a;
const termStr = (k, s) => (k === 1 ? '' : k + ' ') + s;
function combustion(f, complete) {
  const x = f.C, y = f.H, z = f.O, X = (f.F || 0) + (f.Cl || 0) + (f.Br || 0) + (f.I || 0), halo = ['F', 'Cl', 'Br', 'I'].find(k => f[k]);
  const water = (y - X) / 2, o2 = complete ? (2 * x + water - z) / 2 : (x + water - z) / 2;
  let k = 1; while (k < 8 && [o2 * k, water * k].some(v => Math.abs(v - Math.round(v)) > 1e-9)) k++;
  const parts = [k, o2 * k, x * k, water * k, X * k].map(Math.round); const g = parts.filter(Boolean).reduce(gcd); const [a, b, c, d, e] = parts.map(v => v / g);
  return { a, b, c, d, e, halo, x, y, z };
}
// products as molecules (or null)
const addAcross = (m, ga, gb) => { const p = clone(m); const i = m.bond.pos; p.bond = m.bond.t === 3 ? { t: 2, pos: i } : { t: 1, pos: 0 }; if (ga) p.subs.push({ pos: i, g: ga }); if (gb) p.subs.push({ pos: i + 1, g: gb }); return p; };
const markov = (m, g) => { const a = analyse(m), i = m.bond.pos, more = a.H[i] >= a.H[i + 1] ? i + 1 : i, p = clone(m); p.bond = { t: 1, pos: 0 }; p.subs.push({ pos: more, g }); return p; }; // X goes to the carbon with fewer H
function reactions(m, a) {
  const R = [], b = m.bond.t > 1 ? m.bond : null, nm = a.name, F = a.formula, onlyCH = !Object.keys(a.f).some(k => !['C', 'H'].includes(k) && a.f[k]);
  const product = p => { const q = analyse(p); return q.errs.length ? null : { m: p, name: q.name, formula: q.formula }; };
  const cc = combustion(a.f, true);
  R.push({ id: 'comb', title: 'Complete combustion', type: 'Oxidation (burning)', cond: 'Plenty of oxygen, a flame', see: 'A clean blue flame; heat is released (exothermic). Limewater turns milky with the CO₂.',
    names: `${nm} + oxygen → carbon dioxide + water${cc.e ? ` + hydrogen ${({ F: 'fluoride', Cl: 'chloride', Br: 'bromide', I: 'iodide' })[cc.halo]}` : ''}`,
    eq: `${termStr(cc.a, F)} + ${termStr(cc.b, 'O₂')} → ${termStr(cc.c, 'CO₂')} + ${termStr(cc.d, 'H₂O')}${cc.e ? ' + ' + termStr(cc.e, 'H' + cc.halo) : ''}` });
  if (onlyCH) { const ic = combustion(a.f, false); R.push({ id: 'incomb', title: 'Incomplete combustion', type: 'Oxidation (not enough oxygen)', cond: 'Limited oxygen', see: 'A smoky yellow flame and soot. Carbon monoxide is a poisonous gas you cannot see or smell.', names: `${nm} + oxygen → carbon monoxide + water`, eq: `${termStr(ic.a, F)} + ${termStr(ic.b, 'O₂')} → ${termStr(ic.c, 'CO')} + ${termStr(ic.d, 'H₂O')}` }); }
  if (b) {
    const h2 = b.t === 2 ? product(addAcross(m)) : product(addAcross(addAcross(m)));
    if (h2) R.push({ id: 'h2', title: 'Hydrogenation', type: 'Addition', cond: 'Nickel catalyst, about 150 °C', see: 'No colour change. Used to turn vegetable oils into margarine.', names: `${nm} + hydrogen → ${h2.name}`, eq: `${F} + ${b.t === 3 ? '2 ' : ''}H₂ → ${h2.formula}`, p: h2 });
    const br = b.t === 2 ? product(addAcross(m, 'Br', 'Br')) : product(addAcross(addAcross(m, 'Br', 'Br'), 'Br', 'Br'));
    if (br) R.push({ id: 'br2', title: 'Bromine water test', type: 'Addition', cond: 'Shake with bromine water at room temperature', see: 'Orange-brown bromine water turns colourless. This shows a C=C (or C≡C) bond.', names: `${nm} + bromine → ${br.name}`, eq: `${F} + ${b.t === 3 ? '2 ' : ''}Br₂ → ${br.formula}`, p: br, test: true });
    if (b.t === 2) {
      const hb = product(markov(m, 'Br')); if (hb) R.push({ id: 'hbr', title: 'Adding hydrogen bromide', type: 'Addition (Markovnikov’s rule)', cond: 'Room temperature', see: 'The H goes to the carbon that already has more H; the Br goes to the other one.', names: `${nm} + hydrogen bromide → ${hb.name}`, eq: `${F} + HBr → ${hb.formula}`, p: hb });
      const hy = product(markov(m, 'OH')); if (hy) R.push({ id: 'hydr', title: 'Hydration: making an alcohol', type: 'Addition', cond: 'Steam, phosphoric acid catalyst, 300 °C, 60 atm', see: 'Industrial way to make ethanol from ethene.', names: `${nm} + steam → ${hy.name}`, eq: `${F} + H₂O → ${hy.formula}`, p: hy });
      if (!m.ring && (b.pos === 1 || (m.n === 2))) { const mono = nm.replace(/^(.*?)(ene)$/, '$1ene'); R.push({ id: 'poly', title: 'Addition polymerisation', type: 'Polymerisation', cond: 'High pressure and a catalyst', see: 'Thousands of small molecules join into one long chain: a plastic.', names: `n ${nm} → poly(${mono})${mono === 'chloroethene' ? ' (PVC)' : ''}`, eq: `n ${F} → (${F})ₙ` }); }
    }
  } else if (onlyCH) {
    const cl = product({ ...clone(m), bond: { t: 1, pos: 0 }, subs: [...clone(m.subs), { pos: 1, g: 'Cl' }] });
    if (cl) R.push({ id: 'subst', title: 'Free-radical substitution', type: 'Substitution', cond: 'Chlorine and ultraviolet light (sunlight)', see: 'The green chlorine colour fades. A mixture forms; this shows one product.', names: `${nm} + chlorine → ${cl.name} + hydrogen chloride`, eq: `${F} + Cl₂ → ${cl.formula} + HCl`, p: cl });
    if (m.n >= 4 && !m.subs.length && !m.ring) { const alk = product({ n: m.n - 2, bond: { t: 1, pos: 0 }, subs: [] }); R.push({ id: 'crack', title: 'Cracking', type: 'Thermal decomposition', cond: 'Heat with a hot aluminium oxide or zeolite catalyst', see: 'Long, less useful molecules become petrol-size molecules and ethene (for plastics).', names: `${nm} → ${alk.name} + ethene`, eq: `${F} → ${alk.formula} + C₂H₄`, p: alk }); }
  }
  const ohs = m.subs.filter(s => s.g === 'OH');
  if (m.acid) {
    const salt = m.n === 1 ? 'methanoate' : nm.replace(/oic acid$/, 'oate'), cf = a.condensed.replace(/–/g, ''), base = cf.replace(/COOH$/, 'COO');
    R.push({ id: 'neut', title: 'Neutralisation with an alkali', type: 'Acid + base', cond: 'Add sodium hydroxide solution, a few drops at a time', see: 'No fizzing. The solution warms up a little. Universal indicator goes from orange (weak acid, pH 3–4) to green when neutral.', names: `${nm} + sodium hydroxide → sodium ${salt} + water`, eq: `${cf} + NaOH → ${base}Na + H₂O` });
    R.push({ id: 'carb', title: 'Reaction with a carbonate', type: 'Acid + carbonate (test for an acid)', cond: 'Add sodium carbonate or sodium hydrogen carbonate', see: 'Fizzing! The gas turns limewater milky: it is carbon dioxide. This is the test for a carboxylic acid.', names: `${nm} + sodium hydrogen carbonate → sodium ${salt} + water + carbon dioxide`, eq: `${cf} + NaHCO₃ → ${base}Na + H₂O + CO₂` });
    R.push({ id: 'mg', title: 'Reaction with a metal', type: 'Acid + metal', cond: 'Add a strip of magnesium ribbon', see: 'Slow bubbles of hydrogen (weak acids react more slowly than hydrochloric acid). A lit splint gives a squeaky pop.', names: `magnesium + ${nm} → magnesium ${salt} + hydrogen`, eq: `Mg + 2 ${cf} → (${base})₂Mg + H₂` });
    R.push({ id: 'ester2', title: 'Making an ester with ethanol', type: 'Esterification (condensation)', cond: 'Warm with ethanol and a few drops of concentrated sulfuric acid (catalyst)', see: 'A sweet, fruity smell. Esters give fruits and perfumes their smell.', names: `${nm} + ethanol ⇌ ethyl ${salt} + water`, eq: `${cf} + C₂H₅OH ⇌ ${base}C₂H₅ + H₂O` });
  }
  if (m.ring && ohs.length === 1 && !b && m.subs.length === 1) {
    const rn = 'cyclo' + STEMS[m.n];
    R.push({ id: 'ox2', title: 'Oxidation of a secondary alcohol', type: 'Oxidation', cond: 'Warm with acidified potassium dichromate', see: 'Orange turns green; a ketone forms.', names: `${nm} → ${rn}anone (ketone)`, eq: `${F} + [O] → C${SUB(m.n)}H${SUB(2 * m.n - 2)}O + H₂O` });
    R.push({ id: 'ester', title: 'Making an ester', type: 'Esterification (condensation)', cond: 'Warm with ethanoic acid and a few drops of concentrated sulfuric acid', see: 'A fruity smell.', names: `${nm} + ethanoic acid ⇌ ${rn}yl ethanoate + water`, eq: `${F} + CH₃COOH ⇌ CH₃COOC${SUB(m.n)}H${SUB(2 * m.n - 1)} + H₂O` });
    const de = product({ n: m.n, ring: true, bond: { t: 2, pos: ohs[0].pos }, subs: [] }); if (de) R.push({ id: 'dehyd', title: 'Dehydration', type: 'Elimination', cond: 'Heat with concentrated phosphoric acid', see: 'Water is removed and a cycloalkene forms: it will decolourise bromine water.', names: `${nm} → ${de.name} + water`, eq: `${F} → ${de.formula} + H₂O`, p: de });
  } else if (ohs.length === 1 && !b && m.subs.length === 1 && !m.acid) {
    const i = ohs[0].pos, primary = i === 1 || i === m.n, stem = STEMS[m.n];
    if (primary) { R.push({ id: 'ox', title: 'Oxidation of a primary alcohol', type: 'Oxidation', cond: 'Warm with acidified potassium dichromate, distil off', see: 'Orange dichromate turns green.', names: `${nm} → ${stem}anal (aldehyde) → ${stem}anoic acid (carboxylic acid)`, eq: `${F} + [O] → ${stem === 'meth' ? 'HCHO' : `C${SUB(m.n)}H${SUB(2 * m.n)}O`} + H₂O` });
      R.push({ id: 'ester', title: 'Making an ester', type: 'Esterification (condensation)', cond: 'Warm with ethanoic acid and a few drops of concentrated sulfuric acid', see: 'A fruity smell: esters are used in perfumes and flavours.', names: `${nm} + ethanoic acid ⇌ ${stem}yl ethanoate + water`, eq: `${F} + CH₃COOH ⇌ CH₃COOC${SUB(m.n)}H${SUB(2 * m.n + 1)} + H₂O` }); }
    else R.push({ id: 'ox2', title: 'Oxidation of a secondary alcohol', type: 'Oxidation', cond: 'Warm with acidified potassium dichromate', see: 'Orange turns green; a ketone forms.', names: `${nm} → ${m.n === 3 ? 'propanone' : `${stem}an-${Math.min(i, m.n + 1 - i)}-one`} (ketone)`, eq: `${F} + [O] → C${SUB(m.n)}H${SUB(2 * m.n)}O + H₂O` });
    if (m.n >= 2) { const de = product({ n: m.n, bond: { t: 2, pos: i === m.n ? m.n - 1 : i === 1 ? 1 : i }, subs: [] }); if (de) R.push({ id: 'dehyd', title: 'Dehydration', type: 'Elimination', cond: 'Heat with concentrated sulfuric acid at 170 °C (or over hot aluminium oxide)', see: 'Water is removed and an alkene forms: it will decolourise bromine water.', names: `${nm} → ${de.name} + water`, eq: `${F} → ${de.formula} + H₂O`, p: de }); }
  }
  return R;
}
/* ---------- Make a product: small real projects, with every amount worked out ---------- */
// f: what can be set [key, label, unit, min, max, step, start]; work: the sums; do: the steps; safe: what can hurt you; draw: the picture
const OILS = [['oOlive', 'Olive oil', .135, '#c5c23a'], ['oCoco', 'Coconut oil', .183, '#fbfaf3'], ['oPalm', 'Palm oil', .142, '#e8a33d'], ['oSun', 'Sunflower oil', .135, '#f0d668'], ['oNug', 'Niger seed (nug) oil', .135, '#d9b84a'], ['oTal', 'Beef fat (tallow)', .141, '#f3ead3']];
const SCENTS = { ethyl: ['Ethyl ethanoate', 'pear drops and glue', 'ethanoic acid', 60.05, 1.049, 'ethanol', 46.07, .789, 88.11], pentyl: ['Pentyl ethanoate', 'ripe pears and bananas', 'ethanoic acid', 60.05, 1.049, 'pentan-1-ol', 88.15, .814, 130.19], octyl: ['Octyl ethanoate', 'oranges', 'ethanoic acid', 60.05, 1.049, 'octan-1-ol', 130.23, .826, 172.27], butan: ['Ethyl butanoate', 'pineapple', 'butanoic acid', 88.11, .96, 'ethanol', 46.07, .789, 116.16] };
const n1 = (v, d = 1) => !isFinite(v) ? '–' : (+v.toFixed(d)).toLocaleString('en');
const PRODUCTS = {
  soap: { t: 'Bars of soap', by: 'Fat + sodium hydroxide → soap + glycerol',
    f: [...OILS.map(([k, l], i) => [k, l, 'g', 0, 5000, 10, [0, 150, 0, 350, 0, 0][i]]), ['fat', 'Extra fat, so no sodium hydroxide is left over', '%', 0, 15, 1, 6], ['bar', 'Weight of one bar', 'g', 20, 250, 5, 100], ['pOil', 'Price of the oils', 'birr/kg', 0, 5000, 10, 300], ['pLye', 'Price of sodium hydroxide', 'birr/kg', 0, 5000, 10, 250], ['sell', 'I sell one bar for', 'birr', 0, 1000, 1, 60]],
    work: v => { const oil = OILS.reduce((s, o) => s + v[o[0]], 0), lye = OILS.reduce((s, o) => s + v[o[0]] * o[2], 0) * (1 - v.fat / 100), water = lye * 2, all = oil + lye + water, bars = Math.floor(all / v.bar + 1e-9), cost = oil / 1000 * v.pOil + lye / 1000 * v.pLye, coco = oil ? v.oCoco / oil * 100 : 0;
      return { ok: oil > 0 && bars > 0, bars, main: `${bars} bar${bars === 1 ? '' : 's'}`, use: [...OILS.filter(o => v[o[0]] > 0).map(o => [o[1], n1(v[o[0]], 0) + ' g']), ['Sodium hydroxide (solid)', n1(lye) + ' g'], ['Clean cold water', n1(water, 0) + ' g']],
        out: [['The whole mixture weighs', n1(all, 0) + ' g'], ['Glycerol made at the same time, about', n1(lye / 40 / 3 * 92.09, 0) + ' g'], ['Cost of one bar', bars ? n1(cost / bars) + ' birr' : '–'], ['Left after costs, for all the bars', n1(bars * v.sell - cost, 0) + ' birr']],
        note: v.fat < 3 ? 'With so little extra fat, a small weighing mistake would leave sodium hydroxide in the soap. Use 5 to 8%.' : coco > 40 ? 'Over 40% coconut oil cleans strongly but can dry the skin.' : '' }; },
    do: ['Weigh the oils into a pan and warm them until they are all liquid, about 40 °C.', 'Weigh the water into a strong plastic or glass jug. Sprinkle the sodium hydroxide into the water a little at a time, stirring. It gets very hot.', 'Let both cool to about 40 °C. Pour the solution slowly into the oils, stirring.', 'Keep stirring until it is as thick as custard and a drop leaves a trail on the top.', 'Pour it into a lined mould, cover it and leave it for 1 to 2 days. Cut it into bars.', 'Leave the bars in moving air for 4 to 6 weeks. They get harder and milder as the last of the reaction finishes and water dries out.', 'Test with wet pH paper: 8 to 10 is right for soap. Above 11, do not use it.'],
    safe: ['Sodium hydroxide burns skin and blinds eyes. Do this only with a teacher or a trained adult, wearing goggles, gloves and long sleeves.', 'Always add the solid to the water, never the water to the solid. Work where there is moving air.', 'Never use an aluminium pan: it reacts and gives off hydrogen.', 'On the skin or in the eyes: rinse with running water for 20 minutes and get help.', 'Oils differ. Check the sodium hydroxide value of your own oil before a big batch.'] },
  scent: { t: 'A fruit scent (ester)', by: 'Acid + alcohol ⇌ ester + water',
    f: [['kind', 'Which scent', '', Object.keys(SCENTS).map(k => [k, `${SCENTS[k][0]}: ${SCENTS[k][1]}`]), 'pentyl'], ['acid', 'Acid to start with', 'g', .5, 20, .5, 3], ['more', 'Alcohol for each part of acid (moles)', '×', .5, 5, .1, 1], ['keep', 'How much you save when you separate it', '%', 10, 100, 5, 70]],
    work: v => { const s = SCENTS[v.kind], a = v.acid / s[3], b = a * v.more, x = (4 * (a + b) - Math.sqrt(16 * (a + b) ** 2 - 48 * a * b)) / 6, m = x * s[8];   // at balance x² = K(a−x)(b−x), with K about 4
      return { ok: true, main: `${n1(m * v.keep / 100)} g of ${s[0].toLowerCase()}`, use: [[s[2][0].toUpperCase() + s[2].slice(1), `${n1(v.acid)} g (${n1(v.acid / s[4])} cm³)`], [s[5][0].toUpperCase() + s[5].slice(1), `${n1(b * s[6])} g (${n1(b * s[6] / s[7])} cm³)`], ['Concentrated sulfuric acid (the catalyst)', '4 drops, added by the teacher']],
        out: [['Share of the acid that turns into ester', n1(x / a * 100, 0) + '%'], ['Most ester you could have', n1(m) + ' g'], ['Smells of', s[1]]], note: v.kind === 'butan' ? 'Butanoic acid smells very bad and stays on clothes. Use a fume cupboard, or choose another scent.' : v.more < 1.5 ? 'The reaction stops part of the way. Try more alcohol and watch the share of the acid that reacts go up.' : '' }; },
    do: ['Put the acid and the alcohol in a dry boiling tube.', 'The teacher adds 4 drops of concentrated sulfuric acid.', 'Stand the tube in a beaker of hot water, about 70 °C, with no flame near. Leave it for 10 minutes.', 'Pour it into a beaker of cold sodium hydrogencarbonate solution. It fizzes as the acid that is left is used up.', 'The ester floats on the top. Waft the smell to your nose with your hand.', 'Draw off the top layer with a dropper, and weigh it. Compare it with what you planned.'],
    safe: ['Concentrated sulfuric acid burns. Only the teacher handles it, with goggles and gloves.', 'The alcohols and esters catch fire easily: heat water first, put the flame out, then use the hot water.', 'This is a scent for a school experiment. Do not put it on skin or in food.'] },
  plastic: { t: 'Plastic made from starch', by: 'Starch + water + glycerol, heated → a bendy sheet',
    f: [['st', 'Starch (maize, potato or cassava)', 'g', 5, 200, 1, 10], ['gl', 'Glycerol for each 10 g of starch', 'g', 0, 8, .5, 3], ['ar', 'Area of the tray', 'cm²', 50, 3000, 10, 300]],
    work: v => { const g = v.st * v.gl / 10, dry = v.st + g, th = dry / 1.35 / v.ar * 10; return { ok: true, th, soft: v.gl, main: `A sheet ${n1(th, 2)} mm thick`, use: [['Starch', n1(v.st) + ' g'], ['Water', n1(v.st * 8, 0) + ' cm³'], ['Vinegar (5%)', n1(v.st / 2) + ' cm³'], ['Glycerol', `${n1(g)} g (${n1(g / 1.26)} cm³)`]],
      out: [['The dry sheet weighs about', n1(dry) + ' g'], ['Feels', v.gl < 1.5 ? 'hard and brittle: it cracks' : v.gl <= 4 ? 'bendy, like a thick bag' : 'soft and sticky']], note: th < .1 ? 'Very thin: it will tear when you peel it. Use more starch or a smaller tray.' : th > 1.5 ? 'Very thick: it may take a week to dry, and can go mouldy.' : '' }; },
    do: ['Mix everything in a pan while it is cold, until there are no lumps.', 'Heat it gently, stirring all the time. At about 65 to 80 °C it turns clear and thick. Take it off the heat.', 'Spread it evenly on a tray covered with baking paper or smooth plastic.', 'Leave it to dry for 2 to 4 days in moving air.', 'Peel it off. Cut strips of the same size and hang weights on them to test how strong they are.', 'Change only the glycerol, make it again, and compare. Bury a piece in soil and see how fast it breaks down.'],
    safe: ['The hot mixture sticks and burns. Use a long spoon and ask an adult to help at the stove.', 'It is not for keeping food in, and it softens in water.'] },
  plate: { t: 'Copper plating', by: 'At the object: Cu²⁺ + 2e⁻ → Cu',
    f: [['i', 'Current', 'A', .01, 5, .01, .2], ['min', 'Time', 'minutes', 1, 600, 1, 30], ['ar', 'Surface of the object, all sides', 'cm²', 1, 500, 1, 12]],
    work: v => { const m = v.i * v.min * 60 / (2 * 96485) * 63.55, th = m / 8.96 / v.ar * 1e4, j = v.i / v.ar * 1000; return { ok: true, th, main: `${n1(m * 1000, 0)} mg of copper`, use: [['Copper sulfate crystals', '50 g in 250 cm³ of water'], ['A strip of clean copper, joined to +', '1'], ['The object (brass or nickel), joined to −', '1'], ['Battery or power supply with a variable resistor', '1.5 to 3 V']],
      out: [['The copper layer is', n1(th, 1) + ' thousandths of a mm thick'], ['The copper strip loses', n1(m * 1000, 0) + ' mg'], ['Current for each cm²', n1(j) + ' mA']], note: j > 40 ? 'Too much current for this surface: the copper comes out dark and powdery. Stay between 5 and 30 mA for each cm².' : j < 3 ? 'A very small current gives a smooth layer, but slowly.' : '' }; },
    do: ['Rub the object with fine sandpaper, wash it and do not touch it again: grease stops the copper from sticking.', 'Weigh the dry object and the copper strip.', 'Dissolve the copper sulfate. Hang the object and the strip in it, not touching.', 'Join the strip to + and the object to −. Set the current and start the clock.', 'Turn the object round half way through, so both sides are covered.', 'Take it out, rinse it, dry it and weigh it again. Compare the gain with what you planned.'],
    safe: ['Copper sulfate harms you if swallowed and stains skin. Wear goggles and gloves and wash your hands.', 'Never pour it down the sink or on the ground: it kills water life. Keep it in a labelled bottle and use it again.', 'Use batteries or a low-voltage supply only, never the mains. Do not use iron or steel: copper falls on it as a loose powder.'] }
};
const goodProd = p => { if (!p || typeof p !== 'object' || !Object.hasOwn(PRODUCTS, p.kind)) return null; const v = {}, src = p.v && typeof p.v === 'object' ? p.v : {};
  PRODUCTS[p.kind].f.forEach(f => { if (Array.isArray(f[3])) v[f[0]] = f[3].some(o => o[0] === src[f[0]]) ? src[f[0]] : f[4]; else { const x = src[f[0]] == null || src[f[0]] === '' ? NaN : +src[f[0]]; v[f[0]] = isFinite(x) ? clamp(x, f[3], f[4]) : f[6]; } });
  return { kind: p.kind, name: typeof p.name === 'string' ? p.name.slice(0, 40) : '', v }; };
const mixHex = list => { const all = list.reduce((s, l) => s + l[1], 0) || 1, ch = [1, 3, 5].map(i => Math.round(list.reduce((s, [h, k]) => s + parseInt(h.slice(i, i + 2), 16) * k, 0) / all)); return ch; };
// The picture of what is being made
function drawProduct(c, w, h, p, r, t) {
  const css = (a, k = 1, o = 1) => `rgba(${a.map(x => Math.round(clamp(x * k, 0, 255))).join()},${o})`, U = Math.min(w / 560, h / 400), cx = w / 2, cy = h / 2 + 16;
  const poly = (pts, f) => { c.beginPath(); pts.forEach((q, i) => i ? c.lineTo(...q) : c.moveTo(...q)); c.closePath(); c.fillStyle = f; c.fill(); c.strokeStyle = 'rgba(0,0,0,.18)'; c.lineWidth = 1; c.stroke(); };
  c.save(); c.textAlign = 'center';
  if (p.kind === 'soap') { const col = mixHex([['#fffaf0', 400], ...OILS.map(o => [o[3], p.v[o[0]]])]), n = Math.min(r.bars, 12), per = n > 6 ? 4 : 3, k = clamp(Math.cbrt(p.v.bar / 100), .6, 1.3) * (n > 6 ? .8 : 1), bw = 118 * U * k, bh = 38 * U * k, d = 34 * U * k, rows = Math.ceil(n / per);
    for (let i = 0; i < n; i++) { const row = Math.floor(i / per), inRow = Math.min(per, n - row * per), x = cx + (i % per - (inRow - 1) / 2) * (bw + d + 8 * U) - bw / 2 - d / 2, y = cy + (row - (rows - 1) / 2) * (bh + d + 24 * U);
      poly([[x, y], [x + bw, y], [x + bw, y + bh], [x, y + bh]], css(col, .9)); poly([[x, y], [x + d, y - d * .7], [x + bw + d, y - d * .7], [x + bw, y]], css(col, 1.03)); poly([[x + bw, y], [x + bw + d, y - d * .7], [x + bw + d, y + bh - d * .7], [x + bw, y + bh]], css(col, .74));
      c.fillStyle = css(col, .55); c.font = `600 ${Math.max(9, 14 * U * k)}px system-ui`; c.fillText((p.name || 'SOAP').slice(0, 14), x + bw / 2, y + bh / 2 + 5 * U, bw - 8); }
    if (r.bars > 12) { c.fillStyle = T.mut; c.font = '13px system-ui'; c.fillText(`and ${r.bars - 12} more`, cx, h - 16); } }
  else if (p.kind === 'scent') { const bx = cx - 100 * U, by = cy - 40 * U, bw = 200 * U, bh = 160 * U; c.fillStyle = 'rgba(90,160,230,.28)'; c.fillRect(bx, by + 30 * U, bw, bh - 30 * U); c.strokeStyle = T.mut; c.lineWidth = 3; c.beginPath(); c.moveTo(bx, by - 8 * U); c.lineTo(bx, by + bh); c.lineTo(bx + bw, by + bh); c.lineTo(bx + bw, by - 8 * U); c.stroke();
    const tw = 44 * U, ty = by - 90 * U, tb = by + bh - 16 * U, full = clamp((p.v.acid * (1 + p.v.more)) / 25, .12, .75), top = tb - (tb - ty) * full; const tube = y => { c.beginPath(); c.moveTo(cx - tw / 2, y); c.lineTo(cx - tw / 2, tb - tw / 2); c.arc(cx, tb - tw / 2, tw / 2, Math.PI, 0, true); c.lineTo(cx + tw / 2, y); };
    tube(top); c.closePath(); c.fillStyle = 'rgba(245,190,70,.55)'; c.fill(); tube(ty); c.stroke(); c.fillStyle = 'rgba(255,240,170,.95)'; c.fillRect(cx - tw / 2 + 2, top, tw - 4, (tb - top) * .3);
    c.fillStyle = T.mut; for (let i = 0; i < 6; i++) { const q = (t * .25 + i / 6) % 1; c.globalAlpha = (1 - q) * .35; c.beginPath(); c.arc(cx + Math.sin(q * 9 + i) * 14 * U, ty - q * 60 * U, (5 + 9 * q) * U, 0, 7); c.fill(); } c.globalAlpha = 1; c.font = '13px system-ui'; c.fillText('hot water, no flame', cx, by + bh + 20 * U); c.textAlign = 'left'; c.fillText('ester floats on top', bx + bw + 10, top + 14, w - bx - bw - 14); }
  else if (p.kind === 'plastic') { const sag = clamp(r.soft, 0, 8) * 9 * U, W = 260 * U, D = 90 * U, th = clamp(r.th * 14, 2, 22) * U, N = 24, up = [], lo = []; for (let i = 0; i <= N; i++) { const u = i / N, y = cy - 30 * U + Math.sin(u * Math.PI) * sag + Math.sin(u * 6 + t) * r.soft * .25 * U; up.push([cx - W / 2 + u * W - D / 2, y + D / 2]); lo.push([cx - W / 2 + u * W + D / 2, y - D / 2]); }
    poly([...up, ...lo.slice().reverse()], 'rgba(226,214,170,.78)'); poly([...up, ...up.slice().reverse().map(q => [q[0], q[1] + th])], 'rgba(190,172,120,.95)'); c.fillStyle = T.mut; c.font = '13px system-ui'; c.fillText(r.soft < 1.5 ? 'stiff: it cracks if you bend it' : r.soft <= 4 ? 'bends without breaking' : 'soft and sticky', cx, cy + 90 * U + sag * .4); }
  else { const bx = cx - 130 * U, by = cy - 40 * U, bw = 260 * U, bh = 170 * U; c.fillStyle = 'rgba(30,120,220,.38)'; c.fillRect(bx, by + 22 * U, bw, bh - 22 * U); c.strokeStyle = T.mut; c.lineWidth = 3; c.beginPath(); c.moveTo(bx, by); c.lineTo(bx, by + bh); c.lineTo(bx + bw, by + bh); c.lineTo(bx + bw, by); c.stroke();
    const xa = cx - 74 * U, xk = cx + 74 * U, yt = by - 70 * U; c.strokeStyle = '#d64535'; c.lineWidth = 2.5; c.beginPath(); c.moveTo(xa, by + 30 * U); c.lineTo(xa, yt); c.lineTo(cx - 30 * U, yt); c.stroke(); c.strokeStyle = T.ink; c.beginPath(); c.moveTo(xk, by + 40 * U); c.lineTo(xk, yt); c.lineTo(cx + 30 * U, yt); c.stroke();
    c.fillStyle = '#20262f'; c.fillRect(cx - 30 * U, yt - 14 * U, 60 * U, 28 * U); c.fillStyle = '#d9822b'; c.fillRect(cx - 30 * U, yt - 14 * U, 16 * U, 28 * U); c.fillStyle = '#fff'; c.font = `bold ${14 * U}px system-ui`; c.fillText('+', cx - 22 * U, yt + 5 * U); c.fillText('−', cx + 20 * U, yt + 5 * U);
    c.fillStyle = '#b5652a'; c.fillRect(xa - 13 * U, by + 30 * U, 26 * U, 110 * U); const q = clamp(r.th / 8, .12, 1), kc = [200, 178, 92].map((a, i) => Math.round(a + ([184, 98, 44][i] - a) * q)); c.strokeStyle = c.fillStyle = `rgb(${kc})`; c.lineWidth = 9 * U; c.beginPath(); c.arc(xk, by + 56 * U, 17 * U, 0, 7); c.stroke(); c.fillRect(xk - 5 * U, by + 72 * U, 10 * U, 66 * U); c.fillRect(xk, by + 112 * U, 18 * U, 8 * U); c.fillRect(xk, by + 126 * U, 14 * U, 8 * U);
    c.fillStyle = '#c8743a'; for (let i = 0; i < 7; i++) { const z = (t * .12 + i / 7) % 1; c.beginPath(); c.arc(xa + 18 * U + z * (xk - xa - 40 * U), by + (50 + 12 * i) * U + Math.sin(z * 7 + i) * 5 * U, 3 * U, 0, 7); c.fill(); }
    c.fillStyle = T.mut; c.font = '12px system-ui'; c.fillText('copper strip', xa, by + bh + 18 * U); c.fillText('object', xk, by + bh + 18 * U); }
  c.fillStyle = T.ink; c.textAlign = 'left'; c.font = 'bold 16px system-ui'; c.fillText(p.name || PRODUCTS[p.kind].t, 14, 26); c.font = '13px system-ui'; c.fillStyle = T.mut; c.fillText(r.ok ? r.main : 'Put in some oil to start', 14, 46); c.restore();
}
STEM.labProducts = PRODUCTS; // used by the tests
// A molecule, route or note that came with an opened project: only known shapes and plain words are kept
const goodMol = m => { m = m && typeof m === 'object' ? m : {}; const ring = !!m.ring, n = clamp(Math.round(+m.n) || 4, ring ? 3 : 1, ring ? 8 : 10), b = m.bond || {};
  return { n, ...(ring ? { ring: true } : {}), ...(m.acid && !ring ? { acid: true } : {}), bond: { t: [1, 2, 3].includes(+b.t) ? +b.t : 1, pos: clamp(Math.round(+b.pos) || 1, 1, Math.max(1, ring ? n : n - 1)) }, subs: (Array.isArray(m.subs) ? m.subs : []).filter(s => s && Object.hasOwn(GROUPS, s.g) && +s.pos >= 1 && +s.pos <= n).slice(0, 20).map(s => ({ pos: Math.round(+s.pos), g: s.g })) }; };
const plain = (o, keys) => Object.fromEntries(keys.map(k => [k, typeof o[k] === 'string' ? o[k].slice(0, 300) : '']));
STEM.chem = { analyse, reactions, readEq };
SIMS.push({ id: 'molecule-studio', subject: 'chemistry', position: 10, title: 'Synthesis studio: plan a route and work out the amounts', level: 'Grade 10–12',
  blurb: 'Build chains and rings, alkenes, alkynes, alcohols and acids; get the IUPAC name, formula and mass. Then work like a chemist: follow a reaction to its product, build a synthesis route step by step, and work out the amounts — moles, the limiting reagent, the yield you could get and the atom economy. Save the route as a project and download the lab plan.',
  mount(el) {
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ views: ['Formula', 'Ball and stick', 'Make a product'], aria: 'Drawing of the molecule, or of the product you are making', panel: `
      <div class="ppart" style="display:none;gap:12px"></div><div class="mpart" style="display:grid;gap:12px">
      <div class="molname"><small>IUPAC name</small><b class="o-name">–</b><span class="o-form"></span></div>
      <label><b>Shape</b><select class="shape"><option value="chain">Chain (straight or branched)</option><option value="ring">Ring (cyclo-)</option><option value="acid">Carboxylic acid (–COOH on carbon 1)</option></select></label>
      <div class="grid2"><label><b>Carbons in the main chain</b><input type="number" class="cn" min="1" max="10" value="4"></label>
      <label><b>Bond</b><select class="bt"><option value="1">All single (alkane)</option><option value="2">One double C=C (alkene)</option><option value="3">One triple C≡C (alkyne)</option></select></label></div>
      <label class="bpw"><b>Position of the double/triple bond: after carbon</b><input type="number" class="bp" min="1" max="9" value="1"></label>
      <div><b class="flabel">Add a group</b><div class="grid2"><label>Group<select class="sg">${Object.entries(GROUPS).map(([k, g]) => `<option value="${k}">${g.label} (${g.name === 'hydroxy' ? 'alcohol OH' : g.name})</option>`).join('')}</select></label><label>On carbon<input type="number" class="sp" min="1" max="10" value="2"></label></div>
        <div class="row tight" style="margin-top:6px"><button type="button" class="btn ghost sm addg">Add group</button><button type="button" class="btn ghost sm clrg">Remove all groups</button></div><div class="chips subl"></div></div>
      <div class="row tight presets"><span class="note">Try:</span><button type="button" class="btn ghost sm" data-m="methane">Methane</button><button type="button" class="btn ghost sm" data-m="ethene">Ethene</button><button type="button" class="btn ghost sm" data-m="iso">2-methylpropane</button><button type="button" class="btn ghost sm" data-m="ethanol">Ethanol</button><button type="button" class="btn ghost sm" data-m="cyclohexane">Cyclohexane</button><button type="button" class="btn ghost sm" data-m="cyclohexene">Cyclohexene</button><button type="button" class="btn ghost sm" data-m="acetic">Ethanoic acid</button><button type="button" class="btn ghost sm" data-m="octane">Octane</button></div>
      <div class="stats"><div class="stat"><small>Formula</small><b class="o-f">–</b></div><div class="stat"><small>Molar mass</small><b class="o-m">–</b></div><div class="stat"><small>Family</small><b class="o-fam">–</b></div><div class="stat"><small>Condensed</small><b class="o-c" style="font-size:14px;white-space:normal">–</b></div></div>
      <div class="row"><button type="button" class="btn ghost rec">Record molecule</button></div></div>`, extra: `<div class="rboard"><div class="out routebox"></div><div class="row between"><h4>Reaction board: what can this molecule do?</h4><span class="note">Pin ideas to your brainstorm board, then save it as a project.</span></div><div class="rcards"></div><div class="pinned"></div></div>` });
    let lightUp = () => {}, m = { n: 4, bond: { t: 1, pos: 1 }, subs: [] }, view = 0, pins = [], an = null, route = [], bestAE = 0, didCalc = false, prod = null, worked = null, sheet = false;
    kit.views(el, ['Formula', 'Ball and stick', 'Make a product'], v => { view = v; const on = v === 2; $('.ppart', el).style.display = on ? 'grid' : 'none'; $('.mpart', el).style.display = on ? 'none' : 'grid'; $('.rboard', el).style.display = on ? 'none' : ''; if (on) { if (!prod) prod = goodProd({ kind: 'soap' }); making(); STEM.markTried('molecule-studio'); } });
    const showView = i => el.querySelectorAll('.kviews button')[i].click();
    const making = () => { const P = PRODUCTS[prod.kind], box = $('.ppart', el);
      box.innerHTML = `<label><b>What I want to make</b><select class="pk">${Object.entries(PRODUCTS).map(([k, x]) => `<option value="${k}" ${k === prod.kind ? 'selected' : ''}>${E(x.t)}</option>`).join('')}</select></label>
        <p class="mathbox">${E(P.by)}</p><label><b>What I call it</b><input class="pn" maxlength="40" value="${E(prod.name)}" placeholder="A name for your product"></label>
        <div class="grid2">${P.f.map(f => Array.isArray(f[3]) ? `<label style="grid-column:1/-1"><b>${E(f[1])}</b><select data-k="${f[0]}">${f[3].map(o => `<option value="${o[0]}" ${o[0] === prod.v[f[0]] ? 'selected' : ''}>${E(o[1])}</option>`).join('')}</select></label>` : `<label><b>${E(f[1])} (${E(f[2])})</b><input type="number" data-k="${f[0]}" min="${f[3]}" max="${f[4]}" step="${f[5]}" value="${prod.v[f[0]]}"></label>`).join('')}</div>
        <div class="pout" style="display:grid;gap:12px"></div>`;
      $('.pk', box).onchange = e => { prod = goodProd({ kind: e.target.value, name: prod.name }); making(); };
      $('.pn', box).oninput = e => { prod.name = e.target.value; };
      box.querySelectorAll('[data-k]').forEach(i => { i.oninput = () => { prod = goodProd({ ...prod, v: { ...prod.v, [i.dataset.k]: i.value } }); outcome(); }; if (i.type === 'number') i.onchange = () => { i.value = prod.v[i.dataset.k]; }; });
      outcome(); };
    const outcome = () => { const P = PRODUCTS[prod.kind], r = worked = P.work(prod.v), rows = a => a.map(([k, x]) => `<tr><td style="white-space:normal">${E(k)}</td><td style="white-space:normal"><b>${E(x)}</b></td></tr>`).join('');
      $('.pout', el).innerHTML = `<div><b class="flabel">You need</b><table class="ktable"><tbody>${rows(r.use)}</tbody></table></div><div><b class="flabel">You get</b><table class="ktable"><tbody>${rows([['Makes', r.ok ? r.main : 'nothing yet'], ...r.out])}</tbody></table>${r.note ? `<p class="note"><b>Think about it:</b> ${E(r.note)}</p>` : ''}</div>
        <div><b class="flabel">Stay safe</b><ul style="margin:4px 0 0;padding-left:20px">${P.safe.map(x => `<li>${E(x)}</li>`).join('')}</ul></div><div><b class="flabel">What to do</b><ol style="margin:4px 0 0;padding-left:20px">${P.do.map(x => `<li>${E(x)}</li>`).join('')}</ol></div>
        <div class="row"><button type="button" class="btn y psheet">Download my lab sheet</button></div>`;
      $('.psheet', el).onclick = () => { if (!r.ok) { STEM.ui.toast('Put in the amounts first'); return; } sheet = true; const line = a => a.map(([k, x]) => `  ${k}: ${x}`).join('\n');
        STEM.ui.download('lab-sheet.txt', `${(prod.name || P.t).toUpperCase()}\n${P.t}: ${P.by}\n\nSTAY SAFE\n${P.safe.map(x => '  ! ' + x).join('\n')}\n\nYOU NEED\n${line(r.use)}\n\nYOU GET\n${line([['Makes', r.main], ...r.out])}\n\nWHAT TO DO\n${P.do.map((x, i) => `  ${i + 1}. ${x}`).join('\n')}\n\nWHAT REALLY HAPPENED\n  I made: ______________   It weighed: ______________\n  What I would change next time: ____________________________\n`, 'text/plain'); }; };
    const log = kit.logger(el, ['Name', 'Formula', 'Molar mass (g/mol)', 'Family'], { name: 'molecules' });
    $('.rec', el).onclick = () => { if (an.errs.length) { STEM.ui.toast('Fix the molecule first'); return; } log.add([an.name, an.formula, an.mass.toFixed(2), an.family]); };
    const seen = { comb5: false, br2: false };
    const mis = kit.missions(el, [
      { id: 'branch', title: 'Build and name a molecule with 2 or more branches or groups', hint: 'For example 2,3-dimethylbutane. Check: is the main chain really the longest?', check: () => !an.errs.length && m.subs.length >= 2 },
      { id: 'comb', title: 'Balance the combustion of an alkane with 5 or more carbons', hint: 'Build it, then open “Complete combustion” on the reaction board.', check: () => seen.comb5 },
      { id: 'br2', title: 'Do the bromine water test on an alkene', hint: 'Build an alkene, then use the bromine water reaction.', check: () => seen.br2 },
      { id: 'route2', title: 'Plan a synthesis route of two steps or more', hint: 'Open a reaction and press “Follow this step”. The product becomes your new molecule, and you can react it again. The route builds up above the board.', check: () => route.length >= 2 },
      { id: 'calc', title: 'Work out a yield: how much product would you really get?', hint: 'Open a reaction, then “Work out the amounts”. Put in the mass you start with and the percentage yield.', check: () => didCalc },
      { id: 'ae', title: 'Find a reaction with an atom economy of 80% or more', hint: 'Atom economy asks how much of the mass you put in ends up in the product you want. Addition reactions waste nothing; burning and substitution waste a lot.', check: () => bestAE >= 80 },
      { id: 'make', title: 'Plan a real product: set the amounts and download your lab sheet', hint: 'Choose “Make a product” above the picture. Read “Stay safe” before anything else.', check: () => sheet }
    ], 'molecule-studio');
    kit.projects(el, { kind: 'molecule', defaultTitle: 'My synthesis route',
      getData: () => ({ m, pins, route, ...(prod ? { product: prod, view } : {}) }),
      setData: d => { d = d && typeof d === 'object' ? d : {}; const list = a => (Array.isArray(a) ? a : []).filter(x => x && typeof x === 'object').slice(0, 60); m = goodMol(d.m); pins = list(d.pins).map(p => plain(p, ['title', 'eq', 'note'])); route = list(d.route).map(r => ({ ...plain(r, ['from', 'fromF', 'title', 'cond', 'eq', 'to', 'toF']), m: goodMol(r.m) })); prod = goodProd(d.product); sync(); showView(prod && d.view === 2 ? 2 : view === 2 ? 0 : view); },
      describe: () => view === 2 && prod ? `${prod.name ? prod.name + ': ' : ''}${PRODUCTS[prod.kind].t.toLowerCase()}, planned to make ${worked && worked.ok ? worked.main : 'nothing yet'}.` : `${an.name}${route.length ? `, reached in ${route.length} step${route.length > 1 ? 's' : ''} from ${route[0].from}` : ''}: ${pins.length} reactions pinned.` });
    const PRE = { methane: { n: 1, bond: { t: 1, pos: 1 }, subs: [] }, ethene: { n: 2, bond: { t: 2, pos: 1 }, subs: [] }, iso: { n: 3, bond: { t: 1, pos: 1 }, subs: [{ pos: 2, g: 'methyl' }] }, ethanol: { n: 2, bond: { t: 1, pos: 1 }, subs: [{ pos: 1, g: 'OH' }] }, octane: { n: 8, bond: { t: 1, pos: 1 }, subs: [] }, cyclohexane: { n: 6, ring: true, bond: { t: 1, pos: 1 }, subs: [] }, cyclohexene: { n: 6, ring: true, bond: { t: 2, pos: 1 }, subs: [] }, acetic: { n: 2, acid: true, bond: { t: 1, pos: 1 }, subs: [] } };
    el.querySelectorAll('.presets button').forEach(b => b.onclick = () => { m = clone(PRE[b.dataset.m]); sync(); });
    const read = () => { const sh = $('.shape', el).value; m.ring = sh === 'ring'; m.acid = sh === 'acid';
      m.n = clamp(Math.round(+$('.cn', el).value || 1), m.ring ? 3 : 1, m.ring ? 8 : 10);
      m.bond = { t: m.ring && +$('.bt', el).value === 3 ? 2 : +$('.bt', el).value, pos: clamp(Math.round(+$('.bp', el).value || 1), m.acid && m.n > 2 ? 2 : 1, Math.max(1, m.ring ? m.n : m.n - 1)) };
      m.subs = m.subs.filter(s => s.pos <= m.n); sync(); };
    ['shape', 'cn', 'bt', 'bp'].forEach(k => $('.' + k, el).addEventListener('change', read));
    $('.addg', el).onclick = () => { const pos = clamp(Math.round(+$('.sp', el).value || 1), 1, m.n); m.subs.push({ pos, g: $('.sg', el).value }); sync(); STEM.markTried('molecule-studio'); };
    $('.clrg', el).onclick = () => { m.subs = []; sync(); };
    function sync() {
      $('.shape', el).value = m.ring ? 'ring' : m.acid ? 'acid' : 'chain'; $('.cn', el).min = m.ring ? 3 : 1; $('.cn', el).max = m.ring ? 8 : 10;
      $('.bt', el).querySelector('option[value="3"]').disabled = !!m.ring;
      $('.cn', el).value = m.n; $('.bt', el).value = m.bond.t; $('.bp', el).value = m.bond.pos; $('.bp', el).max = Math.max(1, m.ring ? m.n : m.n - 1); $('.sp', el).max = m.n; $('.bpw', el).hidden = m.bond.t === 1;
      an = analyse(m);
      $('.subl', el).innerHTML = m.subs.map((s, i) => `<button type="button" data-i="${i}" title="Remove">${GROUPS[s.g].label} on C${s.pos} ✕</button>`).join('');
      el.querySelectorAll('.subl button').forEach(b => b.onclick = () => { m.subs.splice(+b.dataset.i, 1); sync(); });
      $('.o-name', el).textContent = an.name; $('.o-form', el).textContent = an.errs.length ? '' : `${an.formula} · ${an.mass.toFixed(2)} g/mol`;
      $('.o-f', el).textContent = an.formula; $('.o-m', el).textContent = an.mass.toFixed(2) + ' g/mol'; $('.o-fam', el).textContent = an.family; $('.o-c', el).textContent = an.condensed;
      kit.warn(el, an.errs.length ? '<b>Not a real molecule yet:</b> ' + E(an.errs[0]) : null);
      // reaction cards
      const R = an.errs.length ? [] : reactions(m, an);
      $('.rcards', el).innerHTML = R.map((r, i) => { const q = readEq(r.eq), ae = q && !/comb/.test(r.id) ? atomEconomy(q) : null;   // nobody burns a fuel for its carbon dioxide
        return `<details class="rcard" data-i="${i}"><summary><b>${E(r.title)}</b><span class="badge soft">${E(r.type)}</span>${ae != null ? `<span class="badge soft" title="How much of the mass you put in ends up in the product you want">${ae.toFixed(0)}% atom economy</span>` : ''}</summary>
        <p class="mathbox">${E(r.eq)}${q && !q.balanced ? ' <span class="badge bad">not balanced</span>' : ''}</p><p><b>In words:</b> ${E(r.names)}</p><p><b>Conditions:</b> ${E(r.cond)}</p><p><b>You would see:</b> ${E(r.see)}</p>
        ${q ? `<details class="out calcbox" data-i="${i}"><summary><b>Work out the amounts</b><small>moles, limiting reagent, yield</small></summary>
          <div class="grid3"><label><b>${E(q.L[0].formula)} to start with (g)</b><input type="number" class="cm" min="0" step="any" value="10"></label>
          ${q.L[1] ? `<label><b>${E(q.L[1].formula)} available (${isGas(q.L[1]) ? 'dm³ at room temperature' : 'g'})</b><input type="number" class="co" min="0" step="any" placeholder="plenty"></label>` : ''}
          <label><b>Yield you really get (%)</b><input type="number" class="cy" min="1" max="100" step="any" value="70"></label></div>
          <div class="cout"></div></details>` : ''}
        <div class="row tight">${r.p ? `<button type="button" class="btn ghost sm use" data-i="${i}">Follow this step</button>` : ''}<button type="button" class="btn ghost sm pin" data-i="${i}">📌 Pin to my board</button></div></details>`; }).join('') || '<p class="empty">Fix the molecule to see its reactions.</p>';
      el.querySelectorAll('.calcbox').forEach(d => { const r = R[+d.dataset.i], q = readEq(r.eq);
        const burn = /comb/.test(r.id), run = e => { if (e) didCalc = true; if (!burn) bestAE = Math.max(bestAE, atomEconomy(q) || 0); $('.cout', d).innerHTML = calcHTML(q, burn, +$('.cm', d).value || 0, $('.co', d) && $('.co', d).value !== '' ? +$('.co', d).value : null, clamp(+$('.cy', d).value || 100, 1, 100)); };
        d.querySelectorAll('input').forEach(i => i.oninput = run); d.addEventListener('toggle', e => { e.stopPropagation(); if (d.open) run(); }); });
      el.querySelectorAll('.rcard').forEach(d => d.addEventListener('toggle', () => { if (!d.open) return; const r = R[+d.dataset.i]; if (r.id === 'comb' && an.family === 'alkane' && m.n >= 5) seen.comb5 = true; if (r.id === 'br2' && m.bond.t === 2) seen.br2 = true; }));
      el.querySelectorAll('.use').forEach(b => b.onclick = () => { const r = R[+b.dataset.i]; if (r.id === 'br2' && m.bond.t === 2) seen.br2 = true;
        if (route.length && route[route.length - 1].to !== an.name) { route = []; STEM.ui.toast('This molecule did not come from the last step, so a new route starts here'); }
        route.push({ m: clone(m), from: an.name, fromF: an.formula, title: r.title, cond: r.cond, eq: r.eq, to: r.p.name, toF: r.p.formula });
        m = clone(r.p.m); sync(); STEM.ui.toast('Step added: ' + r.p.name); });
      el.querySelectorAll('.pin').forEach(b => b.onclick = () => { const r = R[+b.dataset.i]; pins.push({ title: `${an.name}: ${r.title}`, eq: r.eq, note: '' }); drawPins(); STEM.ui.toast('Pinned'); });
      drawPins(); drawRoute();
    }
    function drawRoute() { const box = $('.routebox', el); if (!box) return;
      if (!route.length) { box.innerHTML = `<p class="note"><b>Synthesis route.</b> Open a reaction below and press “Follow this step”: its product becomes your molecule, and the route builds up here — the way a chemist plans how to make something.</p>`; return; }
      box.innerHTML = `<div class="row between"><h4 style="margin:0">Synthesis route: ${E(route[0].from)} → ${E(route[route.length - 1].to)}</h4>
        <span class="row tight"><button type="button" class="btn ghost sm rback">Undo the last step</button><button type="button" class="btn ghost sm rclr">Start again</button><button type="button" class="btn ghost sm rdl">Lab plan (CSV)</button></span></div>
        <ol class="pinlist">${route.map((r, i) => `<li><b>Step ${i + 1}: ${E(r.title)}</b><div class="mathbox">${E(r.eq)}</div><small class="muted">${E(r.from)} → ${E(r.to)} · ${E(r.cond)}</small></li>`).join('')}</ol>`;
      $('.rback', box).onclick = () => { const last = route.pop(); if (last && last.m) m = clone(last.m); sync(); };
      $('.rclr', box).onclick = async () => { if (await STEM.ui.confirm('Clear the whole route? The molecule on the screen stays.', 'Clear')) { route = []; drawRoute(); } };
      $('.rdl', box).onclick = () => STEM.ui.download('lab-plan.csv', [['Step', 'Reaction', 'Starting material', 'Product', 'Equation', 'Conditions'],
        ...route.map((r, i) => [i + 1, r.title, r.from, r.to, r.eq, r.cond].map(v => `"${String(v).replace(/"/g, '""')}"`))].map(r => r.join(',')).join('\n'), 'text/csv');
    };
    function drawPins() { const box = $('.pinned', el); box.innerHTML = pins.length ? `<h4>My brainstorm board (${pins.length})</h4><ol class="pinlist">${pins.map((p, i) => `<li><div><b>${E(p.title)}</b><div class="mathbox">${E(p.eq)}</div><input class="pnote" data-i="${i}" maxlength="200" placeholder="My note: why is this useful?" value="${E(p.note)}"></div><button type="button" class="btn ghost sm unpin" data-i="${i}" aria-label="Remove">✕</button></li>`).join('')}</ol>` : '';
      box.querySelectorAll('.pnote').forEach(i => i.oninput = () => { pins[+i.dataset.i].note = i.value; });
      box.querySelectorAll('.unpin').forEach(b => b.onclick = () => { pins.splice(+b.dataset.i, 1); drawPins(); }); };
    sync();
    const COL = { C: '#2b2b2b', H: '#f4f4f4', O: '#e5483a', F: '#9acd32', Cl: '#2c9a59', Br: '#8b2e16', I: '#7a4fd6' };
    let t = 0;
    // the workbench: the shapes, bonds and groups as tiles; the lists they stand for stay behind them
    { const q = c => $(c, el), btn = (t, go) => { const b = document.createElement('button'); b.type = 'button'; b.textContent = t; b.onclick = go; return b; }, put = (c, v) => { const i = q(c); i.value = v; i.dispatchEvent(new Event('change', { bubbles: true })); };
      const ring = '<svg viewBox="0 0 32 32" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" aria-hidden="true"><path d="M16 4l10.4 6v12L16 28 5.6 22V10z"/></svg>', chain = '<svg viewBox="0 0 32 32" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d="M3 20l8.5-8 8.5 8 8.5-8"/></svg>', tx = s => `<b>${s}</b>`;
      const shape = [['chain', 'Chain', chain], ['ring', 'Ring', ring], ['acid', 'Acid', tx('COOH')]].map(([v, n, p]) => [Object.assign(btn(n, () => put('.shape', v)), { __on: () => q('.shape').value === v }), p]);
      const bond = [['1', 'Single', tx('C–C')], ['2', 'Double', tx('C=C')], ['3', 'Triple', tx('C≡C')]].map(([v, n, p]) => [Object.assign(btn(n, () => put('.bt', v)), { __on: () => String(m.bond.t) === v }), p]);
      const grp = Object.entries(GROUPS).map(([k, g]) => { const b = btn(g.name === 'hydroxy' ? 'alcohol' : g.name, () => { q('.sg').value = k; q('.addg').click(); }); b.dataset.g = k; return [b, tx(g.label)]; });
      const start = q('.presets'), sgBox = q('.sg').closest('.grid2'), row = q('.rec').parentNode; start.classList.add('ktool'); start.querySelector('.note').remove();
      const B = kit.bench(el, { shelf: [['Skeleton', shape], ['Bonds', bond], ['Groups to add', grp]], start: { label: 'Start from…', groups: [['Molecules', start]] }, more: [q('.rec')] });
      row.remove(); q('.shape').closest('label').hidden = true; q('.bt').closest('label').hidden = true; q('.sg').closest('label').hidden = true; q('.addg').hidden = true; q('.cn').closest('.grid2').classList.remove('grid2'); sgBox.classList.remove('grid2');
      const lit = () => { [...shape, ...bond].forEach(([b]) => { const on = b.__on(); if (b.__lit !== on) { b.__lit = on; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on); } }); B.hide(view === 2); }; lightUp = lit; }
    return { frame(dt) {
      lightUp();
      mis.check({}); t += dt;
      const cv = $('.fig canvas', el), { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      if (view === 2 && prod && worked) { drawProduct(c, w, h, prod, worked, t); return; }
      if (an.errs.length) { c.fillStyle = T.mut; c.font = '15px system-ui'; c.textAlign = 'center'; c.fillText('Change the molecule: one carbon has too many bonds.', w / 2, h / 2); }
      const n = m.n, ball = view === 1, ring = !!m.ring && n >= 3, gap = clamp((w - 160) / Math.max(1, n - 1), 56, ball ? 120 : 100), x0 = w / 2 - gap * (n - 1) / 2 + (m.acid ? 30 : 0), y0 = h / 2;
      const atoms = [], bonds = [], RR = ring ? clamp(Math.min(w, h) * 0.24, 50, 120) : 0;
      for (let i = 1; i <= n; i++) {
        if (ring) { const t = -Math.PI / 2 + (i - 1) / n * Math.PI * 2; atoms.push({ el: 'C', x: w / 2 + RR * Math.cos(t), y: h / 2 + 10 + RR * Math.sin(t), i, u: [Math.cos(t), Math.sin(t)] }); }
        else atoms.push({ el: 'C', x: x0 + (i - 1) * gap, y: y0 + (ball ? (i % 2 ? -14 : 14) : 0), i });
      }
      const C = i => atoms[i - 1];
      for (let i = 1; i < n; i++) bonds.push([C(i), C(i + 1), m.bond.t > 1 && m.bond.pos === i ? m.bond.t : 1]);
      if (ring) bonds.push([C(n), C(1), m.bond.t > 1 && m.bond.pos === n ? m.bond.t : 1]);
      if (m.acid && !an.errs.length) { const c1 = C(1), o1 = { el: 'O', x: c1.x - 10, y: c1.y - 56 }, o2 = { el: 'O', x: c1.x - 56, y: c1.y + 22 }, ho = { el: 'H', x: o2.x - 34, y: o2.y + 14 }; atoms.push(o1, o2, ho); bonds.push([c1, o1, 2], [c1, o2, 1], [o2, ho, 1]); }
      if (!an.errs.length) for (let i = 1; i <= n; i++) {
        const R = (v, a) => [v[0] * Math.cos(a) - v[1] * Math.sin(a), v[0] * Math.sin(a) + v[1] * Math.cos(a)];
        const dirs = ring ? [R(C(i).u, -0.6), R(C(i).u, 0.6), C(i).u] : m.acid && i === 1 ? [[0, 1]] : [[0, -1], [0, 1], ...(i === 1 ? [[-1, 0]] : []), ...(i === n ? [[1, 0]] : [])], used = [];
        m.subs.filter(s => s.pos === i).forEach(s => { const d = dirs.find(dd => !used.includes(dd)); if (!d) return; used.push(d); const g = GROUPS[s.g], L = 62;
          if (s.g === 'methyl' || s.g === 'ethyl') { const a = { el: 'C', x: C(i).x + d[0] * L, y: C(i).y + d[1] * L, sub: true }; atoms.push(a); bonds.push([C(i), a, 1]);
            if (s.g === 'ethyl') { const a2 = { el: 'C', x: a.x + d[0] * L, y: a.y + d[1] * L, sub: true }; atoms.push(a2); bonds.push([a, a2, 1]); a2.h = 3; a.h = 2; } else a.h = 3; }
          else if (s.g === 'OH') { const o = { el: 'O', x: C(i).x + d[0] * L, y: C(i).y + d[1] * L }; atoms.push(o); bonds.push([C(i), o, 1]); const hh = { el: 'H', x: o.x + (d[0] || 1) * 34, y: o.y + d[1] * 18 }; atoms.push(hh); bonds.push([o, hh, 1]); }
          else { const x = { el: g.X, x: C(i).x + d[0] * L, y: C(i).y + d[1] * L }; atoms.push(x); bonds.push([C(i), x, 1]); } });
        // hydrogens on the chain carbon
        let need = an.H[i]; for (const d of dirs) { if (!need) break; if (used.includes(d)) continue; used.push(d); const hh = { el: 'H', x: C(i).x + d[0] * 44, y: C(i).y + d[1] * 44 }; atoms.push(hh); bonds.push([C(i), hh, 1]); need--; }
        if (need > 0) { [[-.7, -.7], [.7, .7]].forEach(d => { if (need-- > 0) { const hh = { el: 'H', x: C(i).x + d[0] * 44, y: C(i).y + d[1] * 44 }; atoms.push(hh); bonds.push([C(i), hh, 1]); } }); }
      }
      // hydrogens on branch carbons
      atoms.filter(a => a.sub && a.h).forEach(a => { const ang = [-2.4, -0.7, 0.9, 2.5]; for (let k = 0; k < a.h; k++) { const hh = { el: 'H', x: a.x + Math.cos(ang[k]) * 34, y: a.y + Math.sin(ang[k]) * 34 }; atoms.push(hh); bonds.push([a, hh, 1]); } });
      // draw bonds
      bonds.forEach(([a, b, k]) => { const dx = b.x - a.x, dy = b.y - a.y, L = Math.hypot(dx, dy) || 1, nx = -dy / L * 4, ny = dx / L * 4; c.strokeStyle = ball ? '#8a8f99' : T.ink; c.lineWidth = ball ? 5 : 2;
        const offs = k === 1 ? [0] : k === 2 ? [-1, 1] : [-1.6, 0, 1.6]; offs.forEach(o => { c.beginPath(); c.moveTo(a.x + nx * o, a.y + ny * o); c.lineTo(b.x + nx * o, b.y + ny * o); c.stroke(); }); });
      // atoms
      atoms.forEach(a => { if (ball) { const r = a.el === 'H' ? 9 : a.el === 'C' ? 15 : 17; const gr = c.createRadialGradient(a.x - r / 3, a.y - r / 3, 2, a.x, a.y, r); gr.addColorStop(0, '#fff'); gr.addColorStop(1, COL[a.el]); c.fillStyle = gr; c.beginPath(); c.arc(a.x, a.y, r, 0, 7); c.fill(); c.strokeStyle = 'rgba(0,0,0,.25)'; c.lineWidth = 1; c.stroke(); }
        else { c.fillStyle = T.card; c.beginPath(); c.arc(a.x, a.y, 11, 0, 7); c.fill(); c.fillStyle = a.el === 'C' ? T.ink : a.el === 'H' ? T.mut : COL[a.el]; c.font = `${a.el === 'C' ? 'bold ' : ''}17px system-ui`; c.textAlign = 'center'; c.fillText(a.el, a.x, a.y + 6); } });
      if (!ball) { c.fillStyle = T.mut; c.font = '11px system-ui'; c.textAlign = 'center'; atoms.filter(a => a.i).forEach(a => c.fillText(a.i, a.x + 12, a.y - 12)); }
      c.fillStyle = T.ink; c.font = 'bold 16px system-ui'; c.textAlign = 'left'; c.fillText(an.name, 14, 26); c.font = '13px system-ui'; c.fillStyle = T.mut; c.fillText(an.errs.length ? '' : `${an.formula} · ${an.mass.toFixed(2)} g/mol · ${an.family}`, 14, 46);
    } };
  } });
})();
