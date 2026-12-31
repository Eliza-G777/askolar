/* The parts of the Learn, Tutors and Compete front pages that answer to a press. Loaded by name (STEM.front in doors.js).
   Learn:   subjects to choose from, and the courses anyone may open: short courses made of our own labs, and courses by tutors. Each opens on the
            spot to show what is inside. A school's own courses are never here: only its students and staff may see them.
   Tutors:  subject, grade and online or in person, with the tutors who match changing at once; what a tutor's own price and hours come to.
   Compete: practice questions from the labs (practice.js).
   Nothing here is made up: courses, tutors and competitions are read as any visitor may read them. The words are in lang/fronts-words.js. */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store, me = () => STEM.state.user;
const safe = async (f, d) => { try { return await f(); } catch (e) { return d; } };
const n = (x, one, many = one + 's') => `${x} ${x === 1 ? one : many}`;

const css = document.createElement('style');
css.textContent = `
.frpanel{background:var(--panel);color:var(--ink);border:1px solid var(--line2);border-radius:20px;padding:clamp(18px,2.4vw,26px);box-shadow:0 1px 1px rgb(12 20 50/.06),0 14px 34px rgb(12 20 50/.09);text-align:start}
.frpanel h2,.frflat h2{margin:0 0 4px;font-size:1.28rem;line-height:1.25;letter-spacing:-.01em}.frpanel>p,.frflat>p{margin:0 0 14px;color:var(--mut)}
.frsubs{list-style:none;margin:0 -10px;padding:0;display:grid}.frsubs li+li{border-top:1px solid var(--line)}
.frsubs button{display:grid;grid-template-columns:44px minmax(0,1fr) auto;gap:14px;align-items:center;width:100%;min-height:64px;padding:9px 10px;border:0;border-radius:12px;background:none;color:inherit;font:inherit;text-align:start;cursor:pointer}
.frsubs button:hover{background:color-mix(in srgb,var(--brand) 6%,transparent)}.frsubs b{display:block;font-size:1.05rem;line-height:1.3}.frsubs span span{display:block;color:var(--mut);font-size:.92rem;line-height:1.4}.frsubs button>.ico{width:18px;height:18px;color:var(--mut)}
.frsubs .logo,.frrow .logo{width:44px;height:44px;margin:0}
.frwrap{container-type:inline-size}
.frbar{display:flex;flex-wrap:wrap;gap:10px 16px;align-items:center;justify-content:space-between;margin:0 0 16px}
.frchips{display:flex;flex-wrap:wrap;gap:8px}.frchips button{min-height:44px;padding:0 16px;border-radius:12px;border:1px solid var(--line2);background:var(--panel);color:var(--ink);font:inherit;font-size:.96rem;cursor:pointer}
.frchips button:hover{border-color:var(--brand)}.frchips button[aria-pressed=true]{background:color-mix(in srgb,var(--tint) 13%,var(--panel));border-color:color-mix(in srgb,var(--ac) 45%,transparent);color:var(--brand-ink);font-weight:600}
.frbar select{min-height:44px;border-radius:12px}
.frgrid{display:grid;gap:26px;align-items:start}
.frlist{list-style:none;margin:0;padding:0;border-top:1px solid var(--line2)}.frlist>li{border-bottom:1px solid var(--line2)}
.frrow{display:grid;grid-template-columns:44px minmax(0,1fr) auto;gap:14px;align-items:center;width:100%;min-height:76px;padding:12px 10px;border:0;background:none;color:inherit;font:inherit;text-align:start;cursor:pointer;border-radius:12px}
.frrow:hover{background:color-mix(in srgb,var(--brand) 5%,transparent)}.frrow b{display:block;font-size:1.06rem;line-height:1.3}.frrow small{display:flex;flex-wrap:wrap;gap:0 12px;margin-top:3px;font-size:.9rem;color:var(--mut);line-height:1.45}
.frrow>.ico{width:18px;height:18px;color:var(--mut);transition:transform .2s}.frrow[aria-expanded=true]>.ico{transform:rotate(90deg)}
.frin{padding:4px 10px 22px}.frin>p{margin:0 0 14px;max-width:62ch}
.frsteps{list-style:none;counter-reset:s;margin:0 0 18px;padding:0}.frsteps li{counter-increment:s;border-top:1px solid var(--line)}
.frsteps summary,.frsteps .frl{display:grid;grid-template-columns:28px minmax(0,1fr) auto;gap:10px;align-items:center;min-height:48px;padding:8px 0;cursor:pointer;list-style:none}.frsteps .frl{cursor:default}.frsteps summary::-webkit-details-marker{display:none}
.frsteps summary::before,.frsteps .frl::before{content:counter(s);display:grid;place-items:center;width:26px;height:26px;border-radius:50%;background:color-mix(in srgb,var(--brand) 11%,transparent);color:var(--brand-ink);font-size:.86rem;font-weight:700}
.frsteps li.done summary::before{content:"✓";background:var(--ok);color:light-dark(#fff,#052e16)}
.frsteps summary>span{font-weight:550;line-height:1.35}.frsteps small{color:var(--mut);font-size:.86rem;white-space:nowrap}.frsteps summary:hover>span{text-decoration:underline;text-underline-offset:3px}
.frsteps details>div{padding:0 0 14px 38px}.frsteps details p{margin:0 0 10px;color:var(--mut);max-width:56ch}.frsteps h4{margin:14px 0 4px;font-size:1rem}
.frin .row .btn{min-height:44px}
@container (min-width:900px){.frgrid.wide{grid-template-columns:minmax(0,1fr) minmax(0,1.08fr);gap:44px}.frgrid.wide .frside{position:sticky;top:84px;background:var(--panel);border:1px solid var(--line2);border-radius:20px;padding:24px 26px 6px;max-height:calc(100vh - 104px);overflow:auto}
.frgrid.wide .frrow[aria-expanded=true]{background:color-mix(in srgb,var(--brand) 9%,transparent)}.frgrid.wide .frrow[aria-expanded=true]>.ico{transform:none;color:var(--brand-ink)}.frside h3{margin:0 0 8px;font-size:1.4rem;letter-spacing:-.01em;outline:0}.frside .frin{padding:0 0 18px}}
.frgroup{border:0;margin:0 0 16px;padding:0}.frgroup legend{padding:0;margin:0 0 8px;font-weight:600}.frpanel .frchips button{min-height:44px;padding:0 13px}
.frhits{border-top:1px solid var(--line2);padding-top:16px;display:grid;grid-template-columns:auto minmax(0,1fr);gap:4px 14px;align-items:center}
.frhits .faces{display:flex;grid-row:span 2}.frhits .faces>*{width:46px;height:46px;border-radius:50%;object-fit:cover;border:3px solid var(--panel);margin-inline-start:-9px;font-size:.84rem;letter-spacing:-.02em;display:grid;place-items:center;background:color-mix(in srgb,var(--tc,var(--brand)) 16%,var(--panel));color:var(--ink);font-weight:700}.frhits .faces>*:first-child{margin-inline-start:-3px}
.frhits b{font-size:1.12rem;line-height:1.3}.frhits p{margin:0;color:var(--mut);font-size:.95rem}.frhits .btn{grid-column:1/-1;justify-content:center;margin-top:12px;min-height:46px}
.frearn .frsum,.frpanel .frsum{display:grid;gap:18px;margin:0 0 6px}.frsum label{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:4px 12px;font-weight:600}.frsum output{font-variant-numeric:tabular-nums}.frsum input{grid-column:1/-1;width:100%;height:44px;margin:0;accent-color:var(--brand);cursor:pointer}
.frtotal{border-top:1px solid var(--line2);padding-top:14px;margin:0 0 14px}.frtotal b{display:block;font-size:clamp(1.7rem,3.6vw,2.3rem);line-height:1.1;letter-spacing:-.02em;font-variant-numeric:tabular-nums}.frtotal span{color:var(--mut)}
.frearn{max-width:560px;margin-top:26px}.frpanel .note,.frearn .note{font-size:.92rem;color:var(--mut);margin:0 0 14px}
.frquiz .warea:has(h3){min-height:290px}.frquiz h3{margin:0 0 12px;font-size:1.12rem;line-height:1.4;outline:0}.frquiz .frchips{margin:0 0 18px}.frquiz.flat{margin:28px 0}
.frnext{display:flex;align-items:center;gap:12px;border-top:1px solid var(--line2);margin:18px 0 0;padding-top:12px;min-height:52px;text-decoration:none;color:inherit}.frnext b{display:block;line-height:1.3}.frnext small{color:var(--mut);font-size:.92rem}.frnext:hover b{text-decoration:underline;text-underline-offset:3px}.frnext .ico{width:22px;height:22px;flex:none;color:var(--mut)}
.frmore{margin-top:38px}.frmore>h2{margin:0 0 4px}.frmore>p{color:var(--mut);margin:0 0 18px}
.frnone{padding:6px 0}.frnone p{margin:0 0 10px}
@media (prefers-reduced-motion:no-preference){.frin{animation:frin .2s ease-out}@keyframes frin{from{opacity:0}}}
@media (prefers-reduced-motion:reduce){.frrow>.ico{transition:none}}`;
document.head.appendChild(css);
// somebody who changes the language while one of these pages is open gets its words too
new MutationObserver(async () => { const l = STEM.i18n.lang; if (l === 'en' || !document.querySelector('.frpanel,.frwrap,.lvplan,.lvcmp,.lvseason,.lvviews')) return; await STEM.i18n.load(l); await STEM.loadScript('assets/js/lang/fronts-words.js').catch(() => {}); if (STEM.i18n.lang === l) STEM.i18n.refresh(); }).observe(document.documentElement, { attributes: true, attributeFilter: ['lang'] });

