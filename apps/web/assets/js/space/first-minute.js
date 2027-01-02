/* The first minute on the front page: things to do, not pictures of them. Loaded by name when the front page opens (app.js).
   1. The swing (#fmLab, its drawing is in index.html so it is there before the scripts): two pendulums that obey the real equation. Say which is
      faster, then watch. Every full swing leaves a mark on the strip below, so the answer is seen and not told. The bobs can also be pulled by hand.
      What a visitor does here counts as time in the pendulum lab and is offered to the account they make (STEM.carry).
   2. The doors (#fmDoors): each kind of person gets one small piece that works. Its people and numbers are examples and are called that.
   3. Why Supademy (#fmWhy): four lines, each one shows what it says.
   The words are in lang/first-words.js. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, NS = 'http://www.w3.org/2000/svg';
const css = document.createElement('style');
css.textContent = `
.fmpanel{min-width:0}.fmeg{float:inline-end;font-size:var(--small);color:var(--mut)}.fmpanel h3{margin:0 0 14px;font-size:1.2rem;line-height:1.3}.fmpanel p{margin:12px 0 0}
.fmweek{display:grid;grid-template-columns:repeat(7,1fr);gap:6px}.fmweek button{display:grid;grid-template-rows:96px auto;gap:6px;justify-items:center;align-items:end;padding:0 0 6px;border:0;border-radius:8px;background:none;color:var(--mut);font:inherit;font-size:var(--text);cursor:pointer}
.fmweek i{display:block;width:min(30px,80%);min-height:3px;border-radius:5px 5px 0 0;background:color-mix(in srgb,var(--brand) 32%,var(--panel));transition:background .15s}.fmweek button:hover i{background:color-mix(in srgb,var(--brand) 60%,var(--panel))}.fmweek [aria-pressed=true]{color:var(--ink);font-weight:650}.fmweek [aria-pressed=true] i{background:var(--brand)}
.fmday{min-height:3em}.fmday b{display:block}.fmrow{display:flex;flex-wrap:wrap;gap:8px;margin-top:14px}
.fmreg{list-style:none;margin:0;padding:0}.fmreg li+li,.fmboard li+li,.fmoff li+li{border-top:1px solid var(--line2)}
.fmreg button{display:flex;align-items:center;justify-content:space-between;gap:12px;width:100%;min-height:50px;padding:4px 2px;border:0;background:none;color:inherit;font:inherit;text-align:start;cursor:pointer}.fmreg button:hover b{text-decoration:underline;text-underline-offset:3px}
.fmreg span{min-width:92px;padding:5px 10px;border-radius:7px;text-align:center;font-size:var(--text);font-weight:650;color:var(--k);background:color-mix(in srgb,var(--k) 12%,var(--panel))}.fmreg [data-s="0"]{--k:var(--ok)}.fmreg [data-s="1"]{--k:var(--warn)}.fmreg [data-s="2"]{--k:var(--bad)}
.fmslip{display:inline-block;padding:12px 18px;border:1px dashed var(--line);background:var(--surface);font:600 1.15rem/1.3 ui-monospace,Consolas,monospace;letter-spacing:.06em}
.fmcode{display:flex;flex-wrap:wrap;gap:8px;align-items:end;margin-top:14px}.fmcode label{flex:1 1 190px}.fmcode input{width:100%;min-height:44px;font-family:ui-monospace,Consolas,monospace;text-transform:uppercase}
.fmres{border-top:2px solid var(--ink);margin-top:18px;padding-top:12px}.fmres table{width:100%;border-collapse:collapse;margin-top:8px}.fmres td{padding:7px 0;border-top:1px solid var(--line2)}.fmres td:last-child{text-align:end;font-variant-numeric:tabular-nums;font-weight:650}
.fmsum{display:grid;gap:16px}.fmsum label{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:2px 12px;align-items:center;font-weight:600}.fmsum output{font-variant-numeric:tabular-nums}.fmsum input{grid-column:1/-1;width:100%;height:44px;margin:0;accent-color:var(--brand)}.fmsum select{min-height:44px}
.fmwhy details{border-top:1px solid var(--line)}.fmwhy details:last-child{border-bottom:1px solid var(--line)}
.fmwhy summary{display:flex;align-items:center;justify-content:space-between;gap:16px;min-height:72px;padding:12px 2px;cursor:pointer;list-style:none;font-family:var(--font-head);font-weight:800;font-size:clamp(20px,2.5vw,29px);line-height:1.15;letter-spacing:-.01em}.fmwhy summary::-webkit-details-marker{display:none}
.fmwhy summary::after{content:"";flex:none;width:12px;height:12px;margin-inline-end:6px;border:solid var(--brand);border-width:0 2.5px 2.5px 0;transform:translateY(-3px) rotate(45deg);transition:transform .18s}.fmwhy [open]>summary::after{transform:translateY(3px) rotate(225deg)}.fmwhy summary:hover{color:var(--brand-ink)}
html:is([lang=am],[lang=om]) .fmwhy summary{font-family:var(--font);letter-spacing:0}
.fmwhy details>div{max-width:640px;padding:2px 2px 26px;font-size:var(--read)}
.fmoff,.fmboard{list-style:none;margin:14px 0 0;padding:0}.fmoff li,.fmboard li{display:flex;justify-content:space-between;gap:16px;padding:11px 0}.fmoff span{color:var(--mut);text-align:end}.fmboard .me{font-weight:700}.fmboard em{font-style:normal}
.fmsw{display:inline-flex;align-items:center;gap:12px;min-height:44px;border:0;background:none;color:inherit;font:inherit;font-weight:650;cursor:pointer;padding:0}.fmsw i{width:50px;height:28px;border-radius:14px;padding:3px;background:var(--mut);transition:background .18s}.fmsw i::before{content:"";display:block;width:22px;height:22px;border-radius:50%;background:var(--panel);transition:transform .18s}.fmsw[aria-checked=true] i{background:var(--brand)}.fmsw[aria-checked=true] i::before{transform:translateX(22px)}
.fmpick{display:flex;flex-wrap:wrap;gap:8px}.fmpick button{min-height:44px;padding:0 16px;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);font:inherit;cursor:pointer}.fmpick button:hover{border-color:var(--brand)}.fmpick [aria-pressed=true]{background:var(--brand);border-color:var(--brand);color:var(--panel);font-weight:650}
.fmhints{margin:12px 0 0;padding-inline-start:20px}.fmhints li{margin:6px 0}.fmask{display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin-top:14px}.fmask input{width:96px;min-height:44px;padding:0 12px;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);font:inherit}.fmwhy p{margin:14px 0 0}.fmtot{border-top:1px solid var(--line2);padding-top:14px}.fmtot b{display:block;font-size:2rem;line-height:1.15;font-variant-numeric:tabular-nums}
@media(prefers-reduced-motion:reduce){.fmwhy summary::after,.fmsw *,.fmsw i::before,.fmweek i{transition:none}}`;
document.head.appendChild(css);

const words = async () => { const l = STEM.i18n.lang; if (l === 'en') return; await STEM.i18n.load(l); await Promise.all(['first', 'goal', 'fronts'].map(f => STEM.loadScript(`assets/js/lang/${f}-words.js`).catch(() => {}))); if (STEM.i18n.lang === l) STEM.i18n.refresh(); };
new MutationObserver(() => { if (document.querySelector('.view.on #fmLab')) words().catch(() => {}); }).observe(document.documentElement, { attributes: true, attributeFilter: ['lang'] });

/* ---------- The swing ---------- */
const PX = 200, TOP = 34, AT = [165, 355], ROW = [352, 382], X0 = 62, SECS = 8, START = 32 * Math.PI / 180;
// two pendulums that differ in one thing, and the one that swings faster (2: neither)
const ROUNDS = [
  { a: { m: 3, l: 1, g: 9.8 }, b: { m: .5, l: 1, g: 9.8 }, tag: p => p.m + ' kg', ask: 'A is six times heavier. Which one swings faster?', right: 2, told: 'The marks line up. A heavy bob and a light one take the same time.' },
  { a: { m: 1, l: 1, g: 9.8 }, b: { m: 1, l: .36, g: 9.8 }, tag: p => p.l * 100 + ' cm', ask: 'B hangs on a shorter string. Which one swings faster?', right: 1, told: 'B makes more marks. A shorter string swings faster.' },
  { a: { m: 1, l: .8, g: 9.8 }, b: { m: 1, l: .8, g: 1.6 }, tag: p => p.g > 5 ? 'Earth' : 'Moon', ask: 'B is on the Moon. Which one swings faster?', right: 0, told: 'The Moon pulls less, so B comes back more slowly.' }
];
const lab = host => {
  const q = s => host.querySelector(s), svg = q('svg'), say = q('.fmsay'), opts = q('.fmopts'), strips = [...host.querySelectorAll('.fmmarks')], legs = [...host.querySelectorAll('.fmbob')], times = [...host.querySelectorAll('.fmtime')];
  let round = 0, P = [], guess = null, clock = 0, last = 0, raf = 0, seen = true, held = -1, touched = 0, worked = 0;
  const radius = m => 12 + Math.cbrt(m) * 9;
  const draw = () => P.forEach((p, i) => { const g = legs[i]; const d = (-p.th * 180 / Math.PI).toFixed(2); g.setAttribute('transform', `rotate(${d} ${AT[i]} ${TOP})`);
    g.querySelectorAll('text').forEach(t => t.setAttribute('transform', `rotate(${-d} ${AT[i]} ${TOP + p.l * PX})`)); });   // the letters stay upright
  const wipe = () => { clock = 0; strips.forEach(s => s.replaceChildren()); times.forEach(t => { t.textContent = ''; }); P.forEach(p => { p.n = 0; p.was = null; }); };
  const setUp = () => { const r = ROUNDS[round]; P = [r.a, r.b].map(x => ({ ...x, th: 0, om: 0, n: 0, was: null }));
    P.forEach((p, i) => { const y = TOP + p.l * PX, g = legs[i], c = g.querySelector('circle'), [name, tag] = g.querySelectorAll('text');
      g.querySelector('line').setAttribute('y2', y); c.setAttribute('cy', y); c.setAttribute('r', radius(p.m)); name.setAttribute('y', y + 6); tag.setAttribute('y', y + radius(p.m) + 21); tag.textContent = r.tag(p); });
    wipe(); draw(); guess = null; say.textContent = r.ask;
    opts.innerHTML = ['A', 'B', 'Both the same'].map((t, i) => `<button type="button" class="btn ghost" data-g="${i}"${i < 2 ? ' data-noi18n' : ''}>${t}</button>`).join(''); };
  // a mark for each full swing: where it crosses the middle going to the right
  const mark = (i, t) => { const p = P[i]; if (p.was != null) times[i].textContent = (t - p.was).toFixed(2) + ' s'; p.was = t; p.n++; if (t > SECS) return;
    const m = document.createElementNS(NS, 'line'), x = X0 + t / SECS * 378; for (const [k, v] of Object.entries({ x1: x, x2: x, y1: ROW[i] - 9, y2: ROW[i] + 9 })) m.setAttribute(k, v); strips[i].append(m); };
  const verdict = () => { const r = ROUNDS[round], ok = guess === r.right; guess = null; const more = round + 1 < ROUNDS.length;
    say.innerHTML = `<b>${ok ? 'You were right.' : 'Surprised?'}</b> <span>${r.told}</span>`;
    opts.innerHTML = more ? '<button type="button" class="btn y" data-next>Change one thing</button><button type="button" class="btn ghost" data-again>Watch again</button>'
      : `<a class="btn y" href="#pendulum-energy">Open the whole lab</a><button type="button" class="btn ghost" data-over>Start over</button>`;
    if (STEM.carry && !STEM.state.user && STEM.state.labs.some(l => l.id === 'pendulum-energy')) { STEM.carry.add({ lab: 'pendulum-energy', subject: 'physics', kind: 'builtin', secs: Math.min(60, Math.round(worked)), inter: touched }); worked = touched = 0;
      if (!more) say.insertAdjacentHTML('beforeend', ' <span>Make an account and this lab time comes with you.</span>'); } };
  const step = now => { raf = 0; const dt = Math.min(.04, last ? (now - last) / 1000 : 0); last = now; let busy = held >= 0;
    worked += dt; clock += dt;
    P.forEach((p, i) => { if (i === held) return; for (let k = 0; k < 8; k++) { const h = dt / 8, was = p.th; p.om += (-(p.g / p.l) * Math.sin(p.th) - .05 * p.om) * h; p.th += p.om * h; if (was < 0 && p.th >= 0 && Math.abs(p.om) > .15) mark(i, clock - dt + (k + 1) * h); }
      if (Math.abs(p.th) > .012 || Math.abs(p.om) > .03) busy = true; else p.th = p.om = 0; });
    draw(); if (guess !== null && clock > SECS) verdict();
    if (busy && seen && host.isConnected) raf = requestAnimationFrame(step); };
  const run = () => { if (!raf && seen) { last = 0; raf = requestAnimationFrame(step); } };
  const go = () => { wipe(); P.forEach(p => { p.th = -START; p.om = 0; }); run(); };
  opts.onclick = e => { const b = e.target.closest('button'); if (!b) return; touched++;
    if (b.dataset.g) { guess = +b.dataset.g; opts.querySelectorAll('button').forEach(x => { x.disabled = true; x.setAttribute('aria-pressed', String(x === b)); }); say.textContent = 'Watch the marks. Each one is a full swing.'; go(); }
    else if (b.hasAttribute('data-again')) go();
    else { round = b.hasAttribute('data-next') ? round + 1 : 0; setUp(); opts.querySelector('button').focus({ preventScroll: true }); } };
  // pull a bob aside and let go
  const angle = (e, i) => { const r = svg.getBoundingClientRect(), k = 520 / r.width; return Math.max(-1.25, Math.min(1.25, Math.atan2((e.clientX - r.left) * k - AT[i], Math.max(4, (e.clientY - r.top) * k - TOP)))); };
  legs.forEach((g, i) => { g.addEventListener('pointerdown', e => { if (guess !== null) return; e.preventDefault(); held = i; touched++; g.setPointerCapture(e.pointerId); host.classList.add('held'); P[i].om = 0; });
    g.addEventListener('pointermove', e => { if (held !== i) return; P[i].th = angle(e, i); draw(); });
    const off = () => { if (held !== i) return; held = -1; host.classList.remove('held'); wipe(); run(); }; g.addEventListener('pointerup', off); g.addEventListener('pointercancel', off); });
  new IntersectionObserver(([x]) => { seen = x.isIntersecting; if (seen) run(); }).observe(host);
  setUp();
};

