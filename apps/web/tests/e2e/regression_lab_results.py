# Lab results saved to a lecture (lecture -> lab -> back to the lecture): the student saves what they found, sees only
# their own, and the course's teacher sees the class's. Demo mode. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
OUT = os.environ.get('SHOTS')


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            fails.append(m)

    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 380, 'height': 800})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))

        async def go(r, t=1500):
            await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)

        async def login(u, pw):
            await go('login', 700); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', pw)
            await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2000)

        async def logout():
            await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600)

        async def shot(name, full=True):
            if OUT:
                await pg.screenshot(path=os.path.join(OUT, name + '.png'), full_page=full)

        async def card():
            await pg.wait_for_selector('.labcard', timeout=8000)
            return await pg.inner_text('.labcard')

        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        await login('abebe', 'student123')
        cid = await pg.evaluate("STEM.store.listCourses().then(l => (l.find(c => c.code === 'PHYS 101') || {}).id)")
        lid = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.lessons.find(l => l.title === 'Velocity and acceleration').id)")

        # ---------- the lecture shows the student's saved result ----------
        await go(f'lesson-{cid}-{lid}', 2000)
        t = await card()
        check('Your lab result' in t and 'At 45°' in t and '40.8 m' in t, 'the lecture shows the saved result, with its readings')
        check(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth"), 'nothing runs off a 380 px phone')
        await shot('labres-lecture')

        # ---------- opened from the lecture, the lab can save what it shows ----------
        await pg.click('.lablink'); await pg.wait_for_timeout(2500)
        bar = pg.locator('.labfor')
        check(await bar.count() == 1 and 'Velocity and acceleration' in await bar.inner_text(), 'the lab says which lecture it is for')
        await bar.locator('button').click(); await pg.wait_for_selector('.labform')
        await shot('labres-dialog', False)
        check(await pg.locator('.labform .labrow').count() >= 1, 'the dialog starts with readings to fill')
        rows = pg.locator('.labform .labrow')
        for i in range(await rows.count() - 1, -1, -1):
            await rows.nth(i).locator('.rx').click()
        await pg.fill('.labform textarea[name=note]', '')
        await pg.click('.labform button.y'); await pg.wait_for_timeout(600)
        check('Write what you found' in await pg.inner_text('.labform .err'), 'an empty result is refused, with what to do')
        await pg.click('.labform .radd')
        await pg.fill('.labform .labrow .rl', 'Range'); await pg.fill('.labform .labrow .rv', '35.3 m')
        await pg.fill('.labform textarea[name=note]', 'At 60 degrees it went up high and landed closer.')
        await pg.click('.labform button.y'); await pg.wait_for_timeout(1200)
        check(await pg.locator('.labform').count() == 0, 'saving closes the dialog')
        await go(f'lesson-{cid}-{lid}', 2000)
        t = await card()
        check('At 60 degrees' in t and '35.3 m' in t and 'At 45°' not in t, 'the lecture now shows the new result')

        # ---------- a classmate sees only their own ----------
        await logout(); await login('hana', 'student123')
        await go(f'lesson-{cid}-{lid}', 2000)
        t = await card()
        check('Do the lab' in t and 'At 60 degrees' not in t, 'another student does not see it')

        # ---------- the teacher sees the class's results ----------
        await logout(); await login('teacher', 'teacher123')
        await go(f'lesson-{cid}-{lid}', 2000)
        t = await card()
        check('Lab results' in t and 'At 60 degrees' in t and 'Abebe' in t, 'the teacher sees the result with the name')
        await shot('labres-teacher')

        # ---------- the words are translated ----------
        await pg.evaluate("STEM.i18n.set('am')"); await pg.wait_for_timeout(1200)
        check('የቤተ ሙከራ ውጤቶች' in await card(), 'in Amharic the card heading is Amharic')
        await pg.evaluate("STEM.i18n.set('om')"); await pg.wait_for_timeout(1200)
        check("Bu'aa laaboraatorii" in await card(), 'and in Afaan Oromoo')
        await pg.evaluate("STEM.i18n.set('en')"); await pg.wait_for_timeout(600)
        check(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await br.close()
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
