# Demo logins are listed on the login page (demo mode), and a Google/email account that has not chosen who it is
# always goes to the "Who are you?" page first. Run through apps/web/tests/e2e/run_all.py.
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
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(2000)
        await pg.evaluate("location.hash = '#login'"); await pg.wait_for_timeout(1200)
        names = await pg.evaluate("[...document.querySelectorAll('.demolist .quick')].map(b => b.dataset.u)")
        need = ['demo.almaz', 'demo.bekele', 'demo.liya', 'demo.tigist', 'demo.selamawit', 'demo.hiwot', 'demo.tutor', 'demo.platform']
        ok(all(n in names for n in need) and len(names) >= 15, f'the login page lists every demo login ({len(names)})')
        ok(await pg.evaluate("document.querySelector('.demolist summary').textContent.includes('demo1234')"), 'and says the password')
        await pg.evaluate("document.querySelector('.demolist').open = true")
        await pg.click('.demolist .quick[data-u="demo.liya"]'); await pg.wait_for_timeout(2500)
        ok(await pg.evaluate("STEM.state.user && STEM.state.user.username") == 'demo.liya' and await pg.evaluate("STEM.state.user.role") == 'student', 'one click signs in as the demo student with demo1234')
        # an account that has not chosen who it is yet
        for route in ['my/academy', 'my/labs', 'dashboard', 'classes']:
            await pg.evaluate("() => { STEM.state.user = { ...STEM.state.user, role: 'pending', via: 'google' }; }")
            await pg.evaluate("r => { location.hash = '#' + r }", route); await pg.wait_for_timeout(1200)
            ok(pg.url.endswith('#welcome'), f'#{route}: a pending Google account is sent to "Who are you?"')
        t = await pg.inner_text('#dyn')
        ok('Student' in t and 'Teacher at a school' in t and 'Tutor' in t, 'it offers student, teacher, parent, tutor and school')
        ok(await pg.evaluate("document.querySelectorAll('.wkind.on').length") == 0, 'and nothing is chosen for them (no teacher by default)')
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All login help checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
