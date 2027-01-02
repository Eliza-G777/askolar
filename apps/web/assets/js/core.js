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
    const s = SIMS.find(x => x.id === id);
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
    on = top === window && !window.Capacitor && !inApp && ((location.protocol === 'https:' && !location.port && location.hostname !== 'localhost') || localStorage.getItem('dscCleanLinks') === '1');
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
// The sections of the signed-in pages (#my/<app>/<section>). Made here, because the files that fill them do not all come at once (STEM.inside).
STEM.appPages = {};
/* Files on their way to the server. STEM.uploads.add(file, { bucket, folder, kind, label, after }) starts at once and gives { id, state, percent, path }.
   States: waiting, sending, paused, done, failed. This is only the door: the sending, the tray and the words are space/uploads.js, fetched with the first file
   and at the start of a visit that still has files to send. after: { do: name, … } is what happens once the file is there, also after a reload (U.when). */
STEM.uploads = (() => {
  const items = new Map(), jobs = {}, MB = 1048576, EXT = { 'video/webm': 'webm', 'audio/webm': 'webm', 'video/mp4': 'mp4', 'application/pdf': 'pdf', 'image/png': 'png', 'image/webp': 'webp', 'image/jpeg': 'jpg' };
  const LIMITS = { 'studio-files': 300, 'library-files': 50, 'hand-ins': 5 };
  const typeOf = f => String(f.type || '').split(';')[0].trim().toLowerCase() || (Object.entries(EXT).find(e => e[1] === String(f.name || '').split('.').pop().toLowerCase()) || [''])[0];
  const load = () => Promise.all([STEM.loadScript('assets/js/space/uploads.js'), STEM.i18n.lang !== 'en' && STEM.i18n.load(STEM.i18n.lang).then(() => STEM.loadScript('assets/js/lang/uploads-words.js')).catch(() => {})]).then(() => U.ready);
  const U = {
    items, jobs, typeOf, load, MB, when: (name, f) => { jobs[name] = f; }, get: id => items.get(id) || null, list: () => [...items.values()],
    // the largest file, in bytes: what the site allows (/api/config), or the bucket's own limit where that is less
    max: bucket => Math.min(+STEM.CONFIG.maxUploadMB || 50, LIMITS[bucket] || 300) * MB,
    add(file, o = {}) {
      const u = STEM.state.user, id = STEM.id(), type = typeOf(file), img = /^image\//.test(type) && o.small !== false, mime = img ? o.as || 'image/jpeg' : type;
      const it = { id, user: u && u.id, state: 'waiting', percent: 0, bucket: o.bucket, kind: o.kind || '', label: String(o.label || file.name || '').slice(0, 120), mime, size: file.size, was: file.size, created: Date.now(), after: o.after || null,
        path: [u && u.id, o.folder, id + '.' + (EXT[mime] || 'bin')].filter(Boolean).join('/') };
      items.set(id, it);
      const go = () => load().then(() => U.start(it, file, o), () => { it.state = 'failed'; it.why = 'The internet is needed to begin. Try again.'; it.again = go; dispatchEvent(new CustomEvent('uploads', { detail: it })); }); go();
      return it;
    }
  };
  ['wait', 'finish', 'retry', 'cancel', 'pause', 'after', 'show', 'small', 'resume'].forEach(k => { const door = U[k] = (...a) => load().then(() => U[k] === door ? null : U[k](...a)); });
  return U;
})();
/* The part of the site that only signed-in people use comes later in the built site (INSIDE in tools/build-web.mjs; window.STEM_INSIDE): a visitor does
   not download it. It is fetched at once for somebody with a saved log-in, when the log-in page opens, and for a route that no page here knows.
   From the source everything is on the page already and done is true from the start. */
STEM.inside = (() => {
  const files = window.STEM_INSIDE || [], then = []; let going = null, wrapped = false, last = 0;
  // pages keep the order of the source, whichever part they came with: the first page that matches a route is the one that draws it
  STEM.pageMark = n => { const P = STEM.pages || []; let front = true; P.forEach((p, i) => { if (p.no != null) { front = false; return; } p.no = front && P.some(x => x.no != null) ? -last : P.slice(i).some(x => x.no != null) ? P[i - 1].no : last; }); last = n; };
  const X = {
    done: !files.length,
    // what a visitor's page needs from it: a route of ours nobody has claimed yet, and the page of a tutor's course (its price and marks of trust)
    needs: r => /^tutor-course\//.test(r) || !(document.querySelector(`.view[data-view="${CSS.escape(r)}"]:not(#dyn)`) || STEM.pages.some(p => { try { return p.match(r); } catch (e) { return false; } })),
    // work of a first file that builds on something from this part: now when everything is here, otherwise as soon as it is
    after: f => { if (X.done) f(); else then.push(f); },
    load: () => X.done ? Promise.resolve() : going || (going = Promise.all(files.map(f => STEM.loadScript(f))).then(() => {
      STEM.pageMark(0); STEM.pages.sort((a, b) => a.no - b.no); then.splice(0).forEach(f => f()); X.done = true;
      if (STEM.state.user) { STEM.renderNav(); if (STEM.offline) STEM.offline.flush(); }
    }, e => { going = null; throw e; })),
    // before a page is drawn (app.js). false: the page could not be fetched
    async before(r, u) {
      if (X.done) return true;
      if (!wrapped) { wrapped = true; const s = STEM.store; ['signIn', 'signUp'].forEach(k => { const f = s[k]; if (f) s[k] = async (...a) => { const v = await f.apply(s, a); await X.load().catch(() => {}); return v; }; }); }
      if (r === 'login') X.load().catch(() => {});
      if (!u && !X.needs(r)) return true;
      const t = setTimeout(() => { document.querySelectorAll('.view').forEach(v => v.classList.remove('on')); const d = document.getElementById('dyn'); d.classList.add('on'); d.innerHTML = `<div class="band pgload"><div class="wrap">${STEM.ui.loading}</div></div>`; }, 250);
      try { await X.load(); return true; } catch (e) { return false; } finally { clearTimeout(t); }
    }
  };
  return X;
})();
