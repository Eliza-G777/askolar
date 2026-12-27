"""Search finds more than labs and pages: books at once (also offline), then tutors, competitions, schools and clubs."""
import asyncio, os
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
fails = []
def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok: fails.append(what)
ROWS = "s=>[...document.querySelectorAll(s+' a')].map(a=>a.textContent.trim()+' > '+a.getAttribute('href'))"
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        # a visitor, the search sheet on a phone
        pg = await b.new_page(viewport={'width': 390, 'height': 760}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.locator('.searchbtn:visible').first.click(); await pg.wait_for_selector('.ssheet input')
        async def ask(q, wait=700):
            await pg.fill('.ssheet input', q); await pg.wait_for_timeout(wait); return await pg.evaluate(ROWS, '.slist')
        r = await ask('physics grade 9'); check(any('Book' in x and '#books' in x for x in r), f'a textbook is found by subject and grade {r[:2]}')
        r = await ask('tana'); check(any(x.endswith('#s/demo-tana-secondary') for x in r), f'a school is found by its name {r[:3]}')
        r = await ask('mekdes'); check(any('#tutor/' in x for x in r), f'a tutor is found by name {r[:3]}')
        r = await ask('cup'); check(any('#competition/' in x for x in r), f'a competition is found {r[:3]}')
        r = await ask('pendulum'); check(r and '#pendulum' in r[0], f'a lab still comes first {r[:2]}')
        r = await ask('<img src=x onerror=alert(1)>'); check(not r, 'odd text finds nothing and does nothing')
        await ask('mathematics, grade 9'); await pg.locator('.slist a[data-book]').first.click(); await pg.wait_for_selector('.bkfilter')
        await pg.wait_for_timeout(500); q = await pg.input_value('.bkfilter [name=q]'); n = await pg.locator('.bkrow').count()
        check('Grade 9' in q and 0 < n < 5, f'the book opens on its own shelf ({q!r}, {n} shown)')
        await pg.evaluate("location.hash='home'"); await pg.wait_for_timeout(400); await pg.evaluate("location.hash='books'"); await pg.wait_for_timeout(800)
        check(await pg.input_value('.bkfilter [name=q]') == '', 'the next visit to Books is not filtered')
        # when the wider search cannot be asked, what the page knows is still shown
        await pg.evaluate("() => { STEM.store.searchAll = () => Promise.reject(new Error('offline')); }"); await pg.locator('.searchbtn:visible').first.click(); r = await ask('chemistry')
        check(len(r) > 2, 'without a connection labs and books are still found'); check(not errs, f'no errors {errs}'); await pg.close()
        # the box in the bar, for someone who is logged in, with the keyboard only
        pg = await b.new_page(viewport={'width': 1366, 'height': 850}); await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]')
        await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter'); await pg.wait_for_function('()=>STEM.state.user'); await pg.wait_for_selector('#gq:visible')
        await pg.click('#gq'); await pg.keyboard.type('entoto', delay=30); await pg.wait_for_timeout(700)
        r = await pg.evaluate(ROWS, '.gres'); check(any('#s/' in x for x in r), f'the bar finds a school {r}')
        await pg.keyboard.press('Enter'); await pg.wait_for_timeout(700); check('entoto' in await pg.evaluate('location.hash'), 'Enter opens it')
        await b.close()
    print('FAIL' if fails else 'all passed'); raise SystemExit(bool(fails))
asyncio.run(main())
