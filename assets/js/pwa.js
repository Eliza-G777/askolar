/* Askolar as an app: offline support, "Install app", the phone bottom menu, offline and update notices, and the #app page. */
(() => {
const ui = STEM.ui, { E } = ui, $ = STEM.$;
const app = STEM.app = {
  prompt: null,
  standalone: () => matchMedia('(display-mode: standalone), (display-mode: window-controls-overlay), (display-mode: minimal-ui)').matches || navigator.standalone === true,
  ios: () => /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1),
  canRegister: () => { try { return !!navigator.serviceWorker && (location.protocol === 'https:' && !/claudeusercontent|claude\.ai/.test(location.host) || location.hostname === 'localhost'); } catch (e) { return false; } }
};

/* ---------- Offline support and automatic updates ----------
   A new version of the site installs itself in the background. It is switched on straight away when nothing would be
   lost (no typing, no running lab, no exam), otherwise on the next page change, so nobody has to press reload. */
let updateReady = false;
const applyUpdate = () => {
  updateReady = true;
  if (STEM.live && STEM.live.quiet()) { location.reload(); return; }
  showUpdate();
};
window.addEventListener('hashchange', () => { if (updateReady) location.reload(); }, true);
if (app.canRegister()) try {
  let hadController = !!navigator.serviceWorker.controller;
  navigator.serviceWorker.addEventListener('controllerchange', () => { if (!hadController) { hadController = true; return; } applyUpdate(); });
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('/sw.js').then(reg => {
      const check = () => { if (navigator.onLine !== false) reg.update().catch(() => {}); };
      navigator.serviceWorker.addEventListener('message', e => { if (e.data === 'brana-updated') check(); });
      document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') check(); });
      setInterval(check, 10 * 60 * 1000);
    }).catch(e => console.warn('Offline support is off:', e));
  });
} catch (e) { console.warn('Offline support is off:', e); }
const showUpdate = () => {
  if ($('#updbar')) return;
  const b = document.createElement('div'); b.id = 'updbar'; b.className = 'appbar';
  b.innerHTML = `<span>A new version of Askolar is ready. It will switch on when you open another page.</span><button class="btn y sm">Update now</button><button class="linkbtn">Later</button>`;
  b.querySelector('.btn').onclick = () => location.reload();
  b.querySelector('.linkbtn').onclick = () => b.remove();
  document.body.appendChild(b);
};

/* ---------- Offline notice ----------
   Some phones and in-app viewers say "offline" when they are not, so the bar only shows after a real request to this site fails. */
const reallyOffline = async () => {
  if (navigator.onLine !== false) return false;
  if (!/^https?:$/.test(location.protocol) || /claudeusercontent|claude\.ai/.test(location.host)) return false;
  try {
    const ctl = new AbortController(), t = setTimeout(() => ctl.abort(), 5000);
    await fetch('/api/config?ping=' + Date.now(), { cache: 'no-store', signal: ctl.signal }); clearTimeout(t);
    return false; // any answer (even 404) means we are online
  } catch (e) { return true; }
};
let offClosed = false;
const net = async () => {
  const off = await reallyOffline();
  let b = $('#offbar');
  if (!off) { if (b) b.remove(); offClosed = false; return; }
  if (b || offClosed) return;
  b = document.createElement('div'); b.id = 'offbar'; b.className = 'offbar';
  b.innerHTML = `<span>No internet right now. The labs still work. Logins, classes, exams and the AI tutor come back when you reconnect.</span> <button class="linkbtn" aria-label="Close">✕</button>`;
  b.querySelector('button').onclick = () => { offClosed = true; b.remove(); };
  document.body.prepend(b);
};
window.addEventListener('online', net); window.addEventListener('offline', net);
document.addEventListener('DOMContentLoaded', net);

/* ---------- Install ---------- */
window.addEventListener('beforeinstallprompt', e => { e.preventDefault(); app.prompt = e; updateInstall(); });
window.addEventListener('appinstalled', () => { app.prompt = null; updateInstall(); ui.toast('Askolar is installed. Open it from your home screen or apps list.'); });
const updateInstall = () => document.querySelectorAll('.installbtn').forEach(b => { b.hidden = app.standalone() || !(app.prompt || app.ios()); });
app.install = async () => {
  if (app.prompt) {
    app.prompt.prompt();
    const r = await app.prompt.userChoice.catch(() => null);
    app.prompt = null; updateInstall();
    if (r && r.outcome === 'accepted') ui.toast('Installing Askolar…');
    else try { localStorage.setItem('branaInstallDismissed', String(Date.now())); } catch (e) {} // never asked again unless they click
    return;
  }
  const m = ui.modal(`<h3>Install Askolar</h3>${howTo()}<div class="row end"><a class="btn ghost" href="#app">More ways to install</a></div>`);
  m.el.querySelector('a').onclick = () => m.close();
};
const howTo = () => app.ios()
  ? `<ol class="howto"><li>Open this site in <b>Safari</b>.</li><li>Tap the <b>Share</b> button <span aria-hidden="true">⬆︎</span>.</li><li>Tap <b>Add to Home Screen</b>, then <b>Add</b>.</li></ol>`
  : `<ol class="howto"><li>Open the browser menu <b>⋮</b> (Chrome or Edge).</li><li>Tap <b>Install app</b> or <b>Add to Home screen</b>.</li><li>Open <b>Askolar</b> from your home screen or apps list.</li></ol>`;
