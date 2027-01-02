/* Brana STEM offline support (service worker). Made by tools_build_sw.py from sw.template.js: edit the template, not sw.js.
   - Pages and site files: shown at once from the saved copy, while the newest copy is fetched in the background for next time.
   - Fonts, the Python engine and the database library come from versioned links, so the saved copy is used first.
   - Logins, the database, the AI tutor and /api calls are never saved. */
const VERSION = "ca4cb31f02";
const CACHE = 'brana-' + VERSION, CDN = 'brana-cdn-v1';
const FILES = [
 "/",
 "/index.html",
 "/manifest.webmanifest",
 "/404.html",
 "/assets/fonts/inter-latin.woff2",
 "/assets/fonts/literata-latin.woff2",
 "/assets/css/askolar.css",
 "/assets/css/fonts.css",
 "/assets/css/lectures.css",
 "/assets/css/space.css",
 "/assets/css/style.css",
 "/assets/icons/apple-touch-icon.png",
 "/assets/icons/favicon-32.png",
 "/assets/icons/icon-192.png",
 "/assets/icons/logo.svg",
 "/assets/icons/maskable-192.png",
 "/assets/icons/tab.svg",
 "/assets/img/arena-cup.svg",
 "/assets/img/body-iso.webp",
 "/assets/js/app.js",
 "/assets/js/body3d.js",
 "/assets/js/brand.js",
 "/assets/js/coderun.js",
 "/assets/js/config.js",
 "/assets/js/core.js",
 "/assets/js/errors.js",
 "/assets/js/games/balance.js",
 "/assets/js/games/estimate.js",
 "/assets/js/games/graphs.js",
 "/assets/js/games/grid.js",
 "/assets/js/games/prints.js",
 "/assets/js/games/reach.js",
 "/assets/js/i18n.js",
 "/assets/js/lab-bench.js",
 "/assets/js/lab-coach.js",
 "/assets/js/lab-lessons.js",
 "/assets/js/labkit.js",
 "/assets/js/lang/am-more.js",
 "/assets/js/lang/am-space.js",
 "/assets/js/lang/am.js",
 "/assets/js/lang/arena-words.js",
 "/assets/js/lang/cert-words.js",
 "/assets/js/lang/compete-words.js",
 "/assets/js/lang/first-words.js",
 "/assets/js/lang/fronts-words.js",
 "/assets/js/lang/goal-words.js",
 "/assets/js/lang/lab-words-am.js",
 "/assets/js/lang/lab-words-om.js",
 "/assets/js/lang/lab-words-sw.js",
 "/assets/js/lang/maker-words.js",
 "/assets/js/lang/menu-words.js",
 "/assets/js/lang/om-more.js",
 "/assets/js/lang/om.js",
 "/assets/js/lang/page-words.js",
 "/assets/js/lang/privacy-words.js",
 "/assets/js/lang/reader-words.js",
 "/assets/js/lang/refusals.js",
 "/assets/js/lang/report-words.js",
 "/assets/js/lang/school-words.js",
 "/assets/js/lang/site-words.js",
 "/assets/js/lang/sw-more.js",
 "/assets/js/lang/sw.js",
 "/assets/js/lang/teach-words.js",
 "/assets/js/lang/timetable-words.js",
 "/assets/js/lang/today-words.js",
 "/assets/js/lang/try-words.js",
 "/assets/js/live.js",
 "/assets/js/logos.js",
 "/assets/js/look.js",
 "/assets/js/lowdata.js",
 "/assets/js/pages/about.js",
 "/assets/js/pages/account.js",
 "/assets/js/pages/admin.js",
 "/assets/js/pages/blog.js",
 "/assets/js/pages/challenges.js",
 "/assets/js/pages/classes.js",
 "/assets/js/pages/code.js",
 "/assets/js/pages/exams.js",
 "/assets/js/pages/help.js",
 "/assets/js/pages/labs.js",
 "/assets/js/pages/learn.js",
 "/assets/js/pages/lectures.js",
 "/assets/js/pages/library.js",
 "/assets/js/pages/profile.js",
 "/assets/js/pages/reports.js",
 "/assets/js/pages/setup.js",
 "/assets/js/pages/staff.js",
 "/assets/js/pages/studio.js",
 "/assets/js/pages/tutor.js",
 "/assets/js/pwa.js",
 "/assets/js/python.js",
 "/assets/js/qr.js",
 "/assets/js/ratings.js",
 "/assets/js/sims/biology-breathing.js",
 "/assets/js/sims/biology-cell-explorer.js",
 "/assets/js/sims/biology-dissection.js",
 "/assets/js/sims/biology-enzyme.js",
 "/assets/js/sims/biology-genetics.js",
 "/assets/js/sims/biology-heart.js",
 "/assets/js/sims/biology-investigation-studio.js",
 "/assets/js/sims/biology-membrane-diffusion.js",
 "/assets/js/sims/biology-nerve.js",
 "/assets/js/sims/biology-predator-prey.js",
 "/assets/js/sims/chemistry-balance.js",
 "/assets/js/sims/chemistry-collision.js",
 "/assets/js/sims/chemistry-molecule-studio.js",
 "/assets/js/sims/chemistry-ph-scale.js",
 "/assets/js/sims/chemistry-reaction-mixer.js",
 "/assets/js/sims/chemistry-titration.js",
 "/assets/js/sims/index.js",
 "/assets/js/sims/math-advanced-calculus.js",
 "/assets/js/sims/math-applied.js",
 "/assets/js/sims/math-calculus-steps.js",
 "/assets/js/sims/math-calculus.js",
 "/assets/js/sims/math-dice-probability.js",
 "/assets/js/sims/math-geometry.js",
 "/assets/js/sims/math-graph-transformer.js",
 "/assets/js/sims/math-studio.js",
 "/assets/js/sims/math-unit-circle.js",
 "/assets/js/sims/physics-cad-studio.js",
 "/assets/js/sims/physics-circuit-builder.js",
 "/assets/js/sims/physics-circuit-studio.js",
 "/assets/js/sims/physics-electricity-maker.js",
 "/assets/js/sims/physics-forces.js",
 "/assets/js/sims/physics-machines.js",
 "/assets/js/sims/physics-ohms-law.js",
 "/assets/js/sims/physics-optics.js",
 "/assets/js/sims/physics-pendulum.js",
 "/assets/js/sims/physics-projectile.js",
 "/assets/js/skins.js",
 "/assets/js/sound.js",
 "/assets/js/space/account-privacy.js",
 "/assets/js/space/activity.js",
 "/assets/js/space/admin-home.js",
 "/assets/js/space/admin-space.js",
 "/assets/js/space/ai-course.js",
 "/assets/js/space/ai-sample.js",
 "/assets/js/space/arena-code.js",
 "/assets/js/space/arena-data.js",
 "/assets/js/space/arena-edit.js",
 "/assets/js/space/arena-home.js",
 "/assets/js/space/arena-org.js",
 "/assets/js/space/arena-prizes.js",
 "/assets/js/space/arena-problems.js",
 "/assets/js/space/arena-quests.js",
 "/assets/js/space/arena-run.js",
 "/assets/js/space/arena-talks.js",
 "/assets/js/space/arena-works.js",
 "/assets/js/space/arena.js",
 "/assets/js/space/books.js",
 "/assets/js/space/certificates.js",
 "/assets/js/space/classroom-ui.js",
 "/assets/js/space/community.js",
 "/assets/js/space/compete-page.js",
 "/assets/js/space/compete.js",
 "/assets/js/space/course-maker.js",
 "/assets/js/space/dash-learn.js",
 "/assets/js/space/dash-more.js",
 "/assets/js/space/doors.js",
 "/assets/js/space/early-warnings.js",
 "/assets/js/space/exam-edit.js",
 "/assets/js/space/exam-take.js",
 "/assets/js/space/family.js",
 "/assets/js/space/first-minute.js",
 "/assets/js/space/fronts.js",
 "/assets/js/space/fund.js",
 "/assets/js/space/games.js",
 "/assets/js/space/graphs.js",
 "/assets/js/space/home-quick.js",
 "/assets/js/space/home.js",
 "/assets/js/space/lab-finder.js",
 "/assets/js/space/lab-projects.js",
 "/assets/js/space/lab-results.js",
 "/assets/js/space/labsmenu.js",
 "/assets/js/space/landing.js",
 "/assets/js/space/lesson-questions.js",
 "/assets/js/space/library-data.js",
 "/assets/js/space/library-desk.js",
 "/assets/js/space/library.js",
 "/assets/js/space/lively.js",
 "/assets/js/space/look-panel.js",
 "/assets/js/space/nav.js",
 "/assets/js/space/navmenus.js",
 "/assets/js/space/not-found.js",
 "/assets/js/space/notify.js",
 "/assets/js/space/onboard.js",
 "/assets/js/space/pages.js",
 "/assets/js/space/pay-ways.js",
 "/assets/js/space/payments-ui.js",
 "/assets/js/space/pick-help.js",
 "/assets/js/space/pilot-data.js",
 "/assets/js/space/playground.js",
 "/assets/js/space/portal.js",
 "/assets/js/space/practice.js",
 "/assets/js/space/privacy.js",
 "/assets/js/space/products.js",
 "/assets/js/space/question-edit.js",
 "/assets/js/space/questions.js",
 "/assets/js/space/reader-core.js",
 "/assets/js/space/reader-look.js",
 "/assets/js/space/reader.js",
 "/assets/js/space/recorder.js",
 "/assets/js/space/recruit.js",
 "/assets/js/space/report.js",
 "/assets/js/space/school-admin.js",
 "/assets/js/space/school-office.js",
 "/assets/js/space/school-reports.js",
 "/assets/js/space/school.js",
 "/assets/js/space/schools-list.js",
 "/assets/js/space/sessions-ui.js",
 "/assets/js/space/shell.js",
 "/assets/js/space/slides.js",
 "/assets/js/space/staff-pages.js",
 "/assets/js/space/store-activity.js",
 "/assets/js/space/store-arena-code.js",
 "/assets/js/space/store-arena.js",
 "/assets/js/space/store-books.js",
 "/assets/js/space/store-classroom.js",
 "/assets/js/space/store-community.js",
 "/assets/js/space/store-course-drafts.js",
 "/assets/js/space/store-lectures.js",
 "/assets/js/space/store-open.js",
 "/assets/js/space/store-pay-ways.js",
 "/assets/js/space/store-payments.js",
 "/assets/js/space/store-pilot.js",
 "/assets/js/space/store-questions.js",
 "/assets/js/space/store-recruit.js",
 "/assets/js/space/store-school-office.js",
 "/assets/js/space/store-schooladmin.js",
 "/assets/js/space/store-search.js",
 "/assets/js/space/store-space.js",
 "/assets/js/space/store-studio.js",
 "/assets/js/space/store-teach.js",
 "/assets/js/space/store-tutor-courses.js",
 "/assets/js/space/store-tutor-match.js",
 "/assets/js/space/store-tutors.js",
 "/assets/js/space/studio-dash.js",
 "/assets/js/space/studio-room.js",
 "/assets/js/space/studio-ui.js",
 "/assets/js/space/telegram.js",
 "/assets/js/space/timetable.js",
 "/assets/js/space/today.js",
 "/assets/js/space/try.js",
 "/assets/js/space/tutor-courses.js",
 "/assets/js/space/tutor-match.js",
 "/assets/js/space/tutors.js",
 "/assets/js/space/weekly-goal.js",
 "/assets/js/store.js",
 "/assets/js/theme-boot.js",
 "/assets/js/ui.js",
 "/content/quizzes.json"
];
// the pages with an address of their own (/labs/ohms-law/), and the page of the app that stands in for each without internet
const PAGES = '__PAGES__';
// Is this address the app itself (STEM.at in core.js)? Then it opens from the saved copy, like /. Not the pages that are only words (their stand-in is 'home').
const APP = p => { if (p.startsWith('/app/')) return true; const r = PAGES[p.replace(/\/?$/, '/')]; return typeof r === 'string' && r !== 'home'; };
// In the built site (tools/build-web.mjs) the scripts and the stylesheet live under /b/, named by their content.
const NAMED = f => f.startsWith('/b/');
// On the phone's data saver, or a very slow connection, only the app is saved in advance; each lab is saved when first opened.
const saving = () => { const c = self.navigator && self.navigator.connection; return !!c && (!!c.saveData || /(^|-)2g$/.test(c.effectiveType || '')); };
const LAB = f => f.startsWith('/assets/js/sims/') && !f.endsWith('/index.js');

