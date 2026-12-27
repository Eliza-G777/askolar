"""Competitions, phase 12: teams with a code, one clock and one hand-in for a team, rounds, frozen results and
certificates (demo store, which copies the database rules; those are in backend/tests/sql/competitions_test.sql).
    python3 apps/web/tests/e2e/regression_competitions.py
"""
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
OUT = os.environ.get('BRANA_SHOTS', '')
fails = []
def check(ok, label):
    print(('ok   ' if ok else 'FAIL ') + label)
    if not ok: fails.append(label)

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 1280, 'height': 900})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=900): await pg.goto(B + '#home'); await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        async def as_(u, pw): await pg.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)"); await pg.wait_for_timeout(600)
        call = lambda js: pg.evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined ? 'done' : r, e => 'ERR ' + e.message)")
        raw = lambda js: pg.evaluate("(() => { const d = JSON.parse(localStorage.dscDemoDB_v8); " + js + " localStorage.dscDemoDB_v8 = JSON.stringify(d); })()")
        async def shot(n):
            if OUT: await pg.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        await raw("[['u-a','anna','Anna Bekele'],['u-b','beza','Beza Alemu'],['u-c','caleb','Caleb Girma']].forEach(([id, username, full_name]) => d.users.push({ id, username, password: 'pass12345', full_name, role: 'student', grade: 'Grade 10', created_at: new Date().toISOString() }));")
        await pg.reload(); await pg.wait_for_timeout(1200)

        # ---------- The organizer makes a team quiz and a second round ----------
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/new', 1200)
        await pg.fill('.cedit [name=title]', 'Team cup'); await pg.fill('.cedit [name=team_max]', '2')
        await pg.fill('.qblock .qp', '2 + 2?'); await pg.locator('.qo').nth(0).fill('3'); await pg.locator('.qo').nth(1).fill('4'); await pg.locator('.qc').nth(1).check()
        await pg.select_option('.cedit [name=status]', 'published'); await pg.click('.cedit button.btn.y'); await pg.wait_for_timeout(1000)
        c1 = await pg.evaluate("STEM.store.listCompetitions().then(l => l.find(c => c.title === 'Team cup').id)")
        await go(f'my/challenges/organize/{c1}/entries'); await shot('comp_steps')
        check(await pg.locator('.csteps li').count() == 4 and await pg.locator('.cpublish').count() == 0, 'the organizer sees the steps; results wait until the end')
        await pg.click('a[href$="/organize/new/' + c1 + '"]'); await pg.wait_for_timeout(1000)
        check('After “Team cup”' in await text() and await pg.locator('.cedit [name=team_max]').is_disabled(), 'a next round has the same teams')
        await pg.fill('.cedit [name=title]', 'Team cup final'); await pg.check('.cedit [name=kind][value=project]'); await pg.select_option('.cedit [name=status]', 'published'); await pg.click('.cedit button.btn.y'); await pg.wait_for_timeout(1000)
        c2 = await pg.evaluate("STEM.store.listCompetitions().then(l => l.find(c => c.title === 'Team cup final').id)")
        check('cannot compete' in str(await call(f"STEM.store.createTeam('{c1}', 'Mine')")), 'an organizer cannot compete')

        # ---------- Teams ----------
        await as_('anna', 'pass12345'); await go('competitions')
        check('Team cup final' not in await text('.clist'), 'a later round is not in the list')
        await go('competition/' + c1); check(await pg.locator('.crounds li').count() == 2, 'the page shows the rounds')
        await pg.fill('.ctnew [name=name]', 'The Atoms'); await pg.click('.ctnew .btn'); await pg.wait_for_timeout(900)
        code = await text('.tcode'); check(len(code) == 8 and 'Captain' in await text('.cteam'), 'making a team gives a code'); await shot('comp_team')
        check('round before' in str(await call(f"STEM.store.createTeam('{c2}', 'Shortcut')")), 'nobody joins the final directly')
        check(await call(f"STEM.store.competitionQuestions('{c1}')") == [], 'no question before the clock starts')
        await as_('beza', 'pass12345'); await go('competition/' + c1)
        await pg.fill('.ctjoin [name=code]', 'NOPE'); await pg.click('.ctjoin .btn'); await pg.wait_for_timeout(300); check('No team has this code' in await text('.ctjoin'), 'a wrong code')
        await pg.fill('.ctjoin [name=code]', code.lower()); await pg.click('.ctjoin .btn'); await pg.wait_for_timeout(900)
        check('Anna' in await text('.cteam') and 'Beza' in await text('.cteam') and 'captain' in (await text('.cact')).lower(), 'joining with the code')
        check('captain' in str(await call(f"STEM.store.startCompetition('{c1}')")), 'a member cannot start the clock')
        await as_('caleb', 'pass12345'); check('full' in str(await call(f"STEM.store.joinTeam('{code}')")), 'a full team')
        await call(f"STEM.store.createTeam('{c1}', 'Solo')")

        # ---------- One clock, one hand-in ----------
        await as_('anna', 'pass12345'); await go(f'competition/{c1}/play', 1000)
        check('leave' in str(await call(f"STEM.store.leaveCompetition('{c1}')")), 'nobody leaves to get a new clock')
        await as_('beza', 'pass12345'); await go(f'competition/{c1}/play', 1000)
        check(await pg.locator('.qopt').count() == 2 and await pg.locator('.qsend').count() == 0, 'a member reads the open questions but cannot hand in')
        await as_('anna', 'pass12345'); await go(f'competition/{c1}/play', 1000); await pg.locator('.qopt').nth(1).click(); await pg.wait_for_timeout(150)
        await pg.reload(); await pg.wait_for_selector('.qopt'); check(await pg.locator('.qopt.on').count() == 1, 'an answer is still there after the page was closed')
        await pg.evaluate("() => { const s = STEM.store; s._send = s.submitCompetition; s.submitCompetition = () => Promise.reject(new TypeError('Failed to fetch')); }"); await pg.click('.qsend'); await pg.wait_for_timeout(400)
        t = await pg.inner_text('.qcard'); check('No connection' in t and 'kept on this device' in t and await pg.locator('.qopt.on').count() == 1, 'a hand-in that did not arrive says so and keeps the answers')
        await pg.evaluate("() => { STEM.store.submitCompetition = STEM.store._send; }"); await pg.click('.qsend'); await pg.wait_for_timeout(800)
        check('You scored' in await text('.qresult'), 'the captain hands in')
        await as_('caleb', 'pass12345'); await call(f"STEM.store.startCompetition('{c1}')"); await call(f"STEM.store.submitCompetition('{c1}', {{}})")
        await as_('beza', 'pass12345'); await go('competition/' + c1)
        check('Your score' in await text('.cact') and await pg.locator('.cb[data-b=teams] .kboard li').count() == 2 and 'The Atoms' in await text('.kboard li.me'), 'the team is one line on the board and its member has the score')

        # ---------- Results, the next round ----------
        await as_('elizabeth', 'admin123')
        check('can still hand in' in str(await call(f"STEM.store.finishCompetition('{c1}')")), 'no results while people can hand in')
        check('can no longer change' in str(await call(f"STEM.store.getCompetition('{c1}').then(c => STEM.store.saveCompetition(c, [{{ prompt: 'x', options: ['a', 'b'], correct: 0 }}]))")), 'questions are locked once someone started')
        await raw(f"const c = d.competitions.find(x => x.id === '{c1}'); c.starts_at = new Date(Date.now() - 9e7).toISOString(); c.ends_at = new Date(Date.now() - 36e5).toISOString(); d.competitions.find(x => x.id === '{c2}').starts_at = new Date(Date.now() - 18e5).toISOString();")
        await pg.reload(); await pg.wait_for_timeout(1200); await go(f'my/challenges/organize/{c1}/entries')
        check('Anna Bekele, Beza Alemu' in await text('.ebox'), 'entries list a team once')
        await pg.click('.cpublish'); await pg.click('.modal .yes'); await pg.wait_for_timeout(900)
        await pg.fill('.cadv [name=top]', '1'); await pg.click('.cadv .btn'); await pg.wait_for_timeout(900)
        await as_('caleb', 'pass12345'); check(await call(f"STEM.store.myCompetitionEntry('{c2}')") is None, 'the others stay behind')
        await as_('beza', 'pass12345')
        check(await pg.evaluate("STEM.store.listNotifications(30).then(l => ['competition.results', 'competition.advanced'].every(k => l.some(n => n.kind === k)))"), 'the team hears the results and that it goes on')

        # ---------- The final and certificates ----------
        await as_('anna', 'pass12345'); await go('competition/' + c2); await pg.fill('.cproj [name=link]', 'https://example.org/x'); await pg.click('.cproj .btn'); await pg.wait_for_timeout(800)
        await as_('elizabeth', 'admin123'); await raw(f"d.competitions.find(x => x.id === '{c2}').ends_at = new Date(Date.now() - 6e4).toISOString();"); await pg.reload(); await pg.wait_for_timeout(1200); await go(f'my/challenges/organize/{c2}/entries')
        check(await pg.locator('.cpublish').is_disabled(), 'results wait for the judging')
        await pg.fill('.jform [name=score]', '88'); await pg.click('.jform .btn'); await pg.wait_for_timeout(400); await go(f'my/challenges/organize/{c2}/entries'); await pg.click('.cpublish'); await pg.click('.modal .yes'); await pg.wait_for_timeout(900)
        check(await pg.locator('.jform').count() == 0 and 'can no longer change' in str(await call(f"STEM.store.competitionEntries('{c2}').then(l => STEM.store.judgeEntry(l[0].id, 10))")), 'marks are frozen')
        check('Given' in await text('.csteps') and await pg.locator('.ccert').count() == 0, 'publishing the last round gives the certificates in the same step'); await shot('comp_done')
        await as_('beza', 'pass12345'); await go('certificates', 1000)
        check('Prize winner' in await text() and 'Team cup' in await text(), 'a team member has the certificate')
        await pg.click('.certchip'); await pg.wait_for_timeout(800); t = await text('.certificate')
        check('First place' in t and 'The Atoms' in t, 'it names the place and the team'); await shot('comp_cert')
        cert = await pg.evaluate("STEM.store.myCertificates().then(l => l[0].code)")
        for r in ('my/space', 'my/labs', 'dashboard'): await go(r, 900)
        await as_('caleb', 'pass12345'); check(await pg.evaluate("STEM.store.myCertificates().then(l => l.length === 1 && l[0].level === 1 && l[0].place === null)"), 'someone from round one gets one for taking part')
        await pg.evaluate("STEM.store.signOut().then(() => 1)"); await go('verify-' + cert, 1000)
        check('Valid certificate' in await text('.vres') and 'Team cup' in await text('.vres'), 'anyone can check it')
        await as_('anna', 'pass12345'); await pg.set_viewport_size({'width': 360, 'height': 740})
        for r in [f'competition/{c1}', f'competition/{c2}', 'competitions', 'certificates']:
            await go(r, 700); w = await pg.evaluate("document.documentElement.scrollWidth"); check(w <= 361, f'{r[:14]} fits a phone ({w}px)')
        check(not errs, f'no script errors {errs[:3]}')
        await br.close()
    print('\nAll competition checks passed' if not fails else f'\n{len(fails)} failed: {fails}')
    sys.exit(1 if fails else 0)

asyncio.run(main())
