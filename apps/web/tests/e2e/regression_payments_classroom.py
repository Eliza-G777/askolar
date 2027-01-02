"""v3.1 in the browser (demo store, which copies the database rules; those are in backend/tests/sql/payments_test.sql and classroom_test.sql):
a tutor puts a fee on a course, a family pays the tutor and the tutor confirms, the course opens only then; a live class is started,
joined by a student and watched by a parent, and closed to someone who has not paid.
    python3 apps/web/tests/e2e/regression_payments_classroom.py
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
        call = lambda js: pg.evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined || r === null ? 'done' : r, e => 'ERR ' + e.message)")
        raw = lambda js: pg.evaluate("(() => { const d = JSON.parse(localStorage.dscDemoDB_v8); " + js + " localStorage.dscDemoDB_v8 = JSON.stringify(d); })()")
        over = lambda: pg.evaluate("document.documentElement.scrollWidth - innerWidth")
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        await raw("""d.users.push({ id: 'u-mum', username: 'mumx', password: 'pass12345', full_name: 'Tsehay Worku', role: 'parent', independent: true, school_id: null, created_at: new Date().toISOString() });
          const a = d.users.find(u => u.username === 'abebe'); (d.guardianships = d.guardianships || []).push({ id: 'g1', guardian_id: 'u-mum', student_id: a.id, status: 'active' });""")
        await pg.reload(); await pg.wait_for_timeout(1200)

        # ---------- a place before there is a fee ----------
        await as_('mekdes', 'tutor123')
        cid = await pg.evaluate("STEM.store.tutorCourses().then(l => l[0].id)")
        lid = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.lessons[0].id)")
        await as_('abebe', 'student123'); await call(f"STEM.store.askTutorCourse('{cid}', {{agree: true}})")
        await as_('mekdes', 'tutor123'); abebe = await pg.evaluate("STEM.store.tutorCoursePeople('" + cid + "').then(l => l[0].user_id)")
        await call(f"STEM.store.setCoursePlace('{cid}', '{abebe}', 'active')")

        # ---------- the tutor sets a fee ----------
        await go('my/tutors/courses/' + cid, 1300)
        check(await pg.locator('.feeform').count() == 1, 'the tutor sees the fee form')
        await pg.fill('.feeform input[name=fee]', '250'); await pg.fill('.feeform textarea[name=how]', 'Telebirr to 0911 000 000, write the child name')
        await pg.click('.feeform button.y'); await pg.wait_for_timeout(1200)
        t = await text()
        check('250' in t and 'birr' in t, 'the fee is saved and shown')
        check(await pg.locator('.feeform input[name=fee]').input_value() == '250', 'and the form keeps it')
        check(await over() <= 0, 'no sideways scroll on the tutor page')
        await go('tutor-course/' + cid, 900); t = await text()
        check('250' in t and 'Telebirr' not in t, 'a visitor-facing page shows the fee but not how to pay')
        await as_('abebe', 'student123')
        check('ERR' not in str(await call(f"STEM.store.getCourse('{cid}')")), 'a student who had a place before the fee keeps it')

        # ---------- a new student pays the tutor ----------
        await as_('hana', 'student123'); await call(f"STEM.store.askTutorCourse('{cid}', {{agree: true}})")
        await as_('mekdes', 'tutor123'); hana = await pg.evaluate("STEM.store.tutorCoursePeople('" + cid + "').then(l => l.find(p => p.status === 'requested').user_id)")
        await call(f"STEM.store.setCoursePlace('{cid}', '{hana}', 'active')")
        await go('my/tutors/courses/' + cid, 1100); t = await text()
        check('Fee unpaid' in t and 'Waive the fee' in t, 'the tutor sees who has not paid')
        await as_('hana', 'student123')
        check('not found' in str(await call(f"STEM.store.getCourse('{cid}')")), 'a place with an unpaid fee does not open the course')
        await go('tutor-course/' + cid, 1100); t = await text()
        check('Pay to open the course' in t and await pg.locator('.paycard').count() == 1, 'the student is asked to pay')
        check('Telebirr' not in t, 'how to pay is not shown before choosing to pay')
        await pg.set_viewport_size({'width': 375, 'height': 800}); await pg.wait_for_timeout(300)
        check(await over() <= 0, 'no sideways scroll on a phone')
        await pg.set_viewport_size({'width': 1280, 'height': 900})
        await pg.click('.payman'); await pg.wait_for_timeout(1000); t = await text()
        check('Telebirr to 0911' in t and 'I have paid' in t, 'the tutor\'s way of paying is shown after choosing to pay')
        await pg.click('.payclaim'); await pg.wait_for_timeout(900); t = await text()
        check('Waiting for the tutor to confirm' in t, 'the family says they paid')
        check('not found' in str(await call(f"STEM.store.getCourse('{cid}')")), 'saying "I paid" does not open the course')
        await go('my/tutors/payments', 1000); t = await text()
        check('Waiting' in t, 'the family sees the payment on its list')
        await as_('mekdes', 'tutor123'); await go('my/tutors/courses', 1100); t = await text()
        check('1 payment to confirm' in t, 'the tutor sees a payment to confirm')
        await go('my/tutors', 1500)
        check('payment to confirm' in await text('.nexta'), 'and the home page says so')
        await go('my/tutors/courses/' + cid, 1100); await pg.click('.payok'); await pg.wait_for_timeout(1000)
        await as_('hana', 'student123')
        check('ERR' not in str(await call(f"STEM.store.getCourse('{cid}')")), 'once the tutor confirms, the course opens')
        await go('tutor-course/' + cid, 1000); t = await text()
        check('Open the course' in t and 'The fee is paid' in t, 'and the page says it is paid')

        # ---------- a refund closes it again ----------
        await as_('mekdes', 'tutor123')
        pid = await pg.evaluate(f"STEM.store.coursePayments('{cid}').then(p => p.rows.find(r => r.status === 'paid' && r.provider === 'manual').id)")
        await call(f"STEM.store.refundPayment('{pid}', 'Left')")
        await as_('hana', 'student123')
        check('not found' in str(await call(f"STEM.store.getCourse('{cid}')")), 'a payment given back closes the course')
        check('ERR' in str(await call(f"STEM.store.startCoursePayment('{cid}', {{provider: 'chapa'}})")), 'online checkout is refused while it is off')
        await as_('mekdes', 'tutor123'); await call(f"STEM.store.waiveCourseFee('{cid}', '{hana}')")

        # ---------- online checkout is the Supademy team's switch ----------
        await as_('meron', 'student123'); await call(f"STEM.store.askTutorCourse('{cid}', {{agree: true}})")
        await as_('mekdes', 'tutor123'); meron = await pg.evaluate("STEM.store.tutorCoursePeople('" + cid + "').then(l => l.find(p => p.status === 'requested').user_id)")
        await call(f"STEM.store.setCoursePlace('{cid}', '{meron}', 'active')")
        await as_('elizabeth', 'admin123'); await go('my/admin/payments', 1100); t = await text()
        check('Online checkout' in t and 'Off' in t and 'CHAPA_SECRET_KEY' in t, 'the Supademy team sees the switch and what it needs')
        await as_('mekdes', 'tutor123')
        check('ERR' in str(await call("STEM.store.setPaymentsSetting(true)")), 'a tutor cannot switch it on')
        await as_('elizabeth', 'admin123'); await call("STEM.store.setPaymentsSetting(true)")
        await as_('meron', 'student123'); await go('tutor-course/' + cid, 1100)
        check(await pg.locator('.payon').count() == 1, 'a family can now pay online')
        await pg.click('.payon'); await pg.wait_for_timeout(1300)
        check(await pg.locator('.paydemo').count() == 1, 'the demo shows a stand-in for the provider, labelled as a demo')
        check('not found' in str(await call(f"STEM.store.getCourse('{cid}')")), 'starting an online payment opens nothing')
        await pg.click('.paydemo'); await pg.wait_for_timeout(1000)
        check('ERR' not in str(await call(f"STEM.store.getCourse('{cid}')")), 'once the (demo) provider confirms, the course opens')

        # ---------- the live class ----------
        await as_('mekdes', 'tutor123'); await go(f'lesson-{cid}-{lid}', 1500)
        check(await pg.locator('.clsstart').count() == 1, 'the tutor can start a live class')
        await pg.click('.clsstart'); await pg.wait_for_timeout(1200)
        src = await pg.evaluate("(document.querySelector('.clsframe .clsout')||{}).href || ''")
        check(await pg.locator('.clsframe iframe').count() == 0 and 'own window' in await text('.clsown') and await pg.locator('.clsown details').count() == 1, 'a call on the free public server opens in its own window, and the tutor can read why')
        check(await pg.locator('.stroomc .stshow').count() == 1, 'the lab and the board stay on the page')
        check(src.startswith('https://meet.jit.si/askolar-') and 'fileRecordingsEnabled=false' in src, 'the class opens in a video room that does not record')
        check('Live now' in await text('.clsroom'), 'and says it is live')
        check(await over() <= 0, 'no sideways scroll in the theatre')
        await as_('abebe', 'student123'); await go('dashboard', 1500)
        check(await pg.locator('.clslive').count() == 1 and 'Join the class' in await text('.clslive'), 'a student sees "Class is live" first')
        await go(f'lesson-{cid}-{lid}', 1400); await pg.click('.clsjoin'); await pg.wait_for_timeout(900)
        s2 = await pg.evaluate("(document.querySelector('.clsframe .clsout')||{}).href || ''")
        room = src.split('/')[3].split('#')[0]
        check(room in s2 and 'userInfo.displayName=%22Abebe%20K.%22' in s2 and 'startWithAudioMuted=true' in s2, 'the student joins the same room, muted, with a short name')
        await as_('mumx', 'pass12345')
        check('observer' in str(await call(f"STEM.store.joinClassroom('{lid}')")).lower() or 'room' in str(await call(f"STEM.store.joinClassroom('{lid}')")), 'a linked parent can watch')
        await go('my/family', 1500)
        check(await pg.locator('.clslive').count() == 1 and 'Watch' in await text('.clslive'), 'and is shown "Watch"')
        await as_('dawit', 'student123')
        check('ERR' in str(await call(f"STEM.store.joinClassroom('{lid}')")) and await pg.evaluate(f"STEM.store.classroomState('{lid}')") is None, 'a student with no place cannot join, and learns nothing of it')
        await call(f"STEM.store.askTutorCourse('{cid}', {{agree: true}})")
        await as_('mekdes', 'tutor123'); dawit = await pg.evaluate("STEM.store.tutorCoursePeople('" + cid + "').then(l => l.find(p => p.status === 'requested').user_id)")
        await call(f"STEM.store.setCoursePlace('{cid}', '{dawit}', 'active')")
        await as_('dawit', 'student123')
        check('ERR' in str(await call(f"STEM.store.joinClassroom('{lid}')")) and await pg.evaluate("STEM.store.myLiveClasses().then(l => l.length)") == 0, 'a student with a place whose fee is unpaid cannot join')
        await as_('mekdes', 'tutor123')
        n = await pg.evaluate(f"STEM.store.classroomPeople('{lid}').then(l => l.length)")
        check(n == 3, 'the tutor sees who came (host, a student and a parent), and not the ones turned away')
        await go(f'lesson-{cid}-{lid}', 1300); await pg.click('.clsend'); await pg.wait_for_timeout(500)
        await pg.click('.modal .btn.y, .modal .btn.danger, dialog .btn.y'); await pg.wait_for_timeout(1000)
        await as_('abebe', 'student123')
        check('not live' in str(await call(f"STEM.store.joinClassroom('{lid}')")), 'after the class ends, the room is shut')

        check(not errs, 'no script errors' + ('' if not errs else ': ' + '; '.join(errs[:2])))
        await br.close()
    print('\n%s' % ('FAILED: ' + '; '.join(fails) if fails else 'all checks passed'))
    sys.exit(1 if fails else 0)
asyncio.run(main())
