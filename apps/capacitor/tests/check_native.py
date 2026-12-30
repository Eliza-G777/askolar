"""Headless check of the Capacitor shim (apps/capacitor/native/native.js) on the bundled www/ folder.
No phone, no real server: the app's own address is served locally and the Supademy server and Supabase are faked.
Run: npm run bundle ; python tests/check_native.py   (needs Playwright; PLAYWRIGHT_BROWSERS_PATH if the browsers are elsewhere)"""
import json, sys, threading, http.server, functools, pathlib
from playwright.sync_api import sync_playwright

WWW = pathlib.Path(__file__).resolve().parent.parent / 'www'
FAKE_KEY = 'eyJ' + 'a' * 40 + '.' + 'b' * 40 + '.' + 'c' * 30
CONFIG = {'supabaseUrl': 'https://fake-project.supabase.co', 'supabaseAnonKey': FAKE_KEY, 'loginDomain': 'askolar.test', 'errorReporting': 'off'}
passed = failed = 0

def ok(cond, msg):
    global passed, failed
    print(('ok   ' if cond else 'FAIL ') + msg)
    passed += bool(cond); failed += (not cond)

class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass

def serve():
    h = functools.partial(Quiet, directory=str(WWW))
    srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), h)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv

NATIVE = """window.__calls = {listeners: {}, exit: 0, haptic: [], notify: [], opened: [], shared: [], splash: 0, barStyle: [], barColor: []};
window.Capacitor = { isNativePlatform: () => true, getPlatform: () => 'ios', Plugins: {
  App: { addListener: (n, f) => { window.__calls.listeners[n] = f; }, exitApp: () => { window.__calls.exit++; } },
  StatusBar: { setBackgroundColor: o => { window.__calls.bar = o.color; window.__calls.barColor.push(o.color); }, setStyle: o => { window.__calls.barStyle.push(o.style); } },
  Haptics: { impact: o => { window.__calls.haptic.push(o.style); }, notification: o => { window.__calls.notify.push(o.type); } },
  Browser: { open: o => { window.__calls.opened.push(o.url); } },
  Share: { share: o => { window.__calls.shared.push(o); return Promise.resolve({}); } },
  SplashScreen: { hide: () => { window.__calls.splash++; } },
  Keyboard: { addListener: (n, f) => { window.__calls.listeners[n] = f; } } } };"""

def open_page(b, base, native=True, config='ok', cached=False):
    """config: 'ok' answers /api/config on the Supademy server; 'down' makes it fail."""
    ctx = b.new_context(viewport={'width': 390, 'height': 800})
    seen = []
    if native: ctx.add_init_script(NATIVE)
    if cached: ctx.add_init_script("localStorage.setItem('dscCfg', %s)" % json.dumps(json.dumps(CONFIG)))
    def server(route):
        seen.append(route.request.url)
        if config == 'ok': route.fulfill(status=200, content_type='application/json', body=json.dumps(CONFIG), headers={'access-control-allow-origin': '*'})
        else: route.abort()
    ctx.route('https://supademy.netlify.app/**', server)
    # the fake project: tables answer with empty lists, everything else (sign-in checks) with an empty object
    ctx.route('https://fake-project.supabase.co/**', lambda r: r.fulfill(status=200, content_type='application/json',
        body='[]' if '/rest/v1/' in r.request.url else '{}', headers={'access-control-allow-origin': '*'}))
    # anything else on the internet (fonts, the CDN copy of supabase-js) is refused, as on a phone with no signal
    ctx.route(lambda u: not u.startswith(base) and 'supademy.netlify.app' not in u and 'fake-project' not in u, lambda r: r.abort())
    page = ctx.new_page(); errors = []
    page.on('pageerror', lambda e: errors.append(str(e)))
    page.goto(base + '/index.html'); page.wait_for_function('window.STEM && STEM.store', timeout=15000)
    page.wait_for_timeout(1200)
    return ctx, page, seen, errors

