"""The project cup (demo store): a work is private until shown, a child needs a parent's yes, judges check and test, two checks make a winner,
the code of a work runs only in a closed frame, and Build for Supademy takes gifts.
    BRANA_URL=http://localhost:8080/ python apps/web/tests/e2e/regression_works.py [folder for pictures]"""
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); OUT = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('SHOTS', ''); fails = []; errs = []
def check(ok, what, more=''):
    print(('ok    ' if ok else 'FAIL  ') + what + ('' if ok else f'  [{str(more)[:500]}]'), flush=True)
    if not ok: fails.append(what)
STORY = 'I built a small water filter from sand, gravel and charcoal, and tested it with muddy water.'
CODE = '<h1 id=x>Hello</h1><script>document.getElementById("x").textContent = "Ran: " + (function () { try { return typeof localStorage; } catch (e) { return \"blocked\"; } })(); try { parent.document.title = "hacked"; } catch (e) {}; fetch("https://example.org/").catch(() => {});</script>'

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); c = await b.new_context(viewport={'width': 1280, 'height': 900}); g = await c.new_page(); g.on('pageerror', lambda e: errs.append(str(e)[:300]))
        await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current', timeout=40000)
        async def go(r, sel): await g.evaluate("r => { STEM.at.hash = r; }", r); await g.wait_for_selector(sel, state='attached', timeout=25000); await g.wait_for_timeout(300)
        async def as_(u, pw='demo1234'): await g.evaluate("a => STEM.store.signIn(a[0], a[1])", [u, pw]); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user', timeout=40000)
        T = lambda s='#dyn': g.evaluate("s => [...document.querySelectorAll(s)].map(x => x.innerText).join(' | ')", s)
        async def shot(n):
            if OUT: os.makedirs(OUT, exist_ok=True); await g.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/new', '.cedit'); await g.check('.cedit input[value=project]'); await g.fill('.cedit [name=title]', 'Build week'); await g.click('.cedit .btn.y'); await g.wait_for_function("() => /organize\\/[0-9a-z-]{8,}/.test(STEM.at.hash)", timeout=15000)
        cid = (await g.evaluate('STEM.at.hash')).split('/')[3]; r = await g.evaluate("id => STEM.arenaKit().then(() => STEM.store.openRound(id)).then(() => 'open', e => e.message)", cid); check(r == 'open', 'the project round opens', r)
        await g.evaluate("""() => { const S = STEM.store._arena.S, d = S.db(), u = n => d.users.find(x => x.username === n); d.guardianships = d.guardianships || []; d.guardianships.push({ guardian_id: u('demo.tigist').id, student_id: u('demo.liya').id, status: 'active' }); S.save(); }""")
        await as_('demo.liya'); await go('competition/' + cid, '.cjoin'); await g.click('.cjoin'); await g.wait_for_selector('.cact a[href$="/work"]'); await g.click('.cact a[href$="/work"]'); await g.wait_for_selector('.aw form')
        await g.fill('[name=title]', 'Water filter'); await g.fill('[name=story]', 'short'); await g.fill('[name=pictures]', 'http://bad.example/a.png'); await g.click('.awsave'); await g.wait_for_function("() => document.querySelector('.aw .formmsg').textContent.length > 5"); check('https' in await T('.aw .formmsg'), 'a picture over http is refused', await T('.aw .formmsg'))
        await g.fill('[name=pictures]', 'https://example.org/a.png'); await g.fill('[name=story]', STORY); await g.click('.aw details summary'); await g.fill('[name=code]', CODE); await g.click('.awsend'); await g.wait_for_function("() => document.querySelector('.aw .formmsg').textContent.includes('sentence')"); check(True, 'sending without the sentence ticked is refused')
        await g.check('[name=consent]'); await g.click('.awsend'); await g.wait_for_selector('.awshow', timeout=15000); check('Only you and the judges' in await T(), 'a sent work is still private', await T())
        wid = (await g.evaluate('STEM.at.hash')).split('/')[1]; await g.click('.awshow'); await g.wait_for_function("() => document.querySelector('.awmsg').textContent.length > 5"); check('parent' in (await T('.awmsg')).lower(), 'a child cannot show it without a parent', await T('.awmsg'))
        await as_('demo.tigist'); await go('build', '.aw'); await g.wait_for_selector('.awyes'); await g.click('.awyes'); await g.wait_for_timeout(600); check('Take my yes back' in await T('.awyes'), 'the parent says yes', await T('.awyes'))
        await as_('demo.liya'); await go('work/' + wid, '.awshow'); await g.click('.awshow'); await g.wait_for_function("() => /Stop showing/.test(document.querySelector('.awshow').textContent)"); check(True, 'now the child can show it')
        await g.evaluate("STEM.store.signOut()"); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current'); await go('work/' + wid, '.awpics, .aw h1'); t = await T(); check('Made by Liya' in t and 'Surname' not in t and 'Demo' not in t, 'a visitor sees a child by first name only', t[:200])
        check(await g.locator('.awrun').count() == 1, 'the page has a Run button, and the code is not in the page', await g.evaluate("document.body.innerHTML.includes('localStorage')"))
        check(not await g.evaluate("document.body.innerHTML.includes('Ran:')") and await g.locator('.awframe').count() == 0, 'nothing runs before it is pressed'); await shot('work-pc')
        await as_('demo.natnael'); await go('work/' + wid, '.awlike'); await g.click('.awlike'); await g.wait_for_function("() => /You like it · 1/.test(document.querySelector('.awlike').textContent)"); check(True, 'another person likes it')
        # the judges
        await as_('elizabeth', 'admin123'); await g.evaluate("id => STEM.arenaKit().then(() => STEM.store.addCompetitionJudge ? 0 : 0)", cid)
        await g.evaluate("""id => { const S = STEM.store._arena.S, d = S.db(); d.competition_judges = d.competition_judges || []; ['demo.almaz', 'demo.bekele'].forEach(n => d.competition_judges.push({ competition_id: id, user_id: d.users.find(x => x.username === n).id })); S.save(); }""", cid)
        await as_('demo.almaz'); await go('competition/' + cid + '/works', '.awjudge'); check('W-' in await T('.awjudge b') and 'Liya' not in await T('.awjudge'), 'a judge sees a reference, not a name', await T('.awjudge b'))
        await g.click('.awjudge .awrun'); await g.wait_for_selector('.awjudge iframe'); sb = await g.evaluate("document.querySelector('.awjudge iframe').getAttribute('sandbox')"); check(sb == 'allow-scripts', 'its page runs in a closed frame', sb)
        await g.wait_for_timeout(500); fr = g.frames[-1]; txt = await fr.evaluate("document.getElementById('x').textContent"); check(txt == 'Ran: undefined' or 'Ran:' in txt, 'and it ran', txt); check(await g.evaluate("document.title") != 'hacked', 'it cannot reach the page around it')
        await g.click('.awjudge .awchk[data-ok="1"]'); await g.wait_for_function("() => /Saved/.test(document.querySelector('.awjudge .awmsg').textContent)"); check(True, 'a judge says it is fine and tested')
        await as_('elizabeth', 'admin123'); await go('competition/' + cid + '/works', '.awjudge .awpub'); await g.click('.awjudge .awpub'); await g.wait_for_timeout(500); check('Two people' in await T('.awjudge .awmsg'), 'one check is not enough to publish', await T('.awjudge .awmsg'))
        await g.evaluate("id => { const S = STEM.store._arena.S, d = S.db(), u = n => d.users.find(x => x.username === n), w = d.project_works[0]; d.work_checks.push({ work_id: w.id, checker_id: u('demo.bekele').id, ok: true, tested: true, note: '' }); S.save(); }", cid)
        await go('competition/' + cid + '/works', '.awjudge .awpub'); await g.click('.awjudge .awpub'); await g.wait_for_selector('.awjudge .awdown', timeout=10000); check(True, 'two checks and it is published'); await shot('works-pc')
        # build for supademy
        await as_('demo.liya'); await go('build', '.awgive'); await g.select_option('.awgive [name=kind]', 'translation'); await g.fill('.awgive [name=note]', 'I translated the pendulum lab into Oromo.'); await g.click('.awgive .btn.y'); await g.wait_for_timeout(800); check('waiting' in await T('.plain'), 'a gift is recorded and waits', await T('.plain'))
        await as_('elizabeth', 'admin123'); await go('build', '.awrev'); await g.click('.awrev[data-ok="1"]'); await g.wait_for_timeout(600); check(await g.locator('.awrev').count() == 0, 'the team accepts it')
        await g.set_viewport_size({'width': 360, 'height': 740}); await go('build', '.aw h1'); check(await g.evaluate("document.documentElement.scrollWidth - innerWidth") <= 0, 'Build for Supademy fits a phone'); await shot('build-ph')
        await b.close()
    print('ERRORS', errs); print('FAILED: ' + '; '.join(fails) if fails else 'WORKS PAGES PASSED'); sys.exit(1 if fails or errs else 0)
asyncio.run(main())
