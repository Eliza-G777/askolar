# Supademy 1.1, item 4: the weekly goal on the student's home and the cheers. Run through run_all.py (sample store).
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
            ctx = await b.new_context(viewport={'width': w, 'height': h}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
            await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
            await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
            return ctx, pg
        ctx, pg = await login('demo.liya')
        await pg.evaluate("location.hash = '#dashboard'"); await pg.wait_for_timeout(2800)
        ok(await pg.locator('.hrail .wg').count() == 1, 'the student home has one weekly goal card')
        ok(await pg.locator('.wg .seg').count() == 7, 'the ring has seven days')
        ok(await pg.locator('.wgp button').count() >= 4, 'three usual goals and My own are one press away')
        await pg.click('.wgp [data-u=days][data-n="5"]'); await pg.wait_for_timeout(800)
        ok('5 days' in await pg.locator('.wg').inner_text(), 'one press sets the goal')
        ok(await pg.locator('.wgp').count() == 0, 'the choices go away once a goal is set')
        txt = (await pg.locator('.wg').inner_text()).lower()
        ok(not any(w in txt for w in ['lost', 'broke', 'missed', 'streak', 'behind', 'lazy']), 'no guilt words')
        await pg.reload(); await pg.wait_for_timeout(3000)
        ok('5 days' in await pg.locator('.wg').inner_text(), 'the goal is still there after a reload')
        await pg.set_viewport_size({'width': 360, 'height': 780}); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'no sideways scrolling on a phone')
        await ctx.close()
        # a parent sends a cheer to a linked child
        ctx, pg = await login('demo.liya')
        code = await pg.evaluate("STEM.store.makeFamilyCode()"); await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600)
        await pg.goto(B + '#signup-parent'); await pg.wait_for_timeout(900)
        for k, v in {'full_name': 'Almaz Kebede', 'username': 'almazk3', 'password': 'parent-2026', 'password2': 'parent-2026'}.items(): await pg.fill(f'form.signform [name={k}]', v)
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        await pg.evaluate("c => STEM.store.useFamilyCode(c)", code); await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600)
        await pg.goto(B + '#login'); await pg.wait_for_timeout(700)
        await pg.fill('form.login [name=u]', 'almazk3'); await pg.fill('form.login [name=p]', 'parent-2026'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(1800)
        await pg.evaluate("location.hash = '#my/family'"); await pg.wait_for_timeout(2800)
        ok(await pg.locator('.wgkids .wg').count() == 1, 'a parent sees the child\'s week')
        ok(await pg.locator('.wgkids [data-ch]').count() == 6, 'six fixed cheers and no free text')
        ok(await pg.locator('.wgkids .wg textarea, .wgkids .wg input[type=text]').count() == 0, 'there is nowhere to type')
        await pg.click('.wgkids [data-ch="2"]'); await pg.wait_for_timeout(600)
        ok(await pg.locator('.wgkids .wgmsg').inner_text() == 'Sent', 'a cheer is sent')
        ok(await pg.evaluate("Object.values(JSON.parse(localStorage.getItem('supademyGoal') || '{}').cheers || {}).flat().length") == 1, 'the cheer is kept')
        await ctx.close()
        ok(not errs, 'no page errors: ' + '; '.join(errs[:2]))
        await b.close()
    if fails: raise SystemExit(1)
asyncio.run(main())
