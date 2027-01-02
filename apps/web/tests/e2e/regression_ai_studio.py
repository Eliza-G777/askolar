# The AI studio: a hint comes first, then the method, and the answer only after the student's own try. What is left today is shown. Tutors may use it. Sample data.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')


async def login(pg, u):
    await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]')
    await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_function('STEM.state.user')


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        br = await p.chromium.launch(); cx = await br.new_context(viewport={'width': 360, 'height': 800}); await local_only(cx, B); pg = await cx.new_page(); errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        await login(pg, 'demo.liya'); await pg.goto(B + '#ai'); await pg.wait_for_selector('.tool[data-t=solve]')
        await pg.click('.tool[data-t=solve]'); check('hint first' in await pg.inner_text('.tdesc'), 'the helper says that a hint comes first')
        await pg.fill('.sin', 'A car goes 120 km in 2 hours. What is its speed?'); await pg.click('.sform .go')
        await pg.wait_for_selector('.stepnext'); check('Hint' in await pg.inner_text('.abody') and '60 km/h' not in await pg.inner_text('.sturns'), 'the first answer is a hint, without the result')
        check('left today' in await pg.inner_text('.suse'), 'what is left today is shown: ' + await pg.inner_text('.suse'))
        await pg.click('.trybox button'); await pg.wait_for_timeout(200); check(await pg.locator('.sturn').count() == 1 and 'own try' in await pg.inner_text('#toast'), 'no answer without a try')
        await pg.click('.stepnext .more'); await pg.wait_for_function("document.querySelectorAll('.sturn').length === 2 && document.querySelector('.stepnext')"); check(await pg.locator('.stepnext .more').count() == 0 and '60 km/h' not in await pg.inner_text('.sturns'), 'then comes the method')
        await pg.fill('.trybox textarea', '120 / 2 = 60 km'); await pg.click('.trybox button'); await pg.wait_for_function("document.querySelectorAll('.sturn').length === 3 && !document.querySelector('.thinking')")
        check('60 km/h' in await pg.inner_text('.sturns') and await pg.locator('.stepnext').count() == 0, 'after the try the answer is shown')
        await pg.fill('.sin', 'Another problem'); await pg.click('.sform .go'); await pg.wait_for_function("document.querySelectorAll('.sturn').length === 4 && document.querySelector('.stepnext .more')"); check(True, 'a new problem starts at the hint again')
        check(await pg.evaluate('document.documentElement.scrollWidth <= innerWidth'), 'it fits a phone of 360 px')
        check(await pg.locator('.tolang').is_hidden(), 'no language is asked for here'); await pg.click('.tool[data-t=translate]'); check(await pg.locator('.to option').count() == 3, 'translate asks which language')
        for lang, word in [('am', 'ፍንጭ'), ('om', 'akeeka'), ('sw', 'kidokezo')]:
            await pg.evaluate('l => STEM.i18n.set(l)', lang); await pg.reload(); await pg.wait_for_selector('.tool[data-t=solve]'); await pg.click('.tool[data-t=solve]'); await pg.wait_for_timeout(700)
            check(word in await pg.inner_text('.tdesc'), f'the helper speaks {lang}')
        t = await (await br.new_context(viewport={'width': 1280, 'height': 900})).new_page(); await local_only(t.context, B); t.on('pageerror', lambda e: errs.append(str(e)))
        await login(t, 'demo.tutor'); await t.goto(B + '#ai'); await t.wait_for_selector('.tool'); check(True, 'a tutor can open it')
        check(not errs, f'no script errors {errs[:2]}')
        await br.close()
    print(f'{len(fails)} problem(s)'); raise SystemExit(1 if fails else 0)

asyncio.run(main())
