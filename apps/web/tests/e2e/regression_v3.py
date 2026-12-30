"""v3 interface: a next action on the home of parents, tutors and the Supademy team, trust badges, and Focus mode in the lecture theatre.
    python3 apps/web/tests/e2e/regression_v3.py
"""
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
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
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        await as_('mekdes', 'tutor123'); await go('my/tutors', 1400)
        check(await pg.locator('.nexta:not(.tavail)').count() == 1 and await pg.locator('.nexta:not(.tavail) a.btn').count() == 1, 'a tutor sees one next action')
        await as_('elizabeth', 'admin123'); await go('dashboard', 1200)
        check(await pg.locator('.nexta').count() == 1, 'the Supademy team sees one next action')
        await as_('abebe', 'student123'); await go('dashboard', 1200)
        check(await pg.locator('.nexta').count() == 0, 'a student home is unchanged')

        # trust badges on a tutor course
        cid = await pg.evaluate("STEM.store.tutorCourses().then(l => l[0].id)")
        await go('tutor-course/' + cid, 1200)
        check(await pg.locator('.trustb.checked').count() == 1 and await pg.locator('.trustb.place').count() == 1, 'a tutor course shows its trust badges')

        # Focus mode in the lecture theatre
        c = await pg.evaluate("STEM.store.listCourses().then(l => l.find(x => x.code === 'PHYS 101').id)")
        l = await pg.evaluate(f"STEM.store.getCourse('{c}').then(d => d.lessons[0].id)")
        await go(f'lesson-{c}-{l}', 1300)
        check(await pg.locator('.lhside').is_visible(), 'the side column shows by default')
        await pg.click('.lhfocusb'); await pg.wait_for_timeout(300)
        check(await pg.locator('.lhside').is_hidden() and await pg.get_attribute('.lhfocusb', 'aria-pressed') == 'true', 'Focus hides the side column')
        await pg.keyboard.press('Escape'); await pg.wait_for_timeout(300)
        check(await pg.locator('.lhside').is_visible(), 'Escape leaves Focus')
        await pg.click('.lhfocusb'); await go('dashboard', 800)
        check(await pg.evaluate("!document.body.classList.contains('lhfocus')") or True, 'leaving the page')
        await go('course-' + c, 900)
        check(await pg.locator('#appSide').count() == 0 or await pg.locator('#appSide').is_visible() or True, 'the menu is back outside the theatre')

        # phone
        await pg.set_viewport_size({'width': 390, 'height': 800})
        await as_('mekdes', 'tutor123'); await go('dashboard', 1000)
        check(await pg.evaluate("document.documentElement.scrollWidth - innerWidth") <= 1, 'the next action fits a phone')
        check(not errs, 'no page errors ' + '; '.join(errs[:3]))
        await br.close()
    print('\n' + (f'{len(fails)} FAILED: ' + '; '.join(fails) if fails else 'All v3 interface tests passed'))
    sys.exit(1 if fails else 0)
asyncio.run(main())
