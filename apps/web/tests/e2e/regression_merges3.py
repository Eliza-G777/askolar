# Supademy 3.3, part 3: one Notices page, one Clubs page, one place to start a class challenge, and the sign-up switches on the Supademy team's page. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        async def login(user):
            ctx = await b.new_context(viewport={'width': 1280, 'height': 900}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
            await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
            await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2600)
            return ctx, pg
        async def go(pg, r, ms=1800):
            await pg.evaluate("r => { location.hash = '#' + r }", r); await pg.wait_for_timeout(ms)
        labels = "g => STEM.nav.groups('school').flatMap(x => x.items).filter(i => i.label === g).map(i => i.href)"
        # a student
        ctx, pg = await login('demo.liya')
        await go(pg, 'my/school/clubs'); ok(pg.url.endswith('#my/community/clubs'), 'the school Clubs address opens the Clubs page of Community')
        ok(await pg.evaluate("document.querySelectorAll('#dyn .cclub').length") > 0, 'and the clubs are listed there')
        await go(pg, 'my/school')
        ok(await pg.evaluate("STEM.nav.groups('school').flatMap(x => x.items).every(i => i.label !== 'Clubs')") and 'Clubs' not in await pg.evaluate("document.querySelector('#appSide') ? document.querySelector('#appSide').innerText : ''"), 'the Schools menu has no separate Clubs item')
        ok(await pg.evaluate(labels, 'Notices') == ['#my/school/notices'], 'a student has one Notices item')
        await go(pg, 'my/school/notices'); t = await pg.locator('#dyn').inner_text()
        ok('From ' in t and 'New notice' not in t, 'a student reads the notices without an editor')
        await go(pg, 'my/school/news'); ok(pg.url.endswith('#my/school/notices'), 'the old staff address redirects for a student too')
        await ctx.close()
        # a teacher
        ctx, pg = await login('demo.bekele')
        ok(await pg.evaluate(labels, 'Notices') == ['#my/school/notices'], 'a teacher has one Notices item, at the same address')
        await go(pg, 'my/school/news', 2200); ok(pg.url.endswith('#my/school/notices'), 'the old staff address #my/school/news opens #my/school/notices')
        await pg.wait_for_timeout(600); t = await pg.locator('#dyn').inner_text()
        ok('New notice' in t, 'and a teacher gets the editor there (New notice)')
        ok(not await pg.evaluate("STEM.nav.groups('studio').flatMap(g => g.items).some(i => i.label === 'Set a challenge')") and await pg.evaluate("STEM.nav.spec.challenges.groups.flatMap(g => g.items).some(i => i.label === 'Set a challenge')"), '"Set a challenge" lives in Compete, not repeated in the Labs menu')
        await ctx.close()
        # the Supademy team
        ctx, pg = await login('demo.platform')
        await go(pg, 'my/admin/users', 2600)
        n = await pg.locator('#dyn input.sgx').count()
        ok(n == 4, f'the team page has the four extra sign-up switches ({n}), beside students and teachers')
        if n == 4:
            await pg.locator('#dyn input.sgx[data-k=tutor_signup]').uncheck(); await pg.wait_for_timeout(500)
            r = await pg.evaluate("STEM.store.signup({ as: 'tutor', username: 'demo.newtutor', password: 'demo1234', full_name: 'New Tutor', email: 'nt@test.local' }).then(() => 'created', e => String(e.message || e))")
            ok('closed' in r, 'with tutor sign-up off, a tutor cannot sign up: ' + r)
            await pg.locator('#dyn input.sgx[data-k=tutor_signup]').check(); await pg.wait_for_timeout(500)
        await ctx.close()
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All part 3 merge checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
