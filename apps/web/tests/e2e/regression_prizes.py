"""Prizes and ranks (demo store): a money prize stays hidden until it is in place, small prizes show after the results, and the rank page starts with me.
    BRANA_URL=http://localhost:8080/ python apps/web/tests/e2e/regression_prizes.py [folder for pictures]"""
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
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/new', '.cedit'); await g.check('.cedit input[value=project]'); await g.fill('.cedit [name=title]', 'Prize week'); await g.click('.cedit .btn.y'); await g.wait_for_function("() => /organize\\/[0-9a-z-]{8,}/.test(STEM.at.hash)", timeout=15000)
        cid = (await g.evaluate('STEM.at.hash')).split('/')[3]; r = await g.evaluate("id => STEM.arenaKit().then(() => STEM.store.openRound(id)).then(() => STEM.store.savePrizes(id, [{ place: 1, title: 'Cash prize', details: '' }, { place: 2, title: 'Free lessons', details: '' }])).then(() => 'ok', e => e.message)", cid); check(r == 'ok', 'the round has two prizes', r)
        await go('my/challenges/organize/' + cid + '/setup', '.apgift'); check(await g.locator('.apgift').count() == 2, 'the organizer sees the kind of each prize')
        await g.select_option('.apgift[data-p="1"] .k', 'money'); await g.click('.apgift[data-p="1"] .apsave'); await g.wait_for_function("() => /Saved/.test(document.querySelector('.apgift[data-p=\"1\"] .apm').textContent)"); check(True, 'a money prize is saved, not in place yet')
        await g.evaluate("id => STEM.store.competitionExtra && 0", cid)
        await as_('demo.liya'); await go('competition/' + cid, '.cact'); t = await g.evaluate("document.body.textContent"); check('Cash prize' not in t and 'Free lessons' in t, 'the public sees the other prize, not the money prize', t[:300])
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/' + cid + '/setup', '.apgift'); await g.check('.apgift[data-p="1"] .ip'); await g.click('.apgift[data-p="1"] .apsave'); await g.wait_for_timeout(500)
        await as_('demo.liya'); await go('competition/' + cid, '.cact'); t = await g.evaluate("document.body.textContent"); check('Cash prize' in t, 'the money prize shows when it is in place', t[:300])
        await go('competition/' + cid, '.cjoin'); await g.click('.cjoin'); await g.wait_for_timeout(600)
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/' + cid + '/setup', '.apx'); await g.click('.apx[data-k="explanation"] .apgive'); await g.wait_for_function("() => /Given/.test(document.querySelector('.apx[data-k=\"explanation\"] .apm').textContent)", timeout=8000); check(True, 'a small prize is given to somebody who took part')
        await g.evaluate("id => { const S = STEM.store._arena.S, d = S.db(); d.competitions.find(c => c.id === id).results_at = new Date().toISOString(); S.save(); }", cid)
        await as_('demo.natnael'); await go('competition/' + cid, '.cact'); await g.wait_for_selector('.apz li', timeout=10000); check('Best explanation' in await T('.apz li'), 'everybody reads the small prize after the results', await T('.apz'))
        await go('rank', '.rk'); check('Bronze' in await T('.rk') and await g.get_attribute('.tabs [data-k=me]', 'aria-pressed') == 'true', 'the rank page starts with bronze and the view of me', await T('.apz'))
        await g.click('.tabs [data-k=top]'); await g.wait_for_timeout(500); check(await g.get_attribute('.tabs [data-k=top]', 'aria-pressed') == 'true' and 'You' in await T('.list'), 'the top view works', await T('.list'))
        await g.set_viewport_size({'width': 360, 'height': 740}); await go('rank', '.rk'); check(await g.evaluate("document.documentElement.scrollWidth - innerWidth") <= 0, 'the rank page fits a phone'); await shot('rank-ph')
        await b.close()
    print('ERRORS', errs); print('FAILED: ' + '; '.join(fails) if fails else 'PRIZES PASSED'); sys.exit(1 if fails or errs else 0)
asyncio.run(main())
