"""Lecture Hall: university-style courses (weeks, lectures that open on time, slides, notes, Q&A, announcements,
the timetable) and the course editor, in the demo store.
    python3 apps/web/tests/e2e/regression_lecture_hall.py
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

        # ---------- Student: course home ----------
        await login('abebe', 'student123')
        cid = await pg.evaluate("STEM.store.listCourses().then(l => (l.find(c => c.code === 'PHYS 101') || {}).id)")
        check(bool(cid), 'the demo has a lecture course, PHYS 101')
        await go('learn')
        check('PHYS 101' in await pg.inner_text('.cresults'), 'the catalog shows the course code')
        await go('course-' + cid)
        hero = await pg.inner_text('.lhhero')
        check('Mechanics' in hero and 'Demo Teacher' in hero and 'Mon and Wed' in hero, 'the course home shows the instructor and when it meets')
        check(await pg.locator('.lhtabs a').count() == 5, 'five tabs: overview, lectures, assignments, announcements, syllabus')
        check(await pg.locator('.lhnext').count() == 1, 'the next class is shown')
        await go('course-' + cid + '/lectures')
        check(await pg.locator('.lhweek').count() == 3, 'lectures are grouped in three weeks')
        check(await pg.locator('.lhrow.locked').count() >= 2, 'lectures that are not open yet are locked')
        check(await pg.locator('.lhrow.done').count() == 1, 'the lecture already attended is ticked')
        await shot('lh-lectures')
        await go('course-' + cid + '/syllabus')
        check(await pg.locator('.lhcard').count() == 5, 'the syllabus has five parts')

        # a locked lecture: the demo store, like the database, does not hand out its content
        locked = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.outline.find(o => !o.open).id)")
        sent = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.lessons.some(l => l.id === '{locked}'))")
        check(not sent, 'a locked lecture is not sent to students')
        await go(f'lesson-{cid}-{locked}')
        check(await pg.locator('.lhlock').count() == 1 and 'opens on' in await pg.inner_text('.lhlock'), 'opening it shows when it opens')
        refused = await pg.evaluate(f"STEM.store.completeLesson('{locked}', '{cid}').then(() => false, () => true)")
        check(refused, 'a locked lecture cannot be marked as attended')

        # ---------- Student: the lecture theatre ----------
        l1 = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.outline[0].id)")
        l2 = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.outline[1].id)")
        await go(f'lesson-{cid}-{l2}', 1800)
        check(await pg.locator('.lhslide').count() == 4 and 'Velocity' in await pg.inner_text('.lhslide.on'), 'the slides open on the first slide')
        await pg.click('.snext'); await pg.wait_for_timeout(150)
        check(await pg.inner_text('.sno') == '2 / 4', 'the next button moves on a slide')
        # the reading helper on the lecture's own words
        await pg.click('.lhstabs [data-k=notes]'); s = pg.locator('.lhnotes .whunit').first; words = (await s.inner_text()).strip()
        await s.click(position={'x': 8, 'y': 8}); await pg.wait_for_selector('.wh')
        check(await pg.locator('.wh [data-m]').count() >= 5, 'a tap on a sentence of the notes offers help')
        await pg.evaluate("window.askedAI = []; STEM.store.ai = b => { askedAI.push(b); return Promise.resolve({ reply: 'A **short** answer.' }) }; 0")
        await pg.click('.wh [data-m=explain]'); await pg.wait_for_selector('.whside strong, .whside div b')
        q = await pg.evaluate("askedAI[0]"); check(q['mode'] == 'read' and q['title'] and words[:20] in q['text'] + q.get('question', ''), 'the question carries the sentence and the lecture')
        await pg.click('.whx'); await s.click(position={'x': 8, 'y': 8}); await pg.click('.wh [data-m=keep]')
        await go('books', 1500); await pg.click('.bkkinds [data-go=lines]'); check(words[:20] in await pg.inner_text('.bkkept') and 'Open the lesson' in await pg.inner_text('.bkkept'), 'a kept sentence is on the shelf in the library')
        check(await pg.locator('.wh, .whside').count() == 0, 'the helper closes with the lecture')
        await go(f'lesson-{cid}-{l2}', 1500); await pg.click('.snext')
        await pg.focus('.lhdeck'); await pg.keyboard.press('ArrowRight'); await pg.wait_for_timeout(150)
        check(await pg.inner_text('.sno') == '3 / 4', 'the arrow keys move through the slides')
        await pg.click('.lhstabs button[data-k="notes"]'); await pg.wait_for_timeout(150)
        check(await pg.locator('.lhpane[data-k="notes"]').is_visible() and 'acceleration' in (await pg.inner_text('.lhpane[data-k="notes"]')).lower(), 'the notes tab shows the lecture notes')
        check(await pg.locator('.lhkey li').count() == 3, 'the key points are listed')
        check(await pg.locator('.lhlinks .linkcard').count() == 1, 'the lab for the lecture is linked')
        await pg.fill('.lhmynotes textarea', 'a = (v - u) / t'); await pg.wait_for_timeout(1300)
        note = await pg.evaluate(f"STEM.store.lectureNote('{l2}').then(n => n && n.body)")
        check(note == 'a = (v - u) / t', 'my notes save as I type')
        await pg.fill('.lhask textarea', 'Can acceleration be negative?'); await pg.click('.lhask button'); await pg.wait_for_timeout(700)
        check(await pg.locator('.lhq').count() == 1 and 'You' in await pg.inner_text('.lhq header'), 'a student asks a question under the lecture')
        await pg.click('.mk'); await pg.wait_for_timeout(900)
        check('Attended' in await pg.inner_text('.mk'), 'the lecture is marked as attended')
        await shot('lh-theatre')
        await go(f'lesson-{cid}-{l1}', 1500)
        check(await pg.locator('.lhq.pin .lha').count() == 1, 'a pinned question with the teacher\'s answer')
        await go('lectures', 1500)
        check(await pg.locator('.ttday').count() == 7 and await pg.locator('.tt').count() >= 1, 'the timetable shows this week\'s lectures')
        await go('lectures/2099-01-05')
        check(await pg.locator('.tt').count() == 0 and await pg.locator('.empty').count() >= 1, 'an empty week says so')
        await logout()

        # ---------- A second student votes on the question ----------
        await login('hana', 'student123')
        if 'login' not in pg.url:
            await go(f'lesson-{cid}-{l2}', 1500)
            names = await pg.inner_text('.lhq header')
            check('You' not in names and 'Abebe' in names and 'Kebede' not in names, 'other students see a first name and initial only: ' + names.split('\n')[0])
            await pg.click('.lhq .vote'); await pg.wait_for_timeout(600)
            check('You too' in await pg.inner_text('.lhq .vote'), '"I have this question too"')
            await logout()

        # ---------- Teacher: answers, announces, builds a week ----------
        await login('teacher', 'teacher123')
        await go(f'lesson-{cid}-{l2}', 1500)
        check(await pg.locator('.lhq .ans').count() == 1, 'the teacher can answer')
        await pg.click('.lhq .ans'); await pg.fill('.ansform textarea', 'Yes: slowing down is negative acceleration.'); await pg.click('.ansform button.y'); await pg.wait_for_timeout(700)
        check(await pg.locator('.lhq .lha').count() == 1, 'the answer is shown under the question')
        await go('course-' + cid + '/announcements')
        await pg.fill('.lhpost [name=title]', 'Lab on Thursday'); await pg.fill('.lhpost [name=body]', 'Bring your notes.'); await pg.click('.lhpost button'); await pg.wait_for_timeout(900)
        check(await pg.locator('.lhnews').count() == 2, 'the announcement is posted')
        await go('course-edit-' + cid, 1800)
        check(await pg.locator('.uni .qitem').count() == 3 and await pg.locator('.les .qitem').count() == 6, 'the editor loads the weeks and lectures')
        await pg.click('.addu'); await pg.fill('.uni .qitem:last-child .ut', 'Week 4: Momentum')
        await pg.click('.addl')
        last = pg.locator('.les .qitem').last
        await last.locator('.lt').fill('Momentum and impulse')
        await last.locator('.lsch').fill('2099-03-02T10:00')
        await last.locator('.lrel').select_option('given')
        await last.locator('.lsl').fill('# Momentum\n---\n## p = mv')
        await last.locator('.lroom').fill('Room 7')
        await pg.click('.save'); await pg.wait_for_timeout(1500)
        check(pg.url.endswith('#course-' + cid), 'the course saves and opens')
        saved = await pg.evaluate(f"""STEM.store.getCourse('{cid}').then(d => {{ const l = d.lessons.find(x => x.title === 'Momentum and impulse'), u = d.units.find(x => x.title === 'Week 4: Momentum');
          return !!l && !!u && l.unit_id === u.id && l.release_at === l.scheduled_at && l.room === 'Room 7' && l.slides.includes('p = mv'); }})""")
        check(saved, 'the new lecture is in week 4, opens when it is given, with its room and slides')
        await go('course-' + cid + '/lectures')
        check('Opens' in await pg.inner_text('.lhweek:last-child') and 'for students' in await pg.inner_text('.lhweek:last-child'), 'the teacher sees when it opens for students')
        await logout()

        # ---------- The student hears about it ----------
        await login('abebe', 'student123')
        kinds = await pg.evaluate("STEM.store.listNotifications(50).then(l => l.map(n => n.kind))")
        check('lecture.answer' in kinds and 'course.announcement' in kinds, 'the student is told about the answer and the announcement')
        new = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.outline.some(o => o.title === 'Momentum and impulse' && !o.open) && !d.lessons.some(l => l.title === 'Momentum and impulse'))")
        check(new, 'the new lecture is locked for students until it is given')
        # an older course without weeks still works
        old = await pg.evaluate("STEM.store.listCourses().then(l => (l.find(c => c.title === 'Electricity basics') || {}).id)")
        await go('course-' + old + '/lectures')
        check(await pg.locator('.lhrow').count() == 4, 'an older course without weeks lists its lessons')
        ol = await pg.evaluate(f"STEM.store.getCourse('{old}').then(d => d.outline[0].id)")
        await go(f'lesson-{old}-{ol}')
        check(await pg.locator('.lhstage').count() == 1, 'and its lessons open in the theatre')

        print('ERRORS', errs)
        check(not errs, 'no page errors')
        await br.close()
    if fails: sys.exit(1)

asyncio.run(main())
