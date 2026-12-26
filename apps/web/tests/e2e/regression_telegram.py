# Telegram messages in account settings, demo mode: nothing is shown while Telegram is off; when it is on a person can
# connect and stop, in three languages, on a small phone, without opening any bot. The database rules are in
# backend/tests/sql. Run through apps/web/tests/e2e/run_all.py.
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
        ctx = await b.new_context(viewport={'width': 380, 'height': 800}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        outside = []; ctx.on('request', lambda r: outside.append(r.url) if 't.me/' in r.url or 'telegram.org' in r.url else None)
        async def go(h, t=1500):
            await pg.evaluate("h => { if (location.hash === h) STEM.route(); else location.hash = h; }", h); await pg.wait_for_timeout(t)
        await pg.goto(B); await pg.wait_for_function("window.STEM && STEM.store && STEM.pages.length && STEM.state.labs.length", timeout=30000)
        await pg.evaluate("async () => { await STEM.store.signOut(); await STEM.store.signIn('abebe', 'student123'); }"); await pg.wait_for_timeout(800)

        await pg.evaluate("() => { STEM.store._real = STEM.store.telegramStatus; STEM.store.telegramStatus = async () => ({ on: false }); }")
        await go('#my/home/settings')
        ok(await pg.locator('.tgbox').count() == 0, 'nothing is shown while Telegram is off')
        await pg.evaluate("() => { STEM.store.telegramStatus = STEM.store._real; }")
        await go('#home', 600); await go('#my/home/settings')
        await pg.locator('.tgon').click()
        await pg.locator('.tgoff').wait_for(timeout=5000)
        ok(True, 'a person can connect')
        ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), 'fits a 380 px phone')
        await pg.locator('.tgoff').click()
        await pg.locator('.tgon').wait_for(timeout=5000)
        ok(True, 'and stop again')
        for lang, word in (('am', 'አገናኝ'), ('om', 'walqabsiisi')):
            await pg.evaluate("l => STEM.i18n.set(l)", lang); await pg.wait_for_timeout(1200)
            ok(word in await pg.locator('.tgbox').inner_text(), 'translated: ' + lang)
        ok(not outside, 'the demo opens no bot')
        ok(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await b.close()
    print('FAILED: %d' % len(fails) if fails else 'all Telegram checks passed')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
