"""Fair play (demo store): a round with the talk rule, planning by the organizer, a child's talk needs an adult, an objection, the organizer decides.
    BRANA_URL=http://localhost:8080/ python apps/web/tests/e2e/regression_talks.py [folder for pictures]"""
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
        cid = (await g.evaluate('STEM.at.hash')).split('/')[3]; r = await g.evaluate("id => STEM.arenaKit().then(() => STEM.store.openRound(id)).then(() => 'open', e => e.message)", cid); check(r == 'open', 'the round opens', r)
        await go('my/challenges/organize/' + cid + '/setup', '.atkon'); await g.check('.atkon'); await g.wait_for_timeout(500); check(await g.evaluate("id => STEM.store.talkRule(id)", cid), 'the organizer turns the talk rule on')
        await g.evaluate("""id => { const S = STEM.store._arena.S, d = S.db(), u = n => d.users.find(x => x.username === n); d.guardianships = d.guardianships || []; d.guardianships.push({ guardian_id: u('demo.tigist').id, student_id: u('demo.liya').id, status: 'active' }); d.competition_judges = d.competition_judges || []; ['demo.almaz', 'demo.bekele'].forEach(n => d.competition_judges.push({ competition_id: id, user_id: u(n).id })); S.save(); }""", cid)
        await as_('demo.liya'); await go('competition/' + cid, '.cjoin'); await g.click('.cjoin'); await g.wait_for_selector('.atk', timeout=15000); check('five-minute talk' in await T('.atk'), 'a person who entered reads about the talk', await T('.atk')); check('No talk is planned' in await T('.atk'), 'and that none is planned yet')
        await as_('elizabeth', 'admin123'); await go('competition/' + cid, '.atkplan'); await g.click('.atkplan .btn'); await g.wait_for_selector('.atk li', timeout=10000); check('Planned' in await T('.atk li'), 'the organizer plans the talk with two judges', await T('.atk'))
        await as_('demo.almaz'); await go('competition/' + cid, '.atkrec'); await g.select_option('.atkrec .re', 'pass'); await g.click('.atkrec .btn'); await g.wait_for_function("() => document.querySelector('.atkrec .formmsg') ? document.querySelector('.atkrec .formmsg').textContent.length > 5 : false", timeout=8000); check('parent or teacher' in (await T('.atkrec .formmsg')).lower(), 'a child\'s talk cannot be written down without the adult', await T('.atkrec .formmsg'))
        await g.fill('.atkrec .ad', 'Mrs Tigist, teacher'); await g.click('.atkrec .btn'); await g.wait_for_function("() => /Went well/.test(document.querySelector('.atk li').innerText)", timeout=8000); check(True, 'with the adult named it is written down')
        await as_('demo.liya'); await go('competition/' + cid, '.atko'); await g.fill('.atko textarea', 'no'); await g.click('.atko .btn'); await g.wait_for_function("() => document.querySelector('.atko .formmsg').textContent.length > 5", timeout=8000); check('few words' in await T('.atko .formmsg'), 'an objection needs a few words', await T('.atko .formmsg'))
        await g.fill('.atko textarea', 'I was ill that day and could not think well.'); await g.click('.atko .btn'); await g.wait_for_function("() => /The organizers will look/.test(document.querySelector('.atk').innerText)", timeout=8000); check(True, 'the child can say they do not agree'); await shot('talks-pc')
        await as_('demo.almaz'); await go('competition/' + cid, '.atk li'); check(await g.locator('.atkres').count() == 0, 'a judge of the talk cannot decide about the objection')
        await as_('elizabeth', 'admin123'); await go('competition/' + cid, '.atkres'); await g.select_option('.atkres .re', 'again'); await g.click('.atkres .btn'); await g.wait_for_function("() => /Planned/.test(document.querySelector('.atk li').innerText)", timeout=8000); check(True, 'the organizer decides: hold it again')
        await g.set_viewport_size({'width': 360, 'height': 740}); await go('competition/' + cid, '.atk'); check(await g.evaluate("document.documentElement.scrollWidth - innerWidth") <= 0, 'the talks fit a phone'); await shot('talks-ph')
        await b.close()
    print('ERRORS', errs); print('FAILED: ' + '; '.join(fails) if fails else 'TALKS PASSED'); sys.exit(1 if fails or errs else 0)
asyncio.run(main())
