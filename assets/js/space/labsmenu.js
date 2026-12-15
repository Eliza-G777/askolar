/* The Labs menu at the top of the site.
   Everyone: search every lab, filter by grade, open a subject or a project studio.
   Logged in: it asks what you want to do (once each time you log in) and shapes itself around the answer.
   Students also see their progress in each subject and a "continue" card. */
(() => {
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
      <div class="lmfoot"><a class="ddall" href="#my/labs/labs">All labs by subject</a><a class="ddall" href="#code">Python playground</a><a class="ddall" href="#library">Simulation library</a><a class="ddall" href="#labs">Everything in Labs →</a></div>`;
  },
  async wire(menu, u) {
    const st = { q: '', g: 0, intent: u ? getIntent(u) : null };
    const body = menu.querySelector('.lmbody'), labs = () => STEM.state.labs.filter(l => l.published !== false && STEM.state.subjects.some(s => s.id === l.subject_id && s.published !== false));
    const subs = () => STEM.state.subjects.filter(s => s.published !== false);
    const subj = id => STEM.ui.subj(id);
    const done = id => !!(prog || []).find(p => p.lab_id === id && p.completed);
    const labLink = (l, note = '') => `<a href="#${E(l.id)}" style="--c:${E(subj(l.subject_id).color)}"><i></i><span><b>${E(l.title)}</b><small>${E(note || [subj(l.subject_id).name, l.level].filter(Boolean).join(' · '))}</small></span>${done(l.id) ? `<em class="lmok" title="Completed">${ico('check')}</em>` : ''}</a>`;
    const tiles = () => `<div class="ddtiles">${subs().map(s => { const ls = labs().filter(l => l.subject_id === s.id && fits(l, st.g)), n = ls.length, d = ls.filter(l => done(l.id)).length;
      return `<a class="ddtile" href="#${E(s.id)}" style="--c:${E(s.color)}"><span class="ddtn"><b>${E(s.name)}</b><em>${n}</em></span>${kind(u) === 'learner' && prog ? `<span class="lmbar" role="progressbar" aria-label="${d} of ${n} done" aria-valuenow="${d}" aria-valuemax="${n}"><i style="width:${n ? Math.round(100 * d / n) : 0}%"></i></span><small>${d} of ${n} done</small>` : `<small>${n} lab${n === 1 ? '' : 's'}${(() => { const tp = [...new Set(ls.map(l => STEM.branchOf(l)).filter(Boolean))].slice(0, 2); return tp.length ? ' · ' + tp.map(E).join(', ') : ''; })()}</small>`}</a>`; }).join('')}</div>`;
    const studios = () => STEM.STUDIOS.map(x => labs().find(l => l.id === x.id)).filter(Boolean).filter(l => fits(l, st.g));
    const side = () => {
      const i = st.intent || (u ? (kind(u) === 'staff' ? 'find' : 'experiment') : 'experiment');
      if (i === 'project') return `<p class="ddlabel">Project studios</p>${studios().map(l => labLink(l, (STEM.STUDIOS.find(x => x.id === l.id) || {}).tag)).join('')}${u ? '<a class="ddall" href="#my/studio/projects">My projects →</a><a class="ddall" href="#my/studio/create">Start a new project →</a>' : ''}`;
      if (i === 'continue') { const rows = (prog || []).filter(p => !p.completed).sort((a, b) => String(b.last_at).localeCompare(String(a.last_at))).map(p => labs().find(l => l.id === p.lab_id)).filter(Boolean).slice(0, 5);
        return `<p class="ddlabel">Continue where you left off</p>${rows.length ? rows.map(l => labLink(l)).join('') : `<p class="lmnone">Nothing half-done. Pick a subject to start a new lab.</p>`}<a class="ddall" href="#my/labs/mylabs">My labs →</a><a class="ddall" href="#reports">My lab reports →</a>`; }
      if (i === 'learn') return `<p class="ddlabel">Learn a topic</p>${subs().slice(0, 6).map(s => { const tp = [...new Set(labs().filter(l => l.subject_id === s.id).map(l => STEM.branchOf(l)).filter(Boolean))].slice(0, 3);
          return `<a href="#${E(s.id)}" style="--c:${E(s.color)}"><i></i><span><b>${E(s.name)}</b><small>${tp.length ? tp.map(E).join(' · ') : 'Labs and a quick quiz'}</small></span></a>`; }).join('')}${u ? '<a class="ddall" href="#learn">Courses and lessons →</a>' : ''}<a class="ddall" href="#my/labs/subjects">All subjects →</a>`;
      if (i === 'present') return `<p class="ddlabel">Show a lab in class</p><p class="lmnone">Open a lab, then press <b>Focus</b> to show only that lab on the projector.</p>${labs().filter(l => fits(l, st.g)).slice(0, 5).map(l => labLink(l)).join('')}`;
      // experiment / find: labs to try (students: ones not done yet)
      const list = labs().filter(l => fits(l, st.g) && !STEM.STUDIOS.some(x => x.id === l.id)), fresh = list.filter(l => !done(l.id));
      return `<p class="ddlabel">${i === 'find' ? 'Labs' : kind(u) === 'learner' ? 'Try next' : 'Try one now'}</p>${(fresh.length ? fresh : list).slice(0, 6).map(l => labLink(l)).join('')}`;
    };
    const results = () => { const q = st.q.toLowerCase().trim(), words = q.split(/\s+/).filter(Boolean);
      const hit = labs().filter(l => fits(l, st.g) && words.every(w => [l.title, l.blurb, subj(l.subject_id).name, STEM.branchOf(l), l.level].join(' ').toLowerCase().includes(w)));
      return `<div class="lmres"><p class="ddlabel">${hit.length} lab${hit.length === 1 ? '' : 's'}${st.g ? ' for grade ' + st.g : ''}${q ? ` matching “${E(st.q.trim())}”` : ''}</p>${hit.slice(0, 12).map(l => labLink(l)).join('') || `<p class="lmnone">No lab matches. Try fewer words, or the <a href="#library">simulation library</a>.</p>`}${hit.length > 12 ? `<a class="ddall" href="#labs" data-to="studio-search">See all ${hit.length} →</a>` : ''}</div>`; };
    const draw = () => { body.innerHTML = st.q.trim() ? results() : `<div class="ddcol ddsubs"><p class="ddlabel">Subjects</p>${tiles()}</div><div class="ddcol lmside">${side()}</div>`; };
    menu.querySelectorAll('.lmchip[data-i]').forEach(b => b.onclick = e => { e.stopPropagation(); st.intent = b.dataset.i; setIntent(u, st.intent);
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
