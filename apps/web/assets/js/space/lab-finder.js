/* The lab finder: every lab in three clear parts, the same on the public Labs page and in a person's own Labs.
   Labs (Supademy's own benches), Project studios (make something and keep it) and Simulations (free ones from other makers).
   Search, subject and grade work on all three. Loaded by name, with its own styles. */
(() => {
const style = document.createElement('style'); style.textContent = `
.lfn{display:grid;gap:16px;min-width:0}
.lfbar{display:grid;gap:12px;padding:14px;border:1px solid var(--line);border-radius:18px;background:var(--bg)}
.lfparts{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:4px;padding:4px;border-radius:14px;background:var(--surface)}
:root .lfparts button{display:flex;align-items:center;justify-content:center;gap:8px;min-height:46px;padding:6px 10px;border:0;border-radius:11px;background:none;box-shadow:none;color:var(--mut);font:inherit;font-weight:650;font-size:15px;line-height:1.2;cursor:pointer}
:root .lfparts button[aria-pressed=true]{background:var(--brand);color:var(--panel)}
.lfparts .ico{width:18px;height:18px;flex:none}.lfparts small{font-weight:600;font-size:var(--text)}
.lffind{display:flex;flex-wrap:wrap;gap:10px}
.lffind label{flex:1 1 240px;display:flex;align-items:center;gap:8px;min-height:46px;padding:0 12px;border:1px solid var(--line2);border-radius:12px;background:var(--panel)}
.lffind label:focus-within{outline:2px solid var(--brand);outline-offset:1px}
.lffind input{flex:1;min-width:0;border:0;outline:0;background:none;color:var(--ink);font:inherit;padding:8px 0}
.lffind .ico{width:18px;height:18px;color:var(--mut)}
.lffind select{flex:0 1 150px;min-height:46px;border:1px solid var(--field);border-radius:12px;background:var(--panel);color:var(--ink);font:inherit;padding:0 10px}
.lfsubs{display:flex;gap:8px;overflow-x:auto;scrollbar-width:none;padding:2px;margin:-2px}.lfsubs::-webkit-scrollbar{display:none}
:root .lfsubs button{flex:none;display:inline-flex;align-items:center;gap:7px;min-height:42px;padding:0 14px;border:1px solid var(--line2);border-radius:99px;background:var(--panel);box-shadow:none;color:var(--ink);font:inherit;font-size:14.5px;font-weight:600;cursor:pointer}
.lfsubs i{display:none}.lfsubs small{color:var(--mut);font-weight:500}
:root .lfsubs button[aria-pressed=true]{border-color:var(--brand);background:color-mix(in srgb,var(--tint) 12%,var(--panel));color:var(--brand-ink)}
.lfnote{margin:0;color:var(--mut)}
.lfsub{display:grid;gap:12px;min-width:0}.lfsub+.lfsub{margin-top:14px}
.lfsh{display:flex;align-items:center;gap:12px}.lfsh h3{margin:0;font-size:20px;line-height:1.2}.lfsh p{margin:0;font-size:var(--text);color:var(--mut)}
.lfsh .lfi{display:grid;place-items:center;flex:none;width:42px;height:42px;border-radius:12px;background:color-mix(in srgb,var(--c) 15%,var(--bg));color:var(--c)}
.lfsh a{margin-inline-start:auto;white-space:nowrap;font-weight:600;font-size:14.5px}
.lftop{margin:4px 0 -4px;font-weight:650;font-size:var(--text);color:var(--mut)}
.lfgrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,250px),1fr));gap:10px}
.lfcard{position:relative;display:grid;grid-template-columns:minmax(0,1fr) auto;gap:4px 10px;align-content:start;padding:14px;border:1px solid var(--line);border-radius:14px;background:var(--panel);color:var(--ink);text-decoration:none;transition:border-color .15s,transform .15s}
.lfcard:hover{border-color:var(--brand);transform:translateY(-2px)}
.lfimg{grid-column:1/-1;display:block;margin:-14px -14px 8px;aspect-ratio:3/2;overflow:hidden;border-radius:13px 13px 0 0;border-bottom:1px solid var(--line);background:var(--surface)}.lfimg img{display:block;width:100%;height:100%;object-fit:cover;transition:transform .35s}.lfcard:hover .lfimg img{transform:scale(1.04)}.lfstud .lfimg{margin:-18px -18px 0;border-radius:17px 17px 0 0}.lfstud .lfimg~.lfpic{display:none}
.lfcard b{font-size:16px;line-height:1.3}.lfcard p{grid-column:1/-1;margin:0;font-size:var(--text);line-height:1.45;color:var(--mut);display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.lfcard .lfm{grid-column:1/-1;display:flex;flex-wrap:wrap;gap:4px 10px;margin-top:4px;font-size:var(--text);color:var(--mut)}
.lfcard .lfgo{display:grid;place-items:center;width:28px;height:28px;border-radius:50%;background:color-mix(in srgb,var(--c) 14%,var(--panel));color:var(--c)}.lfgo .ico{width:15px;height:15px}
.lfst{font-weight:650}.lfst.done{color:var(--ok)}.lfst.doing{color:light-dark(#8a5a00,#f3c969)}
.lfstud{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,290px),1fr));gap:14px}
.lfstud article{display:flex;flex-direction:column;gap:10px;padding:18px;border:1px solid var(--line);border-radius:18px;background:linear-gradient(180deg,color-mix(in srgb,var(--c) 9%,var(--panel)),var(--panel) 60%)}
.lfstud svg.lfpic{width:52px;height:52px;padding:11px;border-radius:15px;background:var(--c);fill:none;stroke:#fff;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
.lfstud h4{margin:0;font-size:18px}.lfstud small{color:var(--mut)}.lfstud p{margin:0;flex:1;font-size:14.5px;line-height:1.5}
.lfstud footer{display:flex;flex-wrap:wrap;gap:8px}
@media(max-width:560px){.lfbar{padding:10px}:root .lfparts button{flex-direction:column;gap:2px;font-size:var(--text);min-height:62px;padding:6px 4px}.lfparts small{display:none}.lffind select{flex:1 1 130px}.lfgrid{grid-template-columns:minmax(0,1fr)}.lfcard{padding:12px}.lfcard:has(.lfimg){grid-template-columns:104px minmax(0,1fr) auto;column-gap:14px}.lfcard .lfimg{grid-column:1;grid-row:1/span 4;margin:-12px 0 -12px -12px;aspect-ratio:auto;min-height:100%;border:0;border-inline-end:1px solid var(--line);border-radius:13px 0 0 13px}.lfcard .lfimg~:is(p,.lfm){grid-column:2/-1}}
@media(prefers-reduced-motion:reduce){.lfcard,.lfimg img{transition:none}.lfcard:hover,.lfcard:hover .lfimg img{transform:none}}
`; document.head.appendChild(style);
const ui = STEM.ui, { E, subj } = ui, ico = STEM.ico, KEY = 'askolarFinder';
const ICON = { chemistry: 'flask', physics: 'bolt', biology: 'leaf', math: 'sigma', coding: 'code' };
const isStudio = l => STEM.STUDIOS.some(x => x.id === l.id);
const PARTS = [
  ['labs', 'Labs', 'flask', l => !isStudio(l) && !(l.kind === 'embed' && l.open), 'Experiments you can run here. Change one thing at a time and see what happens.'],
  ['studios', 'Project studios', 'cube', isStudio, 'Design and build something of your own, and keep it as a project.'],
  ['more', 'Simulations', 'compass', l => l.kind === 'embed' && l.open && !isStudio(l), 'Free simulations from other makers. They need the internet.']];
const grades = l => { const m = /(\d{1,2})(?:\s*[–-]\s*(\d{1,2}))?/.exec(l.level || ''); return m ? [+m[1], +(m[2] || m[1])] : null; };
const fits = (l, g) => { const r = g && grades(l); return !r || (g >= r[0] && g <= r[1]); };
const narrow = matchMedia('(max-width:560px)').matches;
// the lab as it looks when it runs (the build copies the pictures); a lab without one simply has no picture
const night = () => (document.documentElement.dataset.theme || (matchMedia('(prefers-color-scheme:dark)').matches ? 'dark' : 'light')) === 'dark';
const pic = l => STEM.lowData.on() || !STEM.SIMS.some(s => s.id === l.id) ? '' : `<span class="lfimg"><img src="assets/img/labs/${E(l.id)}-${night() ? 'dark' : 'light'}.webp" alt="" width="480" height="320" loading="lazy" decoding="async"></span>`;

/* box: where to draw · progress: the person's lab progress ([] for visitors) · track: show what is done */
STEM.labFinder = (box, { progress = [], track = false } = {}) => {
  let f = { part: 'labs', q: '', s: '', g: 0, st: '' };
  try { Object.assign(f, JSON.parse(sessionStorage.getItem(KEY) || '{}'), { q: '' }); } catch (e) {}
  if (!track) f.st = '';
  const by = Object.fromEntries(progress.map(p => [p.lab_id, p]));
  const subs = STEM.state.subjects.filter(s => s.published !== false), all = STEM.state.labs.filter(l => l.published !== false && subs.some(s => s.id === l.subject_id));
  const parts = PARTS.filter(p => all.some(p[3])); if (!parts.some(p => p[0] === f.part)) f.part = 'labs'; if (f.s && !subs.some(s => s.id === f.s)) f.s = '';
  const state = l => !by[l.id] ? 'new' : by[l.id].completed ? 'done' : 'doing';
  const words = () => f.q.toLowerCase().split(/\s+/).filter(Boolean);
  const hit = l => { const t = [l.title, l.blurb, subj(l.subject_id).name, STEM.branchOf(l), l.level].join(' ').toLowerCase(); return words().every(w => t.includes(w)); };
  const match = l => fits(l, f.g) && hit(l) && (!f.st || state(l) === f.st);
  box.classList.add('lfn');
  box.innerHTML = `<div class="lfbar"><div class="lfparts" role="group" aria-label="Kind of lab">${parts.map(([id, t, i]) => `<button type="button" data-part="${id}">${ico(i)}<span>${t}</span> <small></small></button>`).join('')}</div>
    <div class="lffind"><label>${ico('search')}<input type="search" class="lq" placeholder="Search labs" aria-label="Search labs" autocomplete="off"></label>
      <select class="lfg" aria-label="Grade"><option value="0">All grades</option>${[9, 10, 11, 12].map(g => `<option value="${g}">Grade ${g}</option>`).join('')}</select>
      ${track ? '<select class="lst" aria-label="Status"><option value="">Any status</option><option value="new">Not started</option><option value="doing">In progress</option><option value="done">Completed</option></select>' : ''}</div>
    <div class="lfsubs lsubs" role="group" aria-label="Subject"></div></div><p class="lfnote"></p><div class="lflist" aria-live="polite"></div>`;
  const $ = s => box.querySelector(s), list = $('.lflist');
  $('.lfg').value = f.g; if ($('.lst')) $('.lst').value = f.st;
  const card = l => { const c = subj(l.subject_id).color, st = track ? state(l) : '';
    return `<a class="lfcard" href="#${E(l.id)}" style="--c:${E(c)}">${pic(l)}<b>${E(l.title)}</b><span class="lfgo">${ico(st === 'done' ? 'check' : 'arrow')}</span><p>${E(l.blurb || '')}</p>
      <span class="lfm">${l.level ? `<span>${E(l.level)}</span>` : ''}${l.kind === 'code' ? '<span>Python</span>' : l.kind === 'guide' ? '<span>Hands-on</span>' : ''}${st && st !== 'new' ? `<span class="lfst ${st}">${st === 'done' ? 'Completed' : 'In progress'}</span>` : ''}</span></a>`; };
  const studio = l => { const x = STEM.STUDIOS.find(y => y.id === l.id), kind = Object.entries(STEM.PROJECT_KINDS || {}).find(([, v]) => v[1] === l.id), c = kind ? kind[1][2] : subj(l.subject_id).color, tpl = STEM.state.user && kind && (STEM.PROJECT_TEMPLATES || []).some(t => t.kind === kind[0]);
    return `<article style="--c:${E(c)}">${pic(l)}<svg class="lfpic" viewBox="0 0 24 24" aria-hidden="true"><path d="${x.icon}"/></svg><div><h4>${E(l.title)}</h4><small>${E(x.tag)}</small></div><p>${E(l.blurb || '')}</p>
      <footer><a class="btn y sm" href="#${E(l.id)}">Open the studio</a>${tpl ? `<a class="btn ghost sm" href="#my/labs/templates" data-tk="${E(kind[0])}">Start from a template</a>` : ''}</footer></article>`; };
  const draw = () => {
    const FEW = narrow ? 3 : Math.max(3, Math.min(5, Math.floor((box.clientWidth + 14) / 254) || 4));      // one full row of each subject at first
    const part = parts.find(p => p[0] === f.part), found = all.filter(match), mine = found.filter(part[3]);
    box.querySelectorAll('.lfparts button').forEach(b => { b.setAttribute('aria-pressed', String(b.dataset.part === f.part)); b.querySelector('small').textContent = found.filter(parts.find(p => p[0] === b.dataset.part)[3]).length; });
    const n = id => mine.filter(l => !id || l.subject_id === id).length;
    if (f.s && !n(f.s) && !f.q && !f.g && !f.st) f.s = '';
    const bar = $('.lfsubs'), at = bar.scrollLeft;
    bar.innerHTML = `<button type="button" data-s="" aria-pressed="${!f.s}">All</button>` + subs.filter(s => all.some(l => l.subject_id === s.id && part[3](l))).map(s => `<button type="button" data-s="${E(s.id)}" aria-pressed="${f.s === s.id}" style="--c:${E(s.color)}"><i></i><span>${E(s.name)}</span> <small>${n(s.id)}</small></button>`).join(''); bar.scrollLeft = at;
    $('.lfnote').textContent = part[4];
    const show = mine.filter(l => !f.s || l.subject_id === f.s);
    if (!show.length) { const other = parts.find(p => p !== part && found.some(l => p[3](l) && (!f.s || l.subject_id === f.s)));
      list.innerHTML = `<div class="empty"><p>No lab matches here. Try another word, grade or subject.</p>${other ? `<button type="button" class="btn ghost sm lfother" data-part="${other[0]}">Look in ${other[1]}</button>` : ''}</div>`; return; }
    if (f.part === 'studios') { list.innerHTML = `<div class="lfstud">${show.map(studio).join('')}</div>`; return; }
    list.innerHTML = subs.filter(s => show.some(l => l.subject_id === s.id)).map(s => {
      const ls = show.filter(l => l.subject_id === s.id), topics = [...new Set(ls.map(l => STEM.branchOf(l) || ''))], short = !f.s && !f.q && ls.length > FEW;
      const done = track ? ls.filter(l => state(l) === 'done').length : 0;
      const body = short ? `<div class="lfgrid">${topics.flatMap(t => ls.filter(l => (STEM.branchOf(l) || '') === t).slice(0, 2)).slice(0, FEW).map(card).join('')}</div>`
        : topics.map(t => `${topics.length > 1 || t ? `<p class="lftop">${E(t || 'More labs')}</p>` : ''}<div class="lfgrid">${ls.filter(l => (STEM.branchOf(l) || '') === t).map(card).join('')}</div>`).join('');
      return `<section class="lfsub" style="--c:${E(s.color)}"><div class="lfsh"><span class="lfi">${ico(ICON[s.id] || 'layers')}</span><div><h3>${E(s.name)}</h3><p>${done ? `${done} of ${ls.length} completed` : `${ls.length} ${f.part === 'more' ? 'simulations' : 'labs'}`}</p></div>${short ? `<a href="#${E(s.id)}" data-s="${E(s.id)}">See all ${ls.length} →</a>` : f.part === 'labs' ? `<a href="#${E(s.id)}">Subject page →</a>` : ''}</div>${body}</section>`; }).join('');
  };
  const set = o => { Object.assign(f, o); try { sessionStorage.setItem(KEY, JSON.stringify({ part: f.part, s: f.s, g: f.g, st: f.st })); } catch (e) {} draw(); };
  $('.lq').oninput = e => { f.q = e.target.value; draw(); };
  $('.lfg').onchange = e => set({ g: +e.target.value });
  if ($('.lst')) $('.lst').onchange = e => set({ st: e.target.value });
  box.addEventListener('click', e => {
    const p = e.target.closest('[data-part]'), s = e.target.closest('[data-s]');
    if (p) set({ part: p.dataset.part });
    else if (s) { e.preventDefault(); const far = s.tagName === 'A'; set({ s: s.dataset.s }); if (far) { box.scrollIntoView({ block: 'start' }); const b = box.querySelector('.lfsubs [aria-pressed=true]'); if (b) b.focus({ preventScroll: true }); } }
  });
  box.addEventListener('error', e => { if (e.target.closest && e.target.closest('.lfimg')) e.target.closest('.lfimg').remove(); }, true);
  draw();
  return { show: part => set({ part, s: '' }) };
};
})();
