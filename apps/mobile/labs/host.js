/* One lab of the website, running inside the phone app with no internet. The website's own files do the work, unchanged:
   tools/build_mobile_labs.py packs them, and this file stands in for the parts a lab page expects around it (the person, the
   store, the page frame). It speaks to the app through one channel, AskolarLab, and never reaches the network itself.
   The app writes the settings into window.LAB before this runs: { id, lang, theme, user }. */
(() => {
const LAB = window.LAB, ui = STEM.ui;
const tell = m => { try { window.AskolarLab.postMessage(JSON.stringify(m)); } catch (e) {} };

// What a lab asks of the database, asked of the app instead. Each call waits for STEM.appReply(id, ok, value).
const waiting = new Map(); let next = 1;
const ask = (call, args) => new Promise((yes, no) => { const id = next++; waiting.set(id, [yes, no]); tell({ t: 'ask', id, call, args }); });
STEM.appReply = (id, ok, value) => { const w = waiting.get(id); if (!w) return; waiting.delete(id); ok ? w[0](value) : w[1](new Error(value)); };

STEM.state.user = LAB.user || null;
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
  if (h.startsWith('#') && h.length > 1) tell({ t: 'site', route: h.slice(1) }); else if (/^https:\/\//.test(h)) tell({ t: 'link', url: h });
}, true);
addEventListener('error', e => tell({ t: 'error', text: String(e.message || e).slice(0, 300) }));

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
window.LAB_READY = Promise.resolve(page.render(el, { s: ui.subj(sim.subject), target: LAB.id })).then(() => {
  const art = el.querySelector('article.sim[id]');
  if (!document.body.classList.contains('labfocus')) STEM.labFocus.open(art);
  if (LAB.lang !== 'en') STEM.i18n.set(LAB.lang);
  tell({ t: 'ready', lab: LAB.id });
}).catch(e => tell({ t: 'error', text: String(e && e.message || e).slice(0, 300) }));
STEM.appStop = () => STEM.tracker.flush();
})();
