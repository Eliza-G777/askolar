"""Code playground in four languages, and live updates without reload (demo store).
    python3 apps/web/tests/e2e/regression_code_live.py
"""
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
fails = []
def check(ok, label):
    print(('ok   ' if ok else 'FAIL ') + label)
    if not ok: fails.append(label)

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 1366, 'height': 900})
        await local_only(pg.context, B)   # the context, not the page: the SQL and Python engines load in workers, which a page-level block does not cover
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=1200): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def login(u, pw, t=1800):
            await go('login', 700); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(t)
        con = lambda: pg.inner_text('.codepanel .console')
        async def code(text): await pg.fill('.codepanel .ed textarea', text)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- languages ----------
        await go('code')
        check(await pg.locator('.langtab').count() == 4, 'four languages to choose from')
        check(await pg.get_attribute('.codepanel .ed textarea', 'aria-label') == 'Python code', '#code opens Python first')
        await go('code/javascript')
        check(await pg.locator('.langtab.on').inner_text() != '' and 'JavaScript' in await pg.locator('.langtab.on').inner_text(), 'the JavaScript tab is marked')
        await pg.click('.codepanel .run'); await pg.wait_for_timeout(800)
        check('Selam, Hirut!' in await con(), 'JavaScript runs, with prompt() reading the program input')
        await pg.select_option('.ex', index=4); await pg.click('.codepanel .run'); await pg.wait_for_timeout(2200)
        check('Launch' in await con(), 'await and timers work')
        await code('let a = 1;\nnull.x;\n'); await pg.click('.codepanel .run'); await pg.wait_for_timeout(600)
        c = await con()
        check('TypeError' in c and '(line 2)' in c, 'errors name the line: ' + c.strip()[:80])
        await code('while (true) {}\n'); await pg.click('.codepanel .run'); await pg.wait_for_timeout(500)
        check(await pg.locator('.codepanel .stop').is_visible(), 'a stuck program shows Stop')
        await pg.click('.codepanel .stop'); await pg.wait_for_timeout(300)
        check('Stopped by you' in await con() and await pg.locator('.codepanel .run').is_enabled(), 'Stop ends it and the page still works')
        # Enter after { indents by two spaces in JavaScript
        await code('if (true) {'); await pg.focus('.codepanel .ed textarea'); await pg.keyboard.press('End'); await pg.keyboard.press('Enter')
        check(await pg.input_value('.codepanel .ed textarea') == 'if (true) {\n  ', 'the editor indents the JavaScript way')

        await go('code/web', 1500)
        fr = pg.frame_locator('iframe.webframe')
        check('Hello from my page' in await fr.locator('h1').inner_text(), 'the web page preview shows the page')
        check(await pg.get_attribute('iframe.webframe', 'sandbox') == '', 'before Run, the preview runs no scripts')
        await pg.click('.codepanel .run'); await pg.wait_for_timeout(600)
        check(await pg.get_attribute('iframe.webframe', 'sandbox') == 'allow-scripts', 'Run allows scripts, still without the same origin')
        await fr.locator('#btn').click(); await pg.wait_for_timeout(400)
        check('click 1' in await con(), 'console.log inside the page shows in the output')
        check(await fr.locator('#out').inner_text() == 'Clicked 1 times', 'the page script works')
        leaked = await fr.locator('body').evaluate("() => { try { return String(localStorage.length) } catch (e) { return 'blocked' } }")
        check(leaked == 'blocked', 'the page cannot read Supademy storage')
        await code('<h1>Changed</h1>'); await pg.wait_for_timeout(900)
        check(await fr.locator('h1').inner_text() == 'Changed', 'the preview updates as you type')

        await go('code/sql')
        await pg.click('.codepanel .run'); await pg.wait_for_timeout(2500)
        c = await con()
        check('could not be downloaded' in c or 'SQL engine' in c, 'without internet SQL says so plainly: ' + c.strip()[:80])
        check(await pg.locator('.codepanel .run').is_enabled(), 'and the page is ready for another try')
        await go('code/nope', 800)
        check('not found' in (await pg.inner_text('#dyn')).lower(), 'an unknown language is not a page')
        await go('code', 800)
        check('SQL' in await pg.locator('.langtab.on').inner_text(), '#code remembers the last language')

        # ---------- live updates ----------
        await login('abebe', 'student123')
        await go('dashboard', 1500)
        n = await pg.evaluate("[...document.querySelectorAll('.side a, .sidenav a')].map(a => a.textContent).join('|')")
        await pg.evaluate("document.querySelector('#dyn > div').dataset.mark = 'old'; window.scrollTo(0, 200)")
        y0 = await pg.evaluate("scrollY")
        await pg.evaluate("STEM.live.refresh('change')"); await pg.wait_for_timeout(1200)
        check(await pg.locator('#dyn > div[data-mark]').count() == 0 and await pg.locator('#dyn > .softnext').count() == 0, 'a change redraws the dashboard by itself')
        check(abs(await pg.evaluate("scrollY") - y0) < 5, 'without jumping to the top')
        check(await pg.locator('.livepill.fyi').count() == 1, 'and says "Updated just now"')
        # the person has touched the page: ask instead of redrawing
        await pg.wait_for_timeout(2000)
        await pg.evaluate("document.querySelector('#dyn > div').dataset.mark = 'old'; document.querySelector('#dyn').dispatchEvent(new Event('input', { bubbles: true }))")
        await pg.evaluate("STEM.live.refresh('change')"); await pg.wait_for_timeout(800)
        check(await pg.locator('#dyn > div[data-mark]').count() == 1 and await pg.locator('.livepill .go').count() == 1, 'after the person changed something, it offers "Show" instead')
        await pg.click('.livepill .go'); await pg.wait_for_timeout(1000)
        check(await pg.locator('#dyn > div[data-mark]').count() == 0 and await pg.locator('.livepill').count() == 0, '"Show" brings the new data')
        # a workspace is never redrawn
        await go('code/javascript', 1000)
        await code('console.log("mine")')
        await pg.evaluate("document.querySelector('#dyn > div').dataset.mark = 'old'; document.activeElement.blur()")
        await pg.evaluate("STEM.live.refresh('change')"); await pg.wait_for_timeout(800)
        check(await pg.locator('#dyn > div[data-mark]').count() == 1 and 'mine' in await pg.input_value('.codepanel .ed textarea'), 'the code playground is never redrawn under you')
        check(await pg.evaluate("STEM.live.quiet()") is False, 'and a site update waits until you leave it')
        check(await pg.evaluate("typeof STEM.live.connected") == 'boolean', 'live status is known (Realtime only in the live database)')

        check(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await br.close()
    if fails: print(f'\n{len(fails)} FAILED'); sys.exit(1)
    print('\nall passed')

asyncio.run(main())
