/* The Labs menu at the top of the site.
   Everyone: search every lab, filter by grade, open a subject or a project studio.
   Logged in: it asks what you want to do (once each time you log in) and shapes itself around the answer.
   Students also see their progress in each subject and a "continue" card. Loaded by name just after the page (app.js), with its own styles. */
(() => {
const style = document.createElement('style'); style.textContent = `
.ddmenu.lm{display:block;position:fixed;top:calc(var(--hh,64px) - 4px);left:50%;transform:translateX(-50%);width:min(780px,94vw);max-width:none;max-height:calc(100vh - var(--hh,64px) - 12px);overflow:auto;padding:14px}
.ddmenu.lm::before{top:-12px;height:12px}
.lmbody .ddsubs{grid-column:auto}
nav.main .ddmenu.lm .ddtile,.ddmenu.lm .ddtile{display:flex;flex-direction:column;align-items:stretch;gap:2px;padding:8px 10px}
.ddmenu.lm .ddtile .ddtn{display:flex;flex-direction:row;justify-content:space-between;align-items:center}
.ddmenu.lm .ddtile .lmbar{display:block}
.lmask{display:flex;flex-wrap:wrap;align-items:center;gap:8px 12px;padding:10px 12px;margin-bottom:10px;border-radius:12px;background:color-mix(in srgb,var(--brand,#2563eb) 8%,var(--bg))}
.lmask.done{background:none;padding:0 4px 4px}
.lmq{margin:0;font-weight:650;font-size:15px}.lmask.done .lmq{font-weight:500;font-size:13px;color:var(--mut)}
.lmchips{display:flex;flex-wrap:wrap;gap:6px}
.ddmenu .lmchip,nav.main .ddmenu .lmchip{display:inline-flex;align-items:center;gap:6px;font:inherit;font-size:14px;font-weight:550;padding:7px 12px;min-height:36px;border-radius:99px;border:1px solid var(--line2);background:var(--panel);color:var(--ink);cursor:pointer;text-decoration:none;white-space:nowrap}
.lmchip .ico{width:16px;height:16px;color:var(--mut)}
nav.main .ddmenu .lmchip[aria-pressed=true],.ddmenu .lmchip[aria-pressed=true]{background:var(--brand,#2563eb);border-color:var(--brand,#2563eb);color:#fff}.ddmenu .lmchip[aria-pressed=true] .ico{color:#fff}
.lmchip:hover{border-color:var(--brand,#2563eb)}
.lmfind{display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin-bottom:10px}
.lmsearch{flex:1 1 220px;display:flex;align-items:center;gap:8px;padding:0 10px;border:1px solid var(--line2);border-radius:10px;background:var(--panel);min-height:40px}
.lmsearch .ico{width:17px;height:17px;color:var(--mut)}.lmsearch input{flex:1;border:0;background:none;font:inherit;font-size:14.5px;color:var(--ink);outline:none;min-width:0;padding:8px 0}
.lmsearch:focus-within{outline:2px solid var(--brand,#2563eb);outline-offset:1px}
.lmgrades{display:flex;gap:4px;flex-wrap:wrap}
.lmgrades button{font:inherit;font-size:13px;padding:6px 10px;border-radius:8px;border:1px solid var(--line2);background:var(--panel);color:var(--ink);cursor:pointer;min-height:34px}
.lmgrades button[aria-pressed=true]{background:var(--ink);color:var(--bg);border-color:var(--ink)}
.lmbody{display:grid;grid-template-columns:minmax(0,1.25fr) minmax(0,1fr);gap:6px 16px;min-height:120px}
.lmbody .ddtiles{width:auto}
.lmbar{display:block;height:5px;border-radius:9px;background:var(--line2);overflow:hidden;margin:4px 0 2px}.lmbar i{display:block;height:100%;background:var(--c)}
.ddmenu a .lmok{margin-inline-start:auto;color:#16a34a;display:grid}.lmok .ico{width:16px;height:16px}
.lmres{grid-column:1/-1;display:grid;grid-template-columns:1fr 1fr;gap:2px 14px}.lmres .ddlabel{grid-column:1/-1}.lmres .lmnone,.lmres .ddall{grid-column:1/-1}
.lmnone{margin:4px 8px 8px;color:var(--mut);font-size:13.5px}
.lmfoot{display:flex;flex-wrap:wrap;gap:4px 16px;border-top:1px solid var(--line2);margin-top:8px;padding-top:6px}.lmfoot .ddall{margin-top:0}
@media(max-width:760px){.lmbody,.lmres{grid-template-columns:1fr}}
.lmnav{border-top:1px solid var(--line);margin-top:8px;padding-top:6px}
.ddmenu.lm{width:min(860px,96vw)}.lmbody{grid-template-columns:200px minmax(0,1fr);gap:0 18px;min-height:292px}.ddmenu.lm .ddsubs{border-inline-end:1px solid var(--line);padding-inline-end:12px}
.lmtabs{display:grid;gap:2px;align-content:start}
:root .ddmenu.lm .ddtile.lmtab{display:flex;flex-direction:row;align-items:center;justify-content:space-between;gap:8px;width:100%;min-height:44px;padding:0 12px;border:0;border-radius:10px;background:none;box-shadow:none;color:var(--ink);font:inherit;font-size:15px;text-align:start;cursor:pointer}
:root .ddmenu.lm .lmtab b{font-weight:550}:root .ddmenu.lm .lmtab em{font-style:normal;font-size:13px;color:var(--mut);background:none;padding:0;white-space:nowrap}.lmtab .ico{width:16px;height:16px;color:var(--mut)}
:root .ddmenu.lm .lmtab:hover{background:color-mix(in srgb,var(--brand) 7%,transparent)}:root .ddmenu.lm .lmtab[aria-pressed=true]{background:color-mix(in srgb,var(--brand) 12%,transparent);color:var(--brand-ink)}:root .ddmenu.lm .lmtab[aria-pressed=true] b{font-weight:700}
.lmtopics{columns:2;column-gap:18px}.lmtopics section{break-inside:avoid;padding-bottom:10px}.lmtopics .ddlabel{margin:0;padding:2px 8px}
:root .ddmenu.lm .lmtopics a{display:flex;align-items:center;gap:6px;min-height:30px;padding:3px 8px;border-radius:8px;font-size:14.5px;line-height:1.3;font-weight:500;color:var(--ink);text-decoration:none}:root .ddmenu.lm .lmtopics a:hover{background:color-mix(in srgb,var(--brand) 7%,transparent)}
.ddmenu.lm .lmnav{display:flex;flex-wrap:wrap;gap:2px 4px;margin-top:10px;padding-top:8px;border-top:1px solid var(--line)}.ddmenu.lm .lmnav .pmgrp{display:contents}.ddmenu.lm .lmnav :is(small,.pmgt){display:none}
:root .ddmenu.lm .lmnav a{display:inline-flex;width:auto;align-items:center;gap:6px;min-height:40px;padding:0 10px;margin:0;border-radius:9px;font-size:14px;font-weight:550}.ddmenu.lm .lmnav a>i,.ddmenu.lm .lmnav a>span:first-child:not(:last-child){background:none;width:auto;height:auto;padding:0}.ddmenu.lm .lmnav .ico{width:17px;height:17px}
@media(max-width:760px){.lmbody{grid-template-columns:1fr;min-height:0}.ddmenu.lm .ddsubs{border:0;padding:0}.lmtabs{display:flex;flex-wrap:wrap}:root .ddmenu.lm .ddtile.lmtab{width:auto}.lmtopics{columns:1}}
`; document.head.appendChild(style);
const E = s => STEM.ui.E(s), ico = (n, c) => STEM.ico(n, c);
const KEY = 'askolarLabIntent';
const ASK = {
  learner: [['experiment', 'Do an experiment', 'flask'], ['learn', 'Learn a topic', 'book'], ['project', 'Build a project', 'pen'], ['continue', 'Continue', 'arrow']],
  staff: [['present', 'Show a lab in class', 'eye'], ['find', 'Find a lab', 'search'], ['assign', 'Assign to a class', 'users', '#my/labs/teach'], ['challenge', 'Set a challenge', 'trophy', '#my/challenges/create']],
  other: [['experiment', 'Try an experiment', 'flask'], ['learn', 'Learn a topic', 'book'], ['project', 'Build a project', 'pen']]
};
const kind = u => !u ? null : ['student', 'pending'].includes(u.role) ? 'learner' : ['teacher', 'admin', 'educator'].includes(u.role) ? 'staff' : 'other';
// the answer is kept for this browser session and this account, so each new login asks again
const getIntent = u => { try { const v = JSON.parse(sessionStorage.getItem(KEY) || 'null'); return v && v.u === u.id ? v.i : null; } catch (e) { return null; } };
const setIntent = (u, i) => { try { sessionStorage.setItem(KEY, JSON.stringify({ u: u.id, i })); } catch (e) {} };
const grades = l => { const m = /(\d{1,2})(?:\s*[–-]\s*(\d{1,2}))?/.exec(l.level || ''); if (!m) return null; const a = +m[1], b = +(m[2] || m[1]); return [a, b]; };
const fits = (l, g) => { if (!g) return true; const r = grades(l); return !r || (g >= r[0] && g <= r[1]); };
let prog = null, progAt = 0, progFor = null;
const loadProgress = async u => {
  if (!u || kind(u) !== 'learner') return [];
  if (prog && progFor === u.id && Date.now() - progAt < 60000) return prog;
  try { prog = await STEM.store.myProgress(); progAt = Date.now(); progFor = u.id; } catch (e) { prog = []; }
  return prog;
};
STEM.labsMenu = {
  html(u) {
    const k = kind(u), intent = u ? getIntent(u) : null, opts = k ? ASK[k] : [];
    const ask = !u ? '' : `<div class="lmask${intent ? ' done' : ''}"><p class="lmq">${intent ? 'You chose:' : 'What would you like to do today?'}</p><div class="lmchips" role="group" aria-label="What would you like to do?">${opts.map(([id, t, i, href]) =>
      href ? `<a class="lmchip" href="${href}">${ico(i)}<span>${E(t)}</span></a>` : `<button type="button" class="lmchip" data-i="${id}" aria-pressed="${intent === id}">${ico(i)}<span>${E(t)}</span></button>`).join('')}</div></div>`;
    return `${ask}<div class="lmfind"><label class="lmsearch">${ico('search')}<input type="search" class="lmq2" placeholder="Search all labs" aria-label="Search all labs" autocomplete="off"></label>
      <div class="lmgrades" role="group" aria-label="Grade">${['', 9, 10, 11, 12].map(g => `<button type="button" data-g="${g}" aria-pressed="${g === ''}">${g === '' ? 'All grades' : 'Grade ' + g}</button>`).join('')}</div></div>
      <div class="lmbody"></div>
      <div class="lmnav pm" style="--pc:#2563eb">${STEM.productGroupsHTML ? STEM.productGroupsHTML('studio', u) : ''}</div>`;
  },
  async wire(menu, u) {
    const st = { q: '', g: 0, tab: '', intent: u ? getIntent(u) : null };
    const body = menu.querySelector('.lmbody'), labs = () => STEM.state.labs.filter(l => l.published !== false && STEM.state.subjects.some(s => s.id === l.subject_id && s.published !== false));
    const subs = () => STEM.state.subjects.filter(s => s.published !== false);
    const subj = id => STEM.ui.subj(id);
    const done = id => !!(prog || []).find(p => p.lab_id === id && p.completed);
    const labLink = (l, note = '') => `<a href="#${E(l.id)}" style="--c:${E(subj(l.subject_id).color)}"><i></i><span><b>${E(l.title)}</b><small>${E(note || [subj(l.subject_id).name, l.level].filter(Boolean).join(' · '))}</small></span>${done(l.id) ? `<em class="lmok" title="Completed">${ico('check')}</em>` : ''}</a>`;
    // down the left: what suits this person first, then each subject on one line; the labs of the chosen one stand beside it, by topic
    const count = id => { const ls = labs().filter(l => l.subject_id === id && fits(l, st.g)), d = ls.filter(l => done(l.id)).length; return [ls.length, d]; };
    const tab = (id, name, right, title = '') => `<button type="button" class="ddtile lmtab" data-t="${E(id)}" aria-pressed="${(st.tab || '') === id}"${title ? ` title="${E(title)}"` : ''}><b>${E(name)}</b>${right}</button>`;
    const FIRST = { project: 'Project studios', continue: 'Continue', learn: 'Learn a topic', present: 'Show in class', find: 'Labs', experiment: 'Try next' };
    const tabs = () => `<div class="lmtabs">${tab('', FIRST[now()] || 'Try next', ico('arrow'))}${subs().map(s => { const [n, d] = count(s.id); return tab(s.id, s.name, kind(u) === 'learner' && d ? `<em>${d} / ${n}</em>` : `<em>${n}</em>`, kind(u) === 'learner' && d ? `${d} of ${n} done` : ''); }).join('')}</div>`;
    const now = () => st.intent || (u && kind(u) === 'staff' ? 'find' : 'experiment');
    const own = l => l.kind === 'builtin' ? 0 : 1;
    const subject = id => { const s = subj(id), ls = labs().filter(l => l.subject_id === id && fits(l, st.g)), by = new Map(); ls.forEach(l => { const k = STEM.branchOf(l) || 'More labs'; if (!by.has(k)) by.set(k, []); by.get(k).push(l); });
      const gs = [...by].map(([k, v]) => [k, v.sort((a, b) => own(a) - own(b))]).sort((a, b) => (a[0] === 'More labs') - (b[0] === 'More labs') || own(a[1][0]) - own(b[1][0]) || b[1].length - a[1].length).slice(0, 6), few = gs.length < 3 ? 6 : 3;
      return `<div class="lmtopics">${gs.map(([k, v]) => `<section><p class="ddlabel">${E(k)}</p>${v.slice(0, few).map(l => `<a href="#${E(l.id)}">${E(l.title)}${done(l.id) ? `<em class="lmok" title="Completed">${ico('check')}</em>` : ''}</a>`).join('')}</section>`).join('') || '<p class="lmnone">No labs for this grade yet.</p>'}</div><a class="ddall" href="#${E(id)}">All ${ls.length} ${E(s.name)} labs →</a>`; };
    const studios = () => STEM.STUDIOS.map(x => labs().find(l => l.id === x.id)).filter(Boolean).filter(l => fits(l, st.g));
    const side = () => {
      if (st.tab) return subject(st.tab); const i = now();
      if (i === 'project') return `<p class="ddlabel">Project studios</p>${studios().map(l => labLink(l, (STEM.STUDIOS.find(x => x.id === l.id) || {}).tag)).join('')}${u ? '<a class="ddall" href="#my/labs/projects">My projects →</a><a class="ddall" href="#my/studio/create">Start a new project →</a>' : ''}`;
      if (i === 'continue') { const rows = (prog || []).filter(p => !p.completed).sort((a, b) => String(b.last_at).localeCompare(String(a.last_at))).map(p => labs().find(l => l.id === p.lab_id)).filter(Boolean).slice(0, 5);
        return `<p class="ddlabel">Continue where you left off</p>${rows.length ? rows.map(l => labLink(l)).join('') : `<p class="lmnone">Nothing half-done. Pick a subject to start a new lab.</p>`}<a class="ddall" href="#my/labs/mylabs">My labs →</a><a class="ddall" href="#reports">My lab reports →</a>`; }
      if (i === 'learn') return `<p class="ddlabel">Learn a topic</p>${subs().slice(0, 6).map(s => { const tp = [...new Set(labs().filter(l => l.subject_id === s.id).map(l => STEM.branchOf(l)).filter(Boolean))].slice(0, 3);
          return `<a href="#${E(s.id)}" style="--c:${E(s.color)}"><i></i><span><b>${E(s.name)}</b><small>${tp.length ? tp.map(E).join(' · ') : 'Labs and a quick quiz'}</small></span></a>`; }).join('')}${u ? '<a class="ddall" href="#learn">Courses and lessons →</a>' : ''}<a class="ddall" href="#my/labs/subjects">All subjects →</a>`;
      if (i === 'present') return `<p class="ddlabel">Show a lab in class</p><p class="lmnone">Open a lab, then press <b>Theatre view</b> to show only that lab on the projector.</p>${labs().filter(l => fits(l, st.g)).slice(0, 5).map(l => labLink(l)).join('')}`;
      // experiment / find: labs to try (students: ones not done yet)
      const list = labs().filter(l => fits(l, st.g) && !STEM.STUDIOS.some(x => x.id === l.id)), fresh = list.filter(l => !done(l.id));
      return `<p class="ddlabel">${i === 'find' ? 'Labs' : kind(u) === 'learner' ? 'Try next' : 'Try one now'}</p>${(fresh.length ? fresh : list).slice(0, 6).map(l => labLink(l)).join('')}`;
    };
    const results = () => { const q = st.q.toLowerCase().trim(), words = q.split(/\s+/).filter(Boolean);
      const hit = labs().filter(l => fits(l, st.g) && words.every(w => [l.title, l.blurb, subj(l.subject_id).name, STEM.branchOf(l), l.level].join(' ').toLowerCase().includes(w)));
      return `<div class="lmres"><p class="ddlabel">${hit.length} lab${hit.length === 1 ? '' : 's'}${st.g ? ' for grade ' + st.g : ''}${q ? ` matching “${E(st.q.trim())}”` : ''}</p>${hit.slice(0, 12).map(l => labLink(l)).join('') || `<p class="lmnone">No lab matches. Try fewer words, or the <a href="#library">simulation library</a>.</p>`}${hit.length > 12 ? `<a class="ddall" href="#labs" data-to="studio-search">See all ${hit.length} →</a>` : ''}</div>`; };
    const draw = () => { body.innerHTML = st.q.trim() ? results() : `<div class="ddcol ddsubs">${tabs()}</div><div class="ddcol lmside">${side()}</div>`; };
    // a click or the keyboard chooses a subject; a mouse resting on one shows it too
    let rest = 0; const choose = (id, focus) => { if ((st.tab || '') === id) return; st.tab = id; body.querySelectorAll('.lmtab').forEach(b => { const on = b.dataset.t === id; b.setAttribute('aria-pressed', String(on)); if (on && focus) b.focus(); }); body.querySelector('.lmside').innerHTML = side(); };
    body.addEventListener('click', e => { const b = e.target.closest('.lmtab'); if (b) { e.stopPropagation(); choose(b.dataset.t); } });
    body.addEventListener('pointerover', e => { const b = e.pointerType === 'mouse' && e.target.closest('.lmtab'); clearTimeout(rest); if (b) rest = setTimeout(() => { if (b.isConnected) choose(b.dataset.t); }, 120); });
    body.addEventListener('keydown', e => { const b = e.target.closest('.lmtab'), d = { ArrowDown: 1, ArrowUp: -1 }[e.key]; if (!b || !d) return; e.preventDefault(); const all = [...body.querySelectorAll('.lmtab')], x = all[(all.indexOf(b) + d + all.length) % all.length]; choose(x.dataset.t, true); });
    menu.querySelectorAll('.lmchip[data-i]').forEach(b => b.onclick = e => { e.stopPropagation(); st.intent = b.dataset.i; st.tab = ''; setIntent(u, st.intent);
      menu.querySelectorAll('.lmchip[data-i]').forEach(x => x.setAttribute('aria-pressed', String(x === b))); const a = menu.querySelector('.lmask'); a.classList.add('done'); a.querySelector('.lmq').textContent = 'You chose:'; draw(); });
    menu.querySelectorAll('.lmgrades button').forEach(b => b.onclick = e => { e.stopPropagation(); st.g = +b.dataset.g || 0; menu.querySelectorAll('.lmgrades button').forEach(x => x.setAttribute('aria-pressed', String(x === b))); draw(); });
    const q = menu.querySelector('.lmq2');
    q.oninput = () => { st.q = q.value; draw(); };
    q.onkeydown = e => { if (e.key === 'Enter') { e.preventDefault(); const a = body.querySelector('.lmres a[href^="#"]:not(.ddall)'); if (a) { location.hash = a.getAttribute('href'); if (STEM.closeDD) STEM.closeDD(); } } };
    q.onclick = e => e.stopPropagation();
    draw();
    if (u && kind(u) === 'learner') { await loadProgress(u); if (menu.isConnected) draw(); }
  },
  reset() { prog = null; },
  // a new login asks again
  forget() { prog = null; try { sessionStorage.removeItem(KEY); } catch (e) {} }
};
})();
