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
// Phone tab bar (Askolar 3.4): one set for each kind of person, Home first and Me last. The phone app uses the same order.
// Search, the bell and the menu are in the top bar. A number on a tab is work that is waiting.
const currentProduct = (u, r) => {
  let id = STEM.products.of(r);
  if (!id && u && STEM.shell) { const ctx = STEM.shell.context(r); const app = ctx && ctx.app ? ctx.app.id : ''; id = app === 'family' ? 'school' : ['studio', 'academy', 'tutors', 'challenges', 'school'].includes(app) ? app : app === 'community' ? 'explore' : ''; }
  if (id === 'community') id = 'explore';
  return id || '';
};
STEM.tabSet = (u = STEM.state.user) => {
  const T = (key, href, short, icon, product = '') => ({ key, href, short, icon, product });
  const at = id => STEM.productHref(id, u);
  if (!u) return [T('home', '#home', 'Home', 'home'), T('tutors', '#tutors', 'Tutors', 'tutors', 'tutors'), T('compete', '#competitions', 'Compete', 'challenges', 'challenges'), T('labs', '#labs', 'Labs', 'studio', 'studio'), T('me', '#login', 'Sign in', 'key')];
  const home = T('home', '#dashboard', 'Home', 'home'), me = T('me', '#my/home/settings', 'Me', 'user');
  const sc = STEM.state.mySchool;
  if (u.role === 'admin' || ((u.role === 'teacher' || u.role === 'educator') && sc && sc.admin)) {
    const t = u.role === 'admin';
    return [home, T('people', t ? '#my/admin/users' : '#my/school/people', 'People', 'users'), T('notices', t ? '#my/admin/news' : '#my/school/notices', 'Notices', 'megaphone'), T('reports', t ? '#my/admin/reports' : '#my/school/reportcards', 'Reports', 'chart'), me];
  }
  if (u.role === 'parent') return [home, T('family', '#my/family', 'Family', 'users', 'school'), T('tutors', at('tutors'), 'Tutors', 'tutors', 'tutors'), T('school', '#schools', 'School', 'school'), me];
  if (u.role === 'tutor') return [home, T('requests', '#my/tutors/requests', 'Requests', 'inbox', 'tutors'), T('schedule', '#lectures', 'Schedule', 'calendar'), T('messages', '#my/tutors/requests', 'Messages', 'message'), me];
  if (u.role === 'teacher' || u.role === 'educator') return [home, T('classes', '#classes', 'Classes', 'users', 'academy'), T('marking', '#my/academy/marking', 'Marking', 'check', 'academy'), T('school', u.role === 'teacher' ? at('school') : '#schools', 'School', 'school', 'school'), me];
  return [home, T('learn', at('academy'), 'Learn', 'academy', 'academy'), T('tutors', at('tutors'), 'Tutors', 'tutors', 'tutors'), T('compete', at('challenges'), 'Compete', 'challenges', 'challenges'), me];   // a student, or someone waiting for approval
};
// Work that is waiting, shown as a number on the tab. Each count is over the same rows the person's own pages list, counted
// without downloading them (a teacher's submissions carry every answer's full text).
STEM.tabBadges = {};
const badgeJobs = () => { const u = STEM.state.user, st = STEM.store; if (!u || !st) return {};
  if (u.role === 'student') return { learn: async () => (STEM.studentWork ? (await STEM.studentWork()).out.filter(x => !x.done).length : 0) };
  if (u.role === 'teacher' || u.role === 'educator') return { marking: () => st.countUngraded() };
  if (u.role === 'tutor') return { requests: () => st.countNewTutorRequests() };
  if (u.role === 'parent' && st.countChildRequestsWaiting) return { tutors: () => st.countChildRequestsWaiting() };
  return {}; };
