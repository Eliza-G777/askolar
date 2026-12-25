# Studio merged into Labs (3.2): one product, one menu; old Studio links, doors and saved choices keep working. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(); errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, ms=1200):
            await pg.evaluate("r => { location.hash = r }", '#' + r); await pg.wait_for_timeout(ms)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(2000)
        # visitors
        names = await pg.evaluate("STEM.products.bar().map(p => p.name)")
        ok(names == ['Labs', 'Learn', 'Tutors', 'Compete', 'Schools'], 'five products in the top bar, no Studio: ' + ', '.join(names))
        ok(await pg.evaluate("!STEM.products.get('create') && !STEM.DOORS.create"), 'Studio is not a product or a door any more')
        await go('studio'); ok(pg.url.endswith('#labs'), 'the old #studio door opens Labs')
        t = await pg.evaluate("STEM.productGroupsHTML('studio', null)")
        ok('Code playground' in t and 'All labs' in t, 'visitors find the code playground in the Labs menu')
        await pg.goto(B + '?from=create'); await pg.wait_for_timeout(1500)
        ok(await pg.evaluate("STEM.from.get()") == 'studio', 'an old ?from=create link counts as Labs')
        ok(await pg.evaluate("STEM.normalizeInterests(['create','academy'])") == ['studio', 'academy'], 'a saved "create" choice becomes Labs')
        ok(await pg.evaluate("STEM.normalizeInterests(['studio','create'])") == ['studio'], 'Labs and Studio together count once')
        # a student
        await go('login', 800); await pg.fill('input[name=u]', 'abebe'); await pg.fill('input[name=p]', 'student123'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        side = lambda: pg.evaluate("(document.querySelector('.sidehead, .apptitle, #appSide h3, #appSide .sname')||{}).textContent||''")
        for old, new in [('my/studio', '#my/labs/projects'), ('my/studio/templates', '#my/labs/templates'), ('my/studio/create', '#my/labs/create'), ('my/projects/new', '#my/labs/create'), ('my/studio/studios', '#my/labs/studios')]:
            await go(old, 1500); ok(pg.url.endswith(new), f'#{old} opens {new}')
        await go('my/labs/projects', 1500)
        ok(await pg.locator('#dyn').inner_text() != '' and 'not available' not in (await pg.locator('#dyn').inner_text()).lower(), 'projects open inside Labs')
        for pid in ['studio']:
            m = await pg.evaluate("p => STEM.nav.groups(p).flatMap(g => g.items)", pid)
            ok(0 < len(m) <= 8, f'the Labs menu has at most eight links for a student ({len(m)}): ' + ', '.join(x['label'] for x in m))
            ok(len({x['icon'] for x in m}) == len(m), 'and every link has its own icon')
        ok(await pg.evaluate("STEM.nav.groups('studio').flatMap(g => g.items).some(x => x.label === 'Project studios')"), 'a student finds the project studios in the Labs menu')
        ok(await pg.evaluate("STEM.shell.myApps().concat(STEM.shell.moreApps()).every(a => a.id !== 'create')"), 'the product switcher has no Studio')
        ok(await pg.evaluate("STEM.products.of('code') === 'studio' && STEM.products.of('profile') === 'studio'"), 'the code playground and portfolio belong to Labs')
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All Labs and Studio merge checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