/* ---------- Learn ---------- */
// The short courses: our own labs in a sensible order, the project studio last. A lab the admin has hidden drops out; a course needs two that are open.
const PATHS = [
  ['physics', 'Forces, motion and machines', 'Predict how things move, then check it: pushes, throws, swings, levers and gears.', ['forces-motion', 'projectile-motion', 'pendulum-energy', 'machines-lab', 'cad-studio']],
  ['physics', 'Electricity, from a bulb to a dam', 'Build circuits, measure them, and find out how a village gets its power.', ['circuit-builder', 'ohms-law', 'phet-circuit-kit', 'electricity-maker', 'circuit-studio']],
  ['chemistry', 'Chemical reactions', 'Mix, balance and speed up reactions, and see what the particles are doing.', ['hands-on-fizz', 'reaction-mixer', 'balance-equations', 'collision-theory', 'molecule-studio']],
  ['chemistry', 'Acids and bases', 'Test everyday liquids, then use a titration to find an unknown concentration.', ['ph-scale', 'titration-lab']],
  ['biology', 'Cells, enzymes and genes', 'Go inside a cell, follow what crosses its wall, and see how a trait is passed on.', ['cell-explorer', 'membrane-diffusion', 'enzyme-lab', 'genetics-lab']],
  ['biology', 'The human body at work', 'Take the body apart organ by organ, then watch the heart, lungs and nerves do their work.', ['dissection-lab', 'heart-detail', 'breathing-lab', 'nerve-muscle']],
  ['biology', 'Living things and fair tests', 'Follow two animal populations, then design an experiment of your own.', ['predator-prey', 'bio-studio']],
  ['math', 'Graphs, circles and waves', 'Move and stretch graphs, and see where the sine wave comes from.', ['graph-transformer', 'unit-circle']],
  ['math', 'Shapes, chance and data', 'Prove it by hand: circles and triangles, dice, solids and statistics.', ['geometry-hands', 'dice-probability', 'applied-math']],
  ['math', 'Calculus you can see', 'From a tangent on a curve to solids of revolution, one rule at a time.', ['calculus-motion', 'calculus-steps', 'advanced-calculus', 'math-studio']],
  ['coding', 'First steps in code', 'Write short programs that answer science and maths questions.', null]
];
const span = level => { const g = String(level || '').match(/\d+/g); return g ? [+g[0], +(g[1] || g[0])] : null; };
const ownCourses = () => { const subs = STEM.state.subjects.filter(s => s.published !== false), labs = STEM.state.labs.filter(l => l.published !== false);
  return PATHS.map(([subject, title, goal, ids], i) => { if (!subs.some(s => s.id === subject)) return null;
    const list = ids ? ids.map(id => labs.find(l => l.id === id)).filter(Boolean) : labs.filter(l => l.subject_id === subject && l.kind === 'code').slice(0, 8); if (list.length < 2) return null;
    const g = list.map(l => span(l.level)).filter(Boolean), lo = Math.min(...g.map(x => x[0])), hi = Math.max(...g.map(x => x[1]));
    return { key: 'p' + i, subject, title, goal, labs: list, lo, hi, grade: g.length ? (lo === hi ? `Grade ${lo}` : `Grade ${lo}–${hi}`) : '' }; }).filter(Boolean); };
