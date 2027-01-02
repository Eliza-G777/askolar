"""Reports on shown solutions (demo store): a solver reports, a stranger cannot, the organizer takes it down, and it is no longer shown.
    BRANA_URL=http://localhost:8080/ python apps/web/tests/e2e/regression_reports.py [folder for pictures]"""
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
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/new', '.cedit'); await g.check('.cedit input[value=code]'); await g.fill('.cedit [name=title]', 'Report week'); await g.click('.cedit .btn.y'); await g.wait_for_function("() => /organize\\/[0-9a-z-]{8,}/.test(STEM.at.hash)", timeout=15000)
        cid = (await g.evaluate('STEM.at.hash')).split('/')[3]
        await g.evaluate("""id => STEM.arenaKit().then(() => { const S = STEM.store._arena.S, d = S.db(), u = n => d.users.find(x => x.username === n).id; d.arena_problems = d.arena_problems || []; d.arena_submissions = d.arena_submissions || [];
          d.arena_problems.push({ id: 'rp-x', competition_id: id, level: 1, topic: '', position: 0, points: 100, title: 'Report test', body: {} });
          [['demo.liya', true], ['demo.natnael', false]].forEach(([n, sh]) => d.arena_submissions.push({ id: 'sub-' + n, problem_id: 'rp-x', competition_id: id, user_id: u(n), lang: 'python', code: 'print(1)', passed: 3, total: 3, accepted: true, shared: sh, facts: {}, ai_note: '', created_at: new Date().toISOString() })); S.save(); })""", cid)
        await as_('demo.natnael')
        r = await g.evaluate("() => STEM.arenaKit().then(() => STEM.store._arena.S && STEM.arenaCodeStore().reportSolution('sub-demo.liya', 'x')).then(() => 'sent', e => e.message)"); check('few words' in r, 'a report needs a reason', r)
        r = await g.evaluate("() => STEM.arenaCodeStore().reportSolution('sub-demo.natnael', 'my own thing').then(() => 'sent', e => e.message)"); check('not shown' in r or 'own' in r, 'a solution that is not shown cannot be reported', r)
        r = await g.evaluate("() => STEM.arenaCodeStore().reportSolution('sub-demo.liya', 'It has rude words in a comment').then(() => 'sent', e => e.message)"); check(r == 'sent', 'a solver reports a shown solution', r)
        await as_('demo.tigist'); r = await g.evaluate("() => STEM.arenaKit().then(() => STEM.arenaCodeStore().reportSolution('sub-demo.liya', 'I am a stranger')).then(() => 'sent', e => e.message)"); check('solved' in r or 'not' in r, 'somebody who did not solve it cannot report', r)
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/' + cid + '/setup', '.aerep .aerdown'); check('rude words' in await T('.aerep summary'), 'the organizer sees the report', await T('.aeq')); await shot('reports-pc')
        await g.click('.aerep summary'); await g.click('.aerep .aerdown'); await g.wait_for_function("() => !document.querySelector('.aerep')", timeout=8000); check(True, 'the organizer takes it down')
        ok = await g.evaluate("() => STEM.arenaCodeStore().arenaSolutions('rp-x').then(l => l.length)"); check(ok == 0, 'it is no longer shown to anybody', ok)
        await b.close()
    print('ERRORS', errs); print('FAILED: ' + '; '.join(fails) if fails else 'REPORTS PASSED'); sys.exit(1 if fails or errs else 0)
asyncio.run(main())
