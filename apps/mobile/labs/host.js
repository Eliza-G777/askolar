/* One lab of the website, running inside the phone app with no internet. The website's own files do the work, unchanged:
   tools/build_mobile_labs.py packs them, and this file stands in for the parts a lab page expects around it (the person, the
   store, the page frame). It speaks to the app through one channel, SupademyLab, and never reaches the network itself.
   The app writes the settings into window.LAB before this runs: { id, lang, theme, user }. */
(() => {
const LAB = window.LAB, ui = STEM.ui;
const tell = m => { try { window.SupademyLab.postMessage(JSON.stringify(m)); } catch (e) {} };

// What a lab asks of the database, asked of the app instead. Each call waits for STEM.appReply(id, ok, value).
const waiting = new Map(); let next = 1;
const ask = (call, args) => new Promise((yes, no) => { const id = next++; waiting.set(id, [yes, no]); tell({ t: 'ask', id, call, args }); });
STEM.appReply = (id, ok, value) => { const w = waiting.get(id); if (!w) return; waiting.delete(id); ok ? w[0](value) : w[1](new Error(value)); };

STEM.state.user = LAB.user || null;
// Mind games: not a lab but the website's games page, packed the same way. It keeps nothing itself: the app remembers the level and the
// day's five between visits (LAB.games) and sends a finished day to the database when there is a network.
const GAMES = LAB.id === 'mind-games';
let shown = '';
const showGames = route => { const el = document.querySelector('[data-view="subject"]'); window.scrollTo(0, 0); STEM.games.page(el, route).then(() => { if (LAB.lang !== 'en') STEM.i18n.set(LAB.lang); }); };
STEM.state.subjects = STEM.DEFAULT_SUBJECTS.map((s, i) => ({ ...s, position: i, published: true }));
const sim = STEM.SIMS.find(x => x.id === LAB.id) || {};
const lab = { id: LAB.id, subject_id: sim.subject, kind: 'builtin', title: sim.title, level: sim.level, blurb: sim.blurb, position: 0, published: true };
STEM.state.labs = [lab];
STEM.userListeners = STEM.userListeners || [];
STEM.COMPLETE = { seconds: 120, interactions: 10 };
let sofar = LAB.progress || null;
STEM.store = {
  mode: 'app',
  myProgress: async () => sofar ? [sofar] : [],
  // the app keeps every minute, with or without a network, and sends it on
  trackLab: async (id, subject, kind, seconds, interactions) => {
    tell({ t: 'progress', lab: id, subject, seconds, interactions });
    sofar = sofar || { lab_id: id, subject_id: subject, seconds: 0, interactions: 0, completed: false };
    sofar.seconds += seconds; sofar.interactions += interactions;
    sofar.completed = sofar.completed || (sofar.seconds >= 120 && sofar.interactions >= 10);
    return sofar;
  }
};
['listProjects', 'labProjects', 'getProject', 'saveProject', 'deleteProject'].forEach(n => { STEM.store[n] = a => ask(n, a); });

// Light or dark as the app is, also where this page may keep nothing
if (LAB.theme && document.documentElement.getAttribute('data-theme') !== LAB.theme) { STEM.theme.set(LAB.theme); document.documentElement.setAttribute('data-theme', LAB.theme); }

// Everything is on this page already
STEM.loadScript = () => Promise.resolve();
window.fetch = () => Promise.reject(new Error('A lab in the app does not use the network'));
STEM.stars = { fill() {}, button: () => '' };
STEM.tutor = { showFab() {}, open() {} };
STEM.challenges = { onMission: (id, mission) => tell({ t: 'mission', lab: id, mission }) };

// Files, copies and links go to the phone
ui.download = (name, text, type = 'text/csv') => tell({ t: 'file', name, type, text: (type.includes('csv') ? '\ufeff' : '') + text });
ui.copy = async text => tell({ t: 'copy', text: String(text) });
ui.shareUrl = route => LAB.site + '/#' + route;
STEM.reports = { attach() {}, print: () => tell({ t: 'site', route: LAB.id }) };
document.addEventListener('click', e => {
  const a = e.target.closest && e.target.closest('a[href]'); if (!a || a.hasAttribute('download')) return;
  const h = a.getAttribute('href'); e.preventDefault();
  if (GAMES && /^#games(\/[a-z]+)?$/.test(h) && !/^#games\/(class|join|cup)$/.test(h)) { showGames(h.slice(1)); return; }
  if (h.startsWith('#') && h.length > 1) tell({ t: 'site', route: h.slice(1) }); else if (/^https:\/\//.test(h)) tell({ t: 'link', url: h });
}, true);
addEventListener('error', e => tell({ t: 'error', text: String(e.message || e).slice(0, 300) }));

// What the hand feels: the app gives the phone's own light taps (an iPhone's page cannot).
let felt = 0;
const feel = k => { const now = performance.now(); if (k === 'tick' && now - felt < 70) return; felt = now; tell({ t: 'feel', k }); };
try { navigator.vibrate = () => { feel('grab'); return true; }; } catch (e) {}
document.addEventListener('click', e => { if (e.target.closest('button, summary, select, input[type=checkbox], input[type=radio]')) feel('tick'); }, true);
document.addEventListener('input', e => { if (e.target.type === 'range') { fill(e.target); feel('tick'); } }, true);

// How far along each slider is, for its colour. A lab also moves its sliders by itself, when the picture is dragged.
const fill = x => { const lo = +x.min || 0, hi = x.max === '' ? 100 : +x.max, p = Math.round((x.value - lo) / ((hi - lo) || 1) * 1000) / 10 + '%'; if (x.__p !== p) x.style.setProperty('--p', x.__p = p); };
setInterval(() => document.querySelectorAll('input[type=range]').forEach(fill), 120);

// The edge between the picture and the controls. Sizes are in shares of the screen, so turning the phone keeps them sensible.
const edge = document.createElement('div'); edge.className = 'dragbar'; edge.tabIndex = 0; edge.innerHTML = '<i></i>';
edge.setAttribute('role', 'separator'); edge.setAttribute('aria-orientation', 'horizontal'); edge.setAttribute('aria-label', 'Picture size'); edge.setAttribute('aria-valuemin', 28); edge.setAttribute('aria-valuemax', 74);
let share = 52;
const size = v => { share = Math.max(28, Math.min(74, v)); document.body.style.setProperty('--fhu', share / 100 * innerHeight + 'px'); edge.setAttribute('aria-valuenow', Math.round(share)); };
const settled = () => dispatchEvent(new Event('resize'));
edge.addEventListener('pointerdown', e => {
  e.preventDefault(); edge.setPointerCapture(e.pointerId); feel('grab');
  const from = e.clientY, was = share, move = m => size(was + (m.clientY - from) / innerHeight * 100);
  const end = () => { edge.removeEventListener('pointermove', move); edge.removeEventListener('pointerup', end); edge.removeEventListener('pointercancel', end); settled(); };
  edge.addEventListener('pointermove', move); edge.addEventListener('pointerup', end); edge.addEventListener('pointercancel', end);
});
edge.addEventListener('keydown', e => { const d = { ArrowDown: 6, ArrowUp: -6 }[e.key]; if (d) { e.preventDefault(); size(share + d); settled(); } });
edge.addEventListener('dblclick', () => { size(52); settled(); });
let high = innerHeight; addEventListener('resize', () => { if (innerHeight !== high) { high = innerHeight; size(share); } });

// The same frame loop as the website (app.js), without the rest of the site
let last = 0, tick = 0; STEM.themeDirty = true;
const loop = t => {
  const dt = Math.min(.05, last ? (t - last) / 1000 : 0); last = t;
  if (STEM.themeDirty || ++tick > 90) { STEM.readTheme(); STEM.themeDirty = false; tick = 0; }
  for (const s of STEM.activeSims || []) if (s.frame && s.__vis !== false) { try { s.frame(dt * (s.speed ?? 1)); } catch (e) { if (!s.__err) { s.__err = 1; tell({ t: 'error', text: String(e.message || e).slice(0, 300) }); } } }
  requestAnimationFrame(loop);
};
requestAnimationFrame(loop);

const page = STEM.pages.find(p => p.name === 'subject'), el = document.querySelector('[data-view="subject"]');
document.body.classList.add('inapp');
if (GAMES) {
  document.body.classList.add('gamesapp');
  try { const g = LAB.games || {}; for (const k in g) if (k.startsWith('supademy.games.')) localStorage.setItem(k, g[k]); } catch (e) {}
  const snap = () => { const o = {}; try { for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); if (k.startsWith('supademy.games.')) o[k] = localStorage.getItem(k); } } catch (e) {} const j = JSON.stringify(o); if (j !== shown) { shown = j; tell({ t: 'games', state: o }); } };
  setInterval(snap, 1500);
  // a finished day waits on the phone and goes when the person is logged in and there is a network
  STEM.games.flush = async () => { const G = STEM.games; let q = []; try { q = JSON.parse(localStorage.getItem('supademy.games.pending') || '[]'); } catch (e) {} if (!q.length || !STEM.state.user) return;
    const rest = []; for (const x of q) { try { await ask('saveGameDay', { day: x.day, score: x.score }); } catch (e) { if (!/too far|five rounds/i.test(String(e && e.message))) rest.push(x); } }
    try { localStorage.setItem('supademy.games.pending', JSON.stringify(rest)); } catch (e) {} snap(); };
  window.LAB_READY = Promise.resolve(STEM.games.page(document.querySelector('[data-view="subject"]'), 'games')).then(() => {
    if (LAB.lang !== 'en') STEM.i18n.set(LAB.lang);
    // class rounds and cups need the website: their links open it inside the app
    tell({ t: 'ready', lab: LAB.id });
  }).catch(e => tell({ t: 'error', text: String(e && e.message || e).slice(0, 300) }));
  STEM.appStop = () => { snap(); };
} else {
window.LAB_READY = Promise.resolve(page.render(el, { s: ui.subj(sim.subject), target: LAB.id })).then(() => {
  const art = el.querySelector('article.sim[id]');
  if (!document.body.classList.contains('labfocus')) STEM.labFocus.open(art);
  if (LAB.lang !== 'en') STEM.i18n.set(LAB.lang);
  art.append(edge); size(share);
  // words under a picture would make it smaller on a phone: they lead the controls instead
  const panel = art.querySelector('.panel'); if (panel) [...art.querySelectorAll('.fstage:not(.fig) > .out')].reverse().forEach(o => panel.prepend(o));
  tell({ t: 'ready', lab: LAB.id });
}).catch(e => tell({ t: 'error', text: String(e && e.message || e).slice(0, 300) }));
STEM.appStop = () => STEM.tracker.flush();
}
})();
