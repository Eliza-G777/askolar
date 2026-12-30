"""School administration (demo store): the school's admin sets up the year, sections and calendar; a teacher keeps a
gradebook and takes attendance; report cards are written, published and reach the student and a linked parent.
Also: the Supademy team's overview and grouped menus, and labs per role (students keep progress and lab reports,
teachers get class tools, visitors just use the labs).
    python3 apps/web/tests/e2e/regression_school_admin.py
"""
import asyncio, os, sys, datetime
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
        async def go(r, t=1000): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600)
        async def login(u, pw):
            await go('login', 700); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(1600)
        async def shot(name):
            if OUT: await pg.screenshot(path=os.path.join(OUT, name + '.png'), full_page=True)
        async def yes(): await pg.click('.modal .yes'); await pg.wait_for_timeout(1000)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        uid = lambda name: pg.evaluate(f"(JSON.parse(localStorage.getItem('dscDemoDB_v8')).users.find(u => u.username === '{name}') || {{}}).id")
        today = datetime.date.today()
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- Visitors: labs work, nothing is tracked ----------
        await go('physics', 2000)
        check('Log in' in await text('#dyn .subhead') and await pg.locator('.pbadge .badge').count() == 0, 'visitors use the labs freely and are told how to save progress')
        check(await pg.locator('.lreport').count() == 0 and await pg.locator('.ltools').count() == 0, 'visitors see no lab report drawer and no teacher tools')

        # ---------- The Supademy team: overview and grouped menu ----------
        await login('elizabeth', 'admin123')
        check(pg.url.endswith('#my/admin'), 'the Supademy admin lands on the Administration overview')
        check('Supademy at a glance' in await text() and await pg.locator('.stats .stat').count() == 4, 'the overview shows the numbers')
        check('Account waiting for approval' in await text() or 'Accounts waiting for approval' in await text(), 'needs attention lists accounts waiting for approval')
        groups = await pg.evaluate("[...document.querySelectorAll('#appSide .sgroup')].map(x => x.textContent)")
        check(groups == ['People', 'Learning content', 'Communication', 'Safety', 'Settings'], 'the admin menu is grouped in five categories')
        check(await pg.locator('#appSide .sitem.soon').count() == 0, 'no "soon" items in the admin menu')
        await shot('admin_overview')
        r = await pg.evaluate(f"STEM.store.setSchoolMember('{await uid('teacher')}', 'admin').then(() => 'ok', e => e.message)")
        check(r == 'ok', 'the Supademy team makes the demo teacher a school admin')
        await logout()

        # ---------- A teacher who is not a school admin cannot change the year ----------
        r = await pg.evaluate("STEM.store.signIn('abebe', 'student123').then(() => STEM.store.saveTerm({ school_id: STEM.state.user.school_id || 'school-1', name: 'X', starts_on: '2026-01-01', ends_on: '2026-02-01' })).then(() => 'saved', e => e.message)")
        check(r != 'saved', 'a student cannot add a term')
        await logout()

        # ---------- The school admin: year, sections, calendar ----------
        await login('teacher', 'teacher123')
        check(pg.url.endswith('#my/school'), 'a school admin lands in My school')
        groups = await pg.evaluate("[...document.querySelectorAll('#appSide .sgroup')].map(x => x.textContent)")
        check(groups == ['More'] and await pg.locator('#appSide .sidenav>.sitem').count() == 7, 'the school admin menu is seven pages, then More')
        check('School year' in await text() and 'Add the terms' in await text('.setup'), 'the overview shows the school year, and its first steps join the set-up checklist')
        await go('my/school/year')
        await pg.click('.addt >> nth=0'); await pg.wait_for_timeout(300)
        await pg.fill('.dlg [name=name]', 'Semester 1')
        await pg.fill('.dlg [name=starts_on]', str(today - datetime.timedelta(days=30))); await pg.fill('.dlg [name=ends_on]', str(today + datetime.timedelta(days=60)))
        await pg.click('.dlg button.y'); await pg.wait_for_timeout(900)
        check('Semester 1' in await text() and 'Current term' in await text(), 'the admin adds the current term')
        await pg.click('.addt >> nth=0'); await pg.wait_for_timeout(300)
        await pg.fill('.dlg [name=name]', 'Bad term'); await pg.fill('.dlg [name=starts_on]', '2027-03-01'); await pg.fill('.dlg [name=ends_on]', '2027-01-01')
        await pg.click('.dlg button.y'); await pg.wait_for_timeout(700)
        check('before the first day' in await text('.modal'), 'a term that ends before it starts is refused')
        await pg.click('.modal .c'); await pg.wait_for_timeout(300)

        await go('my/school/sections')
        await pg.click('.adds >> nth=0'); await pg.wait_for_timeout(300)
        await pg.fill('.dlg [name=name]', '9A'); await pg.fill('.dlg [name=grade]', '9')
        await pg.select_option('.dlg [name=homeroom_teacher]', await uid('teacher'))
        await pg.click('.dlg button.y'); await pg.wait_for_timeout(900)
        check(await pg.locator('.seccard').count() == 1 and 'Homeroom: Demo' in await text('.seccard'), 'the admin adds section 9A with its homeroom teacher')
        await pg.click('.seccard .mem'); await pg.wait_for_timeout(400)
        n = await pg.locator('.mlist .mrow').count()
        await pg.fill('.mq', 'abebe'); await pg.wait_for_timeout(100)
        check(await pg.locator('.mlist .mrow:not([hidden])').count() == 1, 'the student list can be searched')
        await pg.fill('.mq', '')
        for i in range(n): await pg.locator('.mlist .mrow input').nth(i).check()
        await pg.click('.dlg button.y'); await pg.wait_for_timeout(900)
        check(f'{n} students' in await text('.seccard'), f'all {n} students are put in 9A')
        await shot('school_sections')

        await go('my/school/calendar')
        await pg.click('.adde >> nth=0'); await pg.wait_for_timeout(300)
        await pg.fill('.dlg [name=title]', "Parents' day"); await pg.select_option('.dlg [name=kind]', 'meeting')
        await pg.fill('.dlg [name=starts_on]', str(today + datetime.timedelta(days=7)))
        await pg.click('.dlg button.y'); await pg.wait_for_timeout(900)
        await pg.click('.adde >> nth=0'); await pg.wait_for_timeout(300)
        await pg.fill('.dlg [name=title]', 'Staff planning'); await pg.uncheck('.dlg [name=public]')
        await pg.click('.dlg button.y'); await pg.wait_for_timeout(900)
        check(await pg.locator('.evlist li').count() == 2, 'the admin puts two dates on the calendar')
        slug = await pg.evaluate("STEM.state.mySchool.slug")
        await go('s/' + slug, 1500)
        t = await text('.sevwrap')
        check("Parents' day" in t and 'Staff planning' not in t, 'the school site shows public dates only')

        # ---------- Gradebook ----------
        abebe = await uid('abebe')
        cls = await pg.evaluate(f"(() => {{ const d = JSON.parse(localStorage.getItem('dscDemoDB_v8')); const m = d.class_members.find(m => m.user_id === '{abebe}' && m.role === 'student'); return m && m.class_id; }})()")
        await go('my/academy/gradebook', 1200)
        if cls and await pg.locator('.gc').count(): await pg.select_option('.gc', cls); await pg.wait_for_timeout(1200)
        await pg.click('.adda >> nth=0'); await pg.wait_for_timeout(300)
        await pg.fill('.dlg [name=title]', 'Chapter 1 test'); await pg.fill('.dlg [name=max_points]', '20'); await pg.fill('.dlg [name=weight]', '50')
        check(await pg.locator('.dlg [name=term_id] option:checked').inner_text() == 'Semester 1', 'a new test is put in the current term')
        await pg.click('.dlg button.y'); await pg.wait_for_timeout(1000)
        cell = pg.locator(f'tr[data-u="{abebe}"] .gin').first
        check(await cell.count() == 1, 'the gradebook has a box for each student')
        await cell.fill('25'); await pg.wait_for_timeout(100)
        check(await pg.locator('.gin.bad').count() == 1 and await pg.locator('.gsave[disabled]').count() == 1, 'a mark above the maximum is flagged and cannot be saved')
        await cell.fill('15'); await pg.wait_for_timeout(100)
        check('1 change' in await text('.gchg'), 'unsaved changes are counted')
        await pg.click('.gsave'); await pg.wait_for_timeout(1200)
        check('75%' in await text(f'tr[data-u="{abebe}"] .gbres'), 'the weighted result is 75%')
        await shot('gradebook')

        # ---------- Attendance ----------
        await go('my/academy/attendance', 1300)
        check('Not taken yet' in await text('.filters'), 'today\'s register is not taken yet')
        await pg.click(f'.atlist li[data-u="{abebe}"] button[data-s=late]')
        await pg.fill(f'.atlist li[data-u="{abebe}"] .atnote', 'Bus was late')
        await pg.click('.asave'); await pg.wait_for_timeout(1300)
        check('Taken for this day' in await text('.filters') and await pg.locator(f'.atlist li[data-u="{abebe}"] button[data-s=late][aria-pressed=true]').count() == 1, 'the register is saved, with Abebe late')
        r = await pg.evaluate(f"STEM.store.saveAttendance(STEM.state.mySchool && (JSON.parse(localStorage.getItem('dscDemoDB_v8')).school_sections.find(x => x.school_id === STEM.state.mySchool.id).id), '{today + datetime.timedelta(days=3)}', []).then(() => 'saved', e => e.message)")
        check('future' in r, 'attendance for a future day is refused')
        await shot('attendance')

        # ---------- Report cards ----------
        await go('my/school/reportcards', 2000)
        row = pg.locator('.rcwrap tr', has_text='Abebe')
        check(await row.count() == 1 and '75%' in await row.inner_text(), 'the report card list shows Abebe with 75%')
        await row.locator('.cm').click(); await pg.wait_for_timeout(300)
        await pg.fill('.dlg [name=homeroom_comment]', 'Abebe works hard and helps others.')
        await pg.fill('.dlg [name=principal_comment]', 'Keep it up.')
        await pg.click('.dlg button.y'); await pg.wait_for_timeout(1500)
        await pg.click('.pub'); await pg.wait_for_timeout(300); await yes(); await pg.wait_for_timeout(1200)
        check('Published' in await pg.locator('.rcwrap tr', has_text='Abebe').inner_text(), 'the admin publishes the report cards of 9A')
        await pg.locator('.rcwrap tr', has_text='Abebe').locator('.vw').click(); await pg.wait_for_timeout(800)
        t = await text('.modal .rcard')
        check('Semester 1' in t and 'Chapter' not in t and '75%' in t and 'works hard' in t and '1 late' in t, 'the report card shows the term, result, attendance and comments')
        await shot('report_card')
        await pg.click('.modal .cl')

        # ---------- Families: a code for the parent ----------
        await go('my/school/families', 1200)
        await pg.fill('.fq', 'abebe'); await pg.wait_for_timeout(100)
        await pg.locator('.flist li:not([hidden]) .mk').first.click(); await pg.wait_for_timeout(800)
        code = (await text('.modal .slipcode')).strip()
        check(len(code) == 8, 'the school makes a one-time family code')
        await pg.keyboard.press('Escape')
        await logout()

        # ---------- The student ----------
        await login('abebe', 'student123')
        groups = await pg.evaluate("STEM.shell.groupsFor(STEM.APPS.academy).map(g => g.title)")
        check(groups[-1] == 'My work' and len(groups) == 2, 'the student\'s Learn menu is the shared lessons group and My work')
        await go('my/academy/grades', 1500)
        check('Class marks' in await text() and '75%' in await text('.gclass'), 'the student sees the mark in Grades')
        await go('my/academy/reportcards', 1000)
        await pg.click('.vw'); await pg.wait_for_timeout(800)
        check('75%' in await text('.modal .rcard'), 'the student opens the published report card')
        await pg.keyboard.press('Escape')
        await go('my/academy/attendance', 1000)
        check('Bus was late' in await text(), 'the student sees the late day with the note')
        notes = await pg.evaluate("STEM.store.listNotifications(20).then(l => l.map(n => n.title))")
        check('Your report card is ready' in notes, 'the student is told the report card is ready')
        await go('physics', 2000)
        check(await pg.locator('.lreport').count() > 0 and await pg.locator('.pbadge .badge').count() > 0 and await pg.locator('.ltools').count() == 0, 'students keep progress and lab reports in the labs')
        await go('my/labs', 900)
        check(await pg.locator('#appSide a[href="#reports"]').count() == 1, 'students have Lab reports in the Labs menu')
        await logout()

        # ---------- A parent links with the code ----------
        await go('signup-parent', 700)
        for k, v in {'full_name': 'Almaz Kebede', 'username': 'almazk', 'password': 'parent-2026', 'password2': 'parent-2026'}.items(): await pg.fill(f'form.signform [name={k}]', v)
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        check('my/family' in pg.url and 'No child is linked yet' in await text(), 'a new parent lands in My family')
        await go('my/family/link', 800)
        await pg.fill('.lnk [name=code]', 'WRONG123'); await pg.click('.lnk button.y'); await pg.wait_for_timeout(700)
        check('not right' in await text('.lnk .formmsg'), 'a wrong code is refused')
        await pg.fill('.lnk [name=code]', code.lower()); await pg.click('.lnk button.y'); await pg.wait_for_timeout(1500)
        check('my/family/child/' in pg.url and 'Abebe' in await text('#dyn h2'), 'the parent links with the code and sees the child')
        t = await text()
        check('Semester 1' in t and 'Late' in t and 'Bus was late' in t, 'the parent sees the report card and the late day')
        await pg.click('.vw'); await pg.wait_for_timeout(800)
        check('works hard' in await text('.modal .rcard'), 'the parent opens the report card')
        await pg.keyboard.press('Escape')
        await shot('parent_child')
        r = await pg.evaluate(f"STEM.store.useFamilyCode('{code}').then(() => 'linked', e => e.message)")
        check('already' in r, 'a family code works only once')
        await pg.set_viewport_size({'width': 390, 'height': 800}); await go('my/family', 900)
        tabs = await pg.evaluate("[...document.querySelectorAll('.tabbar a')].map(a => a.getAttribute('href'))")
        check(tabs[:2] == ['#dashboard', '#my/family'] and '#schools' in tabs and tabs[-1] == '#my/home/settings', 'the phone bar for a parent is Home, Family, Tutors, School, Me: ' + ', '.join(tabs))
        await pg.set_viewport_size({'width': 1280, 'height': 900})
        await go('physics', 1600)
        check(await pg.locator('.lreport').count() == 0 and await pg.locator('.doneBtn').count() == 0, 'parents use the labs without lab reports')
        await logout()

        # ---------- The student sees the parent and can remove the link ----------
        await login('abebe', 'student123')
        await go('my/home/family', 1000)
        check('Almaz Kebede' in await text(), 'the student sees the linked parent')

        # ---------- Teachers: class tools in the labs, no lab reports ----------
        await logout(); await login('teacher', 'teacher123')
        await go('physics', 2000)
        check(await pg.locator('.ltools').count() > 0 and await pg.locator('.lreport').count() == 0 and await pg.locator('.doneBtn').count() == 0, 'teachers get class tools and no lab reports in the labs')
        await pg.locator('.ltools [data-teachlab]').first.click(); await pg.wait_for_timeout(1200)
        check('my/labs/teach' in pg.url and await pg.locator('.lq').input_value() != '', 'Assign to a class opens with the lab picked')
        await go('my/labs', 900)
        check(await pg.locator('#appSide a[href="#reports"]').count() == 0 and await pg.locator('#appSide a[href="#my/labs/teach"]').count() == 1, 'the Labs menu has teaching tools instead of lab reports')

        check(not errs, 'no script errors' + ('' if not errs else ': ' + ' | '.join(errs[:3])))
        await br.close()
    print(f'\n{len(fails)} failed' if fails else '\nall passed')
    sys.exit(1 if fails else 0)

asyncio.run(main())
