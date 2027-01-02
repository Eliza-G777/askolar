/* Brana STEM offline support (service worker). Made by tools_build_sw.py from sw.template.js: edit the template, not sw.js.
   - Pages and site files: shown at once from the saved copy, while the newest copy is fetched in the background for next time.
   - Fonts, the Python engine and the database library come from versioned links, so the saved copy is used first.
   - Logins, the database, the AI tutor and /api calls are never saved. */
const VERSION = '__VERSION__';
const CACHE = 'brana-' + VERSION, CDN = 'brana-cdn-v1';
const FILES = '__FILES__';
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
