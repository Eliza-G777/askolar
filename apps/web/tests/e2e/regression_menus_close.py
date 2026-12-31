"""One menu at a time: opening the language, bell, account or product menu closes the others, Escape closes it, and so does another page."""
import asyncio, os
from playwright.async_api import async_playwright
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

OPEN = "() => [...document.querySelectorAll('.langmenu,.bellpanel,.ppanel,.acctpanel')].filter(e => !e.hidden && e.getClientRects().length).map(e => e.className).concat(document.body.classList.contains('sideopen') && innerWidth < 1024 ? ['drawer'] : [])"   # a phone's menu is the side drawer
MENUS = ['.langbtn', '.bellbtn', '.acctb', '.pswitch']

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for w, h, who in ((1280, 800, 'demo.liya'), (390, 844, 'demo.bekele')):
            c = await b.new_context(viewport={'width': w, 'height': h}); pg = await c.new_page(); await local_only(pg, B)
            errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]')
            await pg.fill('form.login [name=u]', who); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter')
            await pg.wait_for_function('() => STEM.state.user'); await pg.wait_for_selector('.pswitch'); await pg.wait_for_timeout(600)
            here = [m for m in MENUS if await pg.locator(m).locator('visible=true').count()]; two, stuck, stay = [], [], []
            click = lambda m: pg.locator(m).locator('visible=true').first.click()
            for m in here:
                for n in here:
                    if m == n: continue
                    await click(m); await pg.wait_for_timeout(120); await click(n); await pg.wait_for_timeout(120)
                    if len(await pg.evaluate(OPEN)) != 1: two.append(f'{m} then {n}')
                    await pg.keyboard.press('Escape'); await pg.wait_for_timeout(120)
                    if await pg.evaluate(OPEN): stuck.append(n)
                await pg.evaluate("location.hash = 'dashboard'"); await pg.wait_for_timeout(400); await click(m); await pg.wait_for_timeout(120)
                await pg.evaluate("location.hash = 'books'"); await pg.wait_for_timeout(500)
                if await pg.evaluate(OPEN): stay.append(m)
            check(len(here) >= 2 and not two, f'at {w} px one menu closes the others {two}')
            check(not stuck, f'at {w} px Escape closes each {stuck}')
            check(not stay and not errs, f'at {w} px another page closes each {stay} {errs}')
            await c.close()
        # a visitor's top bar is drawn again when something arrives: an open menu stays open and filled, and the bar does not give way to the ☰ button (it did on narrow screens)
        for w in (1024, 1100, 1280):
            c = await b.new_context(viewport={'width': w, 'height': 800}); pg = await c.new_page(); await local_only(pg, B); await pg.goto(B + '#books'); await pg.wait_for_function('window.STEM && STEM.fitNav && STEM.state.labs.length')
            await pg.locator('#nav .navdd .ddbtn').first.wait_for(state='visible'); await pg.wait_for_timeout(2500); lost = []   # the Labs menu is filled a moment later
            menus = await pg.evaluate("[...document.querySelectorAll('#nav .navdd')].map(d => d.dataset.p)")
            see = "p => { const n = document.querySelector('#nav'), m = n.querySelector(`.navdd[data-p=\"${p}\"] .ddmenu`); return n.getClientRects().length > 0 && !m.hidden && m.getClientRects().length > 0 && m.querySelectorAll('a').length > 1; }"
            for m in menus:
                await pg.mouse.move(600, 780); await pg.wait_for_timeout(250); await pg.locator(f'#nav .navdd[data-p="{m}"] .ddbtn').focus(); await pg.keyboard.press('Enter'); await pg.wait_for_timeout(250)
                before = await pg.evaluate(see, m); await pg.evaluate('STEM.renderNav()'); await pg.wait_for_timeout(300)
                if not before or not await pg.evaluate(see, m): lost.append(m)
                await pg.keyboard.press('Escape'); await pg.wait_for_timeout(100)
                if await pg.evaluate("!!document.querySelector('#nav .navdd.open')"): lost.append(m + ' does not close')
            check(len(menus) >= 5 and not lost, f'at {w} px an open menu stays open when the bar is drawn again {menus} {lost}'); await c.close()
        await b.close()
    print('\n' + ('FAILED: ' + str(len(FAILS)) if FAILS else 'All checks passed.'))
    raise SystemExit(1 if FAILS else 0)

asyncio.run(main())
