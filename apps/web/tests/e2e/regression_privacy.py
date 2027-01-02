# Supademy 1.1, item 3: the privacy centre page. Run through run_all.py (sample store).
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
        async def login(user, w=1280, h=900):
            ctx = await b.new_context(viewport={'width': w, 'height': h}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e) + ' @' + pg.url + ' ' + str(getattr(e,'stack','') or '')[:200]))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
            await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
            await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
            return ctx, pg
        async def open_(pg):
            await pg.evaluate("location.hash = '#privacy'"); await pg.wait_for_timeout(2500)
        ctx, pg = await login('demo.liya'); await open_(pg)
        ok(await pg.locator('.pcn').count() == 1, 'a student sees the privacy centre')
        ok(await pg.locator('.pcn input[type=radio]').count() >= 9, 'the name, write and page choices are there')
        ok(await pg.locator('.pcn table tbody tr').count() >= 6, 'the What we keep table has its rows')
        ok(await pg.locator('.pcacct').count() >= 1, 'download and delete sit on the same page')
        await pg.locator('input[name=board][value=hidden]').check(); await pg.wait_for_timeout(1200)
        await open_(pg)
        ok(await pg.locator('input[name=board][value=hidden]').is_checked(), 'a saved choice is still there after a reload of the page')
        await pg.click('[data-w=stranger]'); await pg.wait_for_timeout(300)
        ok('Student' in await pg.locator('.pcsee').inner_text() or 'Member' in await pg.locator('.pcsee').inner_text(), 'the stranger view hides the name')
        await pg.set_viewport_size({'width': 360, 'height': 780}); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'no sideways scrolling on a phone')
        await ctx.close()
        ctx, pg = await login('demo.mr.bekele'); await open_(pg)
        ok(await pg.locator('.pcn').count() == 1, 'a teacher sees the centre too')
        ok(await pg.locator('input[name=board]:not([disabled])').count() == 0 or await pg.locator('.pcnote').count() >= 1, 'a teacher cannot hide their name from students')
        await ctx.close()
        ctx = await b.new_context(); pg = await ctx.new_page(); await pg.goto(B + '#privacy'); await pg.wait_for_timeout(2000)
        ok(await pg.locator('.pcn input[type=radio]').count() == 0, 'a visitor gets no choices')
        await ctx.close()
        ok(not errs, 'no page errors: ' + '; '.join(errs[:2]))
        await b.close()
    if fails: raise SystemExit(1)
asyncio.run(main())
