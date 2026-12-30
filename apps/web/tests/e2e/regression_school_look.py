# A school's own flavour: its look, its choice of services, and its own address (<school>.supademy.com). The browser is told that the
# address is this computer, so the page really runs under the school's name. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, re
from urllib.parse import urlparse
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/').split('#')[0]
U = urlparse(B); PORT = U.port or 80; PATH = U.path or '/'
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(args=['--host-resolver-rules=MAP *.supademy.com 127.0.0.1']); errs = []
        c = await b.new_context(viewport={'width': 1280, 'height': 860}, service_workers='block'); pg = await c.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.wait_for_function('window.STEM&&STEM.store&&STEM.state.labs')
        await pg.wait_for_function("window.STEM && STEM.store && STEM.store.listSchools && STEM.store.listSchools().then(l => l.some(s => s.name.includes('Tana')))")   # the sample schools come a moment later
        await pg.wait_for_function("async () => (await STEM.store.listSchools()).some(s => s.name.includes('Tana'))")   # the sample schools load after the page
        slug = await pg.evaluate("STEM.store.listSchools().then(l => l.find(s => s.name.includes('Tana')).slug)")
        # the school's admin chooses a look and leaves out what the school does not use
        await pg.evaluate("STEM.store.signIn('demo.almaz', 'demo1234').then(() => { location.hash = 'my/school/site' })"); await pg.wait_for_selector('.sclook .lkskins')
        await pg.evaluate("(() => { const c = document.querySelector('.sform2 [name=color]'); c.value = '#7a1f3d'; c.dispatchEvent(new Event('input', { bubbles: true })) })()")
        await pg.click('.sclook .lkskins [data-v=coffee]'); await pg.click('.sclook [data-set=corners] [data-v=round]'); await pg.uncheck('.sclook [data-p=tutors]'); await pg.click('.sform2 button.y')
        await pg.wait_for_function("document.documentElement.dataset.skin === 'coffee'")
        got = await pg.evaluate("[document.documentElement.dataset.corners, document.documentElement.style.getPropertyValue('--brand'), STEM.products.state('tutors'), STEM.products.state('studio')]")
        ok(got[0] == 'round' and '#7a1f3d' in got[1] and got[2:] == ['off', 'on'], f'the school\'s look and choice count for its people {got}')
        home = await pg.evaluate("STEM.store.mySchool().then(s => s.home)"); ok(home['look'] == {'on': True, 'skin': 'coffee', 'corners': 'round', 'hide': ['tutors']} and home['news'] is True, f'they are saved with the school {home}')
        # a student of the school sees the same, and may still choose their own
        await pg.evaluate("STEM.store.signOut().then(() => STEM.store.signIn('demo.liya', 'demo1234')).then(() => { location.hash = 'dashboard' })"); await pg.wait_for_function("STEM.state.user && STEM.state.user.username === 'demo.liya' && document.documentElement.dataset.skin === 'coffee'")
        ok(not await pg.evaluate("[...document.querySelectorAll('#nav a')].some(a => a.offsetParent && /^Tutors/.test(a.innerText.trim()))"), 'what the school left out is not in its students\' menu')
        await pg.evaluate("STEM.look.set({ skin: 'lake' })"); ok(await pg.evaluate("document.documentElement.dataset.skin") == 'lake', 'a student\'s own look comes before the school\'s')
        await pg.evaluate("STEM.look.clear(); STEM.store.signOut()"); await pg.wait_for_function("document.documentElement.dataset.skin === 'askolar'"); ok(True, 'after signing out the site has its own look again')
        db = await pg.evaluate("Object.fromEntries(Object.entries(localStorage).filter(([k]) => k.startsWith('dscDemoDB')))"); await c.close()

        # the same school at its own address
        host = f'http://{slug}.supademy.com:{PORT}'; c = await b.new_context(viewport={'width': 1280, 'height': 860}, service_workers='block')
        await c.add_init_script("(db => { if (!localStorage.getItem('seeded')) { Object.entries(db).forEach(([k, v]) => localStorage.setItem(k, v)); localStorage.setItem('seeded', '1') } let S; Object.defineProperty(window, 'STEM', { configurable: true, get: () => S, set: v => { S = v; let f; Object.defineProperty(v, 'demoAllowed', { configurable: true, get: () => () => true, set: x => { f = x } }) } }) })(%s)" % __import__('json').dumps(db))
        pg = await c.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(host + PATH); await pg.wait_for_selector('header.top a.brand[data-school]')
        ok('Tana' in await pg.inner_text('header.top a.brand') and await pg.evaluate("location.hash") == '#s/' + slug, f'{slug}.supademy.com opens the school\'s own site, with its name at the top')
        ok(await pg.evaluate("[document.documentElement.dataset.skin, document.documentElement.dataset.corners].join()") == 'coffee,round', 'a visitor there sees the school\'s look')
        ok(await pg.evaluate("STEM.products.state('tutors')") == 'off', 'and only the services the school uses')
        await pg.evaluate("location.hash = 'labs'"); await pg.wait_for_selector('.lfcard'); ok(await pg.evaluate("document.documentElement.dataset.skin") == 'coffee', 'the look stays on the other pages, such as Labs')
        await pg.click('header.top a.brand'); await pg.wait_for_function("location.hash.startsWith('#s/')"); ok(True, 'the name at the top leads back to the school')
        await pg.evaluate("location.hash = 'home'"); await pg.wait_for_function("location.hash.startsWith('#s/')"); ok(True, 'Home is the school\'s page here')
        await pg.set_viewport_size({'width': 380, 'height': 780}); await pg.wait_for_timeout(300); ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'it fits a narrow phone')
        await c.close()
        # an address nobody has is still Supademy
        c = await b.new_context(service_workers='block'); pg = await c.new_page(); await pg.goto(f'http://no-such-school.supademy.com:{PORT}{PATH}'); await pg.wait_for_function('!!(window.STEM&&STEM.route)', timeout=20000); await pg.wait_for_timeout(800)
        ok('Supademy' in await pg.inner_text('header.top a.brand'), 'an address nobody has keeps the name Supademy')
        ok(not errs, f'no page errors {errs[:2]}'); await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All school look checks passed'); raise SystemExit(1 if fails else 0)
asyncio.run(main())
