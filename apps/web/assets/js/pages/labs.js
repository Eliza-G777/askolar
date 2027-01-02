/* Lab pages (one per subject), lab cards on the home page, and automatic progress tracking. */
(() => {
const { E, subj, onColor, icon, labsOf } = STEM.ui;
const $ = STEM.$;
const ui = STEM.ui, store = () => STEM.store;
let QUIZ = null;
// Who sees what in a lab: students keep progress, the "I did this" button and lab reports; teachers get class tools;
// visitors, tutors and parents use the labs freely (nothing is saved for them)
const learner = STEM.labLearner = () => !!STEM.state.user && ['student', 'pending'].includes(STEM.state.user.role);
const teacher = STEM.labTeacher = () => !!STEM.state.user && ['teacher', 'admin', 'educator'].includes(STEM.state.user.role);

/* ---------- Progress tracker: counts active time and interactions in each lab ---------- */
const Tracker = STEM.tracker = {
  labs: new Map(), timer: null, flushTimer: null, lastActive: 0, onUpdate: null,
  start(articles) {
    this.stop();
    if (!learner()) return;
    const io = this.io = new IntersectionObserver(es => es.forEach(e => { const t = this.labs.get(e.target.id); if (t) t.visible = e.isIntersecting; }), { threshold: 0.35 });
    articles.forEach(a => {
      const lab = STEM.state.labs.find(l => l.id === a.id); if (!lab) return;
      this.labs.set(a.id, { lab, visible: false, secs: 0, inter: 0, lastInter: 0 });
      io.observe(a);
      const bump = () => { const t = this.labs.get(a.id); if (!t) return; this.lastActive = Date.now(); if (Date.now() - t.lastInter > 400) { t.inter++; t.lastInter = Date.now(); } };
      a.addEventListener('pointerdown', bump); a.addEventListener('input', bump); a.addEventListener('keydown', bump);
    });
    this.lastActive = Date.now();
    ['scroll', 'pointermove'].forEach(ev => window.addEventListener(ev, this._act = () => this.lastActive = Date.now(), { passive: true }));
    this.timer = setInterval(() => {
      if (document.visibilityState !== 'visible' || Date.now() - this.lastActive > 90000) return;
      this.labs.forEach(t => { if (t.visible || t.lab.kind === 'embed' && document.activeElement && document.activeElement.tagName === 'IFRAME' && document.activeElement.closest('#' + CSS.escape(t.lab.id))) t.secs++; });
    }, 1000);
    this.flushTimer = setInterval(() => this.flush(), 20000);
  },
  async flush() {
    if (!STEM.state.user && STEM.carry) {   // a visitor: the lab time is kept in this browser and goes to the account they make or sign in to
      for (const [id, t] of this.labs) { if (t.secs < 1 && t.inter < 1) continue; const secs = Math.min(t.secs, 60), inter = t.inter; t.secs -= secs; t.inter = 0; STEM.carry.add({ lab: id, subject: t.lab.subject_id, kind: t.lab.kind, secs, inter }); }
      return;
    }
    if (!learner()) return;
    for (const [id, t] of this.labs) {
      if (t.secs < 1 && t.inter < 1) continue;
      const secs = Math.min(t.secs, 60), inter = t.inter; t.secs -= secs; t.inter = 0;
      try { const row = await store().trackLab(id, t.lab.subject_id, t.lab.kind, secs, inter); if (this.onUpdate) this.onUpdate(row); }
      catch (e) { console.warn('progress not saved, kept for later', e); if (STEM.offline) STEM.offline.queue({ lab: id, subject: t.lab.subject_id, kind: t.lab.kind, secs, inter }); }
    }
  },
  stop() {
    if (this.labs.size) this.flush();
    clearInterval(this.timer); clearInterval(this.flushTimer); if (this.io) this.io.disconnect();
    if (this._act) { window.removeEventListener('scroll', this._act); window.removeEventListener('pointermove', this._act); }
    this.labs = new Map();
  }
};
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden') Tracker.flush(); });

/* ---------- Home: lab cards and search ---------- */
// Subject cards, project studios and the lab search. Used on the home page and on the Labs page;
// `at` says where to draw (each part is skipped when its box is not on the page).
STEM.renderHomeLabs = (progress = [], at = {}) => {
  const root = at.root || document, $ = s => (s ? root.querySelector(s) : null);
  const S = { cards: '#labCards', stats: '#heroStats', studios: '#studioCards', q: '#q', filter: '#lvlFilter', list: '#allList', ...at };
  const done = new Set(progress.filter(p => p.completed).map(p => p.lab_id)), seen = new Set(progress.map(p => p.lab_id));
  const cards = $(S.cards); if (cards) cards.innerHTML = STEM.state.subjects.filter(s => s.published !== false).map(s => {
    const labs = labsOf(s.id), c = labs.filter(l => done.has(l.id)).length;
    const branches = [...new Set(labs.map(STEM.branchOf).filter(Boolean))];
    return `<a class="lab" href="#${s.id}" style="--c:${s.color}">${icon(s.id)}<b>${E(s.name)}</b><small lang="am">${E(s.am || '')}</small><span>${E(s.description)}</span>
      ${branches.length ? `<div class="branches">${branches.map(b => `<em>${E(b)}</em>`).join('')}</div>` : ''}
      ${learner() ? `<div class="labprog">${ui.bar(c, labs.length, s.color)}<small>${c} of ${labs.length} labs completed</small></div>` : `<div class="labgo">${labs.length} labs →</div>`}</a>`;
  }).join('');
  const pub = STEM.state.labs.filter(l => l.published && STEM.state.subjects.some(s => s.id === l.subject_id && s.published !== false));
  const hs = $(S.stats); if (hs) hs.innerHTML = `<div><b>${pub.length}</b><span>interactive labs</span></div><div><b>${STEM.state.subjects.filter(s => s.published !== false).length}</b><span>subjects</span></div><div><b>${STEM.STUDIOS.filter(x => pub.some(l => l.id === x.id)).length}</b><span>project studios</span></div><div><b>✓</b><span>labs work without internet</span></div>`;
  const sc = $(S.studios); if (sc) { const st = STEM.STUDIOS.map(x => ({ ...x, lab: pub.find(l => l.id === x.id) })).filter(x => x.lab);
    const box = sc.closest('.band, .lsec'); if (box) box.hidden = !st.length;
    sc.innerHTML = st.map(x => { const col = subj(x.lab.subject_id).color; return `<a class="studio" href="#${E(x.id)}" style="--c:${E(col)}"><span class="sic"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="${x.icon}"/></svg></span><span class="tagline">${E(x.tag)}</span><b>${E(x.lab.title)}</b><small>${E(x.lab.blurb)}</small></a>`; }).join(''); }
  const qi = $(S.q), fi = $(S.filter), li = $(S.list); if (!qi || !fi || !li) return;
  fi.innerHTML = '<option value="">All subjects</option>' + STEM.state.subjects.map(s => `<option value="${E(s.id)}">${E(s.name)}</option>`).join('');
  const render = () => {
    const q = qi.value.toLowerCase().trim(), f = fi.value;
    const m = STEM.state.labs.filter(l => l.published && STEM.state.subjects.some(s => s.id === l.subject_id) && (!f || l.subject_id === f) && (!q || (l.title + ' ' + l.blurb + ' ' + l.subject_id).toLowerCase().includes(q)));
    li.innerHTML = m.length ? m.map(l => `<li><a href="#${E(l.id)}" style="--c:${subj(l.subject_id).color}"><i></i><div><b>${E(l.title)}</b><small>${E(subj(l.subject_id).name)} · ${E(l.level || '')}${l.kind === 'embed' ? ' · outside simulation' : l.kind === 'guide' ? ' · hands-on' : ''}</small>${done.has(l.id) ? '<div class="tried">✓ Completed</div>' : seen.has(l.id) ? '<div class="tried soft">Started</div>' : ''}</div></a></li>`).join('') : '<li class="empty">No labs match. Try another word.</li>';
  };
  qi.oninput = render; fi.onchange = render; render();
};

/* ---------- Only draw labs that are on the screen ---------- */
let simIO = null;
STEM.watchSims = list => {
  if (simIO) simIO.disconnect();
  if (!('IntersectionObserver' in window)) { STEM.watchSims.add = () => {}; return; }
  simIO = new IntersectionObserver(es => es.forEach(e => { const s = list.find(x => x.__el === e.target); if (s) s.__vis = e.isIntersecting || !!s.__el.closest('.staged'); }), { rootMargin: '150px 0px' });
  STEM.watchSims.add = s => { if (s.__el) { s.__vis = false; simIO.unobserve(s.__el); simIO.observe(s.__el); } };   // a lab that starts later joins in
  list.forEach(STEM.watchSims.add);
};

/* ---------- Subject lab page ---------- */
// Labs are grouped by branch (e.g. Physics → Electricity, Mechanics); buttons at the top show one branch at a time
const branchPick = {};
const groupLabs = (labs, prog) => {
  // the project studios first, then the subject's own labs by topic, and the simulations of other makers last
  const isSt = l => STEM.STUDIOS.some(x => x.id === l.id), other = l => l.kind === 'embed' && l.open, part = l => isSt(l) ? 'Project studios' : other(l) ? 'Simulations' : STEM.branchOf(l);
  const own = labs.filter(l => !isSt(l) && !other(l)), order = [...new Set([...labs.filter(isSt), ...own, ...labs.filter(other)].map(part))];
  if (order.length < 2) return labs.map(l => labCard(l, prog)).join('');
  return order.map(b => `<section class="branchgroup" data-branch="${E(b)}" style="display:contents"><p class="branchtitle">${E(b || 'More labs')}</p>${labs.filter(l => part(l) === b).map(l => labCard(l, prog)).join('')}</section>`).join('');
};
const wireBranches = (el, sid) => {
  const groups = [...el.querySelectorAll('.branchgroup')]; if (groups.length < 2) return;
  const counts = groups.map(g => [g.dataset.branch, g.querySelectorAll('article.sim').length]);
  el.querySelector('.subhead .wrap').insertAdjacentHTML('beforeend', `<div class="branchbar" role="tablist" aria-label="Parts of this subject"><button data-b="*" role="tab">All</button>${counts.map(([b, n]) => `<button data-b="${E(b)}" role="tab">${E(b || 'More labs')}<span>${n}</span></button>`).join('')}</div>`);
  const show = b => { branchPick[sid] = b; groups.forEach(g => g.hidden = b !== '*' && g.dataset.branch !== b); el.querySelectorAll('.branchbar button').forEach(x => { const on = x.dataset.b === b; x.classList.toggle('on', on); x.setAttribute('aria-selected', on); }); };
  el.querySelectorAll('.branchbar button').forEach(x => x.onclick = () => show(x.dataset.b));
  show(branchPick[sid] && groups.some(g => g.dataset.branch === branchPick[sid]) ? branchPick[sid] : '*');
};
const labCard = (l, prog) => {
  const p = prog.find(x => x.lab_id === l.id);
  const badge = !learner() ? '' : p && p.completed ? '<span class="badge ok">✓ Completed</span>' : p ? `<span class="badge">In progress · ${ui.fmtDur(p.seconds)}</span>` : '<span class="badge soft">Not started</span>';
  let body;
  if (l.kind === 'embed' && l.open) {
    // an open-source lab: a cover first, so a subject with many of them stays fast; the simulation starts on a click
    const safe = /^https:\/\//i.test(l.embed_url || '') ? E(l.embed_url) : '', s = subj(l.subject_id);
    body = `<div class="oslab" style="--c:${E(s.color)}"><div class="oscover"><span class="osart" aria-hidden="true"><i></i><i></i><i></i></span><div><span class="ostag">Open source</span><b>${E(l.title)}</b><p>${E(l.blurb || '')}</p>
      <button type="button" class="btn y osgo" data-src="${safe}">▶ Start the simulation</button></div></div><div class="embed" hidden></div>
      <p class="note oscredit">By ${E(l.source || 'its authors')}${l.license ? ' · ' + E(l.license) : ''} · <a href="${safe}" target="_blank" rel="noopener">Open in a new tab ↗</a>${navigator.onLine === false ? ' · needs the internet' : ''}</p></div>`;
  } else if (l.kind === 'embed') {
    const safe = /^https:\/\//i.test(l.embed_url || '') ? E(l.embed_url) : '';
    body = `${l.instructions ? `<div class="out task"><b>Your task</b>${ui.richText(l.instructions)}</div>` : ''}
      ${safe ? `<div class="embed"><iframe src="${safe}" title="${E(l.title)}" loading="lazy" allowfullscreen sandbox="allow-scripts allow-same-origin allow-popups allow-forms"></iframe></div><p class="note"><a href="${safe}" target="_blank" rel="noopener">Open full screen ↗</a></p>` : '<p class="empty">This lab has no valid link yet.</p>'}`;
  } else if (l.kind === 'guide') {
    body = `<div class="guide">${ui.richText(l.instructions)}</div>${learner() ? `<button class="btn ghost doneBtn">I did this experiment</button>` : ''}`;
  } else if (l.kind === 'code') {
    body = STEM.codeLabHTML(l);
  } else {
    body = STEM.SIMS.find(x => x.id === l.id) ? '<div class="simbody"></div>' : '<p class="empty">The simulation file for this lab is missing.</p>';
  }
  const kindTag = l.kind === 'embed' && l.open ? '<span class="lvl ostagsm">Open source</span>' : l.kind === 'embed' ? '<span class="lvl">Outside simulation</span>' : l.kind === 'guide' ? '<span class="lvl">Hands-on</span>' : l.kind === 'code' ? '<span class="lvl">Python</span>' : '';
  const s = subj(l.subject_id), ask = STEM.state.user && (s.ai_enabled !== false || ui.isStaff()) && l.kind !== 'code' ? `<button class="linkbtn askBtn" data-lab="${E(l.id)}">✦ Ask the tutor about this lab</button>` : '';
  return `<article class="sim" id="${E(l.id)}" data-branch="${E(STEM.branchOf(l))}"><header><h3>${E(l.title)}</h3>${STEM.STUDIOS.some(x => x.id === l.id) ? '<span class="studiotag">Project studio</span>' : ''}${l.level ? `<span class="lvl">${E(l.level)}</span>` : ''}${kindTag}<span class="pbadge">${badge}</span>${STEM.state.user ? `<span class="rsum" data-rsum="lab:${E(l.id)}" data-title="${E(l.title)}"></span>` : ''}<p>${E(l.blurb)}</p><div class="labacts">${ask}${STEM.stars.button('lab', l.id, l.title)}<button type="button" class="linkbtn focusBtn" title="Show only this lab, as big as the screen">${STEM.ico ? STEM.ico('full') : ''}Theatre view</button>${l.kind === 'builtin' ? '<button type="button" class="linkbtn projBtn">Projects</button>' : ''}${teacher() ? `<span class="ltools"><a class="linkbtn" href="#my/labs/teach" data-teachlab="${E(l.id)}">＋ Assign to a class</a><a class="linkbtn" href="#my/challenges/create">◎ Set a challenge</a></span>` : ''}</div></header>${body}</article>`;
};

const loadQuiz = async () => {
  if (!QUIZ) { try { const r = await fetch('content/quizzes.json'); QUIZ = r.ok ? await r.json() : null; } catch (e) { QUIZ = null; } }
  if (!QUIZ) { try { QUIZ = JSON.parse(document.getElementById('quizFallback').textContent); } catch (e) { QUIZ = {}; } }
};
const quizHTML = (id) => {
  const qs = QUIZ && QUIZ[id]; if (!qs || !qs.length) return '';
  return `<article class="sim quiz"><header><h3>Check yourself</h3><span class="lvl">${qs.length} questions</span><p>Quick practice after trying the labs above. ${STEM.state.user && !['parent', 'tutor', 'pending'].includes(STEM.state.user.role) ? 'For marked exams, open <a href="#exams">Exams</a>.' : ''}</p></header>
    <ol class="qz">${qs.map((q, i) => `<li><p>${E(q.q)}</p><div class="chips">${q.options.map((o, j) => `<button data-i="${i}" data-j="${j}">${E(o)}</button>`).join('')}</div><p class="fb" aria-live="polite"></p></li>`).join('')}</ol><p class="score"></p></article>`;
};
const wireQuiz = (el, id) => {
  const box = el.querySelector('.quiz'), qs = QUIZ && QUIZ[id]; if (!box || !qs) return; const done = {};
  box.querySelectorAll('.chips button').forEach(b => b.onclick = () => {
    const i = +b.dataset.i, j = +b.dataset.j, q = qs[i], li = b.closest('li'); const okk = j === q.answer;
    li.querySelectorAll('button').forEach(x => x.classList.remove('on', 'bad')); b.classList.add(okk ? 'on' : 'bad');
    li.querySelector('.fb').textContent = (okk ? 'Correct. ' : 'Not quite. ') + (q.why || ''); done[i] = okk;
    box.querySelector('.score').textContent = `Score: ${Object.values(done).filter(Boolean).length} of ${qs.length}`;
  });
};

/* ---------- Theatre view: one lab as big as the screen. The picture stays in sight; beside it (under it on a phone) one tab at a time ---------- */
const stageOf = art => art.querySelector('.kfigwrap') || [...art.querySelectorAll('.simbody .split > :first-child')].find(x => x.matches('.fig') || x.querySelector('.fig'));
const bigger = () => dispatchEvent(new Event('resize'));
// The guide arrives after the lab and is put round it. Moving a box in the page takes the cursor out of it and scrolls it back
// to the top, so what somebody was typing would go nowhere: both are put back in the same moment.
STEM.keepCursor = (art, move) => {
  const on = document.activeElement, y = art.scrollTop; let sel = null; try { sel = [on.selectionStart, on.selectionEnd, on.selectionDirection]; } catch (e) {}
  const mine = on && on !== art && art.contains(on); move(); art.scrollTop = y;
  if (mine && on.isConnected && document.activeElement !== on) { on.focus({ preventScroll: true }); if (sel && sel[0] != null) try { on.setSelectionRange(...sel); } catch (e) {} }
};
STEM.labFocus = {
  open(art) {
    if (!art) return; const pic = document.body.classList.contains('labpic'); this.close(true);
    if (art.__begin) art.__begin();
    const all = [...(art.closest('.sims, .view') || document).querySelectorAll('article.sim[id]')];   // its own page's labs, also while that page is being swapped in
    document.body.classList.add('labfocus'); document.body.classList.toggle('labpic', pic); art.classList.add('focused');
    const i = all.indexOf(art), bar = document.createElement('div'), full = !!document.documentElement.requestFullscreen; bar.className = 'focusbar'; bar.setAttribute('role', 'toolbar'); bar.setAttribute('aria-label', 'Theatre view');
    bar.innerHTML = `<button type="button" class="fprev" ${i <= 0 ? 'disabled' : ''} aria-label="Previous lab"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M15 5l-7 7 7 7"/></svg></button><b>${E(art.querySelector('h3') ? art.querySelector('h3').textContent.split(':')[0] : '')}</b><small>${i + 1} of ${all.length}</small><button type="button" class="fnext" ${i >= all.length - 1 ? 'disabled' : ''} aria-label="Next lab"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 5l7 7-7 7"/></svg></button>
      <span class="fsp"></span><button type="button" class="fpic" aria-pressed="${pic}" title="Picture only"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 5h18v14H3zM15 5v14"/></svg><span>Picture only</span></button>${full ? '<button type="button" class="ffull" title="Full screen"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5"/></svg><span>Full screen</span></button>' : ''}<button type="button" class="fexit" title="Close"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg><span>Close</span></button>`;
    document.body.appendChild(bar);
    bar.querySelector('.fprev').onclick = () => this.open(all[i - 1]); bar.querySelector('.fnext').onclick = () => this.open(all[i + 1]);
    bar.querySelector('.fexit').onclick = () => this.close();
    bar.querySelector('.fpic').onclick = e => { e.currentTarget.setAttribute('aria-pressed', document.body.classList.toggle('labpic')); bigger(); };
    if (full) bar.querySelector('.ffull').onclick = () => { if (document.fullscreenElement) document.exitFullscreen(); else document.documentElement.requestFullscreen().catch(() => ui.toast('Full screen is not available in this browser', 'bad')); };
    this.dress(art); scrollTo(0, 0); bigger();
  },
  // Called again when the lab, and then its investigation, have arrived: the tabs are the parts this lab really has.
  dress(art) {
    if (!art || !art.classList.contains('focused')) return;
    const stage = stageOf(art), was = art.querySelector('.ftabs'); if (was) was.remove(); if (!stage) return;
    stage.classList.add('fstage'); art.classList.add('staged');
    const running = (STEM.activeSims || []).find(s => s.__el && art.contains(s.__el)); if (running) running.__vis = true;   // it runs on while its side panel is scrolled away
    const has = q => { const x = art.querySelector(q); return x && x.childElementCount; };
    const tabs = [['controls', 'Controls', true], ['missions', 'Missions', has('.kmis')], ['investigate', 'Investigate', art.__coach], ['data', 'Data', has('.klog') || art.querySelector('.lreport')], ['projects', 'Projects', art.querySelector('.labproj')]].filter(t => t[2]);
    const row = document.createElement('div'); row.className = 'ftabs'; row.setAttribute('role', 'tablist'); row.setAttribute('aria-label', 'Parts of this lab');
    row.innerHTML = tabs.map(([k, name]) => `<button type="button" role="tab" data-k="${k}">${name}</button>`).join('');
    const pick = (k, focus) => { art.dataset.fp = k; row.querySelectorAll('button').forEach(b => { const on = b.dataset.k === k; b.setAttribute('aria-selected', on); b.tabIndex = on ? 0 : -1; if (on && focus) b.focus(); }); if (art.__coach) art.__coach(k === 'investigate'); if (k === 'projects') art.querySelector('.labproj').open = true; art.scrollTop = 0; };
    row.onclick = e => { const b = e.target.closest('button'); if (b) pick(b.dataset.k); };
    row.onkeydown = e => { const d = { ArrowRight: 1, ArrowLeft: -1 }[e.key]; if (!d) return; e.preventDefault(); const at = tabs.findIndex(t => t[0] === art.dataset.fp); pick(tabs[(at + d + tabs.length) % tabs.length][0], true); };
    art.prepend(row); pick(tabs.some(t => t[0] === art.dataset.fp) ? art.dataset.fp : 'controls'); bigger();
  },
  close(quiet) {
    const was = document.querySelector('article.sim.focused');
    document.body.classList.remove('labfocus', 'labpic'); document.querySelectorAll('.ftabs, .focusbar').forEach(b => b.remove()); document.querySelectorAll('.fstage').forEach(x => x.classList.remove('fstage'));
    if (was) (STEM.activeSims || []).filter(s => s.__el && was.contains(s.__el)).forEach(s => STEM.watchSims.add(s));
    document.querySelectorAll('article.sim.focused').forEach(a => { a.classList.remove('focused', 'staged'); delete a.dataset.fp; });
    if (!quiet) { if (document.fullscreenElement) document.exitFullscreen().catch(() => {}); if (was) was.scrollIntoView({ block: 'start' }); bigger(); }
  }
};
addEventListener('keydown', e => { if (e.key === 'Escape' && document.body.classList.contains('labfocus') && !document.querySelector('.modal')) STEM.labFocus.close(); });
addEventListener('hashchange', () => { if (document.body.classList.contains('labfocus')) STEM.labFocus.close(true); });

// Back from a lab opened from a phone's list goes to that lab in the list
let cameFrom = '';
addEventListener('hashchange', () => { if (cameFrom && ![STEM.at.was, STEM.at.hash].includes('#' + cameFrom)) cameFrom = ''; });
STEM.pages.push({
  name: 'subject',
  match: r => { const s = STEM.state.subjects.find(x => x.id === r); if (s) return { s }; const l = STEM.state.labs.find(x => x.id === r && x.published); return l ? { s: subj(l.subject_id), target: l.id } : null; },
  async render(el, { s, target }) {
    if (target) STEM.loadSim(target).catch(() => {});   // the lab a link asks for starts downloading at once
    const mine = learner() ? store().myProgress().catch(() => []) : [];
    const quiz = loadQuiz();
    const phone = innerWidth <= 700;   // asked before the page is written: afterwards the browser would lay all of it out to answer
    const prog = (await mine) || [];
    const labs = labsOf(s.id), col = s.color, on = onColor(col);
    const own = labs.filter(l => !l.open), opened = labs.filter(l => l.open), done = own.filter(l => (prog.find(p => p.lab_id === l.id) || {}).completed).length;
    const TAG = { physics: 'Forces, energy, electricity, waves and space', chemistry: 'Atoms, bonds, reactions and solutions', biology: 'Cells, bodies, genes and ecosystems', math: 'Numbers, functions, shapes and chance', coding: 'Write code that runs, draws and solves' };
    el.innerHTML = `<div style="--c:${col};--on:${on}">
      <div class="band subhead subhero s-${E(s.id)}"><span class="subart" aria-hidden="true"></span><div class="wrap"><p class="am" lang="am">${E(s.am || '')}</p><h2>${E(s.name)} lab</h2><p class="subtag">${E(TAG[s.id] || '')}</p><p>${E(s.description)}</p>
        <div class="substats"><span><b>${own.length}</b> Supademy labs</span>${opened.length ? `<span><b>${opened.length}</b> open-source labs</span>` : ''}<span><b>${new Set(labs.map(STEM.branchOf).filter(Boolean)).size}</b> topics</span>${learner() ? `<span><b>${done}</b> finished</span>` : ''}</div>
        ${learner() ? `<div class="subprog">${ui.bar(done, own.length, on)}<span>${done} of ${own.length} Supademy labs completed. A lab counts as completed after ${STEM.COMPLETE.seconds / 60} minutes of real use.</span></div>`
          : teacher() ? `<p class="note on">Teaching with these labs: open one full screen for the class, assign it to a class, or set a challenge in it. <a href="#my/labs/teach" data-subject="${E(s.id)}">Assign labs from ${E(s.name)} →</a></p>`
          : STEM.state.user ? `<p class="note on">Every lab is free to use. Progress and certificates are for student accounts.</p>`
          : `<p class="note on">Every lab is free to use, no account needed. <a href="#login">Log in</a> as a student to save your progress, write lab reports and earn certificates.</p>`}</div></div>
      <div class="band"><div class="wrap sims">${groupLabs(labs, prog) || '<p class="empty">No labs in this subject yet.</p>'}</div></div></div>`;
    quiz.then(() => { if (!el.isConnected) return; el.querySelector('.sims').insertAdjacentHTML('beforeend', quizHTML(s.id)); wireQuiz(el, s.id); });
    wireBranches(el, s.id);
    const active = [], builtins = labs.filter(l => l.kind === 'builtin'), artOf = l => el.querySelector('#' + CSS.escape(l.id));
    STEM.activeSims = active; STEM.watchSims(active);
    // Each lab is downloaded and started when it comes near the screen: a subject has eight, and a link asks for one.
    let coach = null;
    const started = {}, begin = l => started[l.id] = started[l.id] || start(l);
    const start = async l => {
      const art = artOf(l), box = art && art.querySelector('.simbody'); if (!box) return;
      await STEM.loadSim(l.id).catch(e => console.warn(e));
      const sim = STEM.SIMS.find(x => x.id === l.id); if (!sim || !box.isConnected) return;
      const above = art.getBoundingClientRect().bottom < 0, tall = art.offsetHeight;
      if (sim.lazy) { box.innerHTML = '<p class="empty simfail">This lab could not be loaded. Check the internet connection and reload the page.</p>'; return; }
      let api; try { api = sim.mount(box) || {}; } catch (e) { console.error(e); box.textContent = 'This simulation could not start.'; return; }
      api.__el = box; api.lab = l; active.push(api); STEM.watchSims.add(api); STEM.labFocus.dress(art);
      // a lab that grows above what is being read must not push it down (Safari does not hold the place itself)
      if (above && !(window.CSS && CSS.supports('overflow-anchor', 'auto'))) scrollBy(0, art.offsetHeight - tall);
      // the guided investigation beside each lab, fetched after the first lab is running
      coach = coach || Promise.all([STEM.loadScript('assets/js/lab-lessons.js'), STEM.loadScript('assets/js/lab-coach.js'), STEM.loadScript('assets/js/space/lab-projects.js')]);
      coach.then(() => { if (box.isConnected) STEM.keepCursor(art, () => { STEM.labCoach.attach(art, l, api); STEM.labProjects.attach(art, l); STEM.labFocus.dress(art); }); }).catch(() => {});
    };
    builtins.forEach(l => { const a = artOf(l); if (!a) return; a.__begin = () => begin(l);
      if (!phone) return;   // on a phone this page is a list: a lab opens as its own screen, and downloads only then
      a.classList.add('shut'); a.querySelector('header').insertAdjacentHTML('beforeend', `<a class="btn y labopen" href="#${E(l.id)}">Open the lab</a>`);
      a.querySelector('.labopen').onclick = e => { if (STEM.at.hash === '#' + l.id) { e.preventDefault(); STEM.labFocus.open(a); } else cameFrom = l.id; }; });
    const linked = builtins.find(l => l.id === target);
    // on a phone a linked lab opens by itself, as its own screen, before the very long subject page is ever laid out
    const alone = !!linked && phone;
    if (alone) STEM.labFocus.open(artOf(linked));
    if (linked) await begin(linked);
    if (!el.isConnected || (linked && !artOf(linked))) return;   // they have gone to another page meanwhile
    labs.filter(l => l.kind === 'code').forEach(l => { const a = el.querySelector('#' + CSS.escape(l.id)); if (a) STEM.mountCodeLab(a, l); });
    // opened from a lecture: offer to save what the lab shows to that lecture
    let from = null; try { from = JSON.parse(sessionStorage.getItem('askolarLabFor') || 'null'); } catch (e) {}
    if (from && STEM.labNow(from.lab) === target && learner()) STEM.loadScript('assets/js/space/lab-results.js').then(() => { const a = el.querySelector('#' + CSS.escape(target)); if (a && el.isConnected) STEM.labResults.bar(a, from); }).catch(() => {});
    el.querySelectorAll('.askBtn').forEach(b => b.onclick = () => STEM.tutor.open({ subjectId: s.id, labId: b.dataset.lab }));
    STEM.tutor.showFab(s.id);
    if (s.id === 'coding') el.querySelector('.subhead .wrap').insertAdjacentHTML('beforeend', '<p><a class="btn y" href="#code">Open the Python playground</a></p>');
    el.querySelectorAll('.doneBtn').forEach(b => b.onclick = async () => {
      const lab = STEM.state.labs.find(l => l.id === b.closest('article').id);
      try { await store().trackLab(lab.id, lab.subject_id, 'guide', 60, 1); await store().trackLab(lab.id, lab.subject_id, 'guide', 60, 1); ui.toast('Marked as done. Well done!'); b.disabled = true; b.textContent = '✓ Recorded'; }
      catch (e) { ui.toast(ui.err(e), 'bad'); }
    });
    // the frame is made on the click: twenty empty ones on a page cost a cheap phone half a second
    el.querySelectorAll('.osgo').forEach(b => b.onclick = () => { const w = b.closest('.oslab'), box = w.querySelector('.embed'), f = document.createElement('iframe'); if (!b.dataset.src) return;
      f.title = w.querySelector('.oscover b').textContent; f.allowFullscreen = true; f.setAttribute('sandbox', 'allow-scripts allow-same-origin allow-popups allow-forms'); f.src = b.dataset.src;
      box.replaceChildren(f); box.hidden = false; w.querySelector('.oscover').hidden = true; f.focus(); });
    // Focus: one lab, as big as the screen (for a projector, or to work without distractions); teachers: "assign" opens with this lab picked
    el.querySelectorAll('.focusBtn').forEach(b => b.onclick = () => STEM.labFocus.open(b.closest('article')));
    el.querySelectorAll('.projBtn').forEach(b => b.onclick = () => { const d = b.closest('article').querySelector('.labproj'); if (d) { d.open = true; d.scrollIntoView({ block: 'start' }); d.querySelector('summary').focus({ preventScroll: true }); } });
    el.querySelectorAll('[data-teachlab]').forEach(a => a.onclick = () => { try { sessionStorage.setItem('branaTeachLab', a.dataset.teachlab); } catch (e) {} });
    if (STEM.reports && learner()) el.querySelectorAll('article.sim[id]').forEach(a => { const lab = labs.find(l => l.id === a.id); if (lab && lab.kind !== 'code') STEM.reports.attach(a, lab); });
    STEM.stars.fill(el);
    Tracker.onUpdate = row => { const a = el.querySelector('#' + CSS.escape(row.lab_id) + ' .pbadge'); if (a) a.innerHTML = row.completed ? '<span class="badge ok">✓ Completed</span>' : `<span class="badge">In progress · ${ui.fmtDur(row.seconds)}</span>`; };
    Tracker.start([...el.querySelectorAll('article.sim[id]')]);
    const near = () => {
      if (phone) { const a = !target && cameFrom && document.getElementById(cameFrom); if (a) requestAnimationFrame(() => a.scrollIntoView({ block: 'center' })); return; }
      if (!('IntersectionObserver' in window)) return builtins.forEach(begin);
      const io = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { io.unobserve(e.target); e.target.__begin(); } }), { rootMargin: '600px 0px' });
      builtins.forEach(l => { const a = artOf(l); if (a) io.observe(a); });
    };
    if (!target) near();
    if (target) requestAnimationFrame(() => { const t = el.querySelector('#' + CSS.escape(target)); if (!t) return near(); const g = t.closest('.branchgroup'); if (g && g.hidden) { const b = el.querySelector('.branchbar button[data-b="*"]'); if (b) b.click(); }
      if (!alone) {   // the labs above it are still finding their size: the lab asked for stays at the top until the person does something
        const hold = () => { if (t.isConnected && !t.classList.contains('staged')) t.scrollIntoView({ block: 'start' }); }, ro = 'ResizeObserver' in window ? new ResizeObserver(hold) : null, own = ['wheel', 'touchstart', 'pointerdown', 'keydown'];
        const stop = () => { if (ro) ro.disconnect(); own.forEach(e => removeEventListener(e, stop, true)); }; hold(); if (ro) ro.observe(el); own.forEach(e => addEventListener(e, stop, { capture: true, passive: true })); setTimeout(stop, 6000);
      }
      near(); });
  }
});
// a link to one lab: its code starts downloading while the rest of the site is still starting
const first = STEM.labNow(STEM.at.hash.slice(1)); if (STEM.SIMS.some(x => x.id === first)) STEM.loadSim(first).catch(() => {});
})();
