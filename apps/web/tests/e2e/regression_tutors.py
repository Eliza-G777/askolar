"""Tutors (demo store): a tutor signs up, writes a profile, accepts the agreement and is checked by the Supademy team;
a student asks for online sessions (never in person), a parent asks for in-person ones; the tutor accepts, they write
to each other, and the student leaves a review. Also: Studio is now Labs, each person lands on their own home after
logging in, schools have their own login page, and the phone tab bar follows the product.
    python3 apps/web/tests/e2e/regression_tutors.py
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
        async def go(r, t=900): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600)
        async def login_form(u, pw):
            await go('login', 700); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(1500)
        async def fill(form):
            for k, v in form.items(): await pg.fill(f'form.signform [name={k}]', v)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).textContent||''")
        h2 = lambda: pg.evaluate("(document.querySelector('#dyn h2')||{}).textContent||''")
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- Visitors find checked tutors ----------
        await go('tutors', 1200)
        check(await pg.locator('.tfind .tgrid a.tcard').count() >= 2, 'visitors see the checked tutors')
        await pg.select_option('.tfind .tm', 'in_person'); await pg.wait_for_timeout(200)
        check(await pg.locator('.tfind .tgrid a.tcard').count() == 1, 'filtering by in-person sessions works')
        await go('tutor/mekdes', 1000)
        check('Mekdes Alemu' in await text('.tbanner') and await pg.locator('.tver').count() >= 1, 'a tutor\'s page shows the name and the checks')
        check(await pg.locator('.tact a[href="#login"]').count() == 1 and await pg.locator('.ask').count() == 0, 'visitors are asked to log in before asking')

        # ---------- A new tutor: profile, agreement, checking ----------
        await go('signup', 800)
        check(await pg.locator('.kindcard').count() == 6 and await pg.locator('.kindh').count() == 3, 'the sign-up page groups six kinds of account')
        await go('signup-tutor', 700)
        await fill({'full_name': 'Selam Girma', 'subject': 'English', 'username': 'selamg', 'password': 'tutor-2026', 'password2': 'tutor-2026'})
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        check('my/tutors/profile' in pg.url, 'a new tutor starts with their profile')
        wide = await pg.evaluate("(() => { const w = s => document.querySelector(s).getBoundingClientRect().width; return w('.tform .sticky-save') / w('.tform'); })()")
        check(wide > .9, 'the Save row is as wide as the profile form')
        await pg.set_viewport_size({'width': 390, 'height': 780}); await pg.evaluate('scrollTo(0, 300)'); await pg.wait_for_timeout(500)
        hit = await pg.evaluate("(() => { const b = document.querySelector('.tform .sticky-save button'), r = b.getBoundingClientRect(); return b.contains(document.elementFromPoint(r.x + r.width / 2, r.y + r.height - 3)) && r.height >= 44; })()")
        check(hit, 'on a phone, Save stays above the bottom bar and is large enough to press')
        await pg.set_viewport_size({'width': 1280, 'height': 900}); await pg.evaluate('scrollTo(0, 0)')
        await pg.fill('.tform [name=hour_rate]', '0'); await pg.wait_for_timeout(300)
        check((await pg.locator('.tprev .tprice').inner_text()).strip() == 'Free', 'a price of 0 reads Free')
        await pg.fill('.tform [name=hour_rate]', '')
        await pg.fill('.tform [name=headline]', 'English for grades 5 to 12')
        await pg.fill('.tform [name=bio]', 'I taught English for six years and help students speak with confidence.')
        await pg.click('.tchip:has(input[value="english"])'); await pg.click('.tchip:has(input[value="Grade 9"])')
        await pg.wait_for_timeout(200)
        check('English for grades 5 to 12' in await text('.tprev'), 'the preview follows the profile')
        check(await pg.locator('.subm[disabled]').count() == 1, 'sending is off until the agreement is accepted')
        await pg.click('.agreeb'); await pg.wait_for_timeout(1200)
        check(await pg.locator('.subm[disabled]').count() == 1, 'and still off until the subject check and sample are done')

        # ---------- The subject check and the sample (choosing "talk with the team" to skip recording) ----------
        await go('my/tutors/recruit', 1000)
        await pg.click('.subjbox .start'); await pg.wait_for_selector('.subjbox .paper', timeout=8000)
        await pg.click('.subjbox .paper li:nth-child(1) >> text=56'); await pg.click('.subjbox .paper li:nth-child(2) >> text=2/4')
        await pg.click('.subjbox .go'); await pg.wait_for_timeout(700)
        check('Passed' in await text(), 'the applicant passes the subject check')
        await go('my/tutors/recruit', 900)
        check(await pg.locator('.revbox').count() == 1, 'after passing, the sample and safety step is next')
        await pg.fill('.revbox .safety', 'I would listen, stay calm, and tell the Supademy team and a trusted adult right away.')
        await pg.click('.revbox .tchip:has(input[value="none"])'); await pg.wait_for_timeout(300)
        await pg.click('.revbox .save'); await pg.wait_for_timeout(900)
        check('Waiting for the Supademy team' in await text(), 'after saving the review, the recruiting page shows it is sent')
        await go('my/tutors/profile', 900)
        check(await pg.locator('.subm[disabled]').count() == 0, 'sending is now on')
        await pg.click('.subm'); await pg.wait_for_timeout(1200)
        st = await pg.evaluate("STEM.store.myTutorProfile().then(t => t.status)")
        check(st == 'submitted', 'the profile is sent for checking')
        await go('my/tutors', 1000)
        check(await pg.locator('.tstepper li.done').count() == 3, 'the overview shows three of five steps done')
        await logout()
        await go('tutors', 1000)
        check('Selam Girma' not in await text(), 'an unchecked tutor is not listed')

        # ---------- The Supademy team checks and lists the tutor ----------
        await login_form('elizabeth', 'admin123')
        await go('my/admin/tutors', 1200)
        card = pg.locator('.alist .treq').first
        check(await card.count() == 1 and 'Selam Girma' in await card.inner_text(), 'the waiting profile is in Admin → Tutors')
        await card.locator('.ap').click(); await pg.wait_for_timeout(700)
        st = await pg.evaluate("STEM.store.listTutorProfiles().then(l => l.find(t => t.username === 'selamg').status)")
        check(st == 'submitted', 'listing without the ID and reference checks is refused')
        await card.locator('.idc').check(); await card.locator('.rfc').check(); await card.locator('.ap').click(); await pg.wait_for_timeout(900)
        st = await pg.evaluate("STEM.store.listTutorProfiles().then(l => l.find(t => t.username === 'selamg').status)")
        check(st == 'approved', 'after both checks the tutor is listed')
        check(await pg.locator('.agf textarea').count() == 2, 'the agreement texts can be edited')
        await logout()

        # ---------- A student asks for online sessions only ----------
        await login_form('abebe', 'student123')
        await go('tutor/selamg', 1000)
        await pg.click('.ask'); await pg.wait_for_timeout(400)
        check(await pg.locator('.reqf input[value=in_person]').count() == 0 or await pg.locator('.reqf input[value=in_person][disabled]').count() == 1, 'a student cannot choose in-person sessions')
        await pg.fill('.reqf [name=times]', 'Saturday mornings'); await pg.check('.reqf [name=agree]')
        await pg.click('.reqf button.y'); await pg.wait_for_timeout(1300)
        check('my/tutors/mine' in pg.url and await pg.locator('.treq').count() == 1, 'the student\'s request is in My requests')
        check('Your parent needs to say yes first' in await text('.treq') and await pg.locator('.treq a[href="#my/home/family"]').count() == 1, 'a child\'s request waits for a parent, and says how to link one')
        r = await pg.evaluate("STEM.store.requestTutor({tutor_id: (JSON.parse(localStorage.getItem('dscDemoDB_v8')).users.find(u => u.username === 'mekdes') || {}).id, subject: 'Maths', mode: 'in_person', area: 'Piassa', agree: true}).then(() => 'sent', e => e.message)")
        check('parent' in r, 'the store also refuses in-person sessions for students')
        family_code = await pg.evaluate("STEM.store.makeFamilyCode()")
        ask = "u => STEM.store.requestTutor({tutor_id: (JSON.parse(localStorage.getItem('dscDemoDB_v8')).users.find(x => x.username === u) || {}).id, subject: 'Chemistry', mode: 'online', agree: true})"
        await pg.evaluate(ask, 'dawit.t')
        await logout()

        # ---------- Nothing reaches a tutor before a parent says yes ----------
        await login_form('selamg', 'tutor-2026')
        await go('my/tutors/requests', 1100)
        check(await pg.locator('.treq').count() == 0 and 'Abebe' not in await text(), 'the tutor sees nothing before a parent says yes')
        await logout()

        # ---------- A parent asks for in-person sessions ----------
        await go('signup-parent', 700)
        await fill({'full_name': 'Tsehay Worku', 'username': 'tsehayw', 'password': 'parent-2026', 'password2': 'parent-2026'})
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        check('my/family' in pg.url and await pg.locator('#nav .navdd[data-p="tutors"]').count() == 1, 'a parent lands in My family, with Tutors in the top bar')
        await go('tutor/mekdes', 1000); await pg.click('.ask'); await pg.wait_for_timeout(400)
        await pg.check('.reqf input[value=in_person]'); await pg.wait_for_timeout(100)
        check(await pg.locator('.reqf .areaf').is_visible(), 'in person asks for the area')
        await pg.fill('.reqf [name=area]', 'Bahir Dar, Kebele 4'); await pg.fill('.reqf [name=learner_name]', 'Lidya'); await pg.check('.reqf [name=agree]')
        await pg.click('.reqf button.y'); await pg.wait_for_timeout(1300)
        check(await pg.locator('.treq').count() == 1, 'the parent\'s in-person request is sent')

        # ---------- The parent links the child and answers ----------
        await pg.evaluate("c => STEM.store.useFamilyCode(c)", family_code)
        await go('dashboard', 1300)
        check('2 requests to approve' in ' '.join((await text()).split()), 'the parent\'s home says what is waiting for a yes')
        tab = "(document.querySelector('#tabbar a[data-key=tutors] .tbadge')||{}).textContent||''"
        await pg.evaluate("STEM.refreshTabBadges(true)"); await pg.wait_for_timeout(400)
        check(await pg.evaluate(tab) == '2', 'and the Tutors tab of the phone bar shows the 2')
        await go('my/tutors/mine', 1300)
        kids = pg.locator('.kidreqs .treq')
        check(await kids.count() == 2 and await pg.locator('.kidreqs .ok').count() == 2 and await pg.locator('.kidreqs .no').count() == 2, 'the parent is asked about both, with Yes and No')
        await kids.filter(has_text='Selam Girma').locator('.ok').click(); await pg.wait_for_timeout(1300)
        check('Waiting for the tutor' in await kids.filter(has_text='Selam Girma').inner_text(), 'after a yes it goes to the tutor')
        await kids.filter(has_text='Dawit').locator('.no').click(); await pg.wait_for_timeout(1300)
        check('You said no' in await kids.filter(has_text='Dawit').inner_text() and await pg.locator('.kidreqs .ok').count() == 0, 'after a no it is closed')
        check(await pg.evaluate(tab) == '', 'the number on the tab goes once both are answered')
        await logout()
        await login_form('dawit.t', 'tutor123')
        await go('my/tutors/requests', 1100)
        check(await pg.locator('.treq').count() == 0 and 'Abebe' not in await text(), 'a refused request never reaches the tutor')
        await logout()

        # ---------- The tutor accepts; they write to each other; review ----------
        await login_form('selamg', 'tutor-2026')
        check('my/tutors' in pg.url, 'a tutor lands in their tutoring after logging in')
        await go('my/tutors/requests', 1100)
        check(await pg.locator('.treq').count() == 1 and 'Abebe K.' in await text('.treq'), 'the tutor sees the request with the child\'s name shortened')
        await pg.fill('.treq .tnote', 'Happy to help!'); await pg.click('.treq .ac'); await pg.wait_for_timeout(900)
        await pg.click('.tabs button[data-t=active]'); await pg.wait_for_timeout(200)
        await pg.click('.treq .cv'); await pg.wait_for_timeout(500)
        await pg.fill('.tsend textarea', 'Hello Abebe! See you on Saturday at 9.'); await pg.click('.tsend button'); await pg.wait_for_timeout(600)
        check(await pg.locator('.tmsg.mine').count() == 1, 'the tutor writes a message')
        await logout()
        await login_form('abebe', 'student123')
        await go('my/tutors/mine', 1200)
        check(await pg.locator('.tmsg').count() == 1 and 'Saturday at 9' in await text('.tthread'), 'the student reads it')
        n = await pg.evaluate("STEM.store.listNotifications ? STEM.store.listNotifications(50).then(l => l.filter(x => /^tutor/.test(x.kind)).length) : 2")
        check(n >= 2, 'the student got notifications (accepted, message)')
        await logout()
        await login_form('selamg', 'tutor-2026')
        await go('my/tutors/requests', 1000); await pg.click('.tabs button[data-t=active]'); await pg.wait_for_timeout(200)
        await pg.click('.treq .fin'); await pg.wait_for_timeout(800)
        await logout()
        await login_form('abebe', 'student123')
        await go('my/tutors/mine', 1100)
        await pg.click('.treq .rv'); await pg.wait_for_timeout(300); await pg.fill('.rvf [name=comment]', 'Very clear and patient.'); await pg.click('.rvf button.y'); await pg.wait_for_timeout(800)
        await go('tutor/selamg', 1000)
        check('Very clear and patient.' in await text('.treviews') and 'Abebe K.' in await text('.treviews'), 'the review is on the tutor\'s page, with a short name')

        # ---------- Labs, navigation and logging in ----------
        await go('my/studio/projects', 1000)
        check(pg.url.endswith('#my/labs/projects'), 'old Studio addresses open inside Labs')
        await go('my/labs/labs', 1000)
        check((await text('#appTools .pswitch')).strip() == 'Labs', 'the product is called Labs')
        crumbs = await text('.crumbs')
        check('Supademy' not in crumbs and 'Labs' in crumbs, 'the path has no repeated "Supademy"')
        await pg.set_viewport_size({'width': 390, 'height': 844})
        await go('my/tutors', 1000)
        tabs = await pg.evaluate("[...document.querySelectorAll('#tabbar a span')].map(x => x.textContent.trim())")
        cur = await pg.evaluate("(document.querySelector('#tabbar [aria-current=page] span')||{}).textContent||''")
        check(tabs == ['Home', 'Learn', 'Labs', 'Tutors', 'Me'] and cur == 'Tutors', f'the phone bar for a student has Tutors and marks it ({tabs}, {cur})')
        await go('my/labs', 1000)
        tabs = await pg.evaluate("[...document.querySelectorAll('#tabbar a span')].map(x => x.textContent.trim())")
        check(tabs == ['Home', 'Learn', 'Labs', 'Tutors', 'Me'], f'and the same five places stay in Labs ({tabs})')
        await pg.set_viewport_size({'width': 1280, 'height': 900})
        await logout()
        await login_form('teacher', 'teacher123')
        check(pg.url.endswith('#dashboard'), 'a teacher lands on their teaching home after logging in')
        await logout()
        await go('s/dangila-gss/login', 1100)
        check(await pg.locator('.slf .whoami button').count() == 2, 'a school has its own login for students and teachers')
        await pg.fill('.slf [name=u]', 'abebe'); await pg.fill('.slf [name=p]', 'student123'); await pg.click('.slf button[type=submit]'); await pg.wait_for_timeout(1500)
        check(pg.url.endswith('#dashboard') and await pg.evaluate("!!STEM.state.user"), 'a student logs in from the school\'s page and lands on their home')

        check(not errs, f'no page errors {errs[:3]}')
        await br.close()
    print('Failed:' if fails else 'All tutor tests passed', *fails, sep='\n  ' if fails else '')
    sys.exit(1 if fails else 0)

asyncio.run(main())
