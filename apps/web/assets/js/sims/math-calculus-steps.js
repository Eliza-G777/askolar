/* Mathematics: take any function apart. The student types a function; the lab splits it into parts, asks which rule each
   part needs, then puts the answers back together, for derivatives and for integrals. The graph beside it can be held:
   slide a point along the curve and its slope is plotted, or stretch the shaded area and the area so far is plotted.
   Every answer is checked against numbers before it is shown, so the lab never prints a wrong one.
   The parser and the printer are the maths studio's (STEM.mathEngine), fetched when this lab opens. */
(() => {
const { $, clamp, fit, slider, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
let M;
// ---------- small helpers on expressions (num, var, add, sub, mul, div, pow, neg, fn)
const N = v => ({ t: 'num', v }), V = n => ({ t: 'var', n }), op = (t, a, b) => ({ t, a, b }), fn = (f, a) => ({ t: 'fn', f, a });
const mul = (a, b) => op('mul', a, b), pow = (a, b) => op('pow', a, b), neg = a => ({ t: 'neg', a });
const has = n => n.t === 'var' || !!((n.a && has(n.a)) || (n.b && has(n.b)));
const F1 = { sin: Math.sin, cos: Math.cos, tan: Math.tan, exp: Math.exp, ln: Math.log, sqrt: Math.sqrt, abs: Math.abs, atan: Math.atan };
const val = (n, x) => { switch (n.t) { case 'num': return n.v; case 'var': return x; case 'neg': return -val(n.a, x); case 'fn': return F1[n.f](val(n.a, x));
  case 'add': return val(n.a, x) + val(n.b, x); case 'sub': return val(n.a, x) - val(n.b, x); case 'mul': return val(n.a, x) * val(n.b, x); case 'div': return val(n.a, x) / val(n.b, x); default: return Math.pow(val(n.a, x), val(n.b, x)); } };
const tidy = n => M.simp(M.simp(n)), is1 = n => n.t === 'num' && !n.name && Math.abs(n.v - 1) < 1e-12;
const put = (n, u) => n.t === 'var' ? u : { ...n, ...(n.a ? { a: put(n.a, u) } : {}), ...(n.b ? { b: put(n.b, u) } : {}) };
const varOf = n => n.t === 'var' ? n : (n.a && varOf(n.a)) || (n.b && varOf(n.b)) || null;
const terms = (n, s = 1) => n.t === 'add' ? [...terms(n.a, s), ...terms(n.b, s)] : n.t === 'sub' ? [...terms(n.a, s), ...terms(n.b, -s)] : n.t === 'neg' ? terms(n.a, -s) : [[s, n]];
const join = ts => ts.reduce((a, [s, n]) => a ? op(s < 0 ? 'sub' : 'add', a, n) : s < 0 ? neg(n) : n, null) || N(0);
// a product or fraction as a list of factors (one over something becomes a power of −1), and back again
const inv = f => f.t === 'num' && !f.name ? N(1 / f.v) : f.t === 'pow' && !has(f.b) ? pow(f.a, N(-val(f.b, 0))) : f.t === 'pow' ? pow(f.a, tidy(neg(f.b))) : f.t === 'fn' && f.f === 'exp' ? fn('exp', tidy(neg(f.a))) : pow(f, N(-1));
const facs = n => n.t === 'mul' ? [...facs(n.a), ...facs(n.b)] : n.t === 'neg' ? [N(-1), ...facs(n.a)] : n.t === 'div' ? [...facs(n.a), ...facs(n.b).map(inv)] : [n];
const times = fs => fs.reduce((a, b) => a ? mul(a, b) : b, null);
const prod = fs => { const low = f => f.t === 'pow' && f.b.t === 'num' && f.b.v < 0, top = times(fs.filter(f => !low(f))), bot = times(fs.filter(low).map(f => f.b.v === -1 ? f.a : f.b.v === -.5 ? fn('sqrt', f.a) : pow(f.a, N(-f.b.v)))); return bot ? op('div', top || N(1), bot) : top || N(1); };
// k·xᵖ as [k, p]; a polynomial as its list of coefficients; else null
const xpow = n => {
  if (!has(n)) return [val(n, 0), 0]; if (n.t === 'var') return [1, 1];
  if (n.t === 'neg') { const a = xpow(n.a); return a && [-a[0], a[1]]; }
  if (n.t === 'mul' || n.t === 'div') { const a = xpow(n.a), b = a && xpow(n.b); return b && (n.t === 'mul' ? [a[0] * b[0], a[1] + b[1]] : [a[0] / b[0], a[1] - b[1]]); }
  if (n.t === 'pow' && !has(n.b)) { const a = xpow(n.a), k = val(n.b, 0); return a && (Number.isInteger(k) || a[1] === 1 && a[0] > 0) ? [a[0] ** k, a[1] * k] : null; }
  if (n.t === 'fn' && n.f === 'sqrt') { const a = xpow(n.a); return a && a[0] > 0 && a[1] % 2 ? [Math.sqrt(a[0]), a[1] / 2] : null; }
  return null;
};
const xp = (p, x) => p === 0 ? N(1) : p === 1 ? x : pow(x, N(p));
const poly = n => {
  if (!has(n)) return [val(n, 0)]; const A = n.a && poly(n.a), B = n.b && poly(n.b), conv = (p, q) => { const r = Array(p.length + q.length - 1).fill(0); p.forEach((a, i) => q.forEach((b, j) => r[i + j] += a * b)); return r; };
  switch (n.t) { case 'var': return [0, 1]; case 'neg': return A && A.map(v => -v);
    case 'add': case 'sub': return A && B && Array.from({ length: Math.max(A.length, B.length) }, (_, i) => (A[i] || 0) + (n.t === 'sub' ? -1 : 1) * (B[i] || 0));
    case 'mul': return A && B && conv(A, B); case 'div': return !has(n.b) && A ? A.map(v => v / val(n.b, 0)) : null;
    case 'pow': { const k = has(n.b) ? -1 : val(n.b, 0); return A && Number.isInteger(k) && k > 0 && k <= 6 ? Array(k - 1).fill(A).reduce(conv, A) : null; } }
  return null;
};
const deg = p => { let d = p.length - 1; while (d > 0 && Math.abs(p[d]) < 1e-12) d--; return d; };
const unpoly = (p, x) => tidy(join(p.map((v, i) => [Math.sign(v), v ? mul(N(Math.abs(v)), xp(i, x)) : null]).filter(q => q[1]).reverse()));
// is a(x) = c·b(x) for every x? returns c
const SAMPLE = [0.37, 0.81, 1.43, 2.11, -0.59, -1.27, 3.3, 0.12, 5.7];
const ratioOf = (a, b) => { const q = SAMPLE.map(x => [val(a, x), val(b, x)]).filter(([p, r]) => isFinite(p) && isFinite(r) && Math.abs(r) > 1e-9).map(([p, r]) => p / r); return q.length > 2 && Math.abs(q[0]) > 1e-12 && q.every(v => Math.abs(v - q[0]) < 1e-7 * Math.max(1, Math.abs(q[0]))) ? +q[0].toPrecision(12) : null; };
// tidy an answer the way a teacher writes it: one number in front, x before functions, like terms together, no negative powers
const split = n => { const fs = facs(n), k = fs.reduce((a, f) => f.t === 'num' && !f.name ? a * f.v : a, 1), rs = fs.filter(f => f.t !== 'num' || f.name), xs = rs.filter(f => f.t !== 'num' && xpow(f) && xpow(f)[0] === 1), p = xs.reduce((a, f) => a + xpow(f)[1], 0);
  return [+k.toPrecision(13), [...rs.filter(f => f.t === 'num'), ...(xs.length && p ? [p === .5 ? fn('sqrt', varOf(xs[0])) : xp(p, varOf(xs[0]))] : []), ...rs.filter(f => f.t !== 'num' && !xs.includes(f))]]; };
const glue = (k, rs) => { if (!k) return N(0); const R = prod(rs), m = Math.abs(k), q = ratio(m) || [m, 1], by = (v, e) => v === 1 ? e : is1(e) ? N(v) : mul(N(v), e), one = R.t === 'div' ? op('div', by(q[0], R.a), by(q[1], R.b)) : q[1] === 1 ? by(q[0], R) : ['add', 'sub'].includes(R.t) || is1(R) ? by(m, R) : op('div', by(q[0], R), N(q[1])); return k < 0 ? neg(one) : one; };
const polish0 = n => {
  if (!has(n)) return n; const m = { ...n, ...(n.a ? { a: polish0(n.a) } : {}), ...(n.b ? { b: polish0(n.b) } : {}) };
  if (m.t === 'pow') return m.b.t === 'num' && m.b.v === 1 ? m.a : m.b.t === 'num' && m.b.v === .5 ? fn('sqrt', m.a) : m.b.t === 'num' && m.b.v < 0 ? glue(1, [m]) : m;
  if (['mul', 'div', 'neg'].includes(m.t)) return glue(...split(m)); if (m.t !== 'add' && m.t !== 'sub') return m;
  const like = []; terms(m).forEach(([s, t]) => { const [k, rs] = split(t), key = rs.map(M.str).sort().join('·'), old = like.find(l => l.key === key); old ? old.k += s * k : like.push({ key, k: s * k, rs }); });
  const ts = like.filter(l => Math.abs(l.k) > 1e-10), i = ts.findIndex(l => l.k > 0); if (i > 0) ts.unshift(...ts.splice(i, 1)); return join(ts.map(l => [Math.sign(l.k), glue(Math.abs(l.k), l.rs)]));
};
const polish = n => { try { const p = polish0(n); return SAMPLE.every(x => { const a = val(n, x), b = val(p, x); return !isFinite(a) || Math.abs(a - b) <= 1e-7 * Math.max(1, Math.abs(a)); }) ? p : n; } catch (e) { return n; } };
// does the slope of F equal f, at every place we can test?
const checks = (F, f) => { let ok = 0; for (const x of SAMPLE) { const h = 1e-5, d = (val(F, x + h) - val(F, x - h)) / (2 * h), v = val(f, x); if (!isFinite(d) || !isFinite(v)) continue; if (Math.abs(d - v) > 1e-4 * Math.max(1, Math.abs(v))) return false; ok++; } return ok > 1; };

// ---------- textbook writing
function ratio(v) { for (let q = 1; q <= 60; q++) { const p = v * q; if (Math.abs(p - Math.round(p)) < 1e-8) return [Math.round(p), q]; } return null; }
const nice = n => { if (n.t === 'num') { const r = !n.name && ratio(Math.abs(n.v)); if (!r || r[1] === 1) return n; const f = op('div', N(r[0]), N(r[1])); return n.v < 0 ? neg(f) : f; } return { ...n, ...(n.a ? { a: nice(n.a) } : {}), ...(n.b ? { b: nice(n.b) } : {}) }; };
const PR = { add: 1, sub: 1, neg: 1.5, mul: 2, div: 2.5, pow: 4, fn: 5, num: 6, var: 6 };
const fr = (a, b) => `<span class="mfr"><span>${a}</span><span>${b}</span></span>`;
const first = n => n.t === 'mul' ? first(n.a) : n, last = n => n.t === 'mul' ? last(n.b) : n, plain = n => n.t === 'num' && !n.name || (n.t === 'div' && plain(n.a) && plain(n.b));
const mx = n => {
  const w = (c, min) => PR[c.t] < min || (c.t === 'num' && c.v < 0) ? `(${mx(c)})` : mx(c);
  switch (n.t) {
    case 'num': return n.name ? (n.name === 'e' ? '<i>e</i>' : n.name) : (n.v < 0 ? '−' : '') + +Math.abs(n.v).toFixed(4);
    case 'var': return `<i>${n.n}</i>`;
    case 'add': return `${mx(n.a)} + ${w(n.b, 1.6)}`; case 'sub': return `${mx(n.a)} − ${w(n.b, 1.6)}`; case 'neg': return `−${w(n.a, 1.6)}`;
    case 'mul': { const A = w(n.a, 2), B = w(n.b, 2), l = last(n.a), f = first(n.b); return A + (plain(l) ? (plain(f) || f.t === 'div' ? '·' : '') : l.t === 'fn' && !['sqrt', 'abs', 'exp'].includes(l.f) || plain(f) ? ' · ' : '<span class="mth"></span>') + B; }
    case 'div': return fr(mx(n.a), mx(n.b)); case 'pow': return `${w(n.a, 5.5)}<sup>${mx(n.b)}</sup>`;
    case 'fn': return n.f === 'sqrt' ? `<span class="mrt">√<span>${mx(n.a)}</span></span>` : n.f === 'abs' ? `|${mx(n.a)}|` : n.f === 'exp' ? `<i>e</i><sup>${mx(n.a)}</sup>` : `${n.f === 'atan' ? 'tan<sup>−1</sup>' : n.f}${n.a.t === 'var' ? ' ' + mx(n.a) : `(${mx(n.a)})`}`;
  }
};
const show = n => `<span class="mx">${mx(nice(n))}</span>`;

// ---------- the rules: name, and what to look for (the hint after a wrong choice)
const RULES = {
  const: ['Constant rule', 'It fits when there is no x in the part at all.'], x: ['Slope of x', 'It fits x on its own.'],
  sum: ['Sum rule', 'It fits when whole parts are joined by + or −.'], times: ['Constant multiple rule', 'It fits when a plain number multiplies or divides the rest.'],
  power: ['Power rule', 'It fits x raised to a plain number, and nothing else.'], product: ['Product rule', 'It fits two parts multiplied together, both with x in them.'],
  quotient: ['Quotient rule', 'It fits a fraction with x on the top and on the bottom.'], chain: ['Chain rule', 'It fits when one function sits inside another.'],
  std: ['Standard result', 'It fits a well-known function of x on its own, such as sin x or eˣ.'],
  subst: ['Substitution', 'It fits when the slope of one part is there too, multiplying it.'], parts: ['Integration by parts', 'It fits a product that no substitution can untangle, such as x times eˣ.'],
  rewrite: ['Rewrite it first', 'It fits when the part becomes easy once it is expanded, split or written another way.'], partial: ['Partial fractions', 'It fits a fraction whose bottom splits into two brackets.']
};
const ASK = [['sum', 'times', 'power', 'product', 'quotient', 'chain', 'std'], ['sum', 'times', 'power', 'subst', 'parts', 'rewrite', 'std']];
const OUTER = { sin: u => fn('cos', u), cos: u => neg(fn('sin', u)), tan: u => op('div', N(1), pow(fn('cos', u), N(2))), exp: u => fn('exp', u), ln: u => op('div', N(1), u), sqrt: u => op('div', N(1), mul(N(2), fn('sqrt', u))), abs: u => op('div', u, fn('abs', u)), atan: u => op('div', N(1), op('add', N(1), pow(u, N(2)))) };
const node = (q, rule, say, how, kids = []) => ({ q, rule, say, how, kids, ans: polish(polish(how)) });
// the plain numbers in front, and what is left
const pull = n => { const fs = facs(n), ks = fs.filter(f => !has(f)), k = ks.length ? tidy(prod(ks)) : N(1); return [is1(k) ? null : k, prod(fs.filter(has)), fs.filter(has)]; };

// ---------- differentiate
const D = n => {
  if (!has(n)) return node(n, 'const', 'There is no <i>x</i> here, so it never changes: its slope is 0.', N(0));
  const x = varOf(n);
  if (n.t === 'var') return node(n, 'x', 'The line <i>y</i> = <i>x</i> climbs 1 for every 1 across.', N(1));
  if (n.t === 'add' || n.t === 'sub') { const ts = terms(n), ks = ts.map(([, t]) => D(t)); return node(n, 'sum', `Split it at each + and −. That makes ${ts.length} separate parts.`, join(ks.map((k, i) => [ts[i][0], k.ans])), ks.map((k, i) => [`part ${i + 1}`, k])); }
  const [k, r, rs] = n.t === 'mul' || n.t === 'div' || n.t === 'neg' ? pull(n) : [null, n, [n]];
  if (k) { const a = D(r); return node(n, 'times', `Leave ${show(k)} waiting in front and work on the rest.`, mul(k, a.ans), [['the rest', a]]); }
  const p = xpow(r), direct = r.t === 'pow' && r.a.t === 'var';
  if (p) return node(n, 'power', `${direct ? '' : `Write it as ${show(tidy(mul(N(p[0]), xp(p[1], x))))} first. `}Bring the power down in front, then take 1 off the power.`, mul(N(p[0] * p[1]), xp(p[1] - 1, x)));
  if (r.t === 'mul') { const u = rs[0], v = prod(rs.slice(1)), a = D(u), b = D(v); return node(n, 'product', `Two parts multiplied: <i>u</i> = ${show(u)} and <i>v</i> = ${show(v)}. The slope is <i>u</i>′<i>v</i> + <i>u</i><i>v</i>′.`, op('add', mul(a.ans, v), mul(u, b.ans)), [['u', a], ['v', b]]); }
  if (r.t === 'div' && has(r.a)) { const a = D(r.a), b = D(r.b); return node(n, 'quotient', `Top <i>u</i> = ${show(r.a)}, bottom <i>v</i> = ${show(r.b)}. The slope is (<i>u</i>′<i>v</i> − <i>u</i><i>v</i>′) ÷ <i>v</i>².`, op('div', op('sub', mul(a.ans, r.b), mul(r.a, b.ans)), pow(r.b, N(2))), [['u', a], ['v', b]]); }
  if (r.t === 'div') { const b = D(r.b); return node(n, 'chain', `Write it as (${show(r.b)})<sup>−1</sup>. Outside: a power of −1. Inside: ${show(r.b)}.`, op('div', neg(b.ans), pow(r.b, N(2))), [['the inside', b]]); }
  if (r.t === 'pow' && !has(r.b)) { const e = val(r.b, 0), u = D(r.a); return node(n, 'chain', `Outside: something to the power ${show(r.b)}. Inside: ${show(r.a)}. Take the slope of the outside, then multiply by the slope of the inside.`, mul(mul(r.b, pow(r.a, N(e - 1))), u.ans), [['the inside', u]]); }
  if (r.t === 'pow' && !has(r.a)) {
    const own = r.a.name === 'e' ? r : mul(r, fn('ln', r.a)); if (r.b.t === 'var') return node(n, 'std', `A standard one: the slope of ${show(r)} is ${show(own)}.`, own);
    const u = D(r.b); return node(n, 'chain', `Outside: ${show(r.a)} to a power. Inside: ${show(r.b)}.`, mul(own, u.ans), [['the inside', u]]);
  }
  if (r.t === 'pow') { const u = D(mul(r.b, fn('ln', r.a))); return node(n, 'chain', `Write it as <i>e</i> to the power ${show(mul(r.b, fn('ln', r.a)))}. The outside is its own slope.`, mul(r, u.ans), [['the inside', u]]); }
  if (r.a.t === 'var') return node(n, 'std', `A standard one: the slope of ${show(r)} is ${show(OUTER[r.f](r.a))}.`, OUTER[r.f](r.a));
  const u = D(r.a); return node(n, 'chain', `Outside: ${r.f === 'exp' ? '<i>e</i> to a power' : r.f}. Inside: ${show(r.a)}. Take the slope of the outside, then multiply by the slope of the inside.`, mul(OUTER[r.f](r.a), u.ans), [['the inside', u]]);
};

// ---------- integrate (null when none of these methods works)
const I = (n, d = 0) => {
  if (d > 9) return null; const x = varOf(n) || V('x');
  if (!has(n)) return node(n, 'const', 'Under a flat line the area grows steadily: the height times the width.', mul(n, x));
  if (n.t === 'add' || n.t === 'sub') { const ts = terms(n), ks = ts.map(([, t]) => I(t, d + 1)); return ks.every(Boolean) ? node(n, 'sum', `Split it at each + and −. That makes ${ts.length} separate areas to add up.`, join(ks.map((k, i) => [ts[i][0], k.ans])), ks.map((k, i) => [`part ${i + 1}`, k])) : null; }
  const [k, r, rs] = pull(n);
  if (k) { const a = I(r, d + 1); return a && node(n, 'times', `Leave ${show(k)} waiting in front and work on the rest.`, mul(k, a.ans), [['the rest', a]]); }
  const p = xpow(r);
  if (p && Math.abs(p[1] + 1) < 1e-9) return node(n, 'std', `The power rule would divide by 0 here. But ${show(op('div', N(1), x))} is the slope of ln|${x.n}|.`, mul(N(p[0]), fn('ln', fn('abs', x))));
  if (p) return node(n, 'power', `${r.t === 'var' || (r.t === 'pow' && r.a.t === 'var') ? '' : `Write it as ${show(tidy(mul(N(p[0]), xp(p[1], x))))} first. `}Add 1 to the power, then divide by the new power.`, op('div', mul(N(p[0]), xp(p[1] + 1, x)), N(p[1] + 1)));
  const again = (rule, say, q) => { const a = I(tidy(q), d + 1); return a && node(n, rule, say, a.ans, [['written that way', a]]); };
  // standard results
  for (const [ref, F] of [[fn('sin', x), neg(fn('cos', x))], [fn('cos', x), fn('sin', x)], [fn('exp', x), fn('exp', x)], [op('div', N(1), pow(fn('cos', x), N(2))), fn('tan', x)]])
    if (ratioOf(r, ref) === 1) return node(n, 'std', `Think backwards: which function has the slope ${show(ref)}? It is ${show(F)}.`, F);
  if (r.t === 'pow' && !has(r.a) && r.b.t === 'var') return node(n, 'std', `The slope of ${show(r)} is ${show(mul(r, fn('ln', r.a)))}, so divide by ${show(fn('ln', r.a))}.`, op('div', r, fn('ln', r.a)));
  // polynomials: multiply out; fractions: split, divide, partial fractions
  const pl = poly(r); if (pl && deg(pl) < 5 && !(r.t === 'pow' && deg(poly(r.a)) === 1)) return again('rewrite', `Multiply it out: ${show(unpoly(pl, x))}.`, unpoly(pl, x));
  if (r.t === 'div') {
    if (['add', 'sub'].includes(r.a.t) && xpow(r.b)) { const ts = terms(r.a).map(([s, t]) => { const q = xpow(op('div', t, r.b)); return [s, q ? tidy(mul(N(q[0]), xp(q[1], x))) : op('div', t, r.b)]; }); return again('rewrite', `Divide each part of the top by the bottom: ${show(join(ts))}.`, join(ts)); }
    const A = poly(r.a), B = poly(r.b);
    if (A && B && deg(B) > 0 && deg(B) < 3) {
      const db = deg(B), rem = A.slice(0, deg(A) + 1), quo = [];
      if (deg(A) >= db) {
        for (let i = deg(A) - db; i >= 0; i--) { quo[i] = rem[i + db] / B[db]; for (let j = 0; j <= db; j++) rem[i + j] -= quo[i] * B[j]; }
        const rest = rem.slice(0, db), left = rest.some(v => Math.abs(v) > 1e-9), q = left ? op('add', unpoly(quo, x), op('div', unpoly(rest, x), r.b)) : unpoly(quo, x);
        return again('rewrite', `The top is as big as the bottom, so divide first: ${show(tidy(q))}.`, q);
      }
      if (db === 2 && Math.abs(B[1]) < 1e-12 && B[0] / B[2] > 0 && deg(A) === 0) { const m = Math.sqrt(B[0] / B[2]); return node(n, 'std', `Think backwards: the slope of tan<sup>−1</sup> <i>x</i> is ${show(op('div', N(1), op('add', pow(x, N(2)), N(1))))}.`, mul(N(A[0] / (B[2] * m)), fn('atan', op('div', x, N(m))))); }
      const dis = db === 2 ? B[1] ** 2 - 4 * B[2] * B[0] : 0, slope = db === 2 && ratioOf(r.a, unpoly([B[1], 2 * B[2]], x));
      if (dis > 1e-9 && !slope) {
        const [a, b] = [1, -1].map(s => (-B[1] + s * Math.sqrt(dis)) / (2 * B[2])), top = v => (A[0] || 0) + (A[1] || 0) * v, br = v => Math.abs(v) < 1e-12 ? x : op(v < 0 ? 'add' : 'sub', x, N(+Math.abs(v).toPrecision(12)));
        const q = join([[a, b], [b, a]].map(([v, o]) => { const c = top(v) / (B[2] * (v - o)); return [Math.sign(c) || 1, op('div', N(+Math.abs(c).toPrecision(12)), br(v))]; }));
        return again('partial', `The bottom is zero at ${show(N(a))} and ${show(N(b))}, so it splits into two simple fractions: ${show(q)}.`, q);
      }
    }
  }
  if (r.t === 'fn' && r.f === 'tan') return again('rewrite', `Write tan as sin over cos: ${show(op('div', fn('sin', r.a), fn('cos', r.a)))}.`, op('div', fn('sin', r.a), fn('cos', r.a)));
  if (r.t === 'pow' && r.b.t === 'num' && r.b.v === 2 && r.a.t === 'fn' && ['sin', 'cos'].includes(r.a.f)) { const q = op(r.a.f === 'sin' ? 'sub' : 'add', N(.5), mul(N(.5), fn('cos', tidy(mul(N(2), r.a.a))))); return again('rewrite', `Use the double angle: ${show(r)} = ${show(q)}.`, q); }
  // substitution: a part u whose slope is there too, multiplying it
  for (const own of [false, true]) for (let i = 0; i < rs.length; i++) {
    const f = rs[i], rest = prod(rs.filter((_, j) => j !== i)), U = V(x.n === 'u' ? 'w' : 'u');
    const [u, g] = own ? [f, U] : f.t === 'pow' && !has(f.b) ? [f.a, pow(U, f.b)] : f.t === 'pow' && !has(f.a) ? [f.b, pow(f.a, U)] : f.t === 'fn' ? [f.a, fn(f.f, U)] : [null];
    if (!u || u.t === 'var') continue; const du = D(u).ans, c = ratioOf(rest, du); if (c === null) continue;
    const a = I(tidy(g), d + 1); if (!a) continue; const flat = !has(du);
    return node(n, 'subst', `Let <i>${U.n}</i> = ${show(u)}. Its slope is ${show(du)}, so d<i>${U.n}</i> = ${show(du)} d<i>${x.n}</i>${flat ? '' : ', and that is in the question'}.${c === 1 ? '' : ` The number left over is ${show(N(c))}.`}`, mul(N(c), put(a.ans, u)), [[`now with ${U.n}`, a]]);
  }
  // by parts: logarithms first, then powers of x
  const lg = rs.findIndex(f => f.t === 'fn' && f.f === 'ln' || f.t === 'pow' && f.a.t === 'fn' && f.a.f === 'ln' && !has(f.b) && val(f.b, 0) > 0), al = rs.findIndex(f => poly(f)), at = lg >= 0 ? lg : rs.length > 1 ? al : -1;
  if (at >= 0 && d < 6) {
    const u = rs[at], dv = prod(rs.filter((_, j) => j !== at)), v = I(tidy(dv), d + 1), du = D(u).ans, J = v && I(tidy(prod(facs(tidy(mul(v.ans, du))))), d + 1);
    if (J) return node(n, 'parts', `Let <i>u</i> = ${show(u)}, which gets simpler when differentiated (<i>u</i>′ = ${show(du)}), and <i>v</i>′ = ${show(dv)}. The answer is <i>u</i><i>v</i> − ∫<i>v</i><i>u</i>′ d<i>${x.n}</i>.`, op('sub', mul(u, v.ans), J.ans), [['v', v], ['∫ v u′', J]]);
  }
  return null;
};
// the whole job: read it, take it apart, and check the answer with numbers
STEM.takeApart = (src, how) => {
  const f = typeof src === 'string' ? M.parse(src) : src; if (/y|t/.test(JSON.stringify(f, (k, v) => k === 't' && v !== 'var' ? undefined : v).match(/"n":"[yt]"/) || '')) throw new Error('Use x as the letter, for example x^2 + 3x.');
  let tree = null; try { tree = how ? I(tidy(f)) : D(f); } catch (e) { tree = null; }
  if (tree && !(how ? checks(tree.ans, f) : checks(f, tree.ans))) tree = null;
  return { f, tree };
};
STEM.takeApart.ready = () => STEM.mathEngine ? Promise.resolve(M = STEM.mathEngine) : STEM.loadScript('assets/js/sims/math-studio.js').then(() => { M = STEM.mathEngine; });

// ---------- the lab
const CSS = `<style>.mx{font-family:'Cambria Math','STIX Two Math',Cambria,Georgia,serif;font-size:1.12em;white-space:nowrap}.mfr{display:inline-flex;flex-direction:column;vertical-align:middle;text-align:center;font-size:.86em;line-height:1.15;margin:0 2px}.mfr>span+span{border-top:1.4px solid currentColor;padding-top:1px}.mfr>span{padding:0 3px}.mx sup{font-size:.72em;line-height:0}.mth{margin-left:3px}.mrt>span{border-top:1.4px solid currentColor;padding:1px 2px 0}
.czt{display:grid;gap:8px}.cz{border:1px solid var(--line);border-left:3px solid var(--line);border-radius:9px;padding:9px 11px;background:var(--bg);display:grid;gap:6px;min-width:0;overflow-x:auto}.cz.now{border-color:var(--pc,#1f5fd0);box-shadow:0 0 0 2px color-mix(in srgb,var(--pc,#1f5fd0) 22%,transparent)}.cz.ok{border-left-color:#2c8a57}.czq{display:flex;gap:8px;align-items:center;flex-wrap:wrap}.czl{font-size:13px;color:var(--mut);font-weight:600}.czr{margin:0;font-size:14.5px;line-height:1.55}.cza{font-weight:600;overflow-x:auto;padding:2px 0}.czk{display:grid;gap:8px;padding-left:4px}.czp{display:grid;gap:8px;border:1px solid var(--line);border-radius:10px;padding:11px;background:var(--surface)}.czp p{margin:0}.czp button{min-height:44px;justify-content:flex-start;text-align:left}.czp button.no{text-decoration:line-through;opacity:.6}.czend{font-size:17px}</style>`;
const TRY = [['x^2·sin(x)', 'sin(x^2)', '3x^2 - 4x + 7', 'x/(x^2+1)', 'exp(-x^2)', 'sqrt(1+cos(x))', 'ln(x)/x', '(2x+1)^5'], ['3x^2 - 4x + 7', 'x·exp(x)', 'x·cos(x^2)', 'ln(x)', '1/(x^2-1)', 'sin(x)^2', 'x^2·sin(x)', 'x·sqrt(x^2+1)']];
SIMS.push({ id: 'calculus-steps', subject: 'math', position: 1, title: 'Take a function apart: derivatives and integrals', level: 'Grade 11–12',
  blurb: 'Type any function and break it down one rule at a time: you choose the rule, the lab shows what each part becomes and how the parts join. Then slide along the curve, or stretch the area under it, and see the answer drawn.',
  mount(el) {
    if (!$('#czcss')) document.head.insertAdjacentHTML('beforeend', CSS.replace('<style>', '<style id="czcss">'));
    el.innerHTML = kit.shell({ views: ['Differentiate', 'Integrate'], aria: 'Graph of the function', panel: `
      <label><b>f(x) =</b><input class="fx" value="${TRY[0][0]}" spellcheck="false" autocomplete="off" autocapitalize="off" inputmode="text"></label>
      <div class="row tight ex"></div>
      <p class="kwarn" role="alert" hidden></p>
      <div class="czp" aria-live="polite"></div>
      <div class="czt"></div>
      <div class="v0">${slider('px', 'Point at x', -4, 4, .05, 1, '')}<div class="stats"><div class="stat"><small>Height f(x)</small><b class="o-f">–</b></div><div class="stat"><small>Slope there</small><b class="o-s">–</b></div></div></div>
      <div class="v1" hidden><div class="grid2">${slider('la', 'From x = a', -4, 4, .05, 0, '')}${slider('lb', 'To x = b', -4, 4, .05, 2, '')}</div><div class="stats"><div class="stat"><small>Area from a to b</small><b class="o-a">–</b></div><div class="stat"><small>By the formula</small><b class="o-e">–</b></div></div></div>
      <div class="row"><button type="button" class="btn ghost sm rec">Record this</button><label class="check"><input type="checkbox" class="qz" checked> Let me choose each rule</label></div>` });
    let mode = 0, f = null, tree = null, steps = [], at = 0, streak = 0, best = 0, dots = [], opts = null, said = '', moved = 0, checked = false, finished = [new Set(), new Set()], yr = [-4, 4];
    const g = k => +$('.' + k, el).value, at0 = x => f ? val(f, x) : NaN, slope = x => (at0(x + 1e-5) - at0(x - 1e-5)) / 2e-5;
    const area = (a, b) => { const n = 400, h = (b - a) / n; let s = 0; for (let i = 0; i <= n; i++) { const v = at0(a + i * h); if (!isFinite(v)) return NaN; s += v * (i === 0 || i === n ? 1 : i % 2 ? 4 : 2); } return s * h / 3; };
    const log = kit.logger(el, ['Job', 'Function', 'Answer', 'Reading'], { name: 'calculus-steps' });
    const mis = kit.missions(el, [
      { id: 'finish', title: 'Take a function apart and put it back together', hint: 'Go on until the last line.', check: () => finished[0].size + finished[1].size > 0 },
      { id: 'flat', title: 'Find a place where the slope is zero', hint: 'Slide the point to a peak or a valley.', check: () => mode === 0 && moved && Math.abs(slope(g('px'))) < .06 },
      { id: 'chain', title: 'Differentiate something that needs the chain rule', hint: 'One function inside another, such as sin(x²).', check: () => finished[0].has('chain') },
      { id: 'five', title: 'Choose five rules in a row with no mistake', check: () => best >= 5 },
      { id: 'parts', title: 'Do an integral by substitution, and one by parts', hint: 'Try x·cos(x²), then x·eˣ.', check: () => finished[1].has('subst') && finished[1].has('parts') },
      { id: 'back', title: 'Check an integral by differentiating it', hint: 'The button is at the end of an integral.', check: () => checked }
    ], 'calculus-steps');
    const walk = n => { steps.push([n, 0]); n.kids.forEach(([, k]) => walk(k)); if (n.kids.length) steps.push([n, 1]); };
    const ask = n => { const v = (varOf(n.q) || V('x')).n; return mode ? `<span class="mx" style="font-size:1.45em">∫</span>${show(n.q)}<span class="mx">d<i>${v}</i></span>` : `<span class="mx">${fr('d', 'd<i>x</i>')}</span>${show(n.q)}`; };
    const card = (n, label) => { const open = n.at < at, shut = n.end < at, now = steps[at] && steps[at][0] === n, a = M.str(n.how), b = M.str(n.ans);
      return `<div class="cz${now ? ' now' : ''}${shut ? ' ok' : ''}"><div class="czq">${label ? `<b class="czl">${label}</b>` : ''}${ask(n)}</div>${open ? `<p class="czr"><b>${RULES[n.rule][0]}.</b> ${n.say}</p>` : ''}${open && n.kids.length ? `<div class="czk">${n.kids.map(([l, k]) => card(k, l)).join('')}</div>` : ''}${shut ? `<div class="cza">= ${show(n.how)}${a === b ? '' : `<br>= ${show(n.ans)}`}</div>` : ''}</div>`; };
    const names = () => { const s = new Set(); (function go(n) { s.add(n.rule); n.kids.forEach(k => go(k[1])); })(tree); return s; };
    const next = (all, how) => {
      if (!tree || at >= steps.length) return; const from = at; at = all ? steps.length : at + 1; opts = null; said = how || '';
      if (at === steps.length) { if (!all) names().forEach(r => finished[mode].add(r)); log.add([mode ? 'Integral' : 'Derivative', $('.fx', el).value, M.str(nice(tree.ans)) + (mode ? ' + C' : ''), `${steps.length} steps`]); STEM.markTried('calculus-steps'); if (STEM.sound) STEM.sound.play('ding'); }
      else if (STEM.sound && from !== at) STEM.sound.play('click');
      draw(true);
    };
    const draw = move => {
      const P = $('.czp', el), n = steps[at], ends = tree && at >= steps.length;
      $('.czt', el).innerHTML = tree ? card(tree) : '';
      if (!tree) P.innerHTML = f ? `<p><b>No short answer found.</b> None of the methods in this lab untangles this one. ${mode ? 'The area on the graph is still right: drag a and b.' : 'Drag the point to read the slope.'}</p>` : '<p>Type a function to begin.</p>';
      else if (ends) {
        P.innerHTML = `<p class="czend"><b>${mode ? '∫ f(x) dx' : 'f′(x)'}</b> = ${show(tree.ans)}${mode ? ' + <i>C</i>' : ''}</p><p class="note">${mode ? 'The green curve on the graph is this answer: its height is the area so far.' : 'The red curve on the graph is this answer. It runs through every slope you plotted.'}</p><div class="row"><button type="button" class="btn ghost sm again">Do it again</button>${mode ? '<button type="button" class="btn ghost sm back">Check: differentiate the answer</button>' : ''}</div>`;
        $('.again', P).onclick = () => { at = 0; opts = null; said = ''; draw(true); };
        if (mode) $('.back', P).onclick = () => { const a = tree.ans; checked = true; $('.kviews [data-v="0"]', el).click(); $('.fx', el).value = M.str(nice(a)); begin(a); };
      } else {
        const quiz = $('.qz', el).checked && !n[1] && ASK[mode].includes(n[0].rule);
        if (quiz && !opts) { const others = ASK[mode].filter(r => r !== n[0].rule).sort(() => Math.random() - .5).slice(0, 2); opts = { list: [n[0].rule, ...others].sort(() => Math.random() - .5), no: new Set() }; }
        P.innerHTML = quiz ? `<p><b>Which rule fits the outlined part?</b></p>${opts.list.map(r => `<button type="button" class="btn ghost sm${opts.no.has(r) ? ' no' : ''}" data-r="${r}"${opts.no.has(r) ? ' disabled' : ''}>${RULES[r][0]}</button>`).join('')}${said ? `<p class="note">${said}</p>` : ''}<div class="row"><button type="button" class="btn ghost sm nx">Show me</button><button type="button" class="btn ghost sm all">Show every step</button></div>`
          : `<p>${n[1] ? 'Every part is done. Join them again.' : 'Go on to the outlined part.'}</p><div class="row"><button type="button" class="btn y nx">${n[1] ? 'Join the parts' : 'Next step'}</button><button type="button" class="btn ghost sm all">Show every step</button></div>`;
        P.querySelectorAll('[data-r]').forEach(b => b.onclick = () => { const r = b.dataset.r;
          if (r === n[0].rule) { best = Math.max(best, ++streak); next(false); } else { streak = 0; opts.no.add(r); said = `Not here. ${RULES[r][0]}: ${RULES[r][1].replace(/^It fits/, 'it fits')}`; if (STEM.sound) STEM.sound.play('pop'); draw(); } const k = $('.czp button:not([disabled])', el); if (k) k.focus({ preventScroll: true }); });
        $('.nx', P).onclick = () => { if (quiz) streak = 0; next(false); const k = $('.czp button', el); if (k) k.focus({ preventScroll: true }); }; $('.all', P).onclick = () => next(true);
      }
      mis.check({});
    };
    const begin = src => {
      dots = []; at = 0; steps = []; opts = null; said = ''; tree = null; f = null; kit.warn(el, '');
      try { const r = STEM.takeApart(src, mode); f = r.f; tree = r.tree; } catch (e) { kit.warn(el, E(e.message)); }
      if (tree) { walk(tree); steps.forEach(([n, e], i) => { if (!e) n.at = i; if (e || !n.kids.length) n.end = i; }); }
      const ys = f ? Array.from({ length: 161 }, (_, i) => at0(-4 + i / 20)).filter(isFinite).sort((a, b) => a - b) : [], q = p => ys.length ? ys[Math.floor(p * (ys.length - 1))] : 0, lo = clamp(Math.min(q(.06), -1), -12, 0), hi = clamp(Math.max(q(.94), 1), 0, 12); yr = [lo - (hi - lo) * .12, hi + (hi - lo) * .12];
      draw();
    };
    const chips = () => { $('.ex', el).innerHTML = TRY[mode].map(s => `<button type="button" class="btn ghost sm" data-f="${s}">${s.replace(/\^2/g, '²').replace(/\^5/g, '⁵').replace(/exp\(([^)]*)\)/g, 'e^($1)')}</button>`).join(''); $('.ex', el).querySelectorAll('button').forEach(b => b.onclick = () => { $('.fx', el).value = b.dataset.f; begin(b.dataset.f); STEM.markTried('calculus-steps'); }); };
    kit.views(el, ['Differentiate', 'Integrate'], v => { mode = v; $('.v0', el).hidden = !!v; $('.v1', el).hidden = !v; if (v && $('.fx', el).value === TRY[0][0]) $('.fx', el).value = TRY[1][0]; chips(); begin($('.fx', el).value); });
    let wait = 0; $('.fx', el).oninput = () => { clearTimeout(wait); wait = setTimeout(() => begin($('.fx', el).value), 350); };
    $('.fx', el).onkeydown = e => { if (e.key === 'Enter') { clearTimeout(wait); begin(e.target.value); } };
    $('.qz', el).onchange = () => { opts = null; draw(); };
    const mark = () => { moved++; const x = mode ? g('lb') : g('px'), v = mode ? area(g('la'), x) : slope(x); if (isFinite(v) && !dots.some(p => Math.abs(p[0] - x) < .04)) dots.push([x, v]); if (dots.length > 220) dots.shift(); mis.check({}); };
    [['px', mark], ['la', () => { dots = []; mark(); }], ['lb', mark]].forEach(([k, then]) => $('.' + k, el).oninput = () => { $('.' + k + 'v', el).textContent = g(k).toFixed(2); then(); });
    $('.rec', el).onclick = () => { if (f) log.add(mode ? ['Area', $('.fx', el).value, area(g('la'), g('lb')).toFixed(4), `x = ${g('la')} to ${g('lb')}`] : ['Slope', $('.fx', el).value, slope(g('px')).toFixed(4), `at x = ${g('px')}`]); };
    let geo = null; const toX = x => geo ? (x - geo.x) / geo.w * 8 - 4 : 0, hand = kit.grab($('.fig canvas', el), { p: { move: x => kit.put(el, 'px', toX(x)) }, a: { move: x => kit.put(el, 'la', toX(x)) }, b: { move: x => kit.put(el, 'lb', toX(x)) } });
    chips(); STEM.takeApart.ready().then(() => begin($('.fx', el).value), () => kit.warn(el, 'The lab could not load all of its parts. Check your connection and open it again.'));
    return { frame() {
      const { c, w, h } = fit($('.fig canvas', el)); c.clearRect(0, 0, w, h); geo = { x: 34, w: w - 48 };
      const Xx = v => geo.x + (v + 4) / 8 * geo.w, Y = v => h - 26 - (v - yr[0]) / (yr[1] - yr[0]) * (h - 44), y0 = clamp(Y(0), 12, h - 26);
      c.font = '12px system-ui,sans-serif'; c.lineWidth = 1; const st = (yr[1] - yr[0]) / 6, big = 10 ** Math.floor(Math.log10(st)), dy = big * (st / big > 5 ? 10 : st / big > 2 ? 5 : st / big > 1 ? 2 : 1);
      c.strokeStyle = T.line || T.mut; c.fillStyle = T.mut; c.textBaseline = 'middle'; for (let v = Math.ceil(yr[0] / dy) * dy; v <= yr[1]; v += dy) { c.globalAlpha = .28; c.beginPath(); c.moveTo(geo.x, Y(v)); c.lineTo(w - 14, Y(v)); c.stroke(); c.globalAlpha = 1; c.textAlign = 'right'; c.fillText(String(+v.toFixed(3)), geo.x - 5, Y(v)); }
      c.textAlign = 'center'; for (let v = -4; v <= 4; v++) { c.globalAlpha = .28; c.beginPath(); c.moveTo(Xx(v), 12); c.lineTo(Xx(v), h - 26); c.stroke(); c.globalAlpha = 1; c.fillText(v, Xx(v), h - 13); }
      c.strokeStyle = T.ink; c.lineWidth = 1.4; c.beginPath(); c.moveTo(geo.x, y0); c.lineTo(w - 14, y0); c.moveTo(Xx(0), 12); c.lineTo(Xx(0), h - 26); c.stroke();
      if (!f) return; c.save(); c.beginPath(); c.rect(geo.x, 8, geo.w, h - 34); c.clip();
      const line = (fun, col, wd, dash = []) => { c.strokeStyle = col; c.lineWidth = wd; c.setLineDash(dash); c.beginPath(); let up = false, prev = 0; for (let i = 0; i <= 320; i++) { const v = -4 + i / 40, y = fun(v); if (!isFinite(y) || Math.abs(y) > 1e4 || (up && Math.abs(y - prev) > (yr[1] - yr[0]) * 2)) { up = false; prev = y; continue; } up ? c.lineTo(Xx(v), Y(y)) : c.moveTo(Xx(v), Y(y)); up = true; prev = y; } c.stroke(); c.setLineDash([]); };
      const over = tree && at >= steps.length, key = [['f(x)', '#2b62d9']];
      if (mode) {
        const a = g('la'), b = g('lb'), A = area(a, b); c.fillStyle = 'rgba(43,98,217,.2)'; c.beginPath(); c.moveTo(Xx(a), Y(0)); for (let i = 0; i <= 120; i++) { const v = a + (b - a) * i / 120, y = at0(v); c.lineTo(Xx(v), Y(isFinite(y) ? clamp(y, yr[0] - 9, yr[1] + 9) : 0)); } c.lineTo(Xx(b), Y(0)); c.fill();
        if (over) { const Fa = val(tree.ans, a); line(v => val(tree.ans, v) - Fa, '#2c8a57', 2.6); key.push(['the area so far', '#2c8a57']); $('.o-e', el).textContent = isFinite(Fa) ? (val(tree.ans, b) - Fa).toFixed(4) : 'none here'; } else $('.o-e', el).textContent = 'finish the steps';
        $('.o-a', el).textContent = isFinite(A) ? A.toFixed(4) : 'none here';
      } else if (over) { line(v => val(tree.ans, v), '#d1402f', 2.6); key.push(['its slope, f′(x)', '#d1402f']); }
      line(at0, '#2b62d9', 3);
      c.fillStyle = mode ? '#2c8a57' : '#d1402f'; dots.forEach(p => { c.beginPath(); c.arc(Xx(p[0]), Y(p[1]), 3.4, 0, 7); c.fill(); });
      if (!mode) { const x = g('px'), y = at0(x), s = slope(x); $('.o-f', el).textContent = isFinite(y) ? y.toFixed(3) : 'none here'; $('.o-s', el).textContent = isFinite(s) ? s.toFixed(3) : 'none here';
        if (isFinite(y) && isFinite(s)) { c.strokeStyle = '#d1402f'; c.lineWidth = 2; c.setLineDash([7, 5]); c.beginPath(); c.moveTo(Xx(x - 1.3), Y(y - 1.3 * s)); c.lineTo(Xx(x + 1.3), Y(y + 1.3 * s)); c.stroke(); c.setLineDash([]); } }
      c.restore();
      key.forEach(([n, col], i) => { c.textAlign = 'left'; c.fillStyle = T.bg; c.globalAlpha = .85; c.fillRect(geo.x + 6, 13 + i * 19, c.measureText(n).width + 30, 18); c.globalAlpha = 1; c.fillStyle = col; c.fillRect(geo.x + 10, 20 + i * 19, 14, 4); c.fillStyle = T.ink; c.fillText(n, geo.x + 30, 22 + i * 19); });
      const dot = (n, x, y, col) => { c.fillStyle = col; c.beginPath(); c.arc(x, y, 7, 0, 7); c.fill(); c.strokeStyle = '#fff'; c.lineWidth = 2; c.stroke(); hand.at(n, x, y, 8); };
      if (mode) { hand.off('p'); [['b', g('lb')], ['a', g('la')]].forEach(([n, v]) => { c.strokeStyle = T.ink; c.lineWidth = 1.5; c.beginPath(); c.moveTo(Xx(v), y0); c.lineTo(Xx(v), Y(clamp(isFinite(at0(v)) ? at0(v) : 0, yr[0], yr[1]))); c.stroke(); dot(n, Xx(v), y0, '#14233a'); c.fillStyle = T.ink; c.textAlign = 'center'; c.font = '600 13px system-ui,sans-serif'; c.fillText(n, Xx(v), y0 + 18); }); }
      else { hand.off('a'); hand.off('b'); const y = at0(g('px')); dot('p', Xx(g('px')), isFinite(y) ? clamp(Y(y), 12, h - 28) : y0, '#d1402f'); }
      hand.draw(c);
    } };
  } });
})();
