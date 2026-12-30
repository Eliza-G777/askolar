"""Supademy schools (demo store): a school asks to join, the Supademy team creates it, its admin sets up the site,
pages and notices, teachers join with the teacher code or by approval, students join with a class code,
and two schools never see each other's people.
    python3 apps/web/tests/e2e/regression_schools.py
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
        pg.on('dialog', lambda d: asyncio.ensure_future(d.accept()))
        async def go(r, t=800): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def login(u, pw):
            await pg.evaluate(f"STEM.store.signIn('{u}', '{pw}')"); await pg.wait_for_timeout(900)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600)
        async def fill(form):
            for k, v in form.items(): await pg.fill(f'form.signform [name={k}]', v)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).textContent||''")
        h2 = lambda: pg.evaluate("(document.querySelector('#dyn h2')||{}).textContent||''")
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- A school asks to join; the Supademy team creates it ----------
        await go('signup-school', 700)
        await fill({'sname': 'Bahir Dar Academy', 'city': 'Bahir Dar', 'region': 'Amhara', 'students': '600', 'full_name': 'Ato Getachew Mulu', 'role': 'Director',
                    'email': 'office@example.org', 'username': 'bdprincipal', 'password': 'school-2026', 'password2': 'school-2026'})
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        await logout()
        await login('elizabeth', 'admin123')
        await go('my/admin/schools', 1200)
        mk = pg.locator('button.mk').first
        check(await mk.count() == 1, 'the Supademy team sees "Create the school" for the request')
        await mk.click(); await pg.wait_for_timeout(400)
        check(await pg.input_value('.mkf [name=slug]') == 'bahir-dar-academy', 'the address is suggested from the name')
        await pg.click('.mkf button.y'); await pg.wait_for_timeout(1200)
        sid = await pg.evaluate("STEM.store.getSchool('bahir-dar-academy').then(s => s && s.id)")
        check(bool(sid), 'the school is created')
        check('Bahir Dar Academy' in await text() and 'School created' in await text(), 'the request shows the school was created')
        await logout()

        # ---------- The principal is the school admin and sets up the site ----------
        await login('bdprincipal', 'school-2026')
        ms = await pg.evaluate("STEM.state.mySchool && {name: STEM.state.mySchool.name, admin: STEM.state.mySchool.admin}")
        check(ms and ms['name'] == 'Bahir Dar Academy' and ms['admin'], 'the principal is admin of the new school')
        await go('my/school', 1200)
        check('Bahir Dar Academy' in await h2(), 'My school opens with the school\'s name')
        check(await pg.locator('#appSide a[href="#my/school/site"]').count() == 1, 'the school admin has Customize the site in the menu')
        check(await pg.locator('.setup li').count() == 8, 'the overview has a set-up checklist (site, people and the school year)')
        await go('my/school/site', 1000)
        await pg.fill('.sform2 [name=tagline]', 'Learning by doing')
        await pg.fill('.sform2 [name=about]', 'A secondary school by Lake Tana.\n\n- Grades 9 to 12\n- A strong science club')
        await pg.evaluate("document.querySelector('.sform2 [name=color]').value = '#0f766e'; document.querySelector('.sform2').dispatchEvent(new Event('input'))")
        check('Learning by doing' in await text('.spreview'), 'the preview follows what you type')
        await pg.click('.sform2 .sticky-save button.y'); await pg.wait_for_timeout(900)
        sc = await pg.evaluate("STEM.store.getSchool('bahir-dar-academy')")
        check(sc['tagline'] == 'Learning by doing' and sc['color'] == '#0f766e', 'the site settings are saved')
        await go('my/school/pages', 1000)
        await pg.click('.starter[data-i="0"]'); await pg.wait_for_timeout(300)
        check(await pg.input_value('.pform2 [name=slug]') == 'admissions', 'a starter page fills the form')
        await pg.check('.pform2 [name=published]'); await pg.click('.pform2 button.y:not(.pv)'); await pg.wait_for_timeout(800)
        check(await pg.locator('.prows li').count() == 1, 'the page is listed')
        await go('my/school/news', 900)
        await pg.click('.addn'); await pg.wait_for_timeout(200)
        await pg.fill('.nform [name=title]', 'School opens on Supademy'); await pg.fill('.nform [name=body]', 'Welcome, everyone.')
        await pg.click('.nform button.y'); await pg.wait_for_timeout(700)
        check(await pg.locator('.nlist .drows li').count() == 1, 'a notice is posted')
        await go('my/school/join', 900)
        tcode = (await text('.tcode')).strip()
        check(len(tcode) == 8 and tcode.startswith('T'), 'the school admin sees the teacher code')
        await pg.evaluate("STEM.ui.copy = t => { window.copied = t; }"); await pg.click('.bigcode .newc'); await pg.locator('.modal button', has_text='Make a new code').last.click()
        await pg.wait_for_function("old => (document.querySelector('.tcode') || {}).textContent !== old", arg=tcode); tcode = (await text('.tcode')).strip(); await pg.click('.bigcode .cpc')
        check(await pg.evaluate('window.copied') == tcode, 'after a new code, Copy takes the new one')
        await pg.evaluate("STEM.store.saveClass({name: 'Grade 10 Physics B', subject_id: 'physics', grade: 'Grade 10'})"); await pg.wait_for_timeout(300)
        bcode = await pg.evaluate("STEM.store.listClasses().then(l => (l.find(c => c.name === 'Grade 10 Physics B') || {}).code)")
        check(bool(bcode), 'the school admin creates a class')
        n = await pg.evaluate("STEM.store.listProfiles().then(l => l.filter(p => p.username === 'abebe').length)")
        check(n == 0, 'the new school does not see school 1\'s students')
        n = await pg.evaluate("STEM.store.listClasses().then(l => l.length)")
        check(n == 1, 'and none of school 1\'s classes')
        await logout()

        # ---------- The public site ----------
        await go('s/bahir-dar-academy', 1200)
        check('Bahir Dar Academy' in await text('.shero2') and 'Learning by doing' in await text('.shero2'), 'the site shows the name and short line')
        check(await pg.locator('.snav a[href="#s/bahir-dar-academy/admissions"]').count() == 1, 'the published page is in the site\'s menu')
        check('School opens on Supademy' in await text('.snews'), 'the site shows the notice')
        check(await pg.locator('.sabout li').count() == 2, 'the About text keeps its list')
        await go('s/bahir-dar-academy/admissions', 900)
        check('Who can join' in await text('.spage'), 'a page opens on the site')
        await go('academy/bahir-dar-academy', 1200)
        check('#s/bahir-dar-academy' in pg.url, 'the old school address opens the new site')
        await go('academy', 1200)
        check(await pg.locator('a.pcard.school[href="#s/bahir-dar-academy"]').count() == 1, 'the school is in the list of schools')

        # ---------- Teachers join with the code, or ask and are approved ----------
        await go('s/bahir-dar-academy/join', 900)
        await pg.click('[data-jointeach]'); await pg.wait_for_timeout(900)
        check(await pg.evaluate("document.querySelector('form.signform [name=school]').value") == 'bahir-dar-academy', 'the school is chosen when coming from its site')
        await fill({'code': tcode, 'full_name': 'Hana Bekele', 'subject': 'Physics', 'username': 'hanab', 'password': 'teach-2026', 'password2': 'teach-2026'})
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        u = await pg.evaluate("STEM.state.user && {role: STEM.state.user.role, s: STEM.state.mySchool && STEM.state.mySchool.slug, a: STEM.state.mySchool && STEM.state.mySchool.admin}")
        check(u and u['role'] == 'teacher' and u['s'] == 'bahir-dar-academy' and not u['a'], 'the teacher code makes a teacher of the school (not an admin)')
        await go('my/school/site', 900)
        check('Not available' in await h2(), 'a teacher who is not an admin cannot customize the site')
        await go('my/school/people', 1000)
        check(await pg.locator('button.act').count() == 0, 'and cannot manage people')
        await logout()
        await go('signup-teacher', 900)
        await pg.select_option('form.signform [name=school]', 'bahir-dar-academy')
        await fill({'full_name': 'Selam Tadesse', 'subject': 'Maths', 'username': 'selamt', 'password': 'teach-2026', 'password2': 'teach-2026'})
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        check(await pg.evaluate("STEM.state.user.role") == 'pending', 'without the code a teacher waits for approval')
        await logout()
        await login('bdprincipal', 'school-2026')
        await go('my/school/people', 1200)
        check(await pg.locator('.tabs button.on[data-t="waiting"]').count() == 1, 'the school admin sees the waiting tab first')
        await pg.locator('button.act[data-a="approve"]').first.click(); await pg.wait_for_timeout(900)
        role = await pg.evaluate("STEM.store.schoolPeople(STEM.state.mySchool.id).then(l => (l.find(p => p.username === 'selamt') || {}).role)")
        check(role == 'teacher', 'the school admin approves the teacher')
        await logout()

        # ---------- Students join with a class code; never another school's class ----------
        await go('signup-student', 900)
        await fill({'code': bcode, 'full_name': 'Dawit Mulu', 'username': 'dawitm', 'password': 'dawit1', 'password2': 'dawit1'})
        await pg.select_option('form.signform [name=grade]', 'Grade 10')
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        check(await pg.evaluate("STEM.state.user && STEM.state.user.school_id") == sid, 'a class code puts the student in the school')
        code1 = await pg.evaluate("JSON.parse(localStorage.getItem('dscDemoDB_v8')).classes.find(c => c.school_id === undefined || c.school_id === 'school-1' || c.school_id === STEM.DEFAULT_SCHOOL.id).code")
        r = await pg.evaluate(f"STEM.store.joinClass('{code1}').then(() => 'joined', e => e.message)")
        check('another school' in r, 'a student cannot join another school\'s class')
        await logout()

        # ---------- School 1 does not see school 2 ----------
        await login('teacher', 'teacher123')
        names = await pg.evaluate("STEM.store.listProfiles().then(l => l.map(p => p.username))")
        check('dawitm' not in names and 'hanab' not in names and 'abebe' in names, 'a school 1 teacher sees only school 1 people')
        await go('s/bahir-dar-academy', 1000)
        check(await pg.locator('.smanage').count() == 0, 'another school\'s teacher gets no Manage button')
        await logout()

        # ---------- The Supademy team can suspend a school ----------
        await login('elizabeth', 'admin123')
        await go('my/admin/schools', 1200)
        await pg.select_option(f'select.sst[data-id="{sid}"]', 'suspended'); await pg.wait_for_timeout(300)
        await pg.click('.modal .yes'); await pg.wait_for_timeout(700)
        await logout()
        await go('s/bahir-dar-academy', 1000)
        check('not found' in (await h2()).lower() or 'not open' in (await text()).lower(), 'a suspended school\'s site is closed')

        check(not errs, f'no page errors {errs[:3]}')
        await br.close()
    print('Failed:' if fails else 'All school tests passed', *fails, sep='\n  ' if fails else '')
    sys.exit(1 if fails else 0)

asyncio.run(main())