/* ---------- The doors ---------- */
const DAYS = [['Mon', 18, 'Titration lab, and two practice questions'], ['Tue', 0, ''], ['Wed', 32, 'Lesson: heart and blood. Quiz 4 of 5'], ['Thu', 11, 'Dice and probability lab'], ['Fri', 25, 'Lab report handed in'], ['Sat', 0, ''], ['Sun', 8, 'Two practice questions']];
const top = t => `<small class="fmeg">Example</small><h3>${t}</h3>`;
// money: its name, the lowest and highest price on the slider, the step, where it starts
const CASH = [['ETB', 50, 1000, 10, 300], ['KES', 100, 3000, 50, 800], ['EUR', 5, 60, 1, 20], ['INR', 100, 2000, 20, 500], ['USD', 5, 60, 1, 20]];
const DOORS = {
  parent(el) { el.innerHTML = top('Amina’s week') + `<div class="fmweek" role="group" aria-label="Days">${DAYS.map(([d, m], i) => `<button type="button" data-d="${i}"><i style="height:${m * 2.9}px"></i>${d}</button>`).join('')}</div><p class="fmday" aria-live="polite"></p><div class="fmrow"></div>`;
    const day = i => { el.querySelectorAll('[data-d]').forEach(b => b.setAttribute('aria-pressed', String(+b.dataset.d === i))); const [, m, what] = DAYS[i]; el.querySelector('.fmday').innerHTML = m ? `<b><span data-noi18n>${m}</span> <span>minutes</span></b><span>${what}</span>` : '<b>A day off</b><span>That is fine.</span>'; };
    el.querySelectorAll('[data-d]').forEach(b => b.onclick = () => day(+b.dataset.d)); day(2);
    const row = el.querySelector('.fmrow'); row.innerHTML = ['Well done this week', 'I am proud of you'].map(t => `<button type="button" class="btn ghost sm">${t}</button>`).join('');
    row.onclick = e => { const b = e.target.closest('button'); if (b) row.innerHTML = '<span role="status">Sent. Amina sees it beside her week.</span>'; }; },
  teacher(el) { const S = ['Here', 'Late', 'Absent'], who = ['Chen Wei', 'Liya Girma', 'Mateo Rojas', 'Sara Haddad', 'Yusuf Okoro'], now = [0, 0, 0, 0, 0];
    el.innerHTML = top('The register, in five presses') + `<ul class="fmreg">${who.map((n, i) => `<li><button type="button" data-n="${i}"><b data-noi18n>${n}</b><span data-s="0">Here</span></button></li>`).join('')}</ul><p role="status"></p>`;
    const sum = () => { el.querySelector('p').innerHTML = S.map((s, k) => `<b data-noi18n>${now.filter(x => x === k).length}</b> <span>${s}</span>`).join(' &nbsp; '); };
    el.querySelectorAll('[data-n]').forEach(b => b.onclick = () => { const i = +b.dataset.n, s = b.querySelector('span'); now[i] = (now[i] + 1) % 3; s.dataset.s = now[i]; s.textContent = S[now[i]]; sum(); }); sum(); },
  school(el) { const code = 'K7MQ-2XRA-9TPH';
    el.innerHTML = top('Results on a slip of paper') + `<span class="fmslip" data-noi18n>${code}</span><p>A family without an account types the code from the slip.</p><form class="fmcode"><label><span>The code</span><input name="c" autocomplete="off" spellcheck="false" maxlength="16" value="${code}"></label><button class="btn y">Open the result</button></form><div class="fmout" aria-live="polite"></div>`;
    el.querySelector('form').onsubmit = e => { e.preventDefault(); const ok = e.target.c.value.toUpperCase().replace(/[^A-Z0-9]/g, '') === code.replace(/-/g, '');
      el.querySelector('.fmout').innerHTML = ok ? `<div class="fmres"><b data-noi18n>Mateo R.</b> <span>Grade 8</span><table>${[['Mathematics', 84], ['Biology', 91], ['English', 77]].map(([s, n]) => `<tr><td>${s}</td><td data-noi18n>${n}</td></tr>`).join('')}</table></div>` : '<p class="bad">That code does not fit. Copy it from the slip.</p>'; }; },
  tutor(el) { el.innerHTML = top('What your hours come to') + `<div class="fmsum"><label><span>Money</span><select data-noi18n>${CASH.map(([c], i) => `<option value="${i}">${c}</option>`).join('')}</select></label><label><span>Your price for an hour</span><output class="p" data-noi18n></output><input type="range" name="p"></label><label><span>Hours you teach in a week</span><output class="h" data-noi18n></output><input type="range" name="h" min="1" max="30" value="6"></label></div><p class="fmtot"><b data-noi18n></b><span>in a month</span></p>`;
    const cash = el.querySelector('select'), price = el.querySelector('[name=p]'), hours = el.querySelector('[name=h]'), now = () => { const c = CASH[cash.value][0]; el.querySelector('.p').textContent = `${(+price.value).toLocaleString('en')} ${c}`; el.querySelector('.h').textContent = hours.value; el.querySelector('.fmtot b').textContent = `${Math.round(price.value * hours.value * 52 / 12).toLocaleString('en')} ${c}`; };
    cash.onchange = () => { const [, lo, hi, st, at] = CASH[cash.value]; Object.assign(price, { min: lo, max: hi, step: st }); price.value = at; now(); }; price.oninput = hours.oninput = now; cash.onchange(); }
};
const doors = host => {
  const list = host.querySelector('.who'), phone = host.querySelector('.fmpanel'), made = { student: phone }, wide = matchMedia('(min-width:861px)'); let now = '';
  // the piece stands beside the list, and on a phone right below the row that was pressed
  const place = () => Object.entries(made).forEach(([k, p]) => { const li = list.querySelector(`[data-door="${k}"]`).closest('li'); p.hidden = k !== now; if (wide.matches) { if (p.parentNode !== host) host.append(p); } else if (p.parentNode !== li) li.append(p); });
  const show = k => { now = now === k && !wide.matches ? '' : k; if (now && !made[k]) { const p = made[k] = document.createElement('div'); p.className = 'fmpanel card'; p.id = 'fmp-' + k; DOORS[k](p); }
    list.querySelectorAll('[data-door]').forEach(b => { b.setAttribute('aria-expanded', String(b.dataset.door === now)); b.setAttribute('aria-controls', 'fmp-' + b.dataset.door); }); place(); };
  phone.id = 'fmp-student'; list.querySelectorAll('[data-door]').forEach(b => b.onclick = () => show(b.dataset.door));
  wide.addEventListener('change', () => { if (!now && wide.matches) show('student'); else place(); });
  if (wide.matches) show('student'); else place();
};

