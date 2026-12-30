/* Supademy inside the Capacitor app. Loaded only in the packaged app (the bundler adds it to www/index.html, never to the website).
   The website's own code is not changed. Everything here is switched off outside the app, and each phone feature is used only if its plugin is there.
   1. The packaged site is served from the phone, so its relative "/api/..." calls are sent to the real server.
   2. Demo mode is for development only, so it is switched off here: with no internet on a first launch the site says
      it cannot reach the server, as it does on the real website, and never pretends to be a demo.
   3. The bundle is the offline copy, so the service worker is not used.
   4. It feels like an app: a light buzz on taps and on notices, a short slide-in on each page, links to other websites open in the
      system browser sheet, Share opens the phone's share sheet, the status bar follows the theme, the keyboard does not hide
      the field or leave the bottom bar floating, the splash screen goes when the site is ready, and Back goes back one page then leaves. */
(function () {
  var C = window.Capacitor;
  if (!C || !C.isNativePlatform || !C.isNativePlatform()) return;
  var ORIGIN = 'https://supademy.netlify.app';
  var P = C.Plugins || {};
  var root = document.documentElement;
  var platform = (C.getPlatform && C.getPlatform()) || 'android';
  root.classList.add('native-app', 'is-app', 'platform-' + platform);

  // 1. relative API calls go to the server
  var realFetch = window.fetch.bind(window);
  window.fetch = function (input, init) {
    try {
      var raw = typeof input === 'string' ? input : input && input.url;
      var u = new URL(raw, location.href);
      if (u.origin === location.origin && u.pathname.indexOf('/api/') === 0) {
        var target = ORIGIN + u.pathname + u.search;
        input = typeof input === 'string' || !(input instanceof Request) ? target : new Request(target, input);
      }
    } catch (e) { /* leave the call as it was */ }
    return realFetch(input, init);
  };

  // 2. never demo mode
  if (window.STEM && STEM.CONFIG) STEM.CONFIG.demoHosts = [];

  // 3. no service worker
  try { Object.defineProperty(navigator, 'serviceWorker', { value: undefined, configurable: true }); } catch (e) { /* not fatal */ }

  var call = function (plugin, method, arg) { try { var p = P[plugin]; if (p && p[method]) return Promise.resolve(p[method](arg)).catch(function () {}); } catch (e) { /* a missing phone feature never breaks the page */ } return Promise.resolve(); };

  // 4a. haptics: a light tap on controls, a success or error buzz when a notice appears
  var last = 0;
  var TAPPABLE = 'button, .btn, [role="button"], [role="tab"], .tabbar a, .chip, a.card, .doorcard, summary, label.switch, input[type="checkbox"], input[type="radio"], select';
  document.addEventListener('click', function (e) {
    var t = e.target && e.target.closest && e.target.closest(TAPPABLE);
    if (!t || t.disabled || t.getAttribute('aria-disabled') === 'true') return;
    var now = Date.now(); if (now - last < 60) return; last = now;
    call('Haptics', 'impact', { style: 'LIGHT' });
  }, true);
  var toast = document.getElementById('toast');
  if (toast && window.MutationObserver) {
    var wasOn = false;
    new MutationObserver(function () {
      var on = toast.classList.contains('on');
      if (on && !wasOn) call('Haptics', 'notification', { type: /\b(err|bad|warn)\b/.test(toast.className) ? 'ERROR' : 'SUCCESS' });
      wasOn = on;
    }).observe(toast, { attributes: true, attributeFilter: ['class'] });
  }

  // 4b. each page change slides in a little
  var main = document.querySelector('main');
  var routeIn = function () {
    if (!main) return;
    main.classList.remove('route-in'); void main.offsetWidth; main.classList.add('route-in');
  };
  window.addEventListener('hashchange', routeIn);

  // 4c. other websites open in the phone's browser sheet, so the app is never replaced by a web page
  document.addEventListener('click', function (e) {
    var a = e.target && e.target.closest && e.target.closest('a[href]');
    if (!a || e.defaultPrevented) return;
    var u; try { u = new URL(a.getAttribute('href'), location.href); } catch (x) { return; }
    if (!/^https?:$/.test(u.protocol) || u.origin === location.origin || u.origin === ORIGIN) return;
    if (!P.Browser || !P.Browser.open) return;
    e.preventDefault();
    call('Browser', 'open', { url: u.href });
  }, true);

  // 4d. Share opens the phone's share sheet (an Android web view has no navigator.share)
  if (P.Share && P.Share.share) {
    navigator.canShare = function (d) { return !!d && !d.files; };
    navigator.share = function (d) {
      return Promise.resolve(P.Share.share({ title: d && d.title, text: d && d.text, url: d && d.url, dialogTitle: d && d.title })).catch(function (err) {
        if (err && /cancel/i.test(String(err.message || err))) { var e = new Error('Share canceled'); e.name = 'AbortError'; throw e; }
        throw err;
      });
    };
  }

  // 4e. the status bar follows the page: the colour of the top bar, and dark or light icons to match
  var hex = function (rgb) { var m = /(\d+)[ ,]+(\d+)[ ,]+(\d+)/.exec(rgb || ''); if (!m) return null; return '#' + [m[1], m[2], m[3]].map(function (n) { return ('0' + (+n).toString(16)).slice(-2); }).join(''); };
  var lum = function (h) { var n = parseInt(h.slice(1), 16), r = n >> 16, g = (n >> 8) & 255, b = n & 255; return (0.299 * r + 0.587 * g + 0.114 * b) / 255; };
  var paintBar = function () {
    var el = document.querySelector('header.top') || document.body;
    var h = hex(getComputedStyle(el).backgroundColor);
    if (!h) h = hex(getComputedStyle(document.body).backgroundColor) || '#0F5A3D';
    call('StatusBar', 'setBackgroundColor', { color: h });                     // Android; the iPhone has no such call
    call('StatusBar', 'setStyle', { style: lum(h) > 0.55 ? 'LIGHT' : 'DARK' }); // LIGHT = dark icons, for a pale bar
  };
  new MutationObserver(function () { setTimeout(paintBar, 60); }).observe(root, { attributes: true, attributeFilter: ['data-theme'] });

  // 4f. the keyboard: keep the field in view and hide the floating bottom bar while it is open
  if (P.Keyboard && P.Keyboard.addListener) {
    P.Keyboard.addListener('keyboardWillShow', function () { root.classList.add('kb-open'); });
    P.Keyboard.addListener('keyboardDidShow', function () { var a = document.activeElement; if (a && a.scrollIntoView) setTimeout(function () { a.scrollIntoView({ block: 'center', behavior: 'smooth' }); }, 50); });
    P.Keyboard.addListener('keyboardWillHide', function () { root.classList.remove('kb-open'); });
  }

  // 4g. the Back button
  if (P.App && P.App.addListener) {
    P.App.addListener('backButton', function (e) {
      var modal = document.querySelector('.modal .x'); if (modal) { modal.click(); return; }   // close an open dialog first
      if (e && e.canGoBack && history.length > 1) history.back(); else P.App.exitApp();
    });
  }

  // 4h. the splash screen goes when the site has drawn its first page (and never stays longer than 4 seconds)
  var hidden = false, hideSplash = function () { if (hidden) return; hidden = true; paintBar(); routeIn(); call('SplashScreen', 'hide', { fadeOutDuration: 250 }); };
  if (document.readyState === 'complete') setTimeout(hideSplash, 250); else window.addEventListener('load', function () { setTimeout(hideSplash, 250); });
  setTimeout(hideSplash, 4000);
})();
