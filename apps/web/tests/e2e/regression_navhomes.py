# Supademy 3.3, part 2: calmer homes and shorter menus. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
HOME = {'demo.liya': '#dashboard', 'demo.tigist': '#my/family', 'demo.bekele': '#dashboard', 'demo.almaz': '#my/school', 'demo.tutor': '#my/tutors', 'demo.platform': '#my/admin'}
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        async def login(user, w=1280, h=900):
            ctx = await b.new_context(viewport={'width': w, 'height': h}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
            await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
            await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2600)
            return ctx, pg
        ctx, pg = await login('demo.liya')
        await pg.evaluate("location.hash = '#dashboard'"); await pg.wait_for_timeout(1800)
        tiles = await pg.evaluate("[...document.querySelectorAll('#dyn .hqs b')].map(x => x.textContent.trim())")
        ok(tiles[:4] == ['Learn', 'Labs', 'Compete', 'Tutors'], 'the student home starts with shortcuts to Learn, Labs, Compete, Tutors: ' + ', '.join(tiles))
        greet = await pg.evaluate("(document.querySelector('#dyn').innerText.match(/Good (morning|afternoon|evening)/g) || []).length")
        ok(greet == 1, f'the greeting appears once on the student home ({greet})')
        side = await pg.evaluate("document.querySelector('#appSide') ? document.querySelector('#appSide').innerText : ''")
        nav = await pg.evaluate("document.querySelector('#appSide .sidenav') ? document.querySelector('#appSide .sidenav').innerText : ''")
        ok('My Space' not in side and 'Studio' not in side, 'the side menu has no "My Space" and no "Studio"')
        ok(nav.count('Home') == 1, f'"Home" is in the side menu list once ({nav.count("Home")})')
        head = await pg.evaluate("(document.querySelector('#appSide .sidehead b') || {}).textContent")
        ok(head == 'Home', f'the Home menu is called Home (not My Space): {head}')
        await pg.evaluate("location.hash = '#learn'"); await pg.wait_for_timeout(1600)
        foot = await pg.evaluate("[...document.querySelectorAll('#appSide .sidefoot a')].map(a => a.textContent.trim())")
        ok(foot == ['Home', 'Supademy website'], 'inside a product the side footer is Home and Supademy website: ' + ', '.join(foot))
        # dropdown length
        n = await pg.evaluate("['academy','tutors','challenges','school'].map(id => [id, (STEM.productGroupsHTML(id).match(/class=\"pmrow\"/g) || []).length, /pmmore/.test(STEM.productGroupsHTML(id))])")
        ok(all(c <= 8 for _, c, _ in n), 'a student sees at most eight links in each product menu: ' + ', '.join(f'{i} {c}' for i, c, _ in n))
        whole = await pg.evaluate("['academy','tutors','challenges','school'].map(id => STEM.nav.groups(id).flatMap(g => g.items).length)")
        ok(all(m == (t > c) for (_, c, m), t in zip(n, whole)), f'"More in <product>" is there exactly when links were left out: {n}, {whole}')
        full = await pg.evaluate("STEM.nav.groups('academy').flatMap(g => g.items).length")
        ok(full >= 8, f'the cut links are still in the side menu and the full list ({full})')
        ok(not await pg.evaluate("STEM.nav.groups('challenges').flatMap(g => g.items).some(x => x.label === 'Certificates')"), 'Certificates are not repeated in the Compete menu for a student')
        # the phone tab
        await ctx.close()
        ctx, pg = await login('demo.liya', 380, 800)
        tabs = await pg.evaluate("[...document.querySelectorAll('#tabbar a')].map(a => a.getAttribute('href'))")
        ok('#my/home/settings' in tabs and not any('my/home/space' in t for t in tabs), 'the phone "Me" tab opens account settings: ' + ', '.join(tabs))
        await ctx.close()
        # old My Space address, for everyone
        for user, home in HOME.items():
            ctx, pg = await login(user)
            await pg.evaluate("location.hash = '#my/home/space'"); await pg.wait_for_timeout(2000)
            ok(pg.url.split(B)[-1].startswith(home), f'{user}: the old #my/home/space opens {home} (got {pg.url.split(B)[-1]})')
            if user in ('demo.tigist', 'demo.tutor'):
                doors = await pg.evaluate("[...document.querySelectorAll('#nav > .navdd')].map(d => d.dataset.p)")
                ok('academy' not in doors, f'{user}: no empty Learn door in the top bar ({", ".join(doors)})')
            await ctx.close()
        # a visitor's menus are unchanged
        ctx = await b.new_context(); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        v = await pg.evaluate("['academy','tutors','challenges','school'].map(id => (STEM.productGroupsHTML(id, null).match(/class=\"pmrow\"/g) || []).length)")
        ok(all(1 <= c <= 6 for c in v), 'a visitor still sees every public link: ' + str(v))
        await ctx.close()
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All navigation and home checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
