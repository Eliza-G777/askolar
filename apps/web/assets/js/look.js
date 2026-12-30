/* The look of the site for the person who is reading: which look (skin), which colour, how big the text, how round the corners.
   Three choices are laid over each other, the later one wins: the site's (brand.js), the school's, the person's own (kept on this device).
   A school's look counts for its members, and for everybody at the school's own address (<school>.supademy.com). It is kept in
   schools.home.look = { on, skin, corners, hide: [products it does not use] }; its colour is the school's main colour.
   The chooser itself is space/look-panel.js (#look). theme-boot.js puts the last result back before the page is drawn. */
(() => {
const KEY = 'askolarLook', NOW = 'askolarLookNow', NONE = { skin: '', color: '', size: '', corners: '', easy: false, clear: false, calm: false };
const root = document.documentElement, okHex = c => /^#[0-9a-f]{6}$/i.test(c || '');
let mine = { ...NONE }; try { mine = { ...NONE, ...JSON.parse(localStorage.getItem(KEY) || '{}') }; } catch (e) {}

/* ---- any colour, made readable: dark enough for white text by day, light enough for dark text by night ---- */
const rgb = c => { const n = parseInt(c.slice(1), 16); return [n >> 16, n >> 8 & 255, n & 255]; };
const lum = a => { const f = v => (v /= 255) <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; return .2126 * f(a[0]) + .7152 * f(a[1]) + .0722 * f(a[2]); };
const ratio = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); };
const mix = (a, to, t) => a.map((v, i) => Math.round(v + (to[i] - v) * t)), out = a => '#' + a.map(v => v.toString(16).padStart(2, '0')).join('');
const until = (a, to, paper, want) => { let t = 0, x = a; while (ratio(x, paper) < want && t < 1) { t += .04; x = mix(a, to, Math.min(1, t)); } return x; };
STEM.tones = c => { const a = rgb(c), W = [255, 255, 255], K = [0, 0, 0], night = [26, 30, 42]; return { day: out(until(a, K, W, 4.9)), dayInk: out(until(a, K, W, 7)), night: out(until(a, W, night, 6)), nightInk: out(until(a, W, night, 8)) }; };

/* ---- the school whose look counts here ---- */
const atAddress = () => STEM.state && STEM.state.siteSchool;
const lookOf = sc => (sc && sc.home && sc.home.look) || null;
const school = () => { const a = atAddress(); if (a) return a; const s = STEM.state && STEM.state.mySchool; return s && !s.managing && lookOf(s) && lookOf(s).on ? s : null; };

const apply = () => {
  const B = STEM.brand ? STEM.brand.get() : {}, sc = school(), L = lookOf(sc) || {}, has = k => k && STEM.SKINS && STEM.SKINS[k] ? k : '';
  const skin = has(mine.skin) || has(L.skin) || has(B.skin) || STEM.DEFAULT_SKIN;
  // a look chosen by the person brings its own colour, unless they chose a colour too
  const color = okHex(mine.color) ? mine.color : mine.skin ? '' : sc && okHex(sc.color) && (atAddress() || L.on) ? sc.color : okHex(B.color) && B.color.toLowerCase() !== STEM.DEFAULT_BRAND.color ? B.color : '';
  const set = (k, v) => v ? root.setAttribute(k, v) : root.removeAttribute(k), ld = window.CSS && CSS.supports('color', 'light-dark(#000,#fff)');
  root.dataset.skin = skin; const css = {};
  if (color) { const t = STEM.tones(color); css['--brand'] = ld ? `light-dark(${t.day},${t.night})` : t.day; css['--brand-ink'] = ld ? `light-dark(${t.dayInk},${t.nightInk})` : t.dayInk; css['--ac'] = css['--brand']; }
  // colours by language, on the site's own look only: a school's or a person's own colours come first
  const l = STEM.i18n ? STEM.i18n.lang : root.lang, T = skin === STEM.DEFAULT_SKIN && (B.tongues || []).includes(l) && !okHex(mine.color) && !(color && sc && color === sc.color) && STEM.TONGUES[l];
  if (T) { css['--weave'] = T[2]; css['--tint'] = css['--ac'] = ld ? `light-dark(${T[3]},${T[4]})` : T[3]; css['--yel'] = T[5]; }
  ['--brand', '--brand-ink', '--ac', '--tint', '--weave', '--yel'].forEach(k => css[k] ? root.style.setProperty(k, css[k]) : root.style.removeProperty(k));
  const at = { 'data-size': mine.size, 'data-corners': mine.corners || L.corners || '', 'data-easy': mine.easy ? '1' : '', 'data-clear': mine.clear ? '1' : '', 'data-calm': mine.calm ? '1' : '', 'data-tongue': T ? l : '' };
  Object.entries(at).forEach(([k, v]) => set(k, v));
  try { localStorage.setItem(NOW, JSON.stringify({ skin, css, at })); } catch (e) {}
  const meta = document.querySelector('meta[name=theme-color]'); if (meta) meta.setAttribute('content', color ? STEM.tones(color).day : (STEM.SKINS[skin] || {}).theme || '#ffffff');
  head();
};

/* ---- at a school's address the school's name and logo stand at the top ---- */
const head = () => {
  const sc = atAddress(); if (!sc) return; const E = STEM.ui.E;
  document.querySelectorAll('header.top a.brand').forEach(a => { if (a.dataset.school === sc.id) return; a.dataset.school = sc.id; a.setAttribute('href', '#s/' + sc.slug); a.setAttribute('aria-label', sc.name + ' home');
    a.innerHTML = `${sc.logo ? `<img class="blogo" src="${E(sc.logo)}" alt="">` : `<span class="blogo blet" aria-hidden="true">${E((sc.name || '?').trim().charAt(0))}</span>`}<b data-noi18n>${E(sc.name)}</b>`; });
};

STEM.look = {
  mine: () => ({ ...mine }), school, atAddress, apply,
  set(next) { mine = { ...mine, ...next }; try { localStorage.setItem(KEY, JSON.stringify(mine)); } catch (e) {} apply(); document.dispatchEvent(new CustomEvent('look')); },
  clear() { mine = { ...NONE }; try { localStorage.removeItem(KEY); } catch (e) {} apply(); document.dispatchEvent(new CustomEvent('look')); },
  // products the school does not use are left out for its people and at its address
  hides: id => { const sc = school(), u = STEM.state && STEM.state.user, h = (lookOf(sc) || {}).hide; return !!(sc && Array.isArray(h) && h.includes(id) && !(u && u.role === 'admin')); },
  // the school this address belongs to (null on the main address)
  async fromAddress(slug) { if (!slug || !STEM.store.getSchool) return null; let sc = null; try { sc = await STEM.store.getSchool(slug); } catch (e) {} if (sc && sc.status === 'active') { STEM.state.siteSchool = sc; apply(); } return sc; }
};
apply();
})();
