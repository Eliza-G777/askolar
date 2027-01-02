"""Data challenge (demo store): the organizer adds data and questions, a person downloads and runs Python on the data, sends answers, gets the open half at once, and has five tries a day.
    BRANA_URL=http://localhost:8080/ python apps/web/tests/e2e/regression_data.py [folder for pictures]"""
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); OUT = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('SHOTS', ''); fails = []; errs = []
def check(ok, what, more=''):
    print(('ok    ' if ok else 'FAIL  ') + what + ('' if ok else f'  [{str(more)[:500]}]'), flush=True)
    if not ok: fails.append(what)
STORY = 'I built a small water filter from sand, gravel and charcoal, and tested it with muddy water.'
CODE = '<h1 id=x>Hello</h1><script>document.getElementById("x").textContent = "Ran: " + (typeof localStorage) ; try { parent.document.title = "hacked"; } catch (e) {}; fetch("https://example.org/").catch(() => {});</script>'

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); c = await b.new_context(viewport={'width': 1280, 'height': 900}); g = await c.new_page(); g.on('pageerror', lambda e: errs.append(str(e)[:300]))
        await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current', timeout=40000)
        async def go(r, sel): await g.evaluate("r => { STEM.at.hash = r; }", r); await g.wait_for_selector(sel, state='attached', timeout=25000); await g.wait_for_timeout(300)
        async def as_(u, pw='demo1234'): await g.evaluate("a => STEM.store.signIn(a[0], a[1])", [u, pw]); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user', timeout=40000)
        T = lambda s='#dyn': g.evaluate("s => [...document.querySelectorAll(s)].map(x => x.innerText).join(' | ')", s)
        async def shot(n):
            if OUT: os.makedirs(OUT, exist_ok=True); await g.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/new', '.cedit'); await g.check('.cedit input[value=project]'); await g.fill('.cedit [name=title]', 'Talk week'); await g.click('.cedit .btn.y'); await g.wait_for_function("() => /organize\\/[0-9a-z-]{8,}/.test(STEM.at.hash)", timeout=15000)
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/new', '.cedit'); check(await g.locator('.cedit input[value=data]').count() == 1, 'the editor offers the data challenge'); await g.check('.cedit input[value=data]'); await g.fill('.cedit [name=title]', 'Rain data'); await g.click('.cedit .btn.y'); await g.wait_for_function("() => /organize\\/[0-9a-z-]{8,}/.test(STEM.at.hash)", timeout=15000)
        cid = (await g.evaluate('STEM.at.hash')).split('/')[3]; await go('my/challenges/organize/' + cid + '/setup', '.adfile'); await g.fill('.adfile .fc', 'day,mm\n1,3\n2,0\n3,12\n'); await g.fill('.adfile .fl', 'CC BY 4.0, made by us'); await g.check('.adfile .fp')
        for i in range(3): await g.click('.adaddq')
        rows = [('q1', 'Total rain?', 'number', 'open', '15'), ('q2', 'Wettest day?', 'number', 'open', '3'), ('q3', 'Dry days?', 'number', 'hidden', '1'), ('q4', 'Wettest day as a word?', 'text', 'hidden', 'day three')]
        for i, (qid, pr, k, h, a) in enumerate(rows):
            d = g.locator('.adq').nth(i); await d.locator('.qi').fill(qid); await d.locator('.qp').fill(pr); await d.locator('.qk').select_option(k); await d.locator('.qh').select_option(h); await d.locator('.qa').fill(a)
        await g.uncheck('.adfile .fp'); await g.click('.adsave'); await g.wait_for_function("() => document.querySelector('.adm2').textContent.length > 3"); check('real people' in await T('.adm2'), 'data without the real-people sentence is refused', await T('.adm2'))
        await g.check('.adfile .fp'); await g.fill('.adm', 'Sum the column, then count the zeros.'); await g.click('.adsave'); await g.wait_for_function("() => document.querySelector('.adm2').textContent === 'Saved'", timeout=8000); check(True, 'the organizer saves data, questions and the method')
        r = await g.evaluate("id => STEM.arenaKit().then(() => STEM.store.openRound(id)).then(() => 'open', e => e.message)", cid); check(r == 'open', 'the round opens', r)
        await as_('demo.natnael'); await go('competition/' + cid, '.cjoin'); await g.click('.cjoin'); await g.wait_for_selector('.cact a[href$="/data"]'); await g.click('.cact a[href$="/data"]'); await g.wait_for_selector('.adform', timeout=15000)
        check('CC BY 4.0' in await T('.adt') and 'real people' in await T('.adt'), 'the person sees the licence and the note about people'); check(await g.locator('.adform [data-id]').count() == 4 and 'hidden' not in (await T('.adform')).lower(), 'four questions, no halves shown', await T('.adform'))
        await g.click('.aded'); await g.wait_for_selector('.adpy:not([hidden])'); await g.fill('.adcode', 'import sys\nprint(len(sys.stdin.read().split()))'); await g.click('.adrun'); await g.wait_for_function("() => /\\d/.test(document.querySelector('.adout').textContent) && !/Running/.test(document.querySelector('.adout').textContent)", timeout=60000); check(True, 'Python runs on the data', await T('.adout'))
        await g.fill('[data-id=q1]', '15'); await g.fill('[data-id=q2]', '3'); await g.fill('[data-id=q3]', '9'); await g.fill('[data-id=q4]', 'no'); await g.click('.adsend'); await g.wait_for_function("() => /Open half/.test(document.querySelector('.adres').textContent)", timeout=8000); check('2 of 2' in await T('.adres') and 'score 100' in await T('.adres'), 'the open half is scored at once', await T('.adres'))
        await g.set_viewport_size({'width': 360, 'height': 740}); check(await g.evaluate("document.documentElement.scrollWidth - innerWidth") <= 0, 'the data page fits a phone'); await shot('data-ph')
        await g.evaluate("id => { const S = STEM.store._arena.S, d = S.db(); d.competitions.find(c => c.id === id).results_at = new Date().toISOString(); S.save(); }", cid)
        await go('competition/' + cid, '.cact'); await go('competition/' + cid + '/data', '.adform'); check('How it was solved' in await T('.adt'), 'the method shows after the results', await T('.adt'))
        await b.close()
    print('ERRORS', errs); print('FAILED: ' + '; '.join(fails) if fails else 'DATA PASSED'); sys.exit(1 if fails or errs else 0)
asyncio.run(main())
