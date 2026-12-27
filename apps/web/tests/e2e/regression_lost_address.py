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
            await pg.click('.nfs'); check(await pg.locator('.ssheet input').is_visible(), f'{who}: and opens search')
            await pg.evaluate('document.activeElement.blur()'); await pg.keyboard.press('Escape'); check(await pg.locator('.ssheet').count() == 0, f'{who}: Escape closes search wherever the focus is')
            await pg.click('.nfs'); await pg.evaluate("location.hash='books'"); await pg.wait_for_timeout(300); check(await pg.locator('.ssheet').count() == 0, f'{who}: and so does going to another page')
            await pg.evaluate("location.hash='pendulum-old-page'"); await pg.wait_for_selector('.nfound')
            check(await pg.evaluate('document.documentElement.scrollWidth<=innerWidth'), f'{who}: nothing runs off the side')
            await pg.evaluate("location.hash='help'"); await pg.wait_for_selector('.hgroup')
            n = await pg.locator('.lfaq details:visible').count(); await pg.fill('.hq', 'password'); m = await pg.locator('.lfaq details:visible').count()
            check(n >= 12 and 0 < m < n and not await pg.locator('.hnone').is_visible(), f'{who}: Help finds answers by their words ({m} of {n})')
            await pg.fill('.hq', 'zzzz'); check(await pg.locator('.hnone').is_visible(), f'{who}: and says when there is none')
            dead = await pg.evaluate("()=>[...document.querySelectorAll('.lfaq a')].map(a=>a.hash).filter(Boolean)")
            for h in dead:
                await pg.evaluate('h=>{location.hash=h}', h); await pg.wait_for_timeout(200)
                if await pg.evaluate(LOST): check(False, f'{who}: {h} from Help is a page')
            await pg.evaluate("location.hash='blog'"); await pg.wait_for_selector('.dempty')
            if who != 'guest':
                await pg.locator('.bidea').nth(1).click(); await pg.wait_for_selector('.bform')
                check(await pg.input_value('.bform [name=title]') == 'Something I built', 'a chosen idea is the title of the draft')
            else: check(await pg.locator('.bidea').count() == 0, 'a guest is not offered a draft')
            check(not errs, f'{who}: no errors {errs}')
            await pg.close()
        # the first choice a new student makes: a small radio beside its words, on a phone too
        pg = await b.new_page(viewport={'width': 390, 'height': 760}); await pg.goto(B + '#signup-student'); await pg.wait_for_selector('fieldset.choice .opt')
        side = await pg.evaluate("()=>[...document.querySelectorAll('fieldset.choice .opt')].every(o=>{const r=o.querySelector('input').getBoundingClientRect(),t=o.querySelector('b').getBoundingClientRect(),s=o.querySelector('small').getBoundingClientRect();return r.width<=24&&r.right<=t.left&&s.top>=t.bottom-2})")
        check(side, 'sign-up: each choice has its radio beside the title, and the line under it'); await pg.close()
        # links that depend on who is logged in: none may end at "Not available"
        for who, h, want in [('demo.bekele', 'my/academy/assignments', 'my/academy/marking'), ('demo.hiwot', 'profile', 'my/home/settings'), ('demo.almaz', 'my/school/attendance', 'my/academy/attendance'), ('demo.liya', 'my/school/people', 'my/school/people')]:
            pg = await b.new_page(); await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]')
            await pg.fill('form.login [name=u]', who); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter'); await pg.wait_for_function('()=>STEM.state.user')
            await pg.evaluate('h=>{location.hash=h}', h); await pg.wait_for_timeout(900)
            check(await pg.evaluate('location.hash') == '#' + want, f'{who}: #{h} opens #{want}')
            await pg.evaluate("location.hash='my/community'"); await pg.wait_for_timeout(900)
            check((await pg.locator('#dyn a[href="#write"]').count() > 0) == (who != 'demo.hiwot'), f'{who}: "Write a story" only for those who can')
            await pg.close()
        # a half-remembered dashboard address, as a parent
        pg = await b.new_page(); await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]')
        await pg.fill('form.login [name=u]', 'demo.tigist'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter'); await pg.wait_for_function('()=>STEM.state.user'); await pg.wait_for_timeout(500)
        for h, to in [('my', '#my/family'), ('my/settings', '#my/home/settings'), ('my/calendar', '#my/family'), ('grades', '#my/family')]:
            await pg.evaluate('h=>{location.hash=h}', h); await pg.wait_for_timeout(700); got = await pg.evaluate('location.hash'); check(got == to, f'a parent: #{h} goes to {to} ({got})')
        await pg.evaluate("location.hash='my/nonsense'"); await pg.wait_for_selector('.nfound'); await pg.close()
        await b.close()
    print('FAIL' if fails else 'all passed')
    raise SystemExit(bool(fails))
asyncio.run(main())
