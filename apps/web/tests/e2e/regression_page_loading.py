"""A page that waits for its data shows a loading sign, never an empty page (demo store, browser)."""
import asyncio, os
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
# every question to the store waits until the test lets go
HOLD = """() => { window.__go = null; const gate = new Promise(r => { window.__go = r; });
  for (const k of Object.keys(STEM.store)) { const f = STEM.store[k]; if (typeof f === 'function' && !/^(onChange|signIn|signOut|init)$/.test(k)) STEM.store[k] = (...a) => { const r = f.apply(STEM.store, a); return r && r.then ? gate.then(() => r) : r; }; } }"""
SIGN = "(() => { const s = document.querySelector('#dyn .pgload'); return !!s && s.getClientRects().length > 0 && s.querySelectorAll('.skbar').length > 2 && !!s.querySelector('[role=status]'); })()"
TEXT = "document.querySelector('#dyn').innerText.trim().length"

async def main():
    fails = []
    def check(ok, what):
        print(('ok   ' if ok else 'FAIL ') + what)
        if not ok: fails.append(what)
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for w in (390, 1280):
            c = await b.new_context(viewport={'width': w, 'height': 844}); pg = await c.new_page(); await local_only(pg, B)
            errs = []; pg.on('pageerror', lambda e: errs.append(str(e)[:160]))
            await pg.goto(B + '#login'); await pg.wait_for_selector('#dyn input[type=password]'); await pg.wait_for_timeout(600)
            for r in ('tutors', 'competitions', 'schools'):
                await pg.evaluate("location.hash = 'login'"); await pg.wait_for_selector('#dyn input[type=password]')
                await pg.evaluate(HOLD); await pg.evaluate("r => { location.hash = r }", r)
                try: await pg.wait_for_function(SIGN, timeout=4000); seen = True
                except Exception: seen = False
                check(seen, f'{w}px, {r}: a loading sign while the data is on its way')
                if seen and r == 'tutors':
                    check(await pg.evaluate("document.querySelector('footer.site').getBoundingClientRect().top > innerHeight * .6"), f'{w}px: the bottom of the site does not jump up meanwhile')
                    await pg.evaluate("void STEM.route({ soft: true })"); await pg.wait_for_timeout(300)
                    check(await pg.evaluate("document.querySelectorAll('#dyn .pgload').length") == 1, f'{w}px: a refresh meanwhile keeps one sign')
                await pg.evaluate('window.__go()')
                try: await pg.wait_for_function(f"!document.querySelector('.pgload') && {TEXT} > 80", timeout=8000); gone = True
                except Exception: gone = False
                check(gone, f'{w}px, {r}: it makes way for the page')
            # leaving while it waits
            await pg.evaluate(HOLD); await pg.evaluate("location.hash = 'tutors'"); await pg.wait_for_function(SIGN, timeout=4000)
            await pg.evaluate("location.hash = 'login'"); await pg.wait_for_selector('#dyn input[type=password]'); await pg.evaluate('window.__go()'); await pg.wait_for_timeout(500)
            check(await pg.evaluate("!document.querySelector('.pgload') && !!document.querySelector('#dyn input[type=password]')"), f'{w}px: leaving meanwhile takes the sign away')
            check(not errs, f'{w}px: no page errors {errs}')
            await c.close()
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All page loading checks passed'); raise SystemExit(1 if fails else 0)
asyncio.run(main())
