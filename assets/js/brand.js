/* Site & Branding: the admin can change the platform name (English and Amharic), tagline, brand colour,
   header logo and certificate issuer in Admin → Site & Branding. Saved in the database, and kept in this
   browser so the right name shows at once, even offline. "Askolar" is the default.
   (The club's own name, "Brana STEM Club", is not the platform name and is never swapped.) */
(() => {
const DEF = STEM.DEFAULT_BRAND = {
  name: 'Askolar', name_am: 'አስኮላር',
  tagline: 'One Space. Many Ways to Learn.', tagline_am: 'አንድ ቦታ። ብዙ የመማሪያ መንገዶች።',
  color: '#1d4ed8', logo: '', issuer: '', skin: 'askolar'   // skin: the look of the site (assets/js/skins.js)
};
const KEY = 'branaBrand';
let B = { ...DEF };
// Earlier default names ("Brana STEM", then "BranaSpace", which the Phase 1 migration also saved in the database)
// were defaults, not choices: they become Askolar. A colour, logo or issuer the admin chose is kept.
const OLD_NAMES = ['Brana STEM', 'BranaSpace'], OLD_TAGLINES = ['One Space. Many Ways to Learn.'];
const norm = v => {
  if (!v || typeof v !== 'object') return { ...DEF };
  const o = { ...DEF, ...v };
  if (!v.name || OLD_NAMES.includes(v.name)) { o.name = DEF.name; o.name_am = DEF.name_am; }
  if (!v.color || ['#1b3a8c', '#1f3f99'].includes(String(v.color).toLowerCase())) o.color = DEF.color;
  if (!STEM.SKINS || !STEM.SKINS[o.skin]) o.skin = DEF.skin;
  if (!v.tagline || OLD_TAGLINES.includes(v.tagline)) { o.tagline = DEF.tagline; o.tagline_am = DEF.tagline_am; }
  return o;
};
try { B = norm(JSON.parse(localStorage.getItem(KEY) || 'null')); } catch (e) {}

const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : DEF.color;
const mix = (c, w, t) => { const n = parseInt(c.slice(1), 16), a = [n >> 16, n >> 8 & 255, n & 255], b = w ? [255, 255, 255] : [0, 0, 0]; return '#' + a.map((v, i) => Math.round(v + (b[i] - v) * t).toString(16).padStart(2, '0')).join(''); };
const custom = () => B.name !== DEF.name || B.name_am !== DEF.name_am;

// Text written with the default name ("Askolar") is shown with the chosen name.
const LEGACY = /BranaSpace|ብራና ስፔስ/;   // text saved under the old name (a school's About text, old notices)
const swap = s => {
  if (!s) return s;
  if (LEGACY.test(s)) s = s.replace(/BranaSpace/g, DEF.name).replace(/ብራና ስፔስ/g, DEF.name_am);
  if (!custom()) return s;
  return s.replace(/Askolar/g, B.name).replace(/ASKOLAR/g, B.name.toUpperCase()).replace(/አስኮላር/g, B.name_am || B.name);
};
// For the translator: turn the chosen name back into the default before looking up a sentence, then forward again.
STEM.brandKey = s => custom() && s ? s.split(B.name).join(DEF.name) : s;
STEM.brandOut = s => swap(s);

const fixNode = n => { const v = n.nodeValue; if (v && /Askolar|ASKOLAR|አስኮላር|BranaSpace|ብራና ስፔስ/.test(v)) { const w = swap(v); if (w !== v) n.nodeValue = w; } };
const fixTree = root => {
  if (!root) return;
  if (root.nodeType === 3) return fixNode(root);
  if (root.nodeType !== 1) return;
  const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT); let n;
  while ((n = w.nextNode())) fixNode(n);
  root.querySelectorAll && root.querySelectorAll('[aria-label],[title],[placeholder]').forEach(el => ['aria-label', 'title', 'placeholder'].forEach(a => { const v = el.getAttribute(a); if (v && /Askolar/.test(v)) el.setAttribute(a, swap(v)); }));
};
let obs = null;
const watch = () => {
  if (obs) { obs.disconnect(); obs = null; }
  obs = new MutationObserver(ms => ms.forEach(m => { if (m.type === 'characterData') fixNode(m.target); else m.addedNodes.forEach(fixTree); }));
  obs.observe(document.body, { childList: true, subtree: true, characterData: true });
};

STEM.brand = {
  get: () => ({ ...B }),
  apply(next) {
    if (next) { B = norm(next); try { localStorage.setItem(KEY, JSON.stringify(B)); } catch (e) {} }
    const root = document.documentElement, c = hex(B.color);
    STEM.CONFIG.clubName = B.name || DEF.name;
    if (c.toLowerCase() !== DEF.color) {
      root.style.setProperty('--brand', `light-dark(${c}, ${mix(c, true, .18)})`);
      root.style.setProperty('--brand-ink', `light-dark(${c}, ${mix(c, true, .55)})`);
      if (!CSS.supports('color', 'light-dark(#000,#fff)')) { root.style.setProperty('--brand', c); root.style.setProperty('--brand-ink', c); }
    } else { root.style.removeProperty('--brand'); root.style.removeProperty('--brand-ink'); }
    root.dataset.skin = B.skin || DEF.skin;
    const meta = document.querySelector('meta[name=theme-color]'); if (meta) meta.setAttribute('content', c.toLowerCase() !== DEF.color ? c : ((STEM.SKINS && STEM.SKINS[B.skin]) || {}).theme || c);
    // header and footer logo
    document.querySelectorAll('a.brand').forEach(a => {
      const old = a.querySelector('svg, img.blogo');
      if (B.logo && /^data:image\//.test(B.logo)) {
        if (!old || old.tagName !== 'IMG') { const img = document.createElement('img'); img.className = 'blogo'; img.alt = ''; img.src = B.logo; old ? old.replaceWith(img) : a.prepend(img); } else old.src = B.logo;
      } else if (old && old.tagName === 'IMG') { old.outerHTML = '<svg viewBox="0 0 40 40" aria-hidden="true"><use href="#logoMark"/></svg>'; }
      a.setAttribute('aria-label', (B.name || DEF.name) + ' home');
    });
    document.querySelectorAll('.btagline').forEach(t => { t.textContent = (STEM.i18n && STEM.i18n.lang === 'am' ? B.tagline_am : '') || B.tagline; });
    if (custom() && STEM.i18n) STEM.i18n.dict[B.name] = B.name_am || B.name;
    if (document.body) { fixTree(document.body); watch(); }
    document.title = swap(document.title);
  },
  // Certificate issuer line (default: the platform's name; the learner's school is printed on the certificate itself when they have one)
  issuer: () => B.issuer || (B.name || DEF.name),
  async load() {
    try { const b = await Promise.race([STEM.store.getBrand(), new Promise((_, r) => setTimeout(() => r(new Error('timeout')), 8000))]); if (b) STEM.brand.apply(b); } catch (e) { /* keep the saved copy */ }
  }
};
if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => STEM.brand.apply()); else STEM.brand.apply();
})();
