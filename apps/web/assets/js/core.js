/* Core helpers shared by every simulation. Loaded first. */
window.STEM = (() => {
  const $ = (s, r = document) => r.querySelector(s);
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const lerp = (a, b, t) => a + (b - a) * t;

  // Theme colours for canvas drawing (updated every frame, same object so sims can keep a reference)
  const T = { ink: '#141a2c', bg: '#fff', card: '#f2f4f9', mut: '#566079' };
  const readTheme = () => {
    const cs = getComputedStyle(document.body);
    T.ink = cs.color; T.bg = cs.backgroundColor;
    const fig = $('.view.on .fig'); if (fig) T.card = getComputedStyle(fig).backgroundColor;
    const probe = $('#probe'); if (probe) T.mut = getComputedStyle(probe).color;
  };

  // Make a canvas sharp on any screen and return its 2D context and size in CSS pixels
  const fit = cv => {
    const r = cv.getBoundingClientRect(), d = window.devicePixelRatio || 1;
    const w = Math.max(1, r.width), h = Math.max(1, r.height);
    if (cv.width !== Math.round(w * d) || cv.height !== Math.round(h * d)) { cv.width = Math.round(w * d); cv.height = Math.round(h * d); }
    const c = cv.getContext('2d'); c.setTransform(d, 0, 0, d, 0, 0);
    return { c, w, h };
  };

  // Labelled slider: the live value shows in an element with class "<cls>v"
  const slider = (cls, label, min, max, step, val, unit = '') =>
    `<label><b>${label}<em class="${cls}v">${val}${unit}</em></b><input type="range" class="${cls}" min="${min}" max="${max}" step="${step}" value="${val}"></label>`;

  // Remember which simulations this student has opened (in their own browser only)
  let tried = {};
  try { tried = JSON.parse(localStorage.getItem('stemTried') || '{}'); } catch (e) {}
  const markTried = id => { tried[id] = 1; try { localStorage.setItem('stemTried', JSON.stringify(tried)); } catch (e) {} };

  const escapeHTML = v => String(v ?? '').replace(/[&<>"']/g, ch => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]));

  // Every simulation file calls SIMS.push({...}). Simulations load when first needed: sims/index.js lists them all
  // (id, subject, title, level, blurb), and STEM.loadSim(id) fetches the code, which then replaces the listing.
  const SIMS = [];
  SIMS.push = function (...items) {
    items.forEach(it => { const i = this.findIndex(s => s.id === it.id); if (i >= 0) this[i] = it; else Array.prototype.push.call(this, it); });
    return this.length;
  };
  const scripts = {};
  const loadScript = src => scripts[src] || (scripts[src] = new Promise((res, rej) => {
    const s = document.createElement('script'); s.src = src; s.async = false;
    s.onload = res; s.onerror = () => { delete scripts[src]; s.remove(); rej(new Error('Could not load ' + src)); };
    document.head.appendChild(s);
  }));
  const loadSim = async id => {
    const s = SIMS.find(x => x.id === id), loadScript = STEM.loadScript;   // the phone app's packed labs have every file already and replace it (apps/mobile/labs/host.js)
    const bench = () => /-studio$/.test(id) && loadScript('assets/js/lab-bench.js');   // the studios also need their workbench
    if (!s || !s.lazy) { await bench(); return s; }   // another lab may have fetched a studio's file already, to use its engine
    const kit = Promise.all([loadScript('assets/js/labkit.js'), bench()]), words = STEM.labWords && STEM.labWords();
    // fetched side by side; scripts added this way still run in order, so the kit is there first
    const src = 'assets/js/sims/' + s.file, code = loadScript(src); code.catch(() => {});
    await kit.catch(e => { delete scripts[src]; throw e; });
    await code; await words;
    const full = SIMS.find(x => x.id === id);
    if (!full || full.lazy) throw new Error('The simulation ' + id + ' did not load');
    return full;
  };


  /* One id maker and one date, time, number and money formatter for the whole site (Supademy 3.3).
     Dates follow the chosen language where the browser knows it (Amharic, Afaan Oromoo, Swahili), else English. */
  const id = () => (window.crypto && crypto.randomUUID) ? crypto.randomUUID() : 'xxxxxxxx-xxxx-4xxx-8xxx-xxxxxxxxxxxx'.replace(/x/g, () => (Math.random() * 16 | 0).toString(16));
  const LOC = { am: 'am-ET', om: 'om-ET', sw: 'sw-KE' }, okLoc = {};
  const loc = () => { const l = LOC[(window.STEM && STEM.i18n && STEM.i18n.lang) || 'en']; if (!l) return 'en-GB'; if (okLoc[l] === undefined) { try { okLoc[l] = Intl.DateTimeFormat.supportedLocalesOf([l]).length > 0; } catch (e) { okLoc[l] = false; } } return okLoc[l] ? l : 'en-GB'; };
  const when = v => v instanceof Date ? v : new Date(typeof v === 'string' && v.length === 10 ? v + 'T12:00:00' : v);
  const fmt = {
    loc,
    date: (v, o = { day: 'numeric', month: 'short', year: 'numeric' }) => { const d = when(v); return isNaN(d) ? '' : d.toLocaleDateString(loc(), o); },
    time: (v, o = { hour: '2-digit', minute: '2-digit' }) => { const d = when(v); return isNaN(d) ? '' : d.toLocaleTimeString(loc(), o); },
    dateTime: (v, o = { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }) => { const d = when(v); return isNaN(d) ? '' : d.toLocaleString(loc(), o); },
    num: (n, o) => Number(n).toLocaleString(loc() === 'en-GB' ? 'en-US' : loc(), o),
    money: (minor, cur = 'ETB') => { const a = (+minor || 0) / 100; return a.toLocaleString('en-US', { maximumFractionDigits: a % 1 ? 2 : 0 }) + ' ' + cur; }
  };

  return { $, clamp, lerp, T, readTheme, fit, slider, tried, markTried, escapeHTML, SIMS, loadSim, loadScript, id, fmt };
})();
// The only links a notification may carry and the app may open: a page of Supademy (packages/contracts/rules.json).
STEM.APP_LINK = /^#[A-Za-z0-9/_.-]{1,200}$/;
/* The page's address. Links, notifications and the phone app name a page as #route, everywhere. On the live site the address bar shows a real
   address instead: / for the home page, /labs/ohms-law/ for a page a search engine can read, /<school>, and /app/<route> for all others.
   Every #route still opens: it is a normal link, and tidy() then rewrites the address. Read and set the route with STEM.at.hash, never location.hash.
   Off (plain #route) on a test server, inside the phone apps and in a frame. tools/build-web.mjs checks OWN against the published pages. */
STEM.at = (() => {
  const OWN = { __proto__: null, labs: 'labs', physics: 'labs/physics', chemistry: 'labs/chemistry', biology: 'labs/biology', math: 'labs/maths', signup: 'signup', learn: 'learn', tutors: 'tutors', 'tutors/teach': 'tutors/teach', competitions: 'compete', books: 'books', schools: 'schools', about: 'about', help: 'help', privacy: 'privacy' };
  const SLUG = /^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/, COMP = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/, back = { __proto__: null };
  for (const r in OWN) back[OWN[r]] = r;
  const bare = p => p.replace(/^\/|\/$/g, '');
  // a page with an address of its own says which page of the app it is (netlify/lib/shell.mjs)
  const PAGE = document.documentElement.dataset.page || '', HERE = PAGE && location.pathname; if (PAGE) back[bare(HERE)] = PAGE;
  let on = false;
  try {
    const ua = navigator.userAgent, inApp = /; wv\)/.test(ua) || (/iPhone|iPad|iPod/.test(ua) && !/Safari\//.test(ua) && !navigator.standalone);
    on = top === window && !window.STEM_TRY && !window.Capacitor && !inApp && ((location.protocol === 'https:' && !location.port && location.hostname !== 'localhost') || localStorage.getItem('dscCleanLinks') === '1');
  } catch (e) {}
  // the page an address of this site opens; sure: only one that is certainly the app's
  const routeOf = (p, sure) => {
    if (p.startsWith('/app/')) return p.slice(5).replace(/%23/g, '#').replace(/%3F/gi, '?');
    const b = bare(p), m = /^(labs|compete)\/([a-z0-9-]+)$/.exec(b);
    return back[b] || (m ? (m[1] === 'labs' ? m[2] : 'competition/' + m[2]) : !sure && SLUG.test(b) && b !== 'app' && b !== 'index' ? 's/' + b : '');
  };
  const read = () => {
    if (location.hash) return location.hash;
    const r = on || location.pathname === HERE ? routeOf(location.pathname) : ''; return r && '#' + r;
  };
  const path = r => {
    if (!on) return '/#' + r;
    if (!r || r === 'home') return '/';
    if (PAGE && r === PAGE) return HERE;
    if (OWN[r]) return `/${OWN[r]}/`;
    if (STEM.SIMS.some(s => s.id === r)) return `/labs/${r}/`;
    if (r.startsWith('competition/') && COMP.test(r.slice(12))) return '/compete/' + r.slice(12);
    return r.startsWith('s/') && SLUG.test(r.slice(2)) ? r.slice(1) : '/app/' + r.replace(/#/g, '%23').replace(/\?/g, '%3F');
  };
  const base = () => on || PAGE ? location.origin + '/' : location.href.split('#')[0].split('?')[0].replace(/[^/]*$/, '');
  let now = read();
  const at = {
    was: '', page: PAGE, path, base, routeOf,
    // for a link a search engine should follow: the real address where there is one
    link: r => on ? `href="${STEM.ui.E(path(r))}" data-r="${STEM.ui.E(r)}"` : `href="#${STEM.ui.E(r)}"`,
    url: r => on ? location.origin + path(r) : base() + '#' + r,
    get hash() { return read(); },
    set hash(v) { v = '#' + String(v).replace(/^#/, ''); if (v !== read()) location.hash = v; },
    // Left alone: a sign-in on its way back (#access_token=…, ?code=…), and a route an address cannot hold (a//b, ../).
    tidy() {
      const r = read().slice(1);
      if (on && !/^[\w.]+=|&/.test(r) && !/[?&](code|error|state)=/.test(location.search) && !(r && /(^|\/)(\.|%2e){0,2}(\/|$)/i.test(r))) {
        const to = path(r); if (location.hash || location.pathname !== to) history.replaceState({ app: 1 }, '', to + location.search);
      }
      const n = read(); if (n !== now) { at.was = now; now = n; }
    }
  };
  addEventListener('hashchange', () => at.tidy(), true);
  // Back and forward between two real addresses: the browser says popstate only
  addEventListener('popstate', () => { if (on && !location.hash && read() !== now) dispatchEvent(new Event('hashchange')); });
  return at;
})();
// work not handed in yet, kept on this device for the signed-in person only: STEM.kept('exam:12').get() / .set(x) / .clear()
STEM.kept = name => {
  const key = `askolarKept:${(STEM.state.user || {}).id || 'guest'}:${name}`;
  return { get: () => { try { return JSON.parse(localStorage.getItem(key)); } catch (e) { return null; } }, set: v => { try { localStorage.setItem(key, JSON.stringify(v)); } catch (e) {} }, clear: () => { try { localStorage.removeItem(key); } catch (e) {} } };
};
