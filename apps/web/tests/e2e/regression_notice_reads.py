# A school sees how many of its students and families have read a notice: numbers only. Demo mode.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            fails.append(m)

    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 1100, 'height': 800})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B)
        await pg.wait_for_function('!!(window.STEM && STEM.store && STEM.store.signIn && document.readyState === "complete")', timeout=60000); await pg.wait_for_timeout(800)   # the sample schools are written while the page starts

        async def become(user, route):
            await pg.evaluate("async (u) => { await STEM.store.signOut().catch(() => {}); await STEM.store.signIn(u, 'demo1234'); }", user)
            await pg.goto(B + '?as=' + user + route)
            await pg.wait_for_selector('#dyn .dhead, #dyn h2', timeout=60000)
            await pg.wait_for_timeout(1500)

        async def counts():
            return await pg.evaluate("async () => { const c = await STEM.store.noticeReadCounts(STEM.state.mySchool.id); return c.map(x => [x.students, x.students_read, x.families, x.families_read]); }")

        await become('demo.almaz', '#my/school/notices')
        before = await counts()
        check(before and before[0][0] > 0, f'the school has notices and students to count {before[:2]}')
        await become('demo.liya', '#my/school/notices')
        check(await pg.evaluate("async () => (await STEM.store.noticeReadCounts(STEM.state.mySchool.id)).length") == 0, 'a student gets no counts')
        await become('demo.tigist', '#my/family')
        await become('demo.almaz', '#my/school/notices')
        after = await counts()
        check(after[0][1] == before[0][1] + 1, f'the student who opened the notices is counted once {before[0]} {after[0]}')
        check(after[0][3] >= 1, f'the family who saw it is counted {after[0]}')
        text = await pg.locator('#dyn .nlist').inner_text()
        check(f'Read by {after[0][1]} of {after[0][0]} students' in text and 'families' in text, 'the notice says how many have read it')
        await pg.evaluate("STEM.i18n.set('am')")
        await pg.wait_for_timeout(800)
        check('አንብበዋል' in await pg.locator('#dyn .nlist').inner_text(), 'in Amharic too')
        check(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await br.close()
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
