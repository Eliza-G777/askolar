"""An address that is not a page: everyday words go to the page they mean, anything else gets a page that helps.
Also: an empty blog offers ways to begin, and an idea becomes the title of the draft."""
import asyncio, os
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
fails = []
def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok: fails.append(what)
LOST = "()=>[...document.querySelectorAll('h1,h2')].some(h=>h.offsetParent&&/Page not found/.test(h.textContent))"
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for who in ['guest', 'demo.liya']:
            pg = await b.new_page(viewport={'width': 390, 'height': 760}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]')
            if who != 'guest':
                await pg.fill('form.login [name=u]', who); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter')
                await pg.wait_for_function('()=>STEM.state.user')
            lost = []
            for w in ['courses', 'maths', 'exam', 'stories', 'news', 'join', 'contact', 'terms', 'download', 'marks', 'settings', 'family', 'parents', 'Labs', 'subjects', 'simulations', 'live']:
                await pg.evaluate('h=>{location.hash=h}', w); await pg.wait_for_function('h=>location.hash!=="#"+h', arg=w); await pg.wait_for_timeout(250)
                if await pg.evaluate(LOST): lost.append(w)
            check(not lost, f'{who}: everyday words reach a page {lost or ""}')
            await pg.evaluate("location.hash='pendulum-old-page'"); await pg.wait_for_selector('.nfound')
            check(await pg.evaluate(LOST), f'{who}: a made-up address says so')
            check(await pg.locator('.nfound a.btn').count() >= 8, f'{who}: and shows places to go')
            await pg.click('.nfs'); check(await pg.locator('.ssheet input').is_visible(), f'{who}: and opens search'); await pg.keyboard.press('Escape')
            check(await pg.evaluate('document.documentElement.scrollWidth<=innerWidth'), f'{who}: nothing runs off the side')
            await pg.evaluate("location.hash='blog'"); await pg.wait_for_selector('.dempty')
            if who != 'guest':
                await pg.locator('.bidea').nth(1).click(); await pg.wait_for_selector('.bform')
                check(await pg.input_value('.bform [name=title]') == 'Something I built', 'a chosen idea is the title of the draft')
            else: check(await pg.locator('.bidea').count() == 0, 'a guest is not offered a draft')
            check(not errs, f'{who}: no errors {errs}')
            await pg.close()
        await b.close()
    print('FAIL' if fails else 'all passed')
    raise SystemExit(bool(fails))
asyncio.run(main())
