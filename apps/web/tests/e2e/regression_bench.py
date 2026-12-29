# The workbench of the five project studios: undo and redo by button and by key, the drawers and menus, and the phone layout. Demo mode.
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
bad = []
def check(ok, label, *more):
    print('ok  ' if ok else 'FAIL', label, *more)
    if not ok: bad.append(label)
DATA = "i => JSON.stringify(document.querySelector('#' + i + ' .klab, #' + i + ' .wb').closest('.wb').__work.getData())"
STUDIOS = ('circuit-studio', 'cad-studio', 'molecule-studio', 'bio-studio', 'math-studio')
# one ordinary change in each studio, made with its own button
CHANGE = {'circuit-studio': '.tpl [data-k=parallel]', 'cad-studio': '.machines [data-m=car]', 'molecule-studio': '.presets [data-m=ethene]', 'math-studio': '.ex button >> nth=1'}

async def open_(br, errs, lab, w, h, dark=False):
    pg = await (await br.new_context(viewport={'width': w, 'height': h}, has_touch=w < 500, color_scheme='dark' if dark else 'light')).new_page()
    pg.on('pageerror', lambda e: errs.append(lab + ': ' + str(e)))
    await pg.goto(B + '#' + lab); await pg.wait_for_selector(f'#{lab} .wbbar', timeout=40000, state='attached')
    await pg.evaluate("i => { const a = document.getElementById(i); if (a.classList.contains('shut')) STEM.labFocus.open(a); }", lab)
    await pg.wait_for_selector(f'#{lab} .wbbar', state='visible'); await pg.wait_for_timeout(500)
    return pg, pg.locator('#' + lab)
async def change(a, lab):
    if lab == 'bio-studio': await a.locator('.reps').evaluate("i => { i.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true })); i.value = 8; i.dispatchEvent(new Event('input', { bubbles: true })); i.dispatchEvent(new PointerEvent('pointerup', { bubbles: true })); }"); return
    b = a.locator(CHANGE[lab]); await b.evaluate('n => STEM.kit.reveal(n)'); await b.click()

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch(args=['--use-gl=swiftshader', '--enable-unsafe-swiftshader']); errs = []
        for lab in STUDIOS:
            pg, a = await open_(br, errs, lab, 1366, 860); un, re = a.locator('.wbbar .undo'), a.locator('.wbbar .redo'); data = lambda: pg.evaluate(DATA, lab)
            check(await un.is_disabled() and await re.is_disabled(), lab + ': nothing to undo when it opens')
            before = await data(); await change(a, lab); await pg.wait_for_timeout(700); after = await data()
            check(before != after and await un.is_enabled(), lab + ': a change can be undone')
            await un.click(); check(await data() == before, lab + ': undo brings the work back'); check(await re.is_enabled(), lab + ': and redo is ready')
            await re.click(); check(await data() == after, lab + ': redo makes the change again')
            await pg.evaluate('document.activeElement.blur()'); await pg.keyboard.press('Control+z'); check(await data() == before, lab + ': Ctrl+Z')
            await pg.keyboard.press('Control+Shift+z'); check(await data() == after, lab + ': Ctrl+Shift+Z')
            await pg.wait_for_timeout(700); check(await re.is_disabled() and await un.is_enabled(), lab + ': going back and forth adds no steps')
            for b in await a.locator('.wbbar [aria-haspopup]').all():
                await b.click(); pop = b.locator('xpath=following-sibling::div[1]'); box = await pop.bounding_box()
                check(bool(box) and box['x'] >= 0 and box['x'] + box['width'] <= 1366 and box['y'] + box['height'] <= 860, lab + ': menu "' + (await b.get_attribute('aria-label')) + '" opens inside the window')
                await pg.keyboard.press('Escape'); check(not await pop.is_visible(), lab + ': and Escape closes it')
            for d in await a.locator('.wbdr:visible').all():
                await d.click(); check(await a.locator('.wbtiles:visible').count() == 1 and await a.locator('.wbtile:visible').count() > 0, lab + ': drawer ' + await d.inner_text())
            await pg.context.close()
            for dark in (False, True):
                pg, a = await open_(br, errs, lab, 390, 844, dark)
                r = await pg.evaluate("""i => { const a = document.getElementById(i), seen = e => e.offsetParent && e.getClientRects().length, out = [];
                  for (const e of a.querySelectorAll('.wbt, .wbdr, .wbtile')) if (seen(e)) { const r = e.getBoundingClientRect(); if (r.height < 43.5 || r.width < 41.5) out.push(e.textContent.trim() || e.title); }
                  return { small: out, side: document.documentElement.scrollWidth - innerWidth }; }""", lab)
                check(not r['small'] and r['side'] <= 0, f"{lab}: on a phone{' at night' if dark else ''} the tools are big enough and nothing sticks out", r)
                await pg.context.close()
        # the calculus lab borrows the maths studio's engine, so its file is there before anyone opens the studio
        pg = await (await br.new_context(viewport={'width': 1280, 'height': 900})).new_page(); await pg.goto(B + '#calculus-steps'); await pg.wait_for_function('window.STEM && STEM.mathEngine', timeout=40000)
        await pg.locator('#math-studio').scroll_into_view_if_needed()
        try: await pg.wait_for_selector('#math-studio .wbbar', timeout=20000); up = True
        except Exception: up = False
        check(up, 'math-studio: opens after another lab borrowed its engine'); await pg.context.close()
        # the function the maths studio opens with needs the chain rule: looking at it, or touching something else, earns nothing
        pg, a = await open_(br, errs, 'math-studio', 1280, 900, False)
        chain = a.locator('.kmis li', has_text='chain rule'); tried = lambda: pg.evaluate("JSON.parse(localStorage.getItem('stemTried') || '{}')['math-studio'] || 0")
        await pg.wait_for_timeout(600); check(await tried() == 0, 'math-studio: opening it does not count as having tried it')
        await a.locator('.steps2').click(); await pg.wait_for_timeout(600)
        check('done' not in (await chain.get_attribute('class') or ''), 'math-studio: the chain rule mission is not won by the example it opens with')
        await a.locator('.fx').fill('sin(x^2)'); await a.locator('.fx').press('Enter'); await a.locator('.go').click()
        try: await pg.wait_for_function("[...document.querySelectorAll('#math-studio .kmis li')].some(l => /chain rule/.test(l.textContent) && l.classList.contains('done'))", timeout=15000); won = True
        except Exception: won = False
        check(won and await tried() == 1, 'math-studio: solving one wins it, and counts as tried'); await pg.context.close()
        check(not errs, 'no page errors', errs[:4]); await br.close()
    print('ERRORS', errs); print('FAILED' if bad else 'ALL OK', bad); sys.exit(1 if bad else 0)
asyncio.run(main())