def main():
    if not (WWW / 'index.html').exists(): sys.exit('run "npm run bundle" first')
    srv = serve(); base = 'http://127.0.0.1:%d' % srv.server_address[1]
    with sync_playwright() as p:
        b = p.chromium.launch()

        ctx, pg, seen, errs = open_page(b, base, config='ok')
        ok(pg.evaluate('STEM.store.mode') == 'live', 'in the app, with the server answering, the site goes live (not demo)')
        ok(any(u.startswith('https://supademy.netlify.app/api/config') for u in seen), 'the relative /api/config call was sent to the Supademy server')
        ok(not any('127.0.0.1' in u and '/api/' in u for u in seen), 'no /api call stayed on the app\'s own address')
        ok(pg.evaluate('typeof window.supabase === "object" && typeof window.supabase.createClient === "function"'), 'the bundled sign-in library is there with no internet')
        ok(pg.evaluate('document.documentElement.classList.contains("native-app")'), 'the page is marked native-app')
        ok(pg.evaluate('navigator.serviceWorker === undefined'), 'the service worker is switched off inside the app')
        ok(pg.evaluate('JSON.stringify(STEM.CONFIG.demoHosts)') == '[]', 'demo hosts are empty inside the app')
        ok(pg.evaluate('JSON.parse(localStorage.getItem("dscCfg")).supabaseUrl') == CONFIG['supabaseUrl'], 'the server settings were saved for the next offline start')
        ok(pg.evaluate('window.__calls.barColor.length') > 0 and pg.evaluate('/^#[0-9a-f]{6}$/.test(window.__calls.bar)'), 'the status bar colour was taken from the top bar')
        ok(pg.evaluate('window.__calls.barStyle[0]') in ('LIGHT', 'DARK'), 'the status bar icons were set to match it')
        pg.evaluate("window.__calls.listeners.backButton({canGoBack:false})")
        ok(pg.evaluate('window.__calls.exit') == 1, 'Back on the first page leaves the app')
        pg.evaluate("location.hash = '#/learn'"); pg.wait_for_timeout(300); pg.evaluate("location.hash = '#/books'"); pg.wait_for_timeout(300)
        pg.evaluate("window.__calls.listeners.backButton({canGoBack:true})"); pg.wait_for_timeout(300)
        ok(pg.evaluate('window.__calls.exit') == 1 and pg.evaluate('location.hash') == '#/learn', 'Back on a later page goes back one page and stays in the app')
        # --- native feel ---
        ok(pg.evaluate('document.documentElement.classList.contains("is-app") && document.documentElement.classList.contains("platform-ios")'), 'the page uses the site\'s own app mode and knows the platform')
        ok(pg.evaluate('window.__calls.splash') == 1, 'the splash screen is hidden once, when the site is ready')
        pg.evaluate("document.body.insertAdjacentHTML('beforeend', '<button id=\"zz\" class=\"btn\">Tap</button>')"); pg.click('#zz')
        ok(pg.evaluate('window.__calls.haptic.includes("LIGHT")'), 'a tap on a button gives a light haptic')
        pg.evaluate("STEM.ui.toast('Saved')"); pg.wait_for_timeout(200)
        ok(pg.evaluate('window.__calls.notify[0]') == 'SUCCESS', 'a notice gives a success buzz')
        pg.evaluate("STEM.ui.toast('Nope', 'bad')"); pg.wait_for_timeout(4000); pg.evaluate("STEM.ui.toast('Nope', 'bad')"); pg.wait_for_timeout(200)
        ok(pg.evaluate('window.__calls.notify.includes("ERROR")'), 'an error notice gives an error buzz')
        pg.evaluate("document.body.insertAdjacentHTML('beforeend', '<a id=\"ext\" href=\"https://example.org/page\">Out</a><a id=\"inn\" href=\"#about\">In</a>')")
        pg.click('#ext'); pg.wait_for_timeout(200)
        ok(pg.evaluate('window.__calls.opened[0]') == 'https://example.org/page' and pg.url.startswith(base), 'a link to another website opens in the browser sheet and the app stays')
        pg.click('#inn'); pg.wait_for_timeout(200)
        ok(len(pg.evaluate('window.__calls.opened')) == 1, 'a link inside Supademy does not open the browser sheet')
        pg.evaluate("navigator.share({title: 'T', text: 'x', url: 'https://supademy.netlify.app/#a'})"); pg.wait_for_timeout(100)
        ok(pg.evaluate('window.__calls.shared[0].url') == 'https://supademy.netlify.app/#a', 'Share opens the phone\'s share sheet')
        ok(pg.evaluate('navigator.canShare({files: [1]}) === false && navigator.canShare({url: "x"}) === true'), 'files are not offered to the share sheet, links and text are')
        pg.evaluate("location.hash = '#/guide'"); pg.wait_for_timeout(150)
        ok(pg.evaluate('document.querySelector("main").classList.contains("route-in")'), 'a page change slides in')
        pg.evaluate("window.__calls.listeners.keyboardWillShow()")
        ok(pg.evaluate('document.documentElement.classList.contains("kb-open")'), 'with the keyboard up the page is marked kb-open')
        ok(pg.evaluate('(() => { const t = document.querySelector(".tabbar"); return !t || getComputedStyle(t).display === "none"; })()'), 'the bottom bar is hidden while the keyboard is up')
        pg.evaluate("window.__calls.listeners.keyboardWillHide()")
        ok(pg.evaluate('!document.documentElement.classList.contains("kb-open")'), 'and it comes back when the keyboard goes')
        pg.evaluate("document.documentElement.setAttribute('data-theme', 'dark')"); pg.wait_for_timeout(400)
        ok(pg.evaluate('window.__calls.barStyle[window.__calls.barStyle.length - 1]') == 'DARK', 'in the dark theme the status bar icons turn light')
        pg.evaluate("document.documentElement.setAttribute('data-theme', 'light')"); pg.wait_for_timeout(400)
        ok(pg.evaluate('window.__calls.barStyle[window.__calls.barStyle.length - 1]') == 'LIGHT', 'in the light theme they turn dark again')
        ok(pg.evaluate('getComputedStyle(document.body).overscrollBehaviorY') == 'none', 'no rubber-band bounce on the page')
        ok(pg.evaluate('getComputedStyle(document.querySelector("#zz")).userSelect') == 'none', 'buttons and bars cannot be selected')
        pg.evaluate("document.body.insertAdjacentHTML('beforeend', '<input id=\"inp\"><p id=\"par\">Words</p>')")
        ok(pg.evaluate('getComputedStyle(document.querySelector("#inp")).userSelect') in ('text', 'auto') and pg.evaluate('parseFloat(getComputedStyle(document.querySelector("#inp")).fontSize)') >= 16, 'fields stay selectable and are never smaller than 16px, so the iPhone does not zoom in')
        ok(pg.evaluate('getComputedStyle(document.querySelector("#par")).userSelect') in ('text', 'auto'), 'reading text can still be selected and copied')
        pg.evaluate("document.body.insertAdjacentHTML('beforeend', '<button class=\"installbtn\" id=\"ib\">Install</button>')")
        ok(pg.evaluate('getComputedStyle(document.querySelector("#ib")).display') == 'none', 'the website\'s "install the app" buttons are hidden inside the app')
        pg.evaluate("STEM.ui.modal('<p>Hello</p>')")
        pg.evaluate("window.__calls.listeners.backButton({canGoBack:true})"); pg.wait_for_timeout(200)
        ok(pg.evaluate('document.querySelectorAll(".modal").length') == 0 and pg.evaluate('window.__calls.exit') == 1, 'Back closes an open dialog first, and does not leave the app')
        ok(not errs, 'no script errors on start' + ('' if not errs else ': ' + errs[0][:120]))
        ctx.close()

        ctx, pg, seen, errs = open_page(b, base, config='down')
        ok(pg.evaluate('STEM.store.mode') == 'unavailable', 'first launch with no internet and no saved settings: "cannot reach the server", never demo')
        ok(pg.evaluate('STEM.store.mode') != 'demo', 'the app never falls into demo mode')
        ctx.close()

        ctx, pg, seen, errs = open_page(b, base, config='down', cached=True)
        ok(pg.evaluate('STEM.store.mode') == 'live', 'later launch with no internet uses the saved settings and stays live')
        ok(pg.evaluate('STEM.configSource') == 'cached', 'the settings came from the saved copy')
        ctx.close()

        ctx, pg, seen, errs = open_page(b, base, native=False, config='down')
        ok(pg.evaluate('STEM.store.mode') == 'demo', 'the same files opened in a plain browser still behave as before (demo on localhost)')
        ok(pg.evaluate('!document.documentElement.classList.contains("native-app")'), 'the shim does nothing outside the app')
        ctx.close(); b.close()
    srv.shutdown()
    print('\n%d passed, %d failed' % (passed, failed)); sys.exit(1 if failed else 0)

main()
