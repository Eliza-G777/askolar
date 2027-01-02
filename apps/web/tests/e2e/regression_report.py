# Supademy 1.1, item 6: the printed progress report. Run through run_all.py (sample store).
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
        ctx = await b.new_context(viewport={'width': 1000, 'height': 1000}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
        await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
        await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        await pg.evaluate("location.hash = 'report'"); await pg.wait_for_timeout(2500)
        ok(await pg.locator('.rp').count() == 1, 'the report opens')
        t = await pg.locator('.rp').inner_text()
        ok('Liya' in t and 'Subjects' in t and 'What comes next' in t, 'it has the name, the subjects and what comes next')
        ok(await pg.locator('.rp .rq svg').count() == 1, 'it has a QR code')
        ok(await pg.locator('.rp tbody tr').count() >= 3, 'the subjects have rows')
        await pg.click('[data-d="7"]'); await pg.wait_for_timeout(1200)
        ok(await pg.locator('.rp').count() == 1, 'the period can be changed')
        await pg.emulate_media(media='print')
        ok(await pg.evaluate("getComputedStyle(document.querySelector('.rpbar')).display") == 'none', 'on paper only the page is shown')
        ok(await pg.evaluate("(() => { const r = document.querySelector('.rp').getBoundingClientRect(); return r.height > 200 && r.height < 1500; })()"), 'it is one page long')
        await pg.emulate_media(media='screen')
        await pg.set_viewport_size({'width': 360, 'height': 780}); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'no sideways scrolling on a phone')
        await pg.evaluate("localStorage.clear(); STEM.store.signOut()"); await pg.wait_for_timeout(500)
        await pg.evaluate("location.hash = 'labs'"); await pg.wait_for_timeout(1200); await pg.evaluate("location.hash = 'report'"); await pg.wait_for_timeout(1500)
        ok(await pg.locator('.rp').count() == 0, 'a visitor does not get a report')
        ok(not errs, 'no page errors: ' + '; '.join(errs[:2]))
        await b.close()
    if fails: raise SystemExit(1)
asyncio.run(main())
