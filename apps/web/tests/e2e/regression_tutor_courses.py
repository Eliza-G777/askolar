"""Tutor courses, phase 13: a tutor builds an online course, families ask for a place, only students with a place open it,
a linked parent can end a place (demo store, which copies the database rules; those are in backend/tests/sql/tutor_courses_test.sql).
    python3 apps/web/tests/e2e/regression_tutor_courses.py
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
        call = lambda js: pg.evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined || r === null ? 'done' : r, e => 'ERR ' + e.message)")
        raw = lambda js: pg.evaluate("(() => { const d = JSON.parse(localStorage.dscDemoDB_v8); " + js + " localStorage.dscDemoDB_v8 = JSON.stringify(d); })()")
        async def shot(n):
            if OUT: await pg.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        await raw("""d.users.push({ id: 'u-mum', username: 'mumx', password: 'pass12345', full_name: 'Tsehay Worku', role: 'parent', independent: true, school_id: null, created_at: new Date().toISOString() });
          const a = d.users.find(u => u.username === 'abebe'); (d.guardianships = d.guardianships || []).push({ id: 'g1', guardian_id: 'u-mum', student_id: a.id, status: 'active' });
          d.users.push({ id: 'u-new', username: 'newt', password: 'pass12345', full_name: 'New Tutor', role: 'tutor', independent: true, school_id: null, created_at: new Date().toISOString() });
          // hana is 18 or older here, so their request for sessions goes straight to the tutor (a child's waits for a parent: regression_tutors.py)
          d.users.find(u => u.username === 'hana').age_band = 'adult';""")
        await pg.reload(); await pg.wait_for_timeout(1200)

        # ---------- Visitors read what a course covers, not its content ----------
        await go('tutors', 1300)
        check('Exam physics' in await text(), 'the tutors page shows open courses')
        ex = await pg.evaluate("STEM.store.tutorCourses('mekdes').then(l => l[0].id)")
        await go('tutor/mekdes', 1200); check(await pg.locator('.tucard').count() == 1, 'and so does the tutor\'s page')
        await go('tutor-course/' + ex, 1200); t = await text(); await shot('tc_public')
        check('Reading a velocity' in t and 'slope' not in t.lower().replace('what the slope and the area tell you', '') and 'Log in to ask' in t, 'a visitor sees titles and is asked to log in')
        page = str(await call(f"STEM.store.tutorCoursePage('{ex}').then(JSON.stringify)"))
        check('displacement' not in page and 'student' not in page.replace('students', '').lower().replace('grade 12 student', ''), 'the public page holds no lecture content and no names')

        # ---------- The tutor builds a course in the same editor ----------
        await as_('mekdes', 'tutor123'); await go('my/tutors/courses', 1100)
        check(await pg.locator('#appSide a[href="#my/tutors/courses"].on').count() == 1 and await pg.locator('.tucard').count() == 1, 'the tutor has My courses')
        await pg.click('a[href="#course-edit-new"]'); await pg.wait_for_timeout(900)
        check(await pg.locator('.lroom').count() == 0 and await pg.locator('[name=instructor_id]').count() == 0 and 'Tutor courses are online' in await text(), 'the editor has no room or other teachers')
        await pg.fill('.cform [name=title]', 'Fractions from zero'); await pg.fill('.lhlec .lt', 'What is a fraction?'); await pg.fill('.lhlec .lb', 'SECRET LECTURE NOTES'); await pg.check('.cform [name=published]')
        await pg.click('.adda'); await pg.fill('.asg .at', 'Ten fractions'); await shot('tc_editor')
        await pg.click('.lhsave .save'); await pg.wait_for_timeout(1300)
        check('Fractions from zero' in await text() and 'TUTOR COURSE' in (await text()).upper(), 'the course opens like every course')
        cid = pg.url.split('#course-')[1]
        lid = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.lessons[0].id)")
        aid = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.assignments[0].id)")
        check('online' in str(await call(f"STEM.store.getCourse('{cid}').then(d => STEM.store.saveCourseFull(d.course, d.units, d.lessons.map(l => ({{...l, room: 'My house'}})), d.assignments))")), 'a place to meet is refused')

        # ---------- Nobody opens it without a place ----------
        await as_('abebe', 'student123')
        check('not found' in str(await call(f"STEM.store.getCourse('{cid}')")), 'a student without a place cannot read the course')
        check('place' in str(await call(f"STEM.store.submitAssignment('{aid}', 'x')")), 'or hand in work')
        check(cid not in str(await call("STEM.store.listCourses().then(l => l.map(c => c.id).join())")), 'and it is not in their courses')
        await go('course-' + cid, 1300)
        check('tutor-course/' + cid in pg.url and await pg.locator('.tujoin').count() == 1, 'a link to the course leads to asking for a place')
        await pg.click('.tujoin'); await pg.wait_for_timeout(400); await shot('tc_ask')
        await pg.fill('.tuask [name=note]', 'Fractions are hard for me'); await pg.check('.tuask [name=agree]'); await pg.click('.tuask button.y'); await pg.wait_for_timeout(1000)
        check('Waiting for the tutor' in await text() and 'not found' in str(await call(f"STEM.store.getCourse('{cid}')")), 'asking does not open the course')
        check('ERR' in str(await call(f"STEM.store.setCoursePlace('{cid}', STEM.state.user.id, 'active')")), 'a student cannot accept themself')
        await as_('elizabeth', 'admin123');
        await as_('teacher', 'teacher123')
        check('not found' in str(await call(f"STEM.store.getCourse('{cid}')")), 'a school teacher cannot open it')

        # ---------- The tutor answers ----------
        await as_('mekdes', 'tutor123'); await go('my/tutors/courses', 1000)
        check('1 request to answer' in await text(), 'the tutor sees who waits')
        await pg.click('a[href="#my/tutors/courses/' + cid + '"]'); await pg.wait_for_timeout(1000); t = await text(); await shot('tc_students')
        check('Abebe K.' in t and 'Abebe Kebede' not in t and 'Fractions are hard for me' in t, 'with the child\'s short name and note')
        await pg.click('.tuok'); await pg.wait_for_timeout(1000); check('Students (1)' in await text(), 'the student has a place')

        # ---------- The student learns in the same theatre, notes, timetable and work ----------
        await as_('abebe', 'student123'); await go('course-' + cid, 1200)
        check('Fractions from zero' in await text() and await pg.locator('a[href^="#lesson-"]').count() >= 1, 'the student opens the course')
        await go(f'lesson-{cid}-{lid}', 1300); check('SECRET LECTURE NOTES' in await text() and await pg.locator('.lhmynotes textarea').count() == 1, 'and the lecture theatre, with private notes')
        await pg.click('.mk'); await pg.wait_for_timeout(600)
        await call(f"STEM.store.askLecture('{lid}', '{cid}', 'Is one half bigger than one third?')"); await call(f"STEM.store.submitAssignment('{aid}', 'half, third')")
        await go('my/tutors/places', 1000); check('1 of 1 lecture' in await text() and await pg.locator('.tucard').count() >= 2, 'their places show progress, and other open courses')
        await as_('mekdes', 'tutor123'); await go('assignment-' + aid, 1200)
        check('Abebe K.' in await text() and await pg.locator('.gv').count() == 1, 'the tutor marks the work')
        await pg.fill('.gv', '8'); await pg.click('.sg'); await pg.wait_for_timeout(600)
        await go('course-report-' + cid, 1200); t = await text(); check('Abebe K.' in t and 'Meron' not in t, 'the progress report lists only the course\'s students')
        await go('lectures', 1000); check('Lectures this week' in await text(), 'the tutor has the timetable')
        check('ERR' in str(await call("STEM.store.listProfiles()")), 'a tutor cannot list people')

        # ---------- A parent sees the place and can end it ----------
        await as_('mumx', 'pass12345'); await go('my/tutors/places', 1100); t = await text(); await shot('tc_parent')
        check('Abebe Kebede' in t and 'Has a place' in t, 'a linked parent sees the place')
        await pg.click('.tuend'); await pg.wait_for_timeout(400); await pg.locator('.modal button', has_text='End the place').last.click(); await pg.wait_for_timeout(1000)
        await as_('abebe', 'student123')
        check('not found' in str(await call(f"STEM.store.getCourse('{cid}')")) and 'parent' in str(await call(f"STEM.store.askTutorCourse('{cid}', {{agree: true}})")), 'the course closes and only a parent can ask again')
        await as_('mumx', 'pass12345'); await go('tutor-course/' + cid, 1100)
        await pg.click('.tukid'); await pg.wait_for_timeout(300); await pg.check('.tuask [name=agree]'); await pg.click('.tuask button.y'); await pg.wait_for_timeout(1000)
        check('Waiting for the tutor' in await text('.tukids'), 'the parent asks again for the child')

        # ---------- Inviting: only people whose request was accepted ----------
        await as_('hana', 'student123')
        me = await pg.evaluate("STEM.state.user && STEM.state.user.username")
        mek = await pg.evaluate("JSON.parse(localStorage.dscDemoDB_v8).users.find(u => u.username === 'mekdes').id")
        if me == 'hana':
            await call(f"STEM.store.requestTutor({{ tutor_id: '{mek}', subject: 'Mathematics', mode: 'online', agree: true }})")
            await as_('mekdes', 'tutor123'); rid = await pg.evaluate("STEM.store.incomingTutorRequests().then(l => l[0].id)")
            check('accepted' in str(await call(f"STEM.store.inviteTutorCourse('{cid}', '{rid}')")), 'inviting before accepting is refused')
            await call(f"STEM.store.setTutorRequest('{rid}', 'accepted')"); await go('my/tutors/courses/' + cid, 1000); await pg.click('.tuinv'); await pg.wait_for_timeout(900)
            check('Invited' in await text(), 'the tutor invites the student')
            await as_('hana', 'student123'); await go('tutor-course/' + cid, 1000); await pg.click('.tujoin'); await pg.wait_for_timeout(300); await pg.check('.tuask [name=agree]'); await pg.click('.tuask button.y'); await pg.wait_for_timeout(1300)
            check('#course-' + cid in pg.url and 'Fractions from zero' in await text(), 'and the student joins')
        else: check(False, 'the demo has the student sara')

        # ---------- An unchecked tutor can only draft; a paused tutor's courses close ----------
        await as_('newt', 'pass12345'); r = str(await call("STEM.store.saveCourseFull({ title: 'Too early', published: true }, [], [{ title: 'One' }], [])"))
        check('lists your tutor profile' in r, 'an unchecked tutor cannot publish')
        check('ERR' not in str(await call("STEM.store.saveCourseFull({ title: 'Draft' }, [], [{ title: 'One' }], [])")), 'but can save a draft')
        check('not found' in str(await call(f"STEM.store.getCourse('{cid}')")) and 'ERR' in str(await call(f"STEM.store.deleteCourse('{cid}')")), 'another tutor cannot open or delete the course')
        await as_('elizabeth', 'admin123'); await call(f"STEM.store.adminSetTutor('{mek}', {{ status: 'suspended', review_note: 'Please call us' }})")
        await as_('hana', 'student123'); check('not found' in str(await call(f"STEM.store.getCourse('{cid}')")), 'a paused tutor\'s course is closed to students')
        await as_('mekdes', 'tutor123'); await go('my/tutors/courses', 1000)
        check('paused' in await text() and 'not found' in str(await call(f"STEM.store.getCourse('{cid}')")), 'and to the tutor')
        await as_('elizabeth', 'admin123'); await call(f"STEM.store.adminSetTutor('{mek}', {{ status: 'approved' }})")

        # ---------- Phone ----------
        await as_('hana', 'student123'); await pg.set_viewport_size({'width': 390, 'height': 800})
        for r in ['my/tutors/places', 'tutor-course/' + cid, 'course-' + cid]:
            await go(r, 900); over = await pg.evaluate("document.documentElement.scrollWidth - innerWidth"); await shot('tc_phone_' + r.split('/')[0].split('-')[0])
            check(over <= 1, f'{r.split("/")[0][:12]}: no sideways scrolling on a phone ({over})')
        for word in ['pay now', 'checkout', 'credit card']:
            await go('tutor-course/' + cid, 500); check(word not in (await text()).lower(), f'no payment wording: {word}')
        check(not errs, 'no page errors ' + '; '.join(errs[:3]))
        await br.close()
    print('\n' + (f'{len(fails)} FAILED: ' + '; '.join(fails) if fails else 'All tutor course tests passed'))
    sys.exit(1 if fails else 0)
asyncio.run(main())
