/* Runs in <head>, before the page is drawn: puts the saved day/night choice and look in place at once,
   so the page never flashes the wrong colours while the rest of the scripts load. */
(function () {
  try {
    var t = localStorage.getItem('dscTheme');
    if (t === 'dark' || t === 'light') document.documentElement.setAttribute('data-theme', t);
    var l = JSON.parse(localStorage.getItem('askolarLookNow') || 'null'), r = document.documentElement, k;   // written by look.js
    if (l) { if (/^[a-z]+$/.test(l.skin)) r.setAttribute('data-skin', l.skin); for (k in l.css) r.style.setProperty(k, l.css[k]); for (k in l.at) if (l.at[k]) r.setAttribute(k, l.at[k]); }
  } catch (e) {}
  // The home page's words are in the file: a visitor reads them at once instead of a bare top and bottom bar. Someone signed in, another
  // language, or another address waits for the scripts, as the page may be a different one. STEM.route takes over (app.js).
  try {
    var in_ = localStorage.getItem('dscDemoSession'), n = localStorage.getItem('dscLang');
    for (k in localStorage) if (/^sb-.+-auth-token$/.test(k)) in_ = 1;
    if (/^(#(home)?)?$/.test(location.hash) && /^\/(index\.html)?$/.test(location.pathname) && !in_ && (!n || n === 'en')) document.documentElement.setAttribute('data-early', 'home');
    else if (document.documentElement.getAttribute('data-page') && !location.hash && !in_ && (!n || n === 'en')) document.documentElement.setAttribute('data-early', 'page');   // netlify/lib/shell.mjs
  } catch (e) {}
  document.documentElement.setAttribute('data-wait', '');   // until the first page is drawn, so the bottom bar does not jump up and down
})();
