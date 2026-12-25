/* English ↔ Amharic for the whole site, and day / night mode.
   How translation works: the site is written in English; when Amharic is chosen, every piece of text
   that appears in the AM list below is swapped on screen (and swapped back for English).
   To improve or add a translation, edit the lists in assets/js/lang/: "English text exactly as on screen": "Amharic".
   Text typed by people (notices, lab titles, student names) stays as written. */
(() => {
const AM = {};   // filled by assets/js/lang/am*.js: the Amharic lists

const SKIP = 'script,style,textarea,pre,code,.ed,.console,.tmsgs,.certificate,[data-noi18n],.notice h3,.notice p,input';
const ATTRS = ['placeholder', 'aria-label', 'title'];
// Languages: English (the site is written in it), Amharic (assets/js/lang/am*.js) and Afaan Oromoo (assets/js/lang/om*.js)
const LANGS = [['en', 'English', 'EN'], ['am', 'አማርኛ', 'አማ'], ['om', 'Afaan Oromoo', 'OM']];
const DICTS = { am: AM, om: {} };
const okLang = l => LANGS.some(x => x[0] === l) ? l : 'en';
let lang = 'en';
try { lang = okLang(localStorage.getItem('dscLang') || 'en'); } catch (e) {}

const NUMERIC = /^[\s\d.,:;%+\-−–×÷=°()]*\d[\s\d.,:;%+\-−–×÷=°()]*(?:[a-zA-ZΩµμ]{1,3}(?:\/[a-zA-Z]{1,3})?[²³]?)?$/; // plain numbers like 20.0 Ω or 9.8 m/s² need no translation
const tr0 = k => {
  const D = DICTS[lang] || {};
  if (Object.prototype.hasOwnProperty.call(D, k)) return D[k];
  if (lang === 'am') for (const [re, out] of (STEM.AM_PATTERNS || [])) { const m = re.exec(k); if (m) return out.replace(/\$(\d)/g, (_, i) => AM[m[i]] || m[i]); }
  if (lang === 'om') for (const [re, out] of (STEM.OM_PATTERNS || [])) { const m = re.exec(k); if (m) return out.replace(/\$(\d)/g, (_, i) => D[m[i]] || m[i]); }
  return null;
};
// The admin may rename the site (Admin → Site & Branding): look sentences up with the default name, show them with the new one.
const tr = s => {
  const k = s.trim(); if (!k || NUMERIC.test(k)) return null;
  const r = tr0(STEM.brandKey ? STEM.brandKey(k) : k);
  return r == null ? null : STEM.brandOut ? STEM.brandOut(r) : r;
};
const skip = el => el && el.closest && el.closest(SKIP);
const doText = n => {
  if (skip(n.parentElement)) return;
  const orig = n.__en != null ? n.__en : n.nodeValue;
  const t = tr(orig);
  if (t == null) return;
  n.__en = orig;
  const v = orig.replace(orig.trim(), t);
  if (n.nodeValue !== v) n.nodeValue = v;
};
const doAttrs = el => { if (skip(el.parentElement) && el.tagName !== 'INPUT' && el.tagName !== 'TEXTAREA') return; ATTRS.forEach(a => { if (!el.hasAttribute(a)) return; const key = '__en_' + a; const orig = el[key] != null ? el[key] : el.getAttribute(a); const t = tr(orig); if (t != null) { el[key] = orig; el.setAttribute(a, t); } }); };
const walk = root => {
  if (root.nodeType === 3) return doText(root);
  if (root.nodeType !== 1 || skip(root)) { if (root.nodeType === 1 && (root.tagName === 'INPUT' || root.tagName === 'TEXTAREA')) doAttrs(root); return; }
  doAttrs(root);
  const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT);
  let n; while ((n = w.nextNode())) { if (n.nodeType === 3) doText(n); else doAttrs(n); }
};
const restore = () => {
  const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT); let n;
  while ((n = w.nextNode())) {
    if (n.nodeType === 3 && n.__en != null) { n.nodeValue = n.__en; n.__en = null; }
    else if (n.nodeType === 1) ATTRS.forEach(a => { if (n['__en_' + a] != null) { n.setAttribute(a, n['__en_' + a]); n['__en_' + a] = null; } });
  }
};
const obs = new MutationObserver(ms => { if (lang === 'en') return; ms.forEach(m => m.addedNodes.forEach(walk)); });

