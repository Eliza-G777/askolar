"""Real addresses instead of #: on the live site the address bar shows /labs/ohms-law/, /<school> or /app/<route> (STEM.at in core.js).
Every old #route link must still open, reload and Back must work, and nothing may change inside the phone app or a frame.
It needs the server rules of netlify.toml, so it serves the built site (apps/web/dist) itself."""
import asyncio, functools, http.server, json, os, pathlib, re, sys, threading
from playwright.async_api import async_playwright
WEB = pathlib.Path(__file__).resolve().parents[2]; DIST = pathlib.Path(os.environ.get('DIST_DIR') or WEB / 'dist'); ROOT = WEB.parents[1]
fails = []; missing = []
def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok: fails.append(what)
if not (DIST / 'app.html').is_file(): print('skip  the site is not built: node tools/build-web.mjs'); sys.exit(0)

class Site(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
    def send_head(self):
        at = self.path.split('?')[0]; f = DIST / at.lstrip('/')
        if at != '/' and not f.is_file() and not (f / 'index.html').is_file():
            if at.startswith('/app/') or at == '/app': self.path = '/app.html'
            elif re.fullmatch(r'/[a-z0-9][a-z0-9-]{1,48}[a-z0-9]', at): self.path = '/index.html'
            elif not at.startswith('/api/'): missing.append(at)
        return super().send_head()
class Server(http.server.ThreadingHTTPServer):
    daemon_threads = True; request_queue_size = 128
    def handle_error(self, *a): pass
srv = Server(('127.0.0.1', 0), functools.partial(Site, directory=str(DIST))); threading.Thread(target=srv.serve_forever, daemon=True).start()
O = f'http://localhost:{srv.server_port}'; FLAG = "try{localStorage.setItem('dscCleanLinks','1')}catch(e){}"

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        async def visitor(clean=True, only=True, **kw):
            c = await b.new_context(viewport={'width': 1200, 'height': 800}, **kw)
            if only: await c.route('**/*', lambda r: r.continue_() if r.request.url.startswith((O, 'data:', 'blob:')) else r.abort())
            if clean: await c.add_init_script(FLAG)
            g = await c.new_page(); g.on('pageerror', lambda e: errs.append(str(e))); return c, g
        ready = "()=>window.STEM&&STEM.current"
        async def on(g, page, at, what):
            try: await g.wait_for_function("([r, at]) => window.STEM && STEM.current && STEM.current.r === r && location.pathname + location.hash === at", arg=[page, at], timeout=15000); check(True, what)
            except Exception: check(False, f"{what}: {await g.evaluate('location.href + ` ` + JSON.stringify(window.STEM && STEM.current)')}")
        c, g = await visitor()

        await g.goto(O + '/'); await on(g, 'home', '/', 'the home page is /')
        await g.evaluate("document.querySelector('a[href=\"#labs\"]').click()"); await on(g, 'labs', '/labs/', 'a link to #labs shows /labs/')
        await g.evaluate("location.hash = 'ohms-law'"); await on(g, 'ohms-law', '/labs/ohms-law/', 'a lab shows /labs/ohms-law/')
        await g.wait_for_selector('.view.on canvas'); check(True, 'and the lab runs')
        await g.go_back(); await on(g, 'labs', '/labs/', 'Back returns to the labs')
        await g.go_back(); await on(g, 'home', '/', 'and Back again to the home page')
        await g.go_forward(); await g.go_forward(); await on(g, 'ohms-law', '/labs/ohms-law/', 'Forward works too')
        await g.reload(); await on(g, 'ohms-law', '/labs/ohms-law/', 'reloading a lab brings the running lab back')
        await g.wait_for_selector('.view.on canvas')
        n = await g.evaluate('history.length'); await g.evaluate("STEM.at.hash = 'ohms-law'"); check(await g.evaluate('history.length') == n, 'opening the page you are on adds nothing to Back')

        # a page a search engine lists is a finished page, and its button opens the app at the same address
        c2, h = await visitor(); await h.goto(O + '/labs/ohms-law/'); check(await h.evaluate('!window.STEM') and await h.locator('h1').count() == 1, 'opened from a search, the lab has its own page to read')
        await h.click('main a[href="/app/ohms-law"]'); await on(h, 'ohms-law', '/labs/ohms-law/', 'its button opens the lab'); await c2.close()

        # old links
        for old, page, at in [('/#tutors', 'tutors', '/tutors/'), ('/#competitions', 'competitions', '/compete/'), ('/#s/tana-demo', 's/tana-demo', '/tana-demo'), ('/tana-demo', 's/tana-demo', '/tana-demo'),
                              ('/#login', 'login', '/app/login'), ('/app/login', 'login', '/app/login'), ('/app/labs', 'labs', '/labs/'), ('/?from=tutors', 'tutors', '/tutors/'), ('/app/tutors#login', 'login', '/app/login')]:
            await g.goto('about:blank'); await g.goto(O + old); await on(g, page, at, f'{old} opens {at}')

        # every address of the shared table survives the trip, and none is changed on the way
        routes = [r['sample'] for r in json.loads((ROOT / 'packages/contracts/routes.json').read_text(encoding='utf-8'))['routes'] if r.get('sample')]
        odd = ['u-abebe%20k', 'verify-AbC123', 'tutor/x#agree', 'read/a.b', 'constructor', 's/tana-demo/about', 'labs/grade', 'a//b', 'a/../b', 'my/']
        trip = await g.evaluate("rs => rs.map(r => { history.replaceState(null, '', '/#' + r); STEM.at.tidy(); return [r, STEM.at.hash, location.pathname + location.hash]; })", [r.lstrip('#') for r in routes] + odd)
        lost = [t for t in trip if t[1] != ('#' + t[0] if t[0] != 'home' else '')]; check(len(routes) > 40 and not lost, f'{len(trip)} routes are read back exactly as they were {lost[:5]}')
        left = [t[2] for t in trip if '#' in t[2]]; check(left == ['/#a//b', '/#a/../b', '/#my/'], f'only what an address cannot hold keeps its #: {left}')
        for keep in ['/#access_token=abc&type=signup', '/?code=abc']:
            await g.goto('about:blank'); await g.goto(O + keep); await g.wait_for_function(ready); got = await g.evaluate('location.pathname + location.search + location.hash')
            check(got == keep, f'a sign-in on its way back is left alone: {got}')

        # links to copy, and where Google sends a person back to
        await g.goto(O + '/#login'); await g.wait_for_function(ready)
        check(await g.evaluate("[STEM.at.url('competition/x'), STEM.at.url('ohms-law'), STEM.at.base()]") == [O + '/app/competition/x', O + '/labs/ohms-law/', O + '/'], 'copied links have no #, and a sign-in returns to the top address')

        # signed in
        await g.fill('form.login [name=u]', 'demo.liya'); await g.fill('form.login [name=p]', 'demo1234'); await g.press('form.login [name=p]', 'Enter')
        await on(g, 'dashboard', '/app/dashboard', 'signing in lands on /app/dashboard')
        await g.goto(O + '/app/my/school/timetable'); await on(g, 'my/school/timetable', '/app/my/school/timetable', 'a page of the school opens by its address')
        await g.wait_for_timeout(1200); await g.reload(); await on(g, 'my/school/timetable', '/app/my/school/timetable', 'and again after a reload')
        await g.evaluate("document.querySelector('#appSide a[href=\"#my/school/notices\"]').click()"); await on(g, 'my/school/notices', '/app/my/school/notices', 'the side menu works from there')
        check(await g.locator('#appSide a[aria-current=page]').get_attribute('href') == '#my/school/notices', 'and marks the page you are on')
        check(await g.evaluate("STEM.handoffLink()") == '#my/school/notices', 'a link sent to the computer or the phone app is still a #route')
        await c.close()

        # a page that needs an account: log in first, then that page
        c, g = await visitor(); await g.goto(O + '/app/my/school/timetable'); await on(g, 'login', '/app/login', 'signed out, a school page asks to log in')
        await g.fill('form.login [name=u]', 'demo.liya'); await g.fill('form.login [name=p]', 'demo1234'); await g.press('form.login [name=p]', 'Enter')
        await on(g, 'my/school/timetable', '/app/my/school/timetable', 'and then opens it')

        # without internet (a visitor whose requests are not watched: watching them goes past the offline helper)
        await c.close(); c, g = await visitor(only=False); await g.goto(O + '/app/labs'); await g.wait_for_function(ready); await g.evaluate("navigator.serviceWorker.ready.then(() => 1)")
        await g.wait_for_function('()=>navigator.serviceWorker.controller', timeout=40000); await g.wait_for_timeout(1500)
        await c.set_offline(True); await g.goto(O + '/app/labs/grade'); await on(g, 'labs/grade', '/app/labs/grade', 'without internet, a page of the app opens by its address'); 
        await g.goto(O + '/labs/ohms-law/'); await on(g, 'ohms-law', '/labs/ohms-law/', 'and so does a lab'); await c.set_offline(False); await c.close()

        # nothing changes in the phone app, in a frame, or where the server has no such rules
        c, g = await visitor(user_agent='Mozilla/5.0 (Linux; Android 13; Pixel 6; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/120.0 Mobile Safari/537.36')
        await g.goto(O + '/#tutors'); await on(g, 'tutors', '/#tutors', 'inside the phone app the address stays #tutors'); await c.close()
        c, g = await visitor(); await g.goto(O + '/404.html'); await g.set_content(f'<iframe src="{O}/?embed=1#labs" width="900" height="600"></iframe>'); f = g.frames[1]; await f.wait_for_function(ready)
        check(await f.evaluate('location.hash') == '#labs', 'in a frame too'); await c.close()
        c, g = await visitor(clean=False); await g.goto(O + '/#tutors'); await on(g, 'tutors', '/#tutors', 'and on a computer used for testing'); await c.close()

        head = (DIST / 'app.html').read_text(encoding='utf-8').split('</head>')[0]
        check('<meta name="robots" content="noindex">' in head and 'canonical' not in head and 'ld+json' not in head, 'a person\'s own pages are kept out of a search')
        check(not missing, f'no file was asked for in the wrong place {sorted(set(missing))[:6]}')
        await b.close(); print('PAGEERR ' + '; '.join(errs) if errs else 'no page errors'); fails.extend(errs)
    print('FAILED: %d' % len(fails) if fails else 'all checks passed'); sys.exit(1 if fails else 0)
asyncio.run(main())
