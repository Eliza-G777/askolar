# Administration's list of labs: folded by subject, searchable, and it stays as it was after a change. The team's home stays short.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

async def main():
    fails = []
    def check(m, c, more=''):
        print(('ok   ' if c else 'FAIL ') + m + ('' if c else f'  {more}'))
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); c = await b.new_context(viewport={'width': 390, 'height': 800}); g = await c.new_page(); await local_only(g, B)
        errs = []; g.on('pageerror', lambda e: errs.append(str(e)))
        await g.goto(B + '#login'); await g.wait_for_selector('#dyn input[type=password]')   # the page has started
        await g.wait_for_function("window.STEM&&STEM.state&&STEM.state.labs&&STEM.store&&STEM.store.signIn('demo.platform','demo1234').then(()=>true,()=>false)", polling=250)   # the sample accounts arrive a moment after the page
        await g.evaluate("location.hash='dashboard'"); await g.wait_for_selector('.nexta b'); await g.wait_for_selector('.itemrow'); await g.wait_for_timeout(400)
        n = await g.evaluate("[document.querySelectorAll('.itemrow').length, [...document.querySelectorAll('.itemrow b')].filter(x=>x.textContent.endsWith('/0')).length, document.querySelectorAll('.approvenote').length, document.querySelector('.nexta a').getAttribute('href')]")
        check('the home lists only labs somebody opened', 0 < n[0] <= 40 and n[1] == 0, n)
        check('accounts that wait are named once', not (n[2] and n[3] == '#my/admin/users'), n)
        await g.evaluate("sessionStorage.setItem('dscAdminTab','labs');location.hash='admin'"); await g.wait_for_selector('.labq')
        opened = "[...document.querySelectorAll('.lgroup')].filter(d=>d.open).map(d=>d.dataset.s)"
        rows = "[...document.querySelectorAll('.lgroup:not([hidden]) tbody tr')].filter(r=>r.getClientRects().length).map(r=>r.querySelector('b').textContent)"
        check('the subjects start folded', await g.evaluate(opened) == [])
        await g.click('.lgroup[data-s=physics] summary'); await g.fill('.labq', 'TITRATION')
        check('searching opens the subject with the match', await g.evaluate(rows) == ['Acid–base titration'], await g.evaluate(rows))
        await g.locator('.lgroup:not([hidden]) .tg').locator('visible=true').first.click(); await g.wait_for_function("[...document.querySelectorAll('.lgroup small')].some(x=>x.textContent.includes('1 hidden'))")
        check('the search stays after a lab is hidden', await g.input_value('.labq') == 'titration' and await g.evaluate(rows) == ['Acid–base titration'], await g.evaluate(rows))
        await g.fill('.labq', 'zzzz'); check('no match says so', await g.is_visible('.nolab') and await g.evaluate(rows) == [])
        await g.fill('.labq', ''); check('emptying the search brings back the list as it was', await g.evaluate(opened) == ['physics'], await g.evaluate(opened))
        check('no page errors', not errs, errs[:3]); await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All admin labs checks passed'); raise SystemExit(1 if fails else 0)
asyncio.run(main())
