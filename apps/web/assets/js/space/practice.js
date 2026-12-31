/* Practice questions from the labs: three at a time, marked at once with the reason. They are practice only, never a competition's own questions.
   Used on a competition's page (compete-page.js) and on the Compete front page (fronts.js). Loaded by name.
   STEM.practice(box, subject)   box holds a .warea with a button in it; subject is physics, chemistry, biology, math or all
   STEM.practice.key(words)      the subject for a competition's own subject line; '' when the labs have nothing on it */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico;
const css = document.createElement('style');
css.textContent = `
.wopts{display:grid;gap:8px}.wopt{display:flex;align-items:center;justify-content:space-between;gap:10px;min-height:48px;padding:10px 14px;border:1px solid var(--line2);border-radius:12px;background:var(--panel);color:var(--ink);font:inherit;text-align:start;cursor:pointer}.wopt:hover:not(:disabled){border-color:var(--brand)}.wopt:disabled{cursor:default;color:var(--ink);opacity:1}
.wopt .ico{width:20px;height:20px;flex:none}.wopt.right{border-color:light-dark(#15803d,#4ade80);box-shadow:inset 0 0 0 1px light-dark(#15803d,#4ade80)}.wopt.right .ico{color:light-dark(#15803d,#4ade80)}.wopt.wrong{border-color:light-dark(#b42318,#fda29b);box-shadow:inset 0 0 0 1px light-dark(#b42318,#fda29b)}
.wwhy{margin:14px 0 0}.wwhy p{margin:4px 0 14px;max-width:65ch}.wstep{display:flex;gap:6px;margin:0 0 14px}.wstep i{height:5px;flex:1;border-radius:5px;background:var(--line2)}.wstep i.on{background:var(--brand)}
.wlabs{list-style:none;margin:12px 0 16px;padding:0;display:grid}.wlabs a{display:flex;align-items:center;gap:10px;min-height:44px}.wlabs .ico{width:19px;height:19px}
@media (prefers-reduced-motion:no-preference){.wwhy{animation:wrin .22s ease-out}@keyframes wrin{from{opacity:0;transform:translateY(4px)}}}`;
document.head.appendChild(css);
const warmKey = s => { s = String(s || '').toLowerCase(); return /phys/.test(s) ? 'physics' : /chem/.test(s) ? 'chemistry' : /bio/.test(s) ? 'biology' : /math|algebra|geometry|calculus/.test(s) ? 'math' : !s || /science|general|stem/.test(s) ? 'all' : ''; };
const run = async (box, key = 'all', { quiet = false } = {}) => {
  box.seen = box.seen || new Set(); const turn = box.turn = (box.turn || 0) + 1;
  const start = box.querySelector('.warea button'); if (start) start.disabled = true;
  try { await STEM.loadScript('assets/js/lab-lessons.js'); if (STEM.labWords) await STEM.labWords(); } catch (e) { ui.toast('The questions did not load. Check your internet.', 'bad'); if (start) start.disabled = false; return; }
  if (turn !== box.turn) return;      // another subject was pressed meanwhile
  const labs = STEM.SIMS.filter(s => STEM.LESSONS[s.id] && (key === 'all' || s.subject === key) && !box.seen.has(s.id)), pick = [];
  while (pick.length < 3 && labs.length) pick.push(labs.splice(Math.floor(Math.random() * labs.length), 1)[0]);
  if (pick.length < 3) { const none = !box.seen.size && !pick.length; box.seen.clear(); if (none) return; if (!pick.length) return run(box, key, { quiet }); }
  pick.forEach(s => box.seen.add(s.id)); let i = 0, got = 0;
  const area = box.querySelector('.warea'), focus = () => { const h = area.querySelector('h3'); if (h) h.focus({ preventScroll: true }); };
  const ask = () => { const s = pick[i], q = STEM.LESSONS[s.id];
    area.innerHTML = `<div class="wstep" aria-hidden="true">${pick.map((_, n) => `<i class="${n <= i ? 'on' : ''}"></i>`).join('')}</div><h3 tabindex="-1">${E(q.q)}</h3><div class="wopts">${q.a.map((x, n) => `<button type="button" class="wopt" data-n="${n}"><span>${E(x)}</span></button>`).join('')}</div><div class="wwhy" aria-live="polite" hidden></div>`;
    area.querySelectorAll('.wopt').forEach(b => b.onclick = () => { const n = +b.dataset.n, ok = n === q.r; if (ok) got++;
      area.querySelectorAll('.wopt').forEach(x => { x.disabled = true; if (+x.dataset.n === q.r) { x.classList.add('right'); x.insertAdjacentHTML('beforeend', ico('check')); } }); if (!ok) b.classList.add('wrong');
      const why = area.querySelector('.wwhy'); why.hidden = false; why.innerHTML = `<b>${ok ? 'Right!' : 'Not this time.'}</b><p>${E(q.why)}</p><button type="button" class="btn y">${i < pick.length - 1 ? 'Next question' : 'See my score'}</button>`;
      const nx = why.querySelector('button'); nx.onclick = () => { i++; if (i < pick.length) ask(); else end(); focus(); }; nx.focus({ preventScroll: true }); }); };
  const end = () => { area.innerHTML = `<h3 tabindex="-1">You got ${got} of ${pick.length}</h3><p>Try these ideas yourself in the labs:</p><ul class="wlabs">${pick.map(s => `<li><a ${STEM.at.link(s.id)}>${ico('flask')}<span>${E(s.title)}</span></a></li>`).join('')}</ul><button type="button" class="btn">Three more questions</button>`;
    area.querySelector('button').onclick = async () => { await run(box, key); focus(); }; };
  ask(); if (!quiet) focus(); };
STEM.practice = run; STEM.practice.key = warmKey;
})();
