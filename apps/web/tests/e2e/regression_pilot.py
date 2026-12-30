"""Demo (pilot) schools: labelled everywhere, complete courses, sections kept apart, and real schools, notices and
numbers untouched (demo store).
    python3 apps/web/tests/e2e/regression_pilot.py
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
        async def go(r, t=900): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        async def as_(u, pw='demo1234'): await pg.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)"); await pg.wait_for_timeout(700)
        async def shot(n):
            if OUT: await pg.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        courses = lambda: pg.evaluate("STEM.store.listCourses().then(l => l.map(c => c.code).filter(Boolean).sort().join(','))")
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- Visitors ----------
        await go('schools')
        cards = await pg.evaluate("[...document.querySelectorAll('.schcard')].map(c => [c.innerText, !!c.querySelector('.demotag')])")
        check(len(cards) == 3 and [c[1] for c in cards] == [False, True, True], 'the list shows real schools first, then two labelled demo schools')
        await shot('schools')
        await go('home', 1200)
        check('Semester 1 courses are open' not in await text('#homeNews'), 'a demo school\'s notice stays off the public notice board')
        await go('s/demo-tana-secondary', 1200)
        t = await text()
        check('Demo school.' in t and 'invented' in t and await pg.locator('.ssite h2 .demotag').count() == 1, 'a demo school says so on its own site')
        check('Semester 1 courses are open' in t and 'Science fair' in t and 'planning meeting' not in t, 'its site shows its notice and public events, not the staff meeting')
        await shot('demo_site')
        await go('signup-teacher', 900)
        opts = await pg.evaluate("[...document.querySelectorAll('select[name=school] option')].map(o => o.value).filter(Boolean)")
        check(opts == ['dangila-gss'], 'teachers signing up can choose only real schools')
        await go('s/demo-tana-secondary', 900); check(await pg.locator('a[href$="/join"]').count() == 0, 'nobody is asked to join a demo school')

        # ---------- One press to look around; the course is complete ----------
        await go('s/demo-tana-secondary', 900); await pg.click('[data-demo-login="demo.liya"]'); await pg.wait_for_timeout(1500)
        check(await courses() == 'PHYS 111', 'a student of 11A has the physics course of 11A and no other school\'s course')
        check(await pg.locator('.hkick .demotag').count() == 1, 'the student home is labelled Demo')
        await shot('demo_student_home')
        cid = await pg.evaluate("STEM.store.listCourses().then(l => l.find(c => c.code === 'PHYS 111').id)")
        d = await pg.evaluate(f"STEM.store.getCourse('{cid}')")
        check(len(d['units']) == 3 and len(d['outline']) == 5 and len(d['assignments']) == 2 and all(d['course']['syllabus'].get(k) for k in ('objectives', 'grading', 'textbook', 'office_hours', 'policies')), 'the course has weeks, lectures, assignments and a full syllabus')
        closed = [o for o in d['outline'] if not o['open']]
        check(len(closed) >= 1 and not any(l['id'] in [o['id'] for o in closed] for l in d['lessons']), 'coming lectures are listed but their content is not sent')
        await go('course-' + cid, 1200); t = await text()
        check('PHYS 111' in t and 'Almaz Demo-Tesfaye' in t and 'Describe motion with displacement' in t, 'the course page shows the code, the teacher and what students will learn')
        await shot('demo_course')
        other = await pg.evaluate("STEM.PILOT[0].courses[1].id")
        check(await pg.evaluate(f"STEM.store.getCourse('{other}').then(() => 'open', () => 'refused')") == 'refused', 'a course of another section cannot be opened by its address')
        await as_('demo.ruth'); check(await courses() == '', 'a student of 11B does not see 11A\'s course')
        await as_('demo.almaz'); check(await courses() == 'MATH 101,PHYS 111', 'a demo school admin sees only their school\'s courses')
        check((await pg.evaluate("STEM.store.schoolPeople(STEM.state.user.school_id).then(l => l.length)")) == 6, 'and only their school\'s people')
        await as_('demo.selamawit'); check(await courses() == 'BIOL 102,CODE 100', 'the other demo school has its own courses')

        # ---------- Real people do not meet the demo ----------
        await as_('abebe', 'student123'); check(await courses() == 'PHYS 101', 'a student of the real school sees no demo course')
        await as_('teacher', 'teacher123'); check(await pg.evaluate("STEM.store.schoolPeople(STEM.state.user.school_id).then(l => l.some(p => /Demo-/.test(p.full_name)))") is False, 'a real teacher sees no demo person')
        await as_('elizabeth', 'admin123')
        st = await pg.evaluate("STEM.store.platformStats()")
        check(st['schools'] == 1 and st['demo_schools'] == 2 and st['users'].get('student') == 4, 'the team\'s numbers do not count the demo')
        await go('my/admin/schools', 1000); check(await pg.locator('#dyn .demotag').count() == 2, 'the team sees which schools are demos')
        check(len((await courses()).split(',')) >= 5, 'the Supademy team can review every course')

        # ---------- Loaded once, and back after a reset ----------
        await pg.reload(); await pg.wait_for_timeout(1300)
        check(await pg.evaluate("STEM.store.listSchools().then(l => l.length)") == 3, 'opening the site again adds nothing')
        await pg.evaluate("STEM.store.resetDemo()"); await pg.wait_for_timeout(500)
        check(await pg.evaluate("STEM.store.listSchools().then(l => l.length)") == 3, 'resetting the demo brings the demo schools back')

        # ---------- Phone: nothing wider than the screen ----------
        await pg.set_viewport_size({'width': 360, 'height': 740})
        for r in ('schools', 's/demo-entoto-academy'):
            await go(r, 900); check(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), f'#{r} fits a phone')
        await shot('demo_phone')
        check(not errs, 'no script errors ' + '; '.join(errs)[:300])
        await br.close()
    print('FAILED: ' + '; '.join(fails) if fails else 'Pilot school checks passed')
    sys.exit(1 if fails else 0)
asyncio.run(main())