/* ---------- Why Supademy ---------- */
const WHY = {
  offline(el) { const rows = [['The labs', 'Run as usual'], ['Books you saved', 'Open from this device'], ['Your lab time', 'Kept here, sent when you are back']];
    el.innerHTML = `<button type="button" class="fmsw" role="switch" aria-checked="true"><i></i><span>The internet is on</span></button><ul class="fmoff"></ul><p>Try it for real: open a lab, switch off your internet, and load the page again.</p>`;
    const b = el.querySelector('button'), paint = on => { b.setAttribute('aria-checked', String(on)); b.querySelector('span').textContent = on ? 'The internet is on' : 'The internet is off'; el.querySelector('ul').innerHTML = rows.map(([a, t]) => `<li><b>${a}</b><span>${on ? 'Ready' : t}</span></li>`).join(''); };
    b.onclick = () => paint(b.getAttribute('aria-checked') !== 'true'); paint(true); },
  language(el) { el.innerHTML = `<div class="fmpick" role="group" aria-label="Language">${STEM.i18n.LANGS.map(([c, n]) => `<button type="button" lang="${c}" data-setlang="${c}" aria-pressed="${c === STEM.i18n.lang}" data-noi18n>${E(n)}</button>`).join('')}</div><p>Press one. This whole page changes, and so do the labs.</p>`;
    el.querySelectorAll('button').forEach(b => b.onclick = () => STEM.i18n.set(b.dataset.setlang)); },
  hints(el) { const H = ['A bigger force speeds it up more. A bigger mass speeds it up less.', 'So divide the force by the mass.', '10 ÷ 2 = ?']; let n = 0;
    el.innerHTML = '<p style="margin-top:0"><b>A 2 kg trolley is pushed with a force of 10 N. What is its acceleration, in m/s²?</b></p><ol class="fmhints"></ol><form class="fmask"><input name="a" inputmode="decimal" autocomplete="off" aria-label="Your answer"><button class="btn y">Check</button><button type="button" class="btn ghost">Give me a hint</button></form><p role="status"></p>';
    const out = el.querySelector('[role=status]'), h = el.querySelector('.btn.ghost');
    h.onclick = () => { const li = document.createElement('li'); li.textContent = H[n++]; el.querySelector('ol').append(li); if (n === H.length) h.hidden = true; };
    el.querySelector('form').onsubmit = e => { e.preventDefault(); const v = e.target.a.value.trim().replace(',', '.'); if (!v) return e.target.a.focus(); out.textContent = Math.abs(parseFloat(v) - 5) < .01 ? 'Yes, 5 m/s². You worked it out yourself.' : n < H.length ? 'Not yet. Take a hint and try again.' : 'Not yet. Look at the last hint again.'; }; },
  names(el) { const N = [['Hidden', 'Student 4821'], ['A nickname', 'Comet'], ['First name and initial', 'Liya G.']];
    el.innerHTML = `<div class="fmpick" role="group" aria-label="Your name on boards">${N.map(([t], i) => `<button type="button" data-i="${i}">${t}</button>`).join('')}</div><ol class="fmboard"><li><span data-noi18n>1. Amina Y.</span><em data-noi18n>420</em></li><li class="me"><span data-noi18n>2. <span class="nm"></span></span><em data-noi18n>385</em></li><li><span data-noi18n>3. Mateo R.</span><em data-noi18n>340</em></li></ol><p>A child starts hidden. Only the child, or a linked parent, can change that.</p>`;
    const pick = i => { el.querySelector('.nm').textContent = N[i][1]; el.querySelectorAll('[data-i]').forEach(b => b.setAttribute('aria-pressed', String(+b.dataset.i === i))); };
    el.querySelectorAll('[data-i]').forEach(b => b.onclick = () => pick(+b.dataset.i)); pick(0); }
};
const why = host => host.querySelectorAll('details').forEach(d => { const make = () => { const b = d.querySelector('div'); if (d.open && !b.firstChild) WHY[d.dataset.why](b); }; d.addEventListener('toggle', make); make(); });

STEM.firstMinute = async view => { if (view.__first) return; view.__first = true;
  for (const [id, f] of [['#fmLab', lab], ['#fmDoors', doors], ['#fmWhy', why]]) try { f(view.querySelector(id)); } catch (e) { console.error('first minute', id, e); }
  await words(); };
})();
