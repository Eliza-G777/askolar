/* Low-data mode, for phones that pay for each megabyte.
   Chosen on the settings page (Automatic / On / Off). Automatic follows the phone's data saver and very slow connections.
   While it is on: pictures and players from other addresses wait for a tap, and screens that refresh by themselves do it
   three times less often. Pictures kept inside the page's own data, or served by this site, cost nothing extra and show. */
(() => {
const KEY = 'askolar_lowdata', counts = {};
const phoneSaves = () => { const c = navigator.connection || {}; return !!c.saveData || /(^|-)2g$/.test(c.effectiveType || ''); };
const L = STEM.lowData = {
  setting() { try { const v = localStorage.getItem(KEY); return v === 'on' || v === 'off' ? v : 'auto'; } catch (e) { return 'auto'; } },
  on() { const s = L.setting(); return s === 'on' || (s === 'auto' && phoneSaves()); },
  set(v) { try { if (v === 'on' || v === 'off') localStorage.setItem(KEY, v); else localStorage.removeItem(KEY); } catch (e) {} L.mark(); },
  skip: src => L.on() && /^(https?:)?\/\//i.test(src || ''),
  // the markup of a picture or player, or a button that puts it there when tapped
  hold: (html, src, label) => L.skip(src) ? `<button type="button" class="ld-hold" data-ld="${encodeURIComponent(html)}">${label}</button>` : html,
  every: ms => L.on() ? ms * 3 : ms,
  due(key) { counts[key] = (counts[key] || 0) + 1; return !L.on() || counts[key] % 3 === 0; },   // for a timer that keeps its own pace
  mark() {
    document.documentElement.classList.toggle('lowdata', L.on());
    document.querySelectorAll('[data-setdata]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.setdata === L.setting())));
  },
};
L.mark();
document.addEventListener('click', e => {
  const set = e.target.closest('[data-setdata]');
  if (set) { L.set(set.dataset.setdata); return; }
  const held = e.target.closest('.ld-hold');
  if (!held) return;
  e.preventDefault(); e.stopPropagation();
  const box = document.createElement('template'); box.innerHTML = decodeURIComponent(held.dataset.ld);
  held.replaceWith(box.content);
}, true);
})();