// One short word for each place of the phone bar, in each language. The app uses the same words (the `bar…` keys in apps/mobile/lib/i18n.dart);
// apps/web/tests/e2e/regression_tabbar.py compares the two. They are kept apart from the site's dictionary because the same English word
// ("Labs", "School") is a longer phrase elsewhere on the page.
STEM.tabLabels = {
  Home: ['Home', 'ቤት', 'Mana'], Learn: ['Learn', 'ተማር', 'Baradhu'], Tutors: ['Tutors', 'አስጠኚ', 'Barsiisa'], Compete: ['Compete', 'ተወዳደር', 'Dorgomi'],
  Labs: ['Labs', 'ሙከራ', 'Laabii'], 'Sign in': ['Sign in', 'ግባ', 'Seeni'], Me: ['Me', 'እኔ', 'Ana'], Family: ['Family', 'ቤተሰብ', 'Maatii'],
  School: ['School', 'ት/ቤት', 'Skuulii'], Classes: ['Classes', 'ክፍሎች', 'Kutaalee'], Marking: ['Marking', 'ማረም', 'Sirreessa'], Requests: ['Requests', 'ጥያቄ', 'Gaaffii'],
  Schedule: ['Schedule', 'ሰሌዳ', 'Sagantaa'], Messages: ['Messages', 'መልዕክት', 'Ergaa'], People: ['People', 'ሰዎች', 'Namoota'], Notices: ['Notices', 'ማስታወቂያ', 'Beeksisa'],
  Reports: ['Reports', 'ሪፖርት', 'Gabaasa'],
};
STEM.tabWaiting = ['waiting', 'በመጠበቅ ላይ', 'eegaa jira'];
const tabLang = () => ({ am: 1, om: 2 }[STEM.i18n && STEM.i18n.lang] || 0);
STEM.tabText = en => { const r = STEM.tabLabels[en]; return r ? r[tabLang()] : en; };
const paintBadges = () => document.querySelectorAll('#tabbar a[data-key]').forEach(a => {
  const n = STEM.tabBadges[a.dataset.key] || 0; let b = a.querySelector('.tbadge');
  if (!n) { if (b) b.remove(); a.removeAttribute('data-waiting'); a.setAttribute('aria-label', a.querySelector('span').textContent); return; }
  if (!b) { b = document.createElement('b'); b.className = 'tbadge'; b.setAttribute('aria-hidden', 'true'); a.appendChild(b); }
  b.textContent = n > 9 ? '9+' : String(n); a.dataset.waiting = String(n); a.setAttribute('aria-label', a.querySelector('span').textContent + ', ' + n + ' ' + STEM.tabWaiting[tabLang()]); });
let badgeAt = 0, badgeFor = '';
STEM.refreshTabBadges = async (force = false) => {
  const u = STEM.state.user, who = u ? u.id : ''; if (who !== badgeFor) { badgeFor = who; STEM.tabBadges = {}; badgeAt = 0; paintBadges(); }
  if (!u || (!force && Date.now() - badgeAt < 90000)) return; badgeAt = Date.now();
  const jobs = badgeJobs();
  for (const [k, f] of Object.entries(jobs)) { try { STEM.tabBadges[k] = await f(); } catch (e) { STEM.tabBadges[k] = 0; } }
  paintBadges();
};
STEM.renderTabbar = () => {
  const u = STEM.state.user, items = STEM.tabSet(u);
  let bar = $('#tabbar');
  if (!bar) { bar = document.createElement('nav'); bar.id = 'tabbar'; bar.className = 'tabbar'; bar.setAttribute('aria-label', 'Quick menu'); document.body.appendChild(bar); }
  const key = items.map(x => x.key + x.href + x.short).join('|') + '|' + tabLang();
  if (bar.dataset.key !== key) {
    bar.dataset.key = key;
    bar.innerHTML = items.map(x => `<a href="${E(x.href)}" data-key="${E(x.key)}"${x.product ? ` data-product="${E(x.product)}"` : ''}>${STEM.ico(x.icon || 'dot')}<span data-noi18n>${E(STEM.tabText(x.short))}</span></a>`).join('');
    paintBadges();
    // tapping the tab of the product you are already in opens that product's full menu
    bar.querySelectorAll('a[data-product]').forEach(a => a.onclick = e => { const now = STEM.state.user, cur = decodeURIComponent((location.hash || '#home').slice(1)) || 'home';
      if (currentProduct(now, cur) !== a.dataset.product || a.getAttribute('aria-current') !== 'page') return;
      const sb = document.querySelector('.sidebtn'); if (now && sb) { e.preventDefault(); e.stopPropagation(); sb.click(); } });
  }
  STEM.markTabbar(); if (u) STEM.refreshTabBadges();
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
// where each kind of person lands: that page lights the Home tab
const HOME_OF = u => u.role === 'tutor' ? 'my/tutors' : u.role === 'admin' ? 'my/admin' : (u.role === 'teacher' || u.role === 'educator') && STEM.state.mySchool && STEM.state.mySchool.admin ? 'my/school' : u.role === 'parent' ? 'my/family' : '';
STEM.markTabbar = () => {
  const u = STEM.state.user, r = decodeURIComponent((location.hash || '#home').slice(1)) || 'home';
  const links = [...document.querySelectorAll('#tabbar a')], prod = currentProduct(u, r);
  // a person's own home lights Home first (for a parent, Home and Family are the same overview; Family lights on a child's page)
  const hit = (r === 'dashboard' || r === 'home' || (u && r === HOME_OF(u)) ? links.find(a => a.dataset.key === 'home') : null)
    || links.find(a => a.getAttribute('href') === '#' + r)
    || (r.startsWith('my/home') || r === 'profile' || r === 'certificates' ? links.find(a => a.dataset.key === 'me') : null)
    || (prod ? links.find(a => a.dataset.product === prod) : null);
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