document.addEventListener('click', e => { const b = e.target.closest('.installbtn'); if (b) { e.preventDefault(); app.install(); } });
document.addEventListener('DOMContentLoaded', updateInstall);
if (app.standalone()) document.documentElement.classList.add('is-app');

/* ---------- Phone bottom menu ---------- */
const ICON = {
  labs: 'M9 3h6M10 3v6l-5 9a2 2 0 0 0 1.7 3h10.6a2 2 0 0 0 1.7-3l-5-9V3M7.5 14h9',
  home: 'M4 11 12 4l8 7v9h-5v-6H9v6H4z',
  classes: 'M3 7h18v12H3zM8 7V4h8v3M3 12h18',
  learn: 'M4 5h7a3 3 0 0 1 3 3v12a2 2 0 0 0-2-2H4zM20 5h-4a2 2 0 0 0-2 2',
  exams: 'M6 3h9l4 4v14H6zM9 12l2 2 4-4',
  me: 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4 21a8 8 0 0 1 16 0',
  students: 'M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zM2 20a7 7 0 0 1 14 0M16 4a3.5 3.5 0 0 1 0 7M18 14a6 6 0 0 1 4 6',
  code: 'M8 7l-5 5 5 5M16 7l5 5-5 5M14 4l-4 16',
  login: 'M10 4h9v16h-9M3 12h11M10 8l4 4-4 4',
  club: 'M12 3l2.5 5 5.5.8-4 3.9.9 5.5L12 15.6 7.1 18.2l.9-5.5-4-3.9 5.5-.8z',
  search: 'M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM20 20l-4-4', menu: 'M4 7h16M4 12h16M4 17h16',
  academy: 'M3 9l9-5 9 5-9 5-9-5zM7 11v5c0 1.5 2.2 3 5 3s5-1.5 5-3v-5', community: 'M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM17 11a2.5 2.5 0 1 0 0-5M3 20a6 6 0 0 1 12 0M15.5 14.2A5 5 0 0 1 21 19'
};
// Phone tab bar (Askolar 3.2): Home, the product you are in, Search, Notifications, Me.
// Visitors: Home, the product, Search, Log in, Menu. The full menu of the product opens from its name (tap it again while you are in it).
const currentProduct = (u, r) => {
  let id = STEM.products.of(r);
  if (!id && u && STEM.shell) { const ctx = STEM.shell.context(r); const app = ctx && ctx.app ? ctx.app.id : ''; id = app === 'family' ? 'school' : ['studio', 'academy', 'tutors', 'challenges', 'school', 'create'].includes(app) ? app : app === 'community' ? 'explore' : ''; }
  if (id === 'community') id = 'explore';
  if (!id) id = u ? (STEM.interestsOf(u)[0] || 'studio') : 'studio';
  if (id === 'explore' && !u) id = 'studio';
  return id;
};
STEM.renderTabbar = () => {
  const u = STEM.state.user, r = decodeURIComponent((location.hash || '#home').slice(1)) || 'home';
  const id = currentProduct(u, r), pr = STEM.products.get(id) || STEM.products.get('studio');
  const T = (href, short, icon, key = '') => ({ href, short, icon, key });
  const prod = { ...T(STEM.productHref(pr, u), pr.short, pr.id, 'product'), product: pr.id };
  const items = u ? [T('#dashboard', 'Home', 'home', 'home'), prod, '@search', '@bell', T('#my/home/space', 'Me', 'user', 'space')]
    : [T('#home', 'Home', 'home', 'home'), prod, '@search', T('#login', 'Log in', 'user'), '@menu'];
  let bar = $('#tabbar');
  if (!bar) { bar = document.createElement('nav'); bar.id = 'tabbar'; bar.className = 'tabbar'; bar.setAttribute('aria-label', 'Quick menu'); document.body.appendChild(bar); }
  const key = items.map(x => typeof x === 'string' ? x : x.href + x.short).join('|');
  if (bar.dataset.key !== key) {
    bar.dataset.key = key;
    const names = { '@search': ['search', 'Search'], '@menu': ['menu', 'Menu'], '@bell': ['bell', 'Alerts'] };
    bar.innerHTML = items.map(x => typeof x === 'string'
      ? `<button type="button" class="tb${x === '@search' ? ' tbsearch' : ''}" data-do="${x.slice(1)}">${STEM.ico(names[x][0])}<span>${names[x][1]}</span></button>`
      : `<a href="${E(x.href)}" data-key="${E(x.key || '')}"${x.product ? ` data-product="${E(x.product)}"` : ''}>${STEM.ico(x.icon || 'dot')}<span>${E(x.short)}</span></a>`).join('');
    bar.querySelectorAll('button[data-do]').forEach(b => b.onclick = () => { const d = b.dataset.do;
      if (d === 'search') STEM.search.open(); else if (d === 'bell') { const bell = document.querySelector('#bellBtn .bell'); if (bell) bell.click(); else STEM.openMenu(); } else STEM.openMenu(); });
    const pa = bar.querySelector('a[data-product]');
    // tapping the product you are already in opens its full menu
    if (pa) pa.onclick = e => { const cur = decodeURIComponent((location.hash || '#home').slice(1)) || 'home', now = STEM.state.user;
      if (currentProduct(now, cur) !== pa.dataset.product || (!now && !STEM.products.of(cur))) return;
      e.preventDefault(); e.stopPropagation(); const sb = document.querySelector('.sidebtn'); if (now && sb) sb.click(); else STEM.openMenu(); };
  }
  STEM.markTabbar();
};
// Phone "Labs" button: a sheet with every subject's simulations, the project studios and the library
const simSheet = () => {
  const subs = STEM.state.subjects.filter(x => x.published !== false), pub = STEM.state.labs.filter(l => l.published !== false);
  const studios = STEM.STUDIOS.map(x => pub.find(l => l.id === x.id)).filter(Boolean);
  const m = ui.modal(`<h3>Labs</h3><nav class="sheetlist"><a href="#labs" style="--c:var(--blue)"><i></i><b>Everything in Labs</b></a>${subs.map(x => { const n = pub.filter(l => l.subject_id === x.id).length; return `<a href="#${E(x.id)}" style="--c:${E(x.color)}"><i></i><b>${E(x.name)}</b><small>${n} lab${n === 1 ? '' : 's'}</small></a>`; }).join('')}</nav>
    ${studios.length ? `<p class="dlabel">Project studios</p><nav class="sheetlist">${studios.map(l => `<a href="#${E(l.id)}" style="--c:${E(ui.subj(l.subject_id).color)}"><i></i><b>${E(l.title)}</b></a>`).join('')}</nav>` : ''}
    <nav class="sheetlist"><a href="#library" style="--c:#64748b"><i></i><b>Simulation library (PhET and more)</b></a></nav>`);
  m.el.classList.add('sheet'); m.el.querySelectorAll('a').forEach(a => a.addEventListener('click', () => m.close()));
};
STEM.markTabbar = () => {
  const r = decodeURIComponent((location.hash || '#home').slice(1)) || 'home';
  const links = [...document.querySelectorAll('#tabbar a')];
  const key = r === 'dashboard' || r === 'home' ? 'home' : r.startsWith('my/home') ? 'space' : 'product';
  const hit = links.find(a => a.getAttribute('href') === '#' + r && a.dataset.key !== 'product') || links.find(a => a.dataset.key === key);
  links.forEach(a => a === hit ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'));
};
window.addEventListener('hashchange', () => STEM.renderTabbar && STEM.renderTabbar());

/* ---------- #app page: install on phones and computers ---------- */
STEM.pages.push({
  name: 'app', match: r => r === 'app' ? {} : null,
  async render(el) {
    const ready = app.standalone();
    el.innerHTML = ui.band('Get the Askolar app', 'Install it once and open it like any other app, on phones, tablets and computers. The labs keep working without internet.') + `<div class="band"><div class="wrap">
      <div class="appintro">
        <img src="${window.BRANA_ICON || 'assets/icons/icon-192.png'}" alt="" width="96" height="96">
        <div>${ready ? '<p class="lead">✓ You are using the installed app.</p>' : `<p class="lead">Installing takes a few seconds and uses very little space.</p><button class="btn y installbtn big">Install Askolar</button>`}
          <p class="note">One app for everyone: students and teachers log in with the same account they use on the website.</p></div>
      </div>
      <div class="appgrid">
        <article class="card"><h3>Android phone or tablet</h3><ol class="howto"><li>Open this website in <b>Chrome</b>.</li><li>Tap <b>Install app</b> (or menu <b>⋮</b> → <b>Add to Home screen</b>).</li><li>Askolar appears with your other apps.</li></ol></article>
        <article class="card"><h3>iPhone or iPad</h3><ol class="howto"><li>Open this website in <b>Safari</b>.</li><li>Tap <b>Share</b> ⬆︎ → <b>Add to Home Screen</b>.</li><li>Tap <b>Add</b>.</li></ol></article>
        <article class="card"><h3>Windows, Mac, Linux or Chromebook</h3><ol class="howto"><li>Open this website in <b>Chrome</b> or <b>Edge</b>.</li><li>Click the install icon <b>⊕</b> at the right end of the address bar.</li><li>Askolar opens in its own window and gets a desktop icon.</li></ol></article>
        <article class="card"><h3>Computer lab with no internet</h3><p>Open each lab once while online. After that, the simulations and the Python editor work offline. Logins, classes, exams and the AI tutor need the internet.</p></article>
      </div>
      <p class="note">For teachers: the app can also be published on the Google Play Store and Microsoft Store. See APP.md in the project files.</p>
    </div></div>`;
    updateInstall();
  }
});
})();
