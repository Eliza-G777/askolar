# Supademy 1.1, item 9: Today on the website. Run through run_all.py (sample store).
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
        ctx = await b.new_context(viewport={'width': 1280, 'height': 900}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
        await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
        await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        await pg.evaluate("location.hash = '#dashboard'"); await pg.wait_for_timeout(3000)
        ok(await pg.locator('.hrail .td').count() == 1, 'the student home has a Today card')
        n = await pg.locator('.td .tdl li').count()
        ok(2 <= n <= 4, f'at most four steps: {n}')
        ok(await pg.locator('.td .tdend').count() == 0, 'not finished at the start')
        await pg.evaluate("location.hash = '#today/puzzle'"); await pg.wait_for_timeout(1800)
        ok(await pg.locator('[data-o]').count() == 4, 'the puzzle has four answers')
        await pg.click('[data-o]'); await pg.wait_for_timeout(500)
        ok('next number' in await pg.locator('.tdw').inner_text(), 'it answers at once and says why')
        await pg.evaluate("location.hash = '#today/practice/physics'"); await pg.wait_for_timeout(1800)
        await pg.wait_for_selector('.wopt', timeout=15000)
        for _ in range(3):
            await pg.click('.wopt'); await pg.wait_for_timeout(300); await pg.click('.wwhy button'); await pg.wait_for_timeout(500)
        ok('You got' in await pg.locator('.warea').inner_text(), 'three practice questions, then the score')
        await pg.evaluate("location.hash = '#today'"); await pg.wait_for_timeout(1800)
        done = await pg.locator('.tdl li.on').count()
        ok(done >= 2, f'practice and the puzzle are ticked: {done}')
        await pg.set_viewport_size({'width': 360, 'height': 780}); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'no sideways scrolling on a phone')
        ok(not errs, 'no page errors: ' + '; '.join(errs[:2]))
        await b.close()
    if fails: raise SystemExit(1)
asyncio.run(main())
