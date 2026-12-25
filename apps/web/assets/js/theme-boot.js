/* Runs in <head>, before the page is drawn: puts the saved day/night choice in place at once,
   so the page never flashes the wrong colours while the rest of the scripts load. */
(function () {
  try {
    var t = localStorage.getItem('dscTheme');
    if (t === 'dark' || t === 'light') document.documentElement.setAttribute('data-theme', t);
  } catch (e) {}
})();
