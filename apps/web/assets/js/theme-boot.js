/* Runs in <head>, before the page is drawn: puts the saved day/night choice and look in place at once,
   so the page never flashes the wrong colours while the rest of the scripts load. */
(function () {
  try {
    var t = localStorage.getItem('dscTheme');
    if (t === 'dark' || t === 'light') document.documentElement.setAttribute('data-theme', t);
    var l = JSON.parse(localStorage.getItem('askolarLookNow') || 'null'), r = document.documentElement, k;   // written by look.js
    if (l) { if (/^[a-z]+$/.test(l.skin)) r.setAttribute('data-skin', l.skin); for (k in l.css) r.style.setProperty(k, l.css[k]); for (k in l.at) if (l.at[k]) r.setAttribute(k, l.at[k]); }
  } catch (e) {}
})();