// Without these the site cannot start. If one cannot be saved (the internet stopped half way), this version is not installed: the one before it
// stays, whole, and the browser tries again on a later visit. Anything else that is missing is saved when it is first used.
const NEEDED = f => f === '/index.html' || (NAMED(f) && !/^\/b\/(lang-|demo)/.test(f));
self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => Promise.all(FILES.filter(f => !(saving() && LAB(f))).map(f => c.add(new Request(f, { cache: NAMED(f) ? 'default' : 'reload' })).catch(err => { if (NEEDED(f)) throw err; })))).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k.startsWith('brana-') && k !== CACHE && k !== CDN).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('message', e => { if (e.data === 'skipWaiting') self.skipWaiting(); });

// Fast on slow internet: answer from the saved copy at once, then quietly fetch the newest copy for next time
// ("stale-while-revalidate"). When the site itself has changed, open pages are told so they can offer "Update now".
async function fresh(req, cache, cached) {
  try {
    const res = await fetch(req.mode === 'navigate' && APP(new URL(req.url).pathname) ? '/' : req, { cache: 'no-cache' });
    if (res && res.ok && res.type === 'basic') {
      if (req.mode === 'navigate' && cached) {
        const [a, b] = await Promise.all([cached.clone().text(), res.clone().text()]);
        if (a !== b) {
          (await self.clients.matchAll()).forEach(c => c.postMessage('brana-updated'));
          // a new page that points at files this version has not saved would break offline: the next version brings both
          if (/["']\/?b\/[^"']+\.js/.test(b)) return res;
        }
      }
      await cache.put(req.mode === 'navigate' ? '/index.html' : req, res.clone());
    }
    return res;
  } catch (e) { return null; }
}
async function staleWhileRevalidate(e) {
  const req = e.request, cache = await caches.open(CACHE);
  const cached = req.mode === 'navigate' ? (await cache.match('/index.html')) || (await cache.match('/')) : await cache.match(req, { ignoreSearch: /\.(js|css|png|svg|json|webmanifest)$/.test(new URL(req.url).pathname) });
  const update = fresh(req, cache, cached);
  if (cached) { e.waitUntil(update); return cached; }
  const res = await update;
  return res || (req.mode === 'navigate' ? Response.error() : new Response('', { status: 504 }));
}
// files named by their content never change: the saved copy is the newest copy
async function keptForever(req) {
  const cache = await caches.open(CACHE);
  const hit = await cache.match(req);
  if (hit) return hit;
  const res = await fetch(req);
  if (res && res.ok) cache.put(req, res.clone());
  return res;
}
async function cacheFirst(req) {
  const cache = await caches.open(CDN);
  const hit = await cache.match(req);
  if (hit) return hit;
  const res = await fetch(req);
  if (res && (res.ok || res.type === 'opaque')) cache.put(req, res.clone());
  return res;
}
self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  if (req.headers.get('X-Supademy-Speedtest')) return;   // the speed test page (speedtest.html) asks for the network on purpose
  const url = new URL(req.url);
  if (url.origin === location.origin) {
    if (url.pathname.startsWith('/api/') || url.pathname.startsWith('/.netlify/')) return;
    // /try is the sample school: always from the network, never saved, and never answered with the real app (nor the real app's pages with it)
    if (/^\/try(\.html|\/)?$/.test(url.pathname)) { e.respondWith(fetch(req, { cache: 'no-cache' }).catch(() => Response.redirect('/', 302))); return; }
    if (req.mode === 'navigate' && url.pathname !== '/' && url.pathname !== '/index.html' && !APP(url.pathname)) {
      e.respondWith(fetch(req).catch(() => { const own = PAGES[url.pathname.replace(/\/?$/, '/')]; return typeof own === 'string' ? Response.redirect('/#' + own, 302) : caches.match('/index.html'); })); return;
    }
    // the PDF engine of the book reader: large, and its folder names its version, so it is saved once, when a book is first opened
    if (url.pathname.startsWith('/assets/vendor/')) { e.respondWith(cacheFirst(req)); return; }
    e.respondWith(NAMED(url.pathname) ? keptForever(req) : staleWhileRevalidate(e));
    return;
  }
  const versioned = (url.host === 'cdn.jsdelivr.net' && /@\d|\/v\d/.test(url.pathname)) || url.host === 'fonts.gstatic.com';
  if (versioned) { e.respondWith(cacheFirst(req)); return; }
  if (url.host === 'fonts.googleapis.com') { e.respondWith(fetch(req).then(r => { const c = r.clone(); caches.open(CDN).then(x => x.put(req, c)); return r; }).catch(() => caches.match(req))); }
  // Anything else (Supabase, AI) goes straight to the internet.
});
