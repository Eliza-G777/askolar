/* Mathematics: calculus solver (step-by-step derivatives, critical points, definite integrals)
   and gradient descent on a contour map of f(x, y). The same differentiation engine gives the gradient. */
(() => {
const { $, clamp, fit, SIMS, T, kit } = STEM;
const E = STEM.escapeHTML;
// ---------- parser: + - * / ^, implicit multiplication (2x, 3sin(x)), functions, pi, e
const FUN = ['sin', 'cos', 'tan', 'exp', 'ln', 'log', 'sqrt', 'abs'];
function parse(src) {
  const s = String(src).replace(/\s+/g, '').replace(/\*\*/g, '^').replace(/²/g, '^2').replace(/³/g, '^3').replace(/π/g, 'pi').replace(/·|×/g, '*').replace(/−/g, '-');
  let i = 0; const peek = () => s[i], eat = ch => { if (s[i] === ch) { i++; return true; } return false; };
  const fail = m => { throw new Error(m || `Unexpected “${s[i] || 'end'}” at position ${i + 1}`); };
  const expr = () => { let a = term(); for (;;) { if (eat('+')) a = { t: 'add', a, b: term() }; else if (eat('-')) a = { t: 'sub', a, b: term() }; else return a; } };
  const startsAtom = () => /[0-9.a-zA-Z(]/.test(peek() || '');
  const term = () => { let a = unary(); for (;;) { if (eat('*')) a = { t: 'mul', a, b: unary() }; else if (eat('/')) a = { t: 'div', a, b: unary() }; else if (startsAtom()) a = { t: 'mul', a, b: power() }; else return a; } };
  const unary = () => eat('-') ? { t: 'neg', a: unary() } : eat('+') ? unary() : power();
  const power = () => { const a = atom(); if (eat('^')) return { t: 'pow', a, b: unary() }; return a; };
  const atom = () => {
    const c = peek(); if (c === undefined) fail('The expression ends too early');
    if (eat('(')) { const e = expr(); if (!eat(')')) fail('A bracket “)” is missing'); return e; }
    if (/[0-9.]/.test(c)) { const m = /^\d*\.?\d+(e[+-]?\d+)?/i.exec(s.slice(i)); if (!m) fail(); i += m[0].length; return { t: 'num', v: +m[0] }; }
    if (/[a-zA-Z]/.test(c)) { const f = FUN.find(f => s.startsWith(f, i)); if (f) { i += f.length; if (!eat('(')) { return { t: 'fn', f: f === 'log' ? 'ln' : f, a: power() }; } const e = expr(); if (!eat(')')) fail('A bracket “)” is missing'); return { t: 'fn', f: f === 'log' ? 'ln' : f, a: e }; }
      if (s.startsWith('pi', i)) { i += 2; return { t: 'num', v: Math.PI, name: 'π' }; }
      i++; if (c === 'e') return { t: 'num', v: Math.E, name: 'e' }; if (c === 'x' || c === 'y' || c === 't') return { t: 'var', n: c }; fail(`“${c}” is not known. Use x and y, and functions like sin, cos, exp, ln, sqrt.`); }
    fail();
  };
  const tree = expr(); if (i < s.length) fail(); return tree;
}
// ---------- evaluate, print, simplify
const ev = (n, env) => { switch (n.t) { case 'num': return n.v; case 'var': return env[n.n] ?? 0; case 'add': return ev(n.a, env) + ev(n.b, env); case 'sub': return ev(n.a, env) - ev(n.b, env); case 'mul': return ev(n.a, env) * ev(n.b, env); case 'div': return ev(n.a, env) / ev(n.b, env); case 'pow': return Math.pow(ev(n.a, env), ev(n.b, env)); case 'neg': return -ev(n.a, env);
  case 'fn': { const v = ev(n.a, env); return { sin: Math.sin, cos: Math.cos, tan: Math.tan, exp: Math.exp, ln: Math.log, sqrt: Math.sqrt, abs: Math.abs }[n.f](v); } } };
const has = (n, v) => n.t === 'var' ? n.n === v : n.t === 'num' ? false : (n.a && has(n.a, v)) || (n.b && has(n.b, v));
const N = v => ({ t: 'num', v }), isN = (n, v) => n.t === 'num' && (v === undefined || Math.abs(n.v - v) < 1e-12);
const fmtNum = v => { if (Math.abs(v - Math.round(v)) < 1e-10) return String(Math.round(v)); const r = Math.round(v * 1e4) / 1e4; return String(r); };
const PREC = { add: 1, sub: 1, mul: 2, div: 2, neg: 3, pow: 4, fn: 5, num: 6, var: 6 };
function str(n) {
  const p = n => PREC[n.t] || 6, wrap = (c, min) => p(c) < min || (c.t === 'num' && c.v < 0) ? `(${str(c)})` : str(c);
  switch (n.t) {
    case 'num': return n.name || fmtNum(n.v);
    case 'var': return n.n;
    case 'add': return `${str(n.a)} + ${wrap(n.b, 1)}`.replace(/\+ -/g, '− ');
    case 'sub': return `${str(n.a)} − ${wrap(n.b, 2)}`;
    case 'mul': { const A = wrap(n.a, 2), B = wrap(n.b, 2); if (n.a.t === 'num' && !n.a.name && /^[a-zA-Z(]/.test(B)) return A + B; return `${A}·${B}`; }
    case 'div': return `${wrap(n.a, 2)} / ${wrap(n.b, 3)}`;
    case 'pow': return `${wrap(n.a, 5)}^${wrap(n.b, 5)}`;
    case 'neg': return `−${wrap(n.a, 3)}`;
    case 'fn': return `${n.f}(${str(n.a)})`;
  }
}
function simp(n) {
  if (!n || n.t === 'num' || n.t === 'var') return n;
  const a = n.a && simp(n.a), b = n.b && simp(n.b), m = { ...n, a, b };
  if (a && a.t === 'num' && !a.name && (!b || (b.t === 'num' && !b.name)) && n.t !== 'fn') { const v = ev(m, {}); if (isFinite(v)) return N(v); }
  switch (n.t) {
    case 'add': if (isN(a, 0)) return b; if (isN(b, 0)) return a; if (b.t === 'neg') return simp({ t: 'sub', a, b: b.a }); if (b.t === 'num' && b.v < 0) return { t: 'sub', a, b: N(-b.v) }; if (str(a) === str(b)) return simp({ t: 'mul', a: N(2), b: a }); break;
    case 'sub': if (isN(b, 0)) return a; if (b.t === 'neg') return simp({ t: 'add', a, b: b.a }); if (isN(a, 0)) return simp({ t: 'neg', a: b }); if (str(a) === str(b)) return N(0); break;
    case 'mul': {
      // gather all number factors of a product into one number in front: 100·(2·u)·v → 200·u·v
      const fs = [], flat = q => q.t === 'mul' ? (flat(q.a), flat(q.b)) : q.t === 'neg' ? (fs.push(N(-1)), flat(q.a)) : fs.push(q); flat(a); flat(b);
      let k = 1; const rest = fs.filter(q => q.t === 'num' && !q.name ? (k *= q.v, false) : true);
      if (k === 0) return N(0);
      if (fs.length > 2 || (rest.length < fs.length && fs.length === 2 && rest.length === 1 && fs[0].t !== 'num')) { const prod = rest.reduce((x, y) => x ? { t: 'mul', a: x, b: y } : y, null); const body = prod ? (Math.abs(k - 1) < 1e-12 ? prod : Math.abs(k + 1) < 1e-12 ? { t: 'neg', a: prod } : k < 0 ? { t: 'neg', a: { t: 'mul', a: N(-k), b: prod } } : { t: 'mul', a: N(k), b: prod }) : N(k); if (str(body) !== str(m)) return simp(body); }
    }
      if (a.t === 'div') return simp({ t: 'div', a: { t: 'mul', a: a.a, b }, b: a.b }); if (b.t === 'div') return simp({ t: 'div', a: { t: 'mul', a, b: b.a }, b: b.b });
      if (isN(a, 0) || isN(b, 0)) return N(0); if (isN(a, 1)) return b; if (isN(b, 1)) return a; if (isN(a, -1)) return simp({ t: 'neg', a: b }); if (b.t === 'num' && a.t !== 'num') return simp({ t: 'mul', a: b, b: a });
      if (a.t === 'num' && b.t === 'mul' && b.a.t === 'num') return simp({ t: 'mul', a: N(a.v * b.a.v), b: b.b }); if (a.t === 'neg') return simp({ t: 'neg', a: { t: 'mul', a: a.a, b } }); if (b.t === 'neg') return simp({ t: 'neg', a: { t: 'mul', a, b: b.a } });
      if (str(a) === str(b)) return { t: 'pow', a, b: N(2) }; if (b.t === 'pow' && str(b.a) === str(a) && b.b.t === 'num') return { t: 'pow', a, b: N(b.b.v + 1) }; break;
    case 'div': if (isN(a, 0)) return N(0); if (isN(b, 1)) return a; if (str(a) === str(b)) return N(1); break;
    case 'pow': if (isN(b, 0)) return N(1); if (isN(b, 1)) return a; if (isN(a, 0)) return N(0); if (isN(a, 1)) return N(1); break;
    case 'neg': if (a.t === 'neg') return a.a; if (a.t === 'num') return N(-a.v); break;
  }
  return m;
}
// ---------- differentiation with written steps
function diff(n, v, steps) {
  const S = (rule, expr, res) => { steps.push({ rule, expr: str(expr), res: str(simp(res)) }); return res; };
  if (!has(n, v)) return n.t === 'num' || n.t === 'var' ? N(0) : S('Constant rule: no ' + v + ' in it, so the derivative is 0', n, N(0));
  switch (n.t) {
    case 'var': return N(1);
    case 'neg': return S('Constant multiple rule (−1)', n, { t: 'neg', a: diff(n.a, v, steps) });
    case 'add': case 'sub': return S('Sum rule: differentiate each term separately', n, { t: n.t, a: diff(n.a, v, steps), b: diff(n.b, v, steps) });
    case 'mul': {
      if (!has(n.a, v)) return S(`Constant multiple rule: keep ${str(n.a)} and differentiate the rest`, n, { t: 'mul', a: n.a, b: diff(n.b, v, steps) });
      if (!has(n.b, v)) return S(`Constant multiple rule: keep ${str(n.b)} and differentiate the rest`, n, { t: 'mul', a: n.b, b: diff(n.a, v, steps) });
      const da = diff(n.a, v, steps), db = diff(n.b, v, steps);
      return S('Product rule: (uv)′ = u′v + uv′', n, { t: 'add', a: { t: 'mul', a: da, b: n.b }, b: { t: 'mul', a: n.a, b: db } });
    }
    case 'div': {
      if (!has(n.b, v)) return S(`Constant multiple rule: divide by ${str(n.b)}`, n, { t: 'div', a: diff(n.a, v, steps), b: n.b });
      const da = diff(n.a, v, steps), db = diff(n.b, v, steps);
      return S('Quotient rule: (u/v)′ = (u′v − uv′) / v²', n, { t: 'div', a: { t: 'sub', a: { t: 'mul', a: da, b: n.b }, b: { t: 'mul', a: n.a, b: db } }, b: { t: 'pow', a: n.b, b: N(2) } });
    }
    case 'pow': {
      const u = n.a, k = n.b;
      if (!has(k, v)) { const inner = u.t !== 'var', du = diff(u, v, steps); const core = { t: 'mul', a: k, b: { t: 'pow', a: u, b: simp({ t: 'sub', a: k, b: N(1) }) } };
        return S(inner ? `Power rule with the chain rule: n·u^(n−1)·u′, where u = ${str(u)}` : 'Power rule: d/dx xⁿ = n·xⁿ⁻¹', n, inner ? { t: 'mul', a: core, b: du } : core); }
      if (!has(u, v)) { const dk = diff(k, v, steps); const isE = u.t === 'num' && u.name === 'e';
        return S(isE ? `Exponential rule${k.t !== 'var' ? ' with the chain rule' : ''}: (eᵘ)′ = eᵘ·u′` : `Exponential rule: (aᵘ)′ = aᵘ·ln(a)·u′`, n, isE ? { t: 'mul', a: n, b: dk } : { t: 'mul', a: { t: 'mul', a: n, b: { t: 'fn', f: 'ln', a: u } }, b: dk }); }
      const du = diff(u, v, steps), dk = diff(k, v, steps);
      return S('General power rule: (uᵛ)′ = uᵛ·(v′·ln u + v·u′/u)', n, { t: 'mul', a: n, b: { t: 'add', a: { t: 'mul', a: dk, b: { t: 'fn', f: 'ln', a: u } }, b: { t: 'div', a: { t: 'mul', a: k, b: du }, b: u } } });
    }
    case 'fn': {
      const u = n.a, du = diff(u, v, steps), chain = u.t !== 'var' ? ` with the chain rule (inside: ${str(u)})` : '';
      const outer = { sin: { t: 'fn', f: 'cos', a: u }, cos: { t: 'neg', a: { t: 'fn', f: 'sin', a: u } }, tan: { t: 'div', a: N(1), b: { t: 'pow', a: { t: 'fn', f: 'cos', a: u }, b: N(2) } }, exp: n, ln: { t: 'div', a: N(1), b: u }, sqrt: { t: 'div', a: N(1), b: { t: 'mul', a: N(2), b: n } }, abs: { t: 'div', a: u, b: n } }[n.f];
      const rule = { sin: 'sin′ = cos', cos: 'cos′ = −sin', tan: 'tan′ = 1/cos²', exp: 'exp′ = exp', ln: 'ln′(u) = 1/u', sqrt: '√u′ = 1/(2√u)', abs: '|u|′ = u/|u|' }[n.f];
      return S(`${rule}${chain}`, n, u.t === 'var' ? outer : { t: 'mul', a: outer, b: du });
    }
  }
}
const derive = (n, v = 'x') => { const steps = []; const d = simp(simp(diff(n, v, steps))); return { d, steps }; };
STEM.mathEngine = { parse, derive, str, simp, ev };
// ---------- gradient descent surfaces
const SURF = {
  bowl: { name: 'Round bowl', f: 'x^2 + y^2', xr: [-3, 3], yr: [-3, 3], min: [0, 0], lr: 0.1, start: [2.5, 2] },
  valley: { name: 'Narrow valley', f: '0.2x^2 + 3y^2', xr: [-4, 4], yr: [-3, 3], min: [0, 0], lr: 0.3, start: [-3.5, 2] },
  rosen: { name: 'Rosenbrock banana', f: '(1 - x)^2 + 100(y - x^2)^2', xr: [-2, 2], yr: [-1, 3], min: [1, 1], lr: 0.001, start: [-1.5, 2.5] },
  two: { name: 'Two valleys (local vs global)', f: '(x^2 - 1)^2 + 0.3x + y^2', xr: [-2, 2], yr: [-2, 2], min: [-1.04, 0], lr: 0.05, start: [1.8, 1.5] },
  custom: { name: 'My own f(x, y)', f: 'x^2 + 2y^2 + sin(2x)', xr: [-3, 3], yr: [-3, 3], min: null, lr: 0.05, start: [2, 2] }
};
SIMS.push({ id: 'math-studio', subject: 'math', position: 10, title: 'Calculus solver and gradient descent', level: 'Grade 11–12',
  blurb: 'Type any function and get its derivative step by step, the integral area, and a gradient-descent run on a 3D-style contour map.',
  mount(el) {
    el.innerHTML = `<div class="kproj"></div>` + kit.shell({ views: ['Calculus solver', 'Gradient descent'], aria: 'Graph', panel: `
      <div class="solv">
        <label><b>f(x) =</b><input class="fx" value="x^2·sin(x) + exp(2x)/3" spellcheck="false" autocomplete="off"></label>
        <div class="row tight ex"><span class="note">Try:</span>${['x^3 - 3x', 'sin(x^2)', 'x·exp(-x)', 'ln(x^2 + 1)', '(x + 1)/(x^2 + 1)', 'sqrt(1 + cos(x))'].map(s => `<button type="button" class="btn ghost sm" data-f="${s}">${s}</button>`).join('')}</div>
        <div class="row"><button type="button" class="btn y go">Differentiate step by step</button></div>
        <div class="grid2"><label><b>Area from x =</b><input class="ia" type="number" value="0" step="0.5"></label><label><b>to x =</b><input class="ib" type="number" value="2" step="0.5"></label></div>
      </div>
      <div class="gd" hidden>
        <label><b>Surface</b><select class="sf">${Object.entries(SURF).map(([k, s]) => `<option value="${k}">${s.name}: ${s.f}</option>`).join('')}</select></label>
        <label class="cw" hidden><b>f(x, y) =</b><input class="fxy" value="${SURF.custom.f}" spellcheck="false"></label>
        <label><b>Learning rate <em class="lrv"></em></b><input type="range" class="lr" min="-3.5" max="0.2" step="0.01" value="-1"></label>
        <label><b>Momentum <em class="mov">0</em></b><input type="range" class="mo" min="0" max="0.95" step="0.05" value="0"></label>
        <div class="row"><button type="button" class="btn y run">Run</button><button type="button" class="btn ghost step">One step</button><button type="button" class="btn ghost rs">Reset</button></div>
        <p class="note">Click the map to choose where to start.</p>
        <div class="kgraphbox"><b class="note">Loss f(x, y) after each step</b><canvas class="kgraph" aria-label="Loss curve"></canvas></div>
      </div>
      <div class="stats"><div class="stat"><small class="l1">f′(x)</small><b class="o1" style="font-size:15px;white-space:normal">–</b></div><div class="stat"><small class="l2">f″(x)</small><b class="o2" style="font-size:15px;white-space:normal">–</b></div><div class="stat"><small class="l3">Area (integral)</small><b class="o3">–</b></div><div class="stat"><small class="l4">Critical points</small><b class="o4" style="font-size:14px;white-space:normal">–</b></div></div>
      <div class="row"><button type="button" class="btn ghost rec">Record</button></div>`, extra: `<div class="out stepsbox"><h4>Steps</h4><ol class="steps2"></ol></div>` });
    let keypad = null, view = 0, fn = null, d1 = null, d2 = null, steps = [], usedChain = false, err = '';
    kit.views(el, ['Calculus solver', 'Gradient descent'], v => { view = v; $('.solv', el).hidden = !!v; $('.gd', el).hidden = !v; $('.stepsbox', el).hidden = !!v; labels(); });
    const labels = () => { const L = view ? ['Position (x, y)', 'f(x, y)', 'Steps', 'Status'] : ['f′(x)', 'f″(x)', 'Area (integral)', 'Critical points']; ['.l1', '.l2', '.l3', '.l4'].forEach((s, i) => $(s, el).textContent = L[i]); };
    const log = kit.logger(el, ['Mode', 'Function', 'Result 1', 'Result 2', 'Result 3'], { name: 'math-studio' });
    const solve = (own = true) => {   // own: the student asked for it. The example it opens with, and a project being opened, earn nothing
      try { fn = parse($('.fx', el).value); const r = derive(fn); d1 = r.d; steps = r.steps; d2 = derive(d1).d; err = ''; if (own) { usedChain = usedChain || steps.some(s => /chain rule/.test(s.rule)); STEM.markTried('math-studio'); } }
      catch (e) { err = e.message; fn = d1 = d2 = null; steps = []; }
      $('.steps2', el).innerHTML = err ? `<li class="bad">${E(err)}</li>` : `<li><b>Start:</b> f(x) = ${E(str(fn))}</li>` + steps.map(s => `<li><span>${E(s.rule)}</span>d/dx [ ${E(s.expr)} ] = <b>${E(s.res)}</b></li>`).join('') + `<li><b>Answer:</b> f′(x) = ${E(str(d1))}</li>`;
    };
    $('.go', el).onclick = () => solve(); $('.fx', el).addEventListener('change', () => solve());
    el.querySelectorAll('.ex button').forEach(b => b.onclick = () => { $('.fx', el).value = b.dataset.f; solve(); });
    solve(false);
    const F = x => fn ? ev(fn, { x }) : NaN, D1 = x => d1 ? ev(d1, { x }) : NaN, D2 = x => d2 ? ev(d2, { x }) : NaN;
    const simpson = (a, b, n = 400) => { if (a === b) return 0; const h = (b - a) / n; let s = F(a) + F(b); for (let i = 1; i < n; i++) s += F(a + i * h) * (i % 2 ? 4 : 2); return s * h / 3; };
    const critical = () => { const out = []; let px = -10, pv = D1(px); for (let x = -10 + 0.02; x <= 10; x += 0.02) { const v = D1(x); if (isFinite(v) && isFinite(pv) && Math.sign(v) !== Math.sign(pv) && Math.abs(v - pv) < 50) { let a = px, b = x; for (let k = 0; k < 50; k++) { const m = (a + b) / 2; if (Math.sign(D1(m)) === Math.sign(D1(a))) a = m; else b = m; } const r = (a + b) / 2, c2 = D2(r); out.push([r, c2 < 0 ? 'max' : c2 > 0 ? 'min' : 'flat']); } px = x; pv = v; } return out; };
    // ---- gradient descent state
    let surf = 'bowl', g = null, gx = null, gy = null, pos = null, vel = [0, 0], path = [], loss = [], running = false, acc = 0, diverged = false, fixedAfter = false, heat = null;
    const setSurf = k => { surf = k; const S = SURF[k]; $('.cw', el).hidden = k !== 'custom'; try { g = parse(k === 'custom' ? $('.fxy', el).value : S.f); gx = derive(g, 'x').d; gy = derive(g, 'y').d; err = ''; } catch (e) { err = e.message; g = null; }
      $('.lr', el).value = Math.log10(S.lr); lrv(); reset(S.start); heat = null; };
    const lr = () => Math.pow(10, +$('.lr', el).value), lrv = () => { $('.lrv', el).textContent = lr() < 0.01 ? lr().toFixed(4) : lr().toFixed(3); };
    const reset = s => { pos = [...(s || pos || SURF[surf].start)]; vel = [0, 0]; path = [[...pos]]; loss = [g ? ev(g, { x: pos[0], y: pos[1] }) : NaN]; running = false; $('.run', el).textContent = 'Run'; };
    const stepGD = () => { if (!g || !pos) return; const grad = [ev(gx, { x: pos[0], y: pos[1] }), ev(gy, { x: pos[0], y: pos[1] })], m = +$('.mo', el).value;
      vel = [m * vel[0] - lr() * grad[0], m * vel[1] - lr() * grad[1]]; pos = [pos[0] + vel[0], pos[1] + vel[1]]; if (Math.hypot(...vel) < 1e-7 && Math.hypot(...grad) < 1e-5) { running = false; $('.run', el).textContent = 'Run'; } path.push([...pos]); const f = ev(g, { x: pos[0], y: pos[1] }); loss.push(f);
      if (!isFinite(f) || Math.abs(f) > 1e6 || Math.abs(pos[0]) > 1e4) { diverged = true; running = false; $('.run', el).textContent = 'Run'; } if (path.length > 600) { running = false; $('.run', el).textContent = 'Run'; } };
    $('.sf', el).onchange = () => setSurf($('.sf', el).value); $('.fxy', el).addEventListener('change', () => setSurf('custom'));
    $('.lr', el).oninput = lrv; $('.mo', el).oninput = () => $('.mov', el).textContent = $('.mo', el).value;
    $('.run', el).onclick = () => { running = !running; $('.run', el).textContent = running ? 'Pause' : 'Run'; if (running && (diverged && path.length > 1 && !isFinite(loss[loss.length - 1]))) reset(SURF[surf].start); };
    $('.step', el).onclick = stepGD; $('.rs', el).onclick = () => reset(SURF[surf].start);
    setSurf('bowl');
    $('.rec', el).onclick = () => { if (!view) { if (!fn) return; log.add(['Solver', str(fn), "f′ = " + str(d1), "f″ = " + str(d2), `∫ from ${$('.ia', el).value} to ${$('.ib', el).value} = ${simpson(+$('.ia', el).value, +$('.ib', el).value).toFixed(5)}`]); }
      else log.add(['Gradient descent', SURF[surf].name, `lr ${lr().toPrecision(3)}, momentum ${$('.mo', el).value}`, `${path.length - 1} steps → (${pos[0].toFixed(3)}, ${pos[1].toFixed(3)})`, `f = ${isFinite(loss[loss.length - 1]) ? loss[loss.length - 1].toPrecision(5) : 'diverged'}`]); };
    const mis = kit.missions(el, [
      { id: 'chain', title: 'Differentiate a function that needs the chain rule', hint: 'A function inside a function, like sin(x²) or exp(2x).', check: () => usedChain },
      { id: 'min', title: 'Reach the minimum in under 50 steps', hint: 'Round bowl or narrow valley: get within 0.01 of (0, 0). Try a bigger learning rate, or add momentum.', check: () => SURF[surf].min && (surf === 'bowl' || surf === 'valley') && path.length - 1 < 50 && path.length > 1 && Math.hypot(pos[0] - SURF[surf].min[0], pos[1] - SURF[surf].min[1]) < 0.01 },
      { id: 'div', title: 'Make gradient descent blow up, then fix it', hint: 'Make the learning rate too big so it diverges. Then lower it and reach the minimum.', check: () => fixedAfter }
    ], 'math-studio');
    kit.projects(el, { kind: 'math', defaultTitle: 'My calculus work', getData: () => ({ fx: $('.fx', el).value, a: $('.ia', el).value, b: $('.ib', el).value, surf, fxy: $('.fxy', el).value, lr: $('.lr', el).value, mo: $('.mo', el).value }),
      setData: d => { if (!d) return; $('.fx', el).value = d.fx || 'x^2'; $('.ia', el).value = d.a ?? 0; $('.ib', el).value = d.b ?? 2; if (d.fxy) $('.fxy', el).value = d.fxy; $('.sf', el).value = d.surf || 'bowl'; setSurf($('.sf', el).value); if (d.lr) { $('.lr', el).value = d.lr; lrv(); } if (d.mo) $('.mo', el).value = d.mo; solve(false); }, describe: () => `f(x) = ${$('.fx', el).value}` });
    const cv = $('.fig canvas', el);
    let mapB = null; cv.addEventListener('click', e => { if (!view || !mapB) return; const r = cv.getBoundingClientRect(), px = e.clientX - r.left, py = e.clientY - r.top, S = SURF[surf]; if (px < mapB.x || px > mapB.x + mapB.w || py < mapB.y || py > mapB.y + mapB.h) return; reset([S.xr[0] + (px - mapB.x) / mapB.w * (S.xr[1] - S.xr[0]), S.yr[1] - (py - mapB.y) / mapB.h * (S.yr[1] - S.yr[0])]); });
    // the workbench: a keypad that writes where the cursor is
    { const q = c => $(c, el), ex = q('.ex'), recRow = q('.rec').parentNode; ex.classList.add('ktool'); ex.querySelector('.note').remove();
      let at = null; ['select', 'keyup', 'click', 'blur'].forEach(k => q('.fx').addEventListener(k, () => { at = [q('.fx').selectionStart, q('.fx').selectionEnd]; }));
      const key = (name, s, back = 0) => { const b = document.createElement('button'); b.type = 'button'; b.textContent = name; b.onclick = () => { const i = q('.fx'), [a, z] = at || [i.value.length, i.value.length]; i.value = i.value.slice(0, a) + s + i.value.slice(z); const p = a + s.length - back; at = [p, p]; if (matchMedia('(hover:hover)').matches) i.focus(); i.setSelectionRange(p, p); try { parse(i.value); solve(); } catch (e) {} }; return b; };
      const pic = s => `<b>${s}</b>`;
      const B = kit.bench(el, { shelf: [
          ['Powers', [[key('variable', 'x'), pic('x')], [key('squared', '^2'), pic('x²')], [key('cubed', '^3'), pic('x³')], [key('power', '^'), pic('xⁿ')], [key('root', 'sqrt()', 1), pic('√')], [key('one over', '1/()', 1), pic('1/x')]]],
          ['Functions', [[key('sine', 'sin()', 1), pic('sin')], [key('cosine', 'cos()', 1), pic('cos')], [key('tangent', 'tan()', 1), pic('tan')], [key('exponential', 'exp()', 1), pic('eˣ')], [key('logarithm', 'ln()', 1), pic('ln')]]],
          ['Signs', [[key('plus', ' + '), pic('+')], [key('minus', ' - '), pic('−')], [key('times', '·'), pic('×')], [key('divided by', '/'), pic('÷')], [key('brackets', '()', 1), pic('( )')], [key('pi', 'pi'), pic('π')]]]
        ], start: { label: 'Start from…', groups: [['Functions to try', ex]] }, more: [q('.rec')] });
      recRow.remove(); keypad = B; }
    return { frame(dt) {
      keypad.hide(!!view);
      const { c, w, h } = fit(cv); c.fillStyle = T.card; c.fillRect(0, 0, w, h);
      if (!view) {
        const a = +$('.ia', el).value, b = +$('.ib', el).value, A = simpson(Math.min(a, b), Math.max(a, b)) * (a <= b ? 1 : -1), cps = fn ? critical() : [];
        $('.o1', el).textContent = d1 ? str(d1) : '–'; $('.o2', el).textContent = d2 ? str(d2) : '–'; $('.o3', el).textContent = isFinite(A) ? A.toFixed(5) : 'undefined';
        $('.o4', el).textContent = cps.length ? cps.slice(0, 4).map(([x, k]) => `${k} at x = ${x.toFixed(3)}`).join(', ') + (cps.length > 4 ? '…' : '') : 'none in −10…10';
        kit.warn(el, err ? `<b>Can’t read that:</b> ${E(err)}` : !isFinite(A) && fn ? '<b>Undefined area:</b> the function is not defined everywhere between the limits (for example ln of a negative number, or dividing by zero).' : null);
        if (fn) { const pts = [], dp = [], vs = []; for (let x = -6; x <= 6; x += .03) { const v = F(x), d = D1(x); pts.push([x, v]); dp.push([x, d]); if (isFinite(v) && Math.abs(v) < 1e3) vs.push(v); if (isFinite(d) && Math.abs(d) < 1e3) vs.push(d); }
          vs.sort((p, q) => p - q); const lo = vs[Math.floor(vs.length * .03)] ?? -5, hi = vs[Math.floor(vs.length * .97)] ?? 5, pad = (hi - lo) * .15 + .5;
          const P = kit.plot(c, 50, 20, w - 70, h - 60, { xr: [-6, 6], yr: [lo - pad, hi + pad], xl: 'x', yl: '', xticks: 12, yticks: 6, series: [] });
          // shaded area
          c.save(); c.beginPath(); c.rect(50, 20, w - 70, h - 60); c.clip(); c.fillStyle = 'rgba(61,111,230,.18)'; c.beginPath(); c.moveTo(P.X(Math.min(a, b)), P.Y(0)); for (let x = Math.min(a, b); x <= Math.max(a, b); x += .02) c.lineTo(P.X(x), P.Y(clamp(F(x), lo - pad * 3, hi + pad * 3))); c.lineTo(P.X(Math.max(a, b)), P.Y(0)); c.closePath(); c.fill(); c.restore();
          kit.plot(c, 50, 20, w - 70, h - 60, { xr: [-6, 6], yr: [lo - pad, hi + pad], xl: '', yl: '', xticks: 12, yticks: 6, grid: false, series: [{ pts, color: parseInt(T.ink.slice(4)) > 128 ? '#8fb0f5' : '#1b3a8c', width: 2.6 }, { pts: dp, color: '#2c9a59', width: 2, dash: [6, 4] }], marks: cps.filter(([x]) => Math.abs(x) <= 6).map(([x, k]) => ({ x, y: F(x), color: k === 'max' ? '#e5483a' : '#e9a400', r: 5, label: k })) });
          c.fillStyle = T.bg; c.fillRect(60, 26, 270, 44); c.font = '12px system-ui'; c.textAlign = 'left'; c.fillStyle = parseInt(T.ink.slice(4)) > 128 ? '#8fb0f5' : '#1b3a8c'; c.fillText('— f(x) = ' + str(fn).slice(0, 34), 68, 42); c.fillStyle = '#2c9a59'; c.fillText('- - f′(x)   ▮ area from ' + a + ' to ' + b, 68, 60); }
        mapB = null;
      } else {
        const S = SURF[surf];
        if (running) { acc += dt * 25; while (acc > 1) { acc--; stepGD(); if (!running) break; } }
        const last = loss[loss.length - 1];
        kit.warn(el, err ? `<b>Can’t read that:</b> ${E(err)}` : !isFinite(last) || Math.abs(last) > 1e6 ? '<b>Diverged!</b> The learning rate is too big: each step jumps past the valley and lands even higher, so it explodes. Lower the learning rate and press Reset.' : null);
        $('.o1', el).textContent = pos ? `(${pos[0].toFixed(3)}, ${pos[1].toFixed(3)})` : '–'; $('.o2', el).textContent = isFinite(last) ? last.toPrecision(5) : 'diverged'; $('.o3', el).textContent = path.length - 1;
        $('.o4', el).textContent = !isFinite(last) || Math.abs(last) > 1e6 ? 'Diverged' : S.min && Math.hypot(pos[0] - S.min[0], pos[1] - S.min[1]) < 0.01 ? 'At the minimum ✓' : running ? 'Running…' : 'Ready';
        // contour heat map (cached image)
        const mw = Math.min(w - 60, (h - 70) * (S.xr[1] - S.xr[0]) / (S.yr[1] - S.yr[0])), mh = mw * (S.yr[1] - S.yr[0]) / (S.xr[1] - S.xr[0]); mapB = { x: (w - mw) / 2 + 10, y: 42 + (h - 70 - mh) / 2, w: mw, h: mh };
        if (g && (!heat || heat.w !== Math.round(mw) || heat.s !== surf + $('.fxy', el).value)) {
          const gw = 140, gh = Math.round(140 * mh / mw), vals = []; for (let j = 0; j < gh; j++) for (let i = 0; i < gw; i++) vals.push(ev(g, { x: S.xr[0] + (i + .5) / gw * (S.xr[1] - S.xr[0]), y: S.yr[1] - (j + .5) / gh * (S.yr[1] - S.yr[0]) }));
          const fin = vals.filter(isFinite), mn = Math.min(...fin), mx = Math.max(...fin), L = v => Math.log1p(Math.max(0, v - mn)) / Math.log1p(mx - mn || 1);
          const off = document.createElement('canvas'); off.width = gw; off.height = gh; const oc = off.getContext('2d'), img = oc.createImageData(gw, gh);
          vals.forEach((v, k) => { const q = isFinite(v) ? L(v) : 1, band = Math.floor(q * 14) % 2 ? 0.92 : 1; const r = 30 + 220 * q, gg = 80 + 120 * (1 - Math.abs(q - .5) * 2), bb = 200 - 170 * q; img.data.set([r * band, gg * band, bb * band, 255], k * 4); });
          oc.putImageData(img, 0, 0); heat = { img: off, w: Math.round(mw), s: surf + $('.fxy', el).value };
        }
        if (heat) { c.imageSmoothingEnabled = true; c.drawImage(heat.img, mapB.x, mapB.y, mw, mh); }
        const X = x => mapB.x + (x - S.xr[0]) / (S.xr[1] - S.xr[0]) * mw, Y = y => mapB.y + (S.yr[1] - y) / (S.yr[1] - S.yr[0]) * mh;
        c.strokeStyle = 'rgba(255,255,255,.6)'; c.lineWidth = 1; c.strokeRect(mapB.x, mapB.y, mw, mh); c.fillStyle = T.ink; c.font = '11px system-ui'; c.textAlign = 'center';
        for (let k = 0; k <= 4; k++) { const xv = S.xr[0] + k * (S.xr[1] - S.xr[0]) / 4, yv = S.yr[0] + k * (S.yr[1] - S.yr[0]) / 4; c.fillText(+xv.toFixed(2), X(xv), mapB.y + mh + 14); c.textAlign = 'right'; c.fillText(+yv.toFixed(2), mapB.x - 4, Y(yv) + 4); c.textAlign = 'center'; }
        if (S.min) { c.strokeStyle = '#fff'; c.lineWidth = 2; c.beginPath(); c.moveTo(X(S.min[0]) - 7, Y(S.min[1])); c.lineTo(X(S.min[0]) + 7, Y(S.min[1])); c.moveTo(X(S.min[0]), Y(S.min[1]) - 7); c.lineTo(X(S.min[0]), Y(S.min[1]) + 7); c.stroke(); }
        c.save(); c.beginPath(); c.rect(mapB.x, mapB.y, mw, mh); c.clip(); c.strokeStyle = '#fff'; c.lineWidth = 2; c.beginPath(); path.forEach((p, i) => { if (!isFinite(p[0])) return; i ? c.lineTo(X(p[0]), Y(p[1])) : c.moveTo(X(p[0]), Y(p[1])); }); c.stroke();
        path.forEach(p => { if (!isFinite(p[0])) return; c.fillStyle = '#111827'; c.beginPath(); c.arc(X(p[0]), Y(p[1]), 2.4, 0, 7); c.fill(); });
        if (pos && isFinite(pos[0])) { c.fillStyle = '#f2b705'; c.beginPath(); c.arc(X(pos[0]), Y(pos[1]), 7, 0, 7); c.fill(); c.strokeStyle = '#111827'; c.stroke(); const gr = [ev(gx, { x: pos[0], y: pos[1] }), ev(gy, { x: pos[0], y: pos[1] })], gl = Math.hypot(...gr) || 1; c.strokeStyle = '#e5483a'; c.lineWidth = 2.5; c.beginPath(); c.moveTo(X(pos[0]), Y(pos[1])); c.lineTo(X(pos[0]) - gr[0] / gl * 40, Y(pos[1]) + gr[1] / gl * 40); c.stroke(); }
        c.restore(); c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText(`f(x, y) = ${g ? str(g) : '?'}    ∂f/∂x = ${gx ? str(gx) : '?'}    ∂f/∂y = ${gy ? str(gy) : '?'}`, 10, 16);
        c.fillText('Blue = low, red = high. Red arrow: downhill (−gradient). + = minimum.', 10, 32);
        const G = fit($('.kgraph', el)); G.c.clearRect(0, 0, G.w, G.h); const lp = loss.map((v, i) => [i, isFinite(v) ? Math.log10(Math.max(1e-8, v - (S.min ? Math.min(0, ev(g, { x: S.min[0], y: S.min[1] })) : Math.min(...loss.filter(isFinite)))) + 1e-12) : NaN]);
        const ys = lp.map(p => p[1]).filter(isFinite); kit.plot(G.c, 36, 8, G.w - 46, G.h - 40, { xr: [0, Math.max(10, loss.length)], yr: [Math.floor(Math.min(...ys, -2)), Math.ceil(Math.max(...ys, 1))], xl: 'step', yl: 'log₁₀ loss', series: [{ pts: lp, color: '#e5483a' }] });
      }
      if (diverged && view && SURF[surf].min && path.length > 1 && isFinite(loss[loss.length - 1]) && Math.hypot(pos[0] - SURF[surf].min[0], pos[1] - SURF[surf].min[1]) < 0.01) fixedAfter = true;
      mis.check({});
    } };
  } });
})();