const label = () => (LANGS.find(x => x[0] === lang) || LANGS[0]);
const GLOBE = '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM3.6 9h16.8M3.6 15h16.8M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/></svg>';
const paintButtons = () => {
  document.querySelectorAll('.langbtn').forEach(b => { b.innerHTML = GLOBE + `<span>${label()[2]}</span>`; b.setAttribute('aria-label', 'Language: ' + label()[1]); b.setAttribute('aria-haspopup', 'true'); });
  document.querySelectorAll('[data-setlang]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.setlang === lang)));
};
// In the built site the two dictionaries are separate files, fetched only for a language in use (tools/build-web.mjs sets
// window.STEM_PACKS). From the source they are already on the page, and there is nothing to fetch.
const PACKS = window.STEM_PACKS || {}, fetching = {}, loaded = {};
const load = l => !PACKS[l] || loaded[l] ? null : fetching[l] || (fetching[l] = new Promise(done => {
  const s = document.createElement('script'); s.src = PACKS[l];
  s.onload = () => { loaded[l] = true; done(true); };
  s.onerror = () => { delete fetching[l]; s.remove(); done(false); };
  document.head.appendChild(s);
}));
const show = () => {
  if (lang !== 'en') { obs.disconnect(); walk(document.body); obs.observe(document.body, { childList: true, subtree: true }); }
  paintButtons();
  if (STEM.brand) STEM.brand.apply();
  if (STEM.fitNav) requestAnimationFrame(STEM.fitNav);
  if (STEM.renderTabbar) STEM.renderTabbar();
};
STEM.i18n = {
  get lang() { return lang; },
  LANGS,
  t: s => lang !== 'en' ? (tr(s) ?? s) : s,
  set(l) {
    l = okLang(l);
    if (lang !== 'en') { obs.disconnect(); restore(); }
    lang = l;
    try { localStorage.setItem('dscLang', lang); } catch (e) {}
    document.documentElement.lang = lang;
    show();
    const wait = load(lang);
    if (wait) wait.then(ok => { if (ok && lang === l) show(); });
    if (STEM.syncLanguage) STEM.syncLanguage();
  },
  load: l => load(l) || Promise.resolve(true),
  // the first page waits for the words of the language it will be shown in (at most 4 s); null when there is nothing to wait for
  ready: () => { const p = load(lang); return p && Promise.race([p, new Promise(r => setTimeout(r, 4000))]); },
  dict: AM,
  dicts: DICTS
};
// The language menu: one list for the header button, the phone menu and settings
const langMenu = btn => {
  const old = document.querySelector('.langmenu'); if (old) { old.remove(); if (old.__for === btn) return; }
  const m = document.createElement('div'); m.className = 'langmenu'; m.setAttribute('role', 'menu'); m.setAttribute('data-noi18n', ''); m.__for = btn;
  m.innerHTML = LANGS.map(([k, n]) => `<button type="button" role="menuitemradio" aria-checked="${k === lang}" data-setlang="${k}" lang="${k}">${n}${k === lang ? ' <span aria-hidden="true">✓</span>' : ''}</button>`).join('');
  document.body.appendChild(m);
  const r = btn.getBoundingClientRect();
  m.style.top = (r.bottom + 6 + window.scrollY) + 'px'; m.style.left = Math.max(8, Math.min(r.right - m.offsetWidth, innerWidth - m.offsetWidth - 8)) + 'px';
  const f = m.querySelector('[aria-checked=true]') || m.firstChild; f.focus();
};
document.addEventListener('keydown', e => { if (e.key === 'Escape') { const m = document.querySelector('.langmenu'); if (m) m.remove(); } });

/* ---------- Day / night mode ---------- */
const SUN = '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/></svg>';
const MOON = '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M20.5 14.5A8.5 8.5 0 1 1 9.5 3.5a7 7 0 0 0 11 11z"/></svg>';
let theme = 'auto';
try { theme = localStorage.getItem('dscTheme') || 'auto'; } catch (e) {}
const applyTheme = () => { STEM.themeDirty = true;
  const root = document.documentElement;
  if (theme === 'auto') root.removeAttribute('data-theme'); else root.setAttribute('data-theme', theme);
  const dark = theme === 'dark' || (theme === 'auto' && matchMedia('(prefers-color-scheme: dark)').matches);
  document.querySelectorAll('.themebtn').forEach(b => { b.innerHTML = dark ? SUN : MOON; b.title = dark ? 'Switch to day mode' : 'Switch to night mode'; b.setAttribute('aria-label', b.title); b.setAttribute('aria-pressed', String(dark)); });
  document.querySelectorAll('[data-settheme]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.settheme === theme)));
};
STEM.theme = {
  // A gentle cross-fade between day and night. Browsers with View Transitions fade the whole page as one picture
  // (smooth even on slow phones); others fade colours for a moment. Nothing moves when "reduce motion" is on.
  toggle() {
    const dark = theme === 'dark' || (theme === 'auto' && matchMedia('(prefers-color-scheme: dark)').matches); theme = dark ? 'light' : 'dark';
    try { localStorage.setItem('dscTheme', theme); } catch (e) {}
    const root = document.documentElement, still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (still) return applyTheme();
    if (document.startViewTransition) { root.classList.add('vt-theme'); const vt = document.startViewTransition(() => applyTheme()); vt.finished.finally(() => root.classList.remove('vt-theme')); return; }
    root.classList.add('theme-anim'); applyTheme(); clearTimeout(STEM._themeT); STEM._themeT = setTimeout(() => root.classList.remove('theme-anim'), 450);
  },
  apply: applyTheme,
  // Light, dark, or follow the device ("auto")
  set(t) { theme = ['light', 'dark', 'auto'].includes(t) ? t : 'auto'; try { localStorage.setItem('dscTheme', theme); } catch (e) {} applyTheme(); },
  get mode() { return theme; }
};
applyTheme();
matchMedia('(prefers-color-scheme: dark)').addEventListener('change', applyTheme);

/* The two buttons work on their own, even before the rest of the site has loaded. */
document.addEventListener('click', e => {
  const t = e.target.closest && e.target.closest('.themebtn, .langbtn, [data-setlang], [data-settheme]');
  if (!t) { const m = document.querySelector('.langmenu'); if (m && !e.target.closest('.langmenu')) m.remove(); return; }
  e.preventDefault();
  if (t.classList.contains('themebtn')) STEM.theme.toggle();
  else if (t.dataset.settheme) STEM.theme.set(t.dataset.settheme);
  else if (t.dataset.setlang) { const m = document.querySelector('.langmenu'); if (m) m.remove(); STEM.i18n.set(t.dataset.setlang); if (t.closest('.dash')) STEM.route({ keepScroll: true }); }
  else langMenu(t);
});
load(lang);   // start fetching the saved language's words while the rest of the page arrives
const start = () => { applyTheme(); if (lang !== 'en') STEM.i18n.set(lang); else paintButtons(); };
if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
})();