const tutorCourses = async (skip = []) => (await safe(() => store().tutorCourses(null), []) || []).filter(c => !skip.some(x => x.id === c.id)).map(c => { const g = span(c.grade);
  return { key: c.id, subject: c.subject_id || '', title: c.title, goal: c.description || '', tutor: c, lo: g ? g[0] : 1, hi: g ? g[1] : 12, grade: c.grade || '' }; });
const subName = id => (ui.subj(id) || {}).name || 'Other subjects', subColor = id => (ui.subj(id) || {}).color || '#1b3a8c';
const mark = c => STEM.logos.html(c.tutor ? c.tutor.logo : '', subColor(c.subject), c.subject, 'logo');

const inside = async (c, done) => {
  if (!c.tutor) { const next = c.labs.find(l => !done.has(l.id)) || c.labs[0], got = c.labs.filter(l => done.has(l.id)).length;
    return `<div class="frin"><p>${E(c.goal)}</p><ol class="frsteps">${c.labs.map((l, i) => `<li class="${done.has(l.id) ? 'done' : ''}"><details${l === next ? ' open' : ''}><summary><span>${E(l.title)}</span><small>${E(l.level || '')}</small></summary><div><p>${E(l.blurb || '')}</p><a class="btn sm" ${STEM.at.link(l.id)}>Open this lab</a></div></details></li>`).join('')}</ol>
      ${got ? `<p>${got === c.labs.length ? 'You finished this course.' : `You finished ${got} of ${c.labs.length} labs.`}</p>` : ''}<div class="row"><a class="btn y" ${STEM.at.link(next.id)}>${got && got < c.labs.length ? 'Continue' : 'Start the course'}</a></div></div>`; }
  const p = await safe(() => store().tutorCoursePage(c.key), null), href = STEM.at.link('tutor-course/' + c.key), les = p ? p.lessons || [] : [], units = p ? p.units || [] : [];
  const rest = les.filter(l => !units.some(u => u.id === l.unit_id)), item = l => `<li><div class="frl"><span>${E(l.title)}</span><small>${l.minutes || 45} min</small></div></li>`;
  return `<div class="frin"><p>${E(c.goal)}</p>${units.map(u => { const own = les.filter(l => l.unit_id === u.id); return own.length ? `<h4>${E(u.title)}</h4><ol class="frsteps">${own.map(item).join('')}</ol>` : ''; }).join('')}${rest.length ? `<ol class="frsteps">${rest.map(item).join('')}</ol>` : ''}
    <div class="row"><a class="btn y" ${href}>See the course</a></div></div>`; };

