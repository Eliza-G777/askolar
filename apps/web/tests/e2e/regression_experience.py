"""Supademy 2.0b and 2.0c: role home pages, the Journey, activities with steps (built, done, marked) and the AI helper (demo store).
    python3 apps/web/tests/e2e/regression_experience.py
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
        pg = await br.new_page(viewport={'width': 1366, 'height': 900})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=1300): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600)
        async def login(u, pw, t=2000):
            await go('login', 700); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(t)
        async def shot(name):
            if OUT: await pg.screenshot(path=os.path.join(OUT, name + '.png'), full_page=True)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- Student home and Journey ----------
        await login('abebe', 'student123')
        check(pg.url.endswith('#dashboard') and await pg.locator('.hhero').count() == 1, 'a student lands on their own home')
        check('Pick up where you left off' in await pg.inner_text('.hhero'), 'the hero says where to pick up')
        check(await pg.locator('.hqs a').count() >= 6 and await pg.locator('.ccont').count() >= 1, 'shortcuts and continue cards')
        check(await pg.locator('.htable a').count() >= 1 and await pg.locator('.hbars button').count() == 7, 'what is coming up, and the week in bars')
        await pg.click('.htabs [data-tab=win]'); check(await pg.locator('#hp-win').is_visible() and not await pg.locator('#hp-todo').is_visible(), 'the panel changes with its tabs')
        await pg.click('.hbars [data-day="6"]'); check((await pg.inner_text('.hday')).strip() != '', 'a tap on a day says what was done')
        # shortcuts: each person's own
        await pg.click('.hq [data-edit]'); n0 = await pg.locator('.hqs li').count(); await pg.locator('.hqs [data-off]').last.click(); await pg.click('.hqadd [data-add="#certificates"]'); await pg.click('.hq [data-edit]')
        check(await pg.locator('.hqs li').count() == n0 and await pg.locator('.hqs a[href="#certificates"]').count() == 1, 'a shortcut can be removed and another added')
        await pg.reload(); await pg.wait_for_selector('.hqs a'); check(await pg.locator('.hqs a[href="#certificates"]').count() == 1, 'and they stay after a reload')
        await go('my/home/journey', 1600)
        check(await pg.locator('.jline .tdot').count() >= 3 and await pg.locator('.jskills li').count() >= 3, 'the Journey draws the steps and skills')
        await shot('journey')
        aid = await pg.evaluate("STEM.studentWork().then(w => (w.out.find(x => x.href.startsWith('#assignment-')) || {}).href.slice(12))")
        await logout()

        # ---------- Teacher: home, then builds an activity ----------
        await login('teacher', 'teacher123')
        await go('dashboard', 1500)
        check(await pg.locator('.hhero.teach').count() == 1 and await pg.locator('.hrail .hcard').count() == 1 and await pg.locator('.hpick b').count() == 1 and await pg.locator('.hqs a[href="#classes"]').count() == 1, 'a teacher has a home made for teaching')
        await go('assignment-' + aid, 1500)
        check(await pg.locator('.actbuild').count() == 1, 'the assignment page has the activity builder')
        await pg.click('.abaddb[data-k="read"]'); await pg.fill('.abstep .at', 'Why it matters'); await pg.fill('.abstep .ab', 'Electricity powers **everything**.')
        await pg.click('.abaddb[data-k="lab"]')
        await pg.click('.abaddb[data-k="quiz"]')
        q = pg.locator('.abstep[data-k="quiz"]')
        await q.locator('.aq').fill('Unit of current?')
        for k, v in enumerate(['Volt', 'Ampere', 'Ohm', 'Watt']): await q.locator('.ao').nth(k).fill(v)
        await q.locator('.ac').nth(1).check()
        await pg.click('.absave'); await pg.wait_for_timeout(900)
        steps = await pg.evaluate(f"STEM.store.getAssignment('{aid}').then(d => d.assignment.steps.map(s => s.kind).join(','))")
        check(steps == 'read,lab,quiz', 'the activity is saved with three steps: ' + steps)
        await shot('builder')
        await logout()

        # ---------- Student: one flow, then hand in ----------
        await login('abebe', 'student123')
        await go('assignment-' + aid, 1500)
        check(await pg.locator('.actline li').count() == 4 and await pg.locator('.actcard').count() == 1, 'the student sees the steps on a line')
        check('everything' in await pg.inner_text('.actcard'), 'step one: the reading')
        await pg.click('.anext'); await pg.wait_for_timeout(400)
        check(await pg.locator('.actlab').count() == 1, 'step two: the lab')
        await pg.click('.anext'); await pg.wait_for_timeout(400)
        await pg.locator('.actq label').nth(1).click(); await pg.wait_for_timeout(150)
        await pg.click('.anext'); await pg.wait_for_timeout(400)
        await pg.fill('.actans', 'The bulb got brighter with more cells.')
        await pg.click('.asend'); await pg.wait_for_timeout(1500)
        r = await pg.evaluate(f"STEM.store.mySubmissions().then(l => {{ const s = l.find(x => x.assignment_id === '{aid}'); return s ? [s.auto_score, s.auto_max, s.steps_done] : null; }})")
        check(r and r[0] == 1 and r[1] == 1 and r[2].get('0') is True, 'the quiz is marked and the steps are recorded')
        await pg.click('.aihelp'); await pg.wait_for_timeout(500)
        check(await pg.locator('aside.tutor:not([hidden])').count() == 1, 'the AI helper opens with this step')
        await shot('activity_student')
        await logout()

        # ---------- Teacher confirms the mark ----------
        await login('teacher', 'teacher123')
        await go('assignment-' + aid, 1600)
        card = pg.locator('.subcard', has=pg.locator('.useauto'))
        check(await card.count() >= 1 and 'Quiz 1/1' in await card.first.inner_text(), 'the teacher sees the automatic part')
        await card.first.locator('.useauto').click()
        check(await card.first.locator('.gv').input_value() != '', 'one click fills the grade')

        # phone check: the homes work on a small screen
        await pg.set_viewport_size({'width': 390, 'height': 800}); await go('dashboard', 1400)
        check(await pg.evaluate("document.documentElement.scrollWidth <= 392"), 'the teacher home fits a phone')
        check(not errs, 'no script errors' + (': ' + '; '.join(errs[:3]) if errs else ''))
        await br.close()
    if fails: print(f'\n{len(fails)} failed'); sys.exit(1)
    print('\nAll passed')

asyncio.run(main())
