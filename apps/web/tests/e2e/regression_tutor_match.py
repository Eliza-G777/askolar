"""Asking every matching tutor at once, "available now", and a course that opens at once and is sold (demo store, which copies the
database rules; those are in backend/tests/sql/tutor_match_test.sql).
    python3 apps/web/tests/e2e/regression_tutor_match.py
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
        pg = await br.new_page(viewport={'width': 390, 'height': 844})   # a phone, where most families are
        await local_only(pg, B)
        errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=900): await pg.goto(B + '#home'); await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        async def as_(u, pw='pass12345'): await pg.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)"); await pg.wait_for_timeout(600)
        call = lambda js: pg.evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined || r === null ? 'done' : r, e => 'ERR ' + e.message)")
        async def fits(n): check(await pg.evaluate('document.documentElement.scrollWidth <= innerWidth + 1'), n + ' fits a phone')
        async def shot(n):
            if OUT: await pg.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        await pg.evaluate("""(() => { const d = JSON.parse(localStorage.dscDemoDB_v8), at = new Date().toISOString(), a = d.users.find(u => u.username === 'abebe'); a.age_band = '13_17';
          d.users.push({ id: 'u-mum', username: 'mumx', password: 'pass12345', full_name: 'Tsehay Worku', role: 'parent', independent: true, school_id: null, created_at: at });
          d.users.push({ id: 'u-two', username: 'twot', password: 'pass12345', full_name: 'Second Tutor', role: 'tutor', independent: true, school_id: null, created_at: at });
          d.users.push({ id: 'u-un', username: 'unt', password: 'pass12345', full_name: 'Unchecked Tutor', role: 'tutor', independent: true, school_id: null, created_at: at });
          const m = d.tutor_profiles.find(t => t.user_id === d.users.find(u => u.username === 'mekdes').id); m.subjects = [...new Set([...m.subjects, 'physics'])];
          d.tutor_profiles.push({ ...m, user_id: 'u-two', online: true }, { ...m, user_id: 'u-un', status: 'submitted' });
          (d.guardianships = d.guardianships || []).push({ id: 'g1', guardian_id: 'u-mum', student_id: a.id, status: 'active' });
          localStorage.dscDemoDB_v8 = JSON.stringify(d); })()""")
        await pg.reload(); await pg.wait_for_timeout(1200)

        # ---------- A visitor reads how to teach ----------
        await go('tutors', 1300); t = await text()
        check('Teach and earn' in t and await pg.locator('a[href="#signup-tutor"]').count() >= 1, 'the tutors page says how to teach and earn'); await shot('tm_landing')

        # ---------- A child asks once; nobody sees it before a parent says yes ----------
        await as_('abebe', 'student123'); await go('my/tutors', 1200); await shot('tm_family')
        check(await pg.locator('.callnow').count() == 1, 'a student can ask all tutors'); await fits('Find a tutor')
        await pg.click('.callnow'); await pg.wait_for_selector('.callf')
        check(await pg.locator('.callf option[value=in_person]').count() == 0, 'a student asks only for online sessions')
        await pg.select_option('.callf [name=subject]', 'physics'); await pg.fill('.callf [name=message]', 'Motion graphs before my exam'); await pg.fill('.callf [name=budget]', '250'); await pg.check('.callf [name=agree]'); await shot('tm_dialog')
        await pg.click('.callf .btn.y'); await pg.wait_for_timeout(1200); t = await text()
        check('my/tutors/mine' in pg.url and 'Waiting for a parent' in t and 'not asked a tutor' not in t, 'the request waits for a parent')
        await as_('mekdes', 'tutor123'); check(await call('STEM.store.openTutorCalls().then(l => l.length)') == 0, 'no tutor sees it yet')
        await as_('mumx'); await go('my/tutors/mine', 1200); t = await text(); await shot('tm_parent')
        check('Motion graphs before my exam' in t and await pg.locator('.cyes').count() == 1, 'the parent reads it and is asked')
        await pg.click('.cyes'); await pg.wait_for_timeout(900); check('Looking for a tutor' in await text(), 'after a yes it looks for a tutor')

        # ---------- Every matching checked tutor sees it; the first gets it ----------
        await as_('unt'); check(await call('STEM.store.openTutorCalls().then(l => l.length)') == 0, 'an unchecked tutor sees nothing')
        check(str(await call('STEM.store.setTutorAvailable(3)')).startswith('ERR'), 'and cannot go available')
        await as_('twot'); raw = str(await call('STEM.store.openTutorCalls().then(JSON.stringify)')); cid = await call('STEM.store.openTutorCalls().then(l => l[0].id)')
        check('Motion graphs' in raw and 'Abebe' not in raw and 'requester' not in raw, 'a second tutor sees it without a name')
        await as_('mekdes', 'tutor123'); await go('my/tutors', 1400); await shot('tm_tutor')
        await fits('The tutor home'); await pg.click('.avb'); await pg.wait_for_timeout(1000)
        check('You are available now' in await text() and await pg.locator('.avb[aria-checked=true]').count() == 1, 'the tutor goes available')
        await go('my/tutors/requests', 1200); check(await pg.locator('.tcalls .ctake').count() == 1, 'the request is under New')
        await pg.click('.ctake'); await pg.wait_for_timeout(1300); check('my/tutors/messages' in pg.url and 'Abebe' in await text(), 'accepting opens the conversation, with the name')
        await as_('twot'); check('Another tutor was faster' in str(await call(f"STEM.store.takeTutorCall('{cid}')")), 'the second tutor is told another was faster')
        await as_('abebe', 'student123'); await go('my/tutors/mine', 1200); check('Accepted' in await text() and await pg.locator('.tsend').count() == 1, 'the student can write to the tutor')
        await go('my/tutors', 1200); check('Available now' in await text('.tfind'), 'families see who is available now')

        # ---------- A family may cancel, and has two open requests at most ----------
        await as_('mumx'); ask = "STEM.store.callTutors({ subject_id: 'physics', subject: 'Physics', mode: 'online', message: 'x', learner_name: 'Sami', agree: true })"
        one = await call(ask); await call(ask); check('2 open requests' in str(await call(ask)), 'a third open request is refused')
        await go('my/tutors/mine', 1200); n = await pg.locator('.callbox .cend').count(); await pg.locator(f'[data-call="{one}"] .cend').click(); await pg.locator('.modal .btn, dialog .btn', has_text='End it').first.click(); await pg.wait_for_timeout(900)
        check(await pg.locator('.callbox .cend').count() == n - 1, 'an open request can be ended')

        # ---------- Selling: the price while making the course, and a place at once ----------
        await as_('mekdes', 'tutor123'); await go('my/tutors/make', 1500)
        await pg.fill('.cmaker [name=title]', 'Optics in a week'); await pg.fill('.cmlinks', 'Mirrors | https://youtu.be/dQw4w9WgXcQ'); await pg.click('.cmadd'); await pg.wait_for_selector('.cmweek li')
        await pg.check('.cmaker [name=published]'); await pg.fill('.cmaker [name=price]', '300'); await pg.click('.cmsave'); await pg.wait_for_timeout(400)
        check('how families pay you' in await text('.cmsaved'), 'a price needs a way to pay'); await fits('The course maker')
        await pg.fill('.cmaker [name=how]', 'Telebirr, then write your name'); await shot('tm_make'); await pg.click('.cmsave'); await pg.wait_for_selector('.cmdone')
        check(await pg.locator('.cmdone .badbox, .cmdone p.badbox').count() == 0, 'the course is saved with its price')
        course = await call("STEM.store.myTutorCourses().then(l => JSON.stringify(l.find(c => c.title === 'Optics in a week')))"); check('"instant":true' in course and '30000' in course, 'it opens at once and has a price')
        id_ = await call("STEM.store.myTutorCourses().then(l => l.find(c => c.title === 'Optics in a week').id)")
        await as_('abebe', 'student123'); await go('tutor-course/' + id_, 1200); check('Buy this course' in await text(), 'a student can buy it')
        await pg.click('.tujoin'); await pg.check('.tuask [name=agree]'); await shot('tm_buy'); await pg.click('.tuask .btn.y'); await pg.wait_for_timeout(1200)
        check(await pg.locator('.paycard .payman').count() == 1, 'and sees how to pay straight away'); await shot('tm_pay'); await fits('The course page')
        await go('course-' + id_, 1200); check('Mirrors' not in await text('.lhbody') or await pg.locator('iframe').count() == 0, 'the lectures stay closed until it is paid')
        pid = await call(f"STEM.store.startCoursePayment('{id_}', {{ provider: 'manual' }}).then(p => p.id)"); await call(f"STEM.store.claimManualPayment('{pid}')")
        await as_('mekdes', 'tutor123'); await call(f"STEM.store.answerManualPayment('{pid}', true)")
        await as_('abebe', 'student123'); check(await call(f"STEM.store.coursePaymentInfo('{id_}').then(i => i.fee_met)") is True, 'the tutor confirms, and the course is open')
        await as_('mekdes', 'tutor123'); await go('my/tutors/courses/' + id_, 1300); check(await pg.locator('.feeform [name=instant]').is_checked(), 'the tutor can change it with the fee')
        await pg.uncheck('.feeform [name=instant]'); await pg.click('.feeform .btn.y'); await pg.wait_for_timeout(900); check(await call(f"STEM.store.tutorCoursePage('{id_}').then(c => c.instant)") is False, 'and turn joining at any time off')
        check('Optics' in str(await call("STEM.store.myTutorCourses().then(JSON.stringify)")), 'the course is still there')

        # ---------- Before the database update the pages leave this out ----------
        await as_('mumx'); await pg.evaluate("STEM.store.myTutorCalls = STEM.store.openTutorCalls = () => Promise.resolve(null)"); await go('my/tutors', 1200)
        check(await pg.locator('.callnow').count() == 0 and await pg.locator('.tcard').count() > 0, 'without the database update, only the list of tutors shows')
        check(not errs, f'no page errors {errs[:3]}')
        await br.close()
    print('\n' + ('FAILED: ' + str(len(fails)) if fails else 'All checks passed.'))
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