const pickState = { subject: '', grade: '', open: '' };      // kept while the site is open, also when a live update draws the page again
const catalogue = async (box, list) => {
  const done = new Set(me() ? (await safe(() => store().myProgress(), [])).filter(p => p.completed).map(p => p.lab_id) : []);
  const subs = [...new Set(list.map(c => c.subject))]; if (!subs.includes(pickState.subject)) pickState.subject = '';
  const grades = []; for (let g = Math.min(...list.map(c => c.lo)); g <= Math.max(...list.map(c => c.hi)); g++) grades.push(g);
  if (!grades.includes(+pickState.grade)) pickState.grade = '';
  box.innerHTML = `<div class="frwrap"><div class="frbar"><div class="frchips" role="group" aria-label="Subject"><button type="button" data-s="">All subjects</button>${subs.map(s => `<button type="button" data-s="${E(s)}">${E(subName(s))}</button>`).join('')}</div>
    <select aria-label="Grade"><option value="">All grades</option>${grades.map(g => `<option value="${g}"${+pickState.grade === g ? ' selected' : ''}>Grade ${g}</option>`).join('')}</select></div>
    <div class="frgrid"><ul class="frlist"></ul><div class="frside" hidden></div></div></div>`;
  const grid = box.querySelector('.frgrid'), ul = box.querySelector('.frlist'), side = box.querySelector('.frside'), wide = () => box.clientWidth >= 900;
  let open = null, turn = 0;
  const show = async (c, press) => { const my = ++turn; ul.querySelectorAll('.frin').forEach(x => x.remove()); open = c; pickState.open = c ? c.key : ''; const w = wide(); grid.classList.toggle('wide', w); side.hidden = !w || !c;
    ul.querySelectorAll('.frrow').forEach(b => b.setAttribute('aria-expanded', String(!!c && b.dataset.k === c.key))); if (!c) return;
    const html = await inside(c, done); if (my !== turn) return;
    if (w) { side.innerHTML = `<h3 tabindex="-1">${E(c.title)}</h3>${html}`; side.scrollTop = 0; if (press && press.detail === 0) side.querySelector('h3').focus({ preventScroll: true }); }   // detail 0: opened with the keyboard
    else { const b = [...ul.querySelectorAll('.frrow')].find(x => x.dataset.k === c.key); if (b) b.insertAdjacentHTML('afterend', html); } };
  const draw = () => { const g = +pickState.grade, hits = list.filter(c => (!pickState.subject || c.subject === pickState.subject) && (!g || (c.lo <= g && c.hi >= g)));
    box.querySelectorAll('[data-s]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.s === pickState.subject)));
    ul.innerHTML = hits.map(c => `<li><button type="button" class="frrow" data-k="${E(c.key)}" aria-expanded="false">${mark(c)}<span><b>${E(c.title)}</b><small>${c.tutor ? `<span>${n(+c.tutor.lectures || 0, 'lecture')}</span>` : `<span>${n(c.labs.length, 'lab')}</span>`}${c.grade ? `<span>${E(c.grade)}</span>` : ''}${c.tutor ? `<span>By ${E(c.tutor.tutor_name)}</span>${c.tutor.price && STEM.pay ? `<span>${STEM.pay.money(c.tutor.price)}</span>` : ''}` : ''}</small></span>${ico('arrow')}</button></li>`).join('') || '<li><p class="empty">No course for this grade yet. Try another subject or all grades.</p></li>';
    ul.querySelectorAll('.frrow').forEach(b => b.onclick = e => { const c = hits.find(x => x.key === b.dataset.k); if (open === c && !wide()) show(null); else show(c, e); });
    show(hits.find(c => c.key === pickState.open) || (wide() ? hits[0] || null : null)); };
  box.querySelectorAll('[data-s]').forEach(b => b.onclick = () => { pickState.subject = b.dataset.s; draw(); });
  box.querySelector('select').onchange = e => { pickState.grade = e.target.value; draw(); };
  let was = wide(); const ro = new ResizeObserver(() => { if (!box.isConnected && was !== null) { if (box.dataset.seen) ro.disconnect(); return; } box.dataset.seen = 1; if (wide() !== was) { was = wide(); show(open || (was ? list[0] : null)); } }); ro.observe(box);
  draw(); return s => { pickState.subject = s; pickState.grade = ''; box.querySelector('select').value = ''; draw(); };
};
const learn = async el => {
  const own = ownCourses(), list = own.concat(await tutorCourses()), box = el.querySelector('.frcourses'), hero = el.querySelector('.frpick');
  if (!list.length) { el.querySelector('.frcsec').hidden = true; hero.hidden = true; return; }
  const go = await catalogue(box, list), subs = [...new Set(list.map(c => c.subject))];
  hero.removeAttribute('style'); hero.innerHTML = `<div class="frpanel"><h2>What do you want to learn?</h2><p>Choose a subject to see its courses.</p><ul class="frsubs">${subs.map(s => { const cs = list.filter(c => c.subject === s); return `<li><button type="button" data-go="${E(s)}">${STEM.logos.html('', subColor(s), s, 'logo')}<span><b>${E(subName(s))}</b><span>${E(cs[0].title)}</span></span>${ico('arrow')}</button></li>`; }).join('')}</ul></div>`;
  hero.querySelectorAll('[data-go]').forEach(b => b.onclick = () => { go(b.dataset.go); const sec = el.querySelector('.frcsec'); sec.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion:reduce)').matches ? 'auto' : 'smooth', block: 'start' }); const on = box.querySelector('[data-s][aria-pressed=true]'); if (on) on.focus({ preventScroll: true }); });
};
// under a student's own courses
const more = async (el, mine) => { const list = ownCourses().concat(await tutorCourses(mine)); if (!list.length) { el.hidden = true; return; }
  el.innerHTML = '<h2>More courses you can open</h2><p>Short courses made of our labs, and courses by tutors. Look inside before you start.</p><div></div>'; await catalogue(el.lastElementChild, list); };

/* ---------- Tutors ---------- */
const birr = x => Math.round(x).toLocaleString('en-US');
const earn = (box, start) => { box.insertAdjacentHTML('beforeend', `<div class="frsum"><label><span>Your price for an hour</span><output class="fro1"></output><input type="range" class="frr" min="50" max="1000" step="10" value="${start}"></label><label><span>Hours you teach in a week</span><output class="fro2"></output><input type="range" class="frh" min="1" max="30" value="6"></label></div>
    <p class="frtotal" aria-live="polite"><b></b><span>a month, before any costs of your own</span></p><p class="note">You choose the price and the hours. Families pay you directly.</p>`);
  const r = box.querySelector('.frr'), h = box.querySelector('.frh'), draw = () => { box.querySelector('.fro1').textContent = `${birr(r.value)} birr`; box.querySelector('.fro2').textContent = n(+h.value, 'hour'); r.setAttribute('aria-valuetext', `${r.value} birr`); box.querySelector('.frtotal b').textContent = `${birr(r.value * h.value * 52 / 12)} birr`; };
  r.oninput = h.oninput = draw; draw(); };
const tutors = async (el, list) => {
  const hero = el.querySelector('.frmatch'), T = STEM.tutorLists, rates = list.map(t => +t.hour_rate).filter(x => x > 0).sort((a, b) => a - b), mid = rates.length ? Math.min(1000, Math.round(rates[rates.length >> 1] / 10) * 10) : 200;
  const side = el.querySelector('.frearn'); if (side) { side.innerHTML = '<h3>What your lessons could come to</h3>'; earn(side, mid); }
  if (!hero) return; hero.removeAttribute('style');
  if (!list.length) { hero.innerHTML = '<div class="frpanel"><h2>Could you be a tutor here?</h2><p>Move the sliders to see what your lessons could come to.</p></div>'; const p = hero.firstElementChild; earn(p, mid);
    if (!me()) p.insertAdjacentHTML('beforeend', `<a class="btn y" ${STEM.at.link('signup-tutor')} data-from="tutors">Start teaching</a>`); return; }
  const subs = [...new Set(list.flatMap(t => t.subjects || []))], grades = T.grades.filter(g => list.some(t => (t.grades || []).includes(g))), pick = { s: '', g: '', m: '' };
  const group = (k, title, opts) => opts.length > 1 ? `<fieldset class="frgroup"><legend>${title}</legend><div class="frchips">${opts.map(([v, l]) => `<button type="button" data-k="${k}" data-v="${E(v)}" aria-pressed="false">${E(l)}</button>`).join('')}</div></fieldset>` : '';
  hero.innerHTML = `<div class="frpanel"><h2>Who can help you?</h2><p>Press what fits. You can change it at any time.</p>${group('s', 'Subject', subs.map(s => [s, T.name(s)]))}${group('g', 'Grade', grades.map(g => [g, g]))}${group('m', 'How', [['online', 'Online'], ['in_person', 'In person']].filter(([k]) => list.some(t => t[k])))}<div class="frhits" aria-live="polite"></div></div>`;
  const out = hero.querySelector('.frhits'), sec = el.querySelector('.tfind');
  const draw = first => { const hits = list.filter(t => (!pick.s || (t.subjects || []).includes(pick.s)) && (!pick.g || (t.grades || []).includes(pick.g)) && (!pick.m || t[pick.m]));
    hero.querySelectorAll('[data-k]').forEach(b => b.setAttribute('aria-pressed', String(pick[b.dataset.k] === b.dataset.v)));
    out.innerHTML = hits.length ? `<span class="faces" aria-hidden="true">${hits.slice(0, 4).map(t => T.photo(t, 'frface')).join('')}</span><b>${pick.s || pick.g || pick.m ? (hits.length === 1 ? '1 tutor matches' : `${hits.length} tutors match`) : n(hits.length, 'checked tutor')}</b><p>${hits.slice(0, 3).map(t => `<span>${E(t.full_name)}</span>`).join(', ')}</p><button type="button" class="btn y">${hits.length === 1 ? 'See this tutor' : 'See these tutors'}</button>` : '<b>No tutor matches all of this yet</b><p>Take one choice away to see who is close.</p>';
    const b = out.querySelector('.btn'); if (b) b.onclick = () => { if (hits.length === 1) STEM.at.hash = 'tutor/' + hits[0].username; else sec.scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion:reduce)').matches ? 'auto' : 'smooth', block: 'center' }); };
    // the list further down follows the same choice
    if (!first) [['.ts', pick.s], ['.tg', pick.g], ['.tm', pick.m]].forEach(([q, v]) => { const s = sec.querySelector(q); if (s && s.value !== v) { s.value = v; s.dispatchEvent(new Event('input')); } }); };
  hero.querySelectorAll('[data-k]').forEach(b => b.onclick = () => { const k = b.dataset.k; pick[k] = pick[k] === b.dataset.v ? '' : b.dataset.v; draw(); }); draw(true);
};

/* ---------- Compete ---------- */
const compete = async (box, open) => {
  await STEM.loadScript('assets/js/space/practice.js');
  const old = [...document.querySelectorAll('.frquiz')].find(x => x !== box && x.firstElementChild && x.className === box.className); if (old) { box.replaceWith(old); return; }   // a live update drew the page again: keep the question
  const flat = box.classList.contains('flat'), subs = STEM.state.subjects.filter(s => ['physics', 'chemistry', 'biology', 'math'].includes(s.id) && s.published !== false), first = [...open].sort((a, b) => new Date(a.ends_at) - new Date(b.ends_at))[0];
  const days = first ? Math.ceil((new Date(first.ends_at) - Date.now()) / 864e5) : 0;
  box.removeAttribute('style'); box.innerHTML = `<div class="frpanel"><h2>${flat ? 'Practise before you enter' : 'Can you answer this?'}</h2><p>Practice questions from our labs. Nothing is saved.</p>${STEM.i18n.lang === 'en' ? '' : '<p>The questions are in English.</p>'}
    <div class="frchips" role="group" aria-label="Subject"><button type="button" data-q="all">Mixed</button>${subs.map(s => `<button type="button" data-q="${E(s.id)}">${E(s.name)}</button>`).join('')}</div><div class="warea"><button type="button" class="btn y">Try three questions</button></div>
    ${first ? `<a class="frnext" ${STEM.at.link('competition/' + first.id)}>${ico('trophy')}<span><b>${E(first.title)}</b><small>${days === 1 ? 'Ends in 1 day' : `Ends in ${days} days`}</small></span></a>` : ''}</div>`;
  let key = 'all'; const tab = () => box.querySelectorAll('[data-q]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.q === key))); tab();
  const area = box.querySelector('.warea'); area.querySelector('button').onclick = () => STEM.practice(box, key);
  box.querySelectorAll('[data-q]').forEach(b => b.onclick = () => { key = b.dataset.q; tab(); STEM.practice(box, key, { quiet: true }); });
  if (!flat && !STEM.lowData.on()) STEM.practice(box, key, { quiet: true });      // on a visitor's first look the question is already there, unless data is to be saved
};
STEM.fronts = { learn, more, tutors, compete };
})();
