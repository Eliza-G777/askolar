"""Supademy accounts (demo store): the sign-up chooser, an independent teacher, an independent student
joining that teacher's class, and a school asking to join.
    python3 apps/web/tests/e2e/regression_accounts.py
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
        async def go(r, t=700): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500)
        async def fill(form):
            for k, v in form.items(): await pg.fill(f'form.signform [name={k}]', v)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        await go('signup', 800)
        check(await pg.locator('.kindcard').count() == 6, 'the sign-up page offers six kinds of account')

        # Independent teacher
        await go('signup-educator', 700)
        await fill({'full_name': 'Meron Tesfaye', 'subject': 'Physics', 'username': 'meronedu', 'password': 'teach-2026', 'password2': 'teach-2026'})
        notes = await pg.evaluate("[...document.querySelectorAll('.aunote.on b')].map(b => b.textContent).join()")
        await pg.evaluate("document.querySelectorAll('.audots button')[1].click()")
        check(notes == 'Labs' and await pg.evaluate("[...document.querySelectorAll('.aunote.on b')].map(b => b.textContent).join() + document.querySelectorAll('.aunote[aria-hidden=true]').length") == 'Learn4', 'beside the form one note shows at a time, and a dot brings another')
        await pg.click('.lpeek'); shown = await pg.evaluate("[...document.querySelectorAll('.signform [name^=password]')].map(i => i.type).join()"); await pg.click('.lpeek')
        check(shown == 'text,text' and await pg.locator('.signform input[type=password]').count() == 2, 'the eye shows both passwords, and hides them again')
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        u = await pg.evaluate("STEM.state.user && {role: STEM.state.user.role, ind: STEM.state.user.independent}")
        check(u and u['role'] == 'educator', 'an independent teacher account is created')
        check('my/academy' in pg.url, 'the independent teacher lands in Academy')
        await go('dashboard', 900); t = await pg.inner_text('.uhome')
        check('Create your first class' in t and 'Getting started' in t and 'All work is marked' not in t and 'Marking done' not in t, 'with no class yet, Home says what to do first')
        await pg.evaluate("STEM.store.saveClass({name: 'Meron Physics', subject_id: 'physics', grade: ''})"); await pg.wait_for_timeout(300)
        code = await pg.evaluate("STEM.store.listClasses().then(l => (l.find(c => c.name === 'Meron Physics') || {}).code)")
        check(bool(code), 'the independent teacher creates a class')
        await go('my/labs', 300); await go('dashboard', 900); t = await pg.inner_text('.uhome')
        check('Meron Physics' in t and 'Getting started' not in t, 'and shows the class once there is one')
        n = await pg.evaluate("STEM.store.listClasses().then(l => l.length)")
        check(n == 1, 'the independent teacher sees only their own class')
        n = await pg.evaluate("STEM.store.listProfiles().then(l => l.filter(p => p.role === 'student').length)")
        check(n == 0, 'the independent teacher sees no students before anyone joins')
        await go('my/labs', 1000)
        check(await pg.locator('.ring').count() == 0 and await pg.locator('.stile').count() >= 4, 'their Studio shows subjects without student progress')
        await go('my/labs/mylabs', 800)
        check('Not available' in await pg.evaluate("(document.querySelector('#dyn')||{}).textContent||''"), 'teachers have no "My labs" to submit')
        await logout()

        # Independent student who joins the class later
        await go('signup-student', 700)
        await pg.check('form.signform input[name=how][value=own]'); await pg.wait_for_timeout(100)
        check(await pg.locator('form.signform .codef').is_hidden(), 'learning on your own hides the class code')
        await fill({'full_name': 'Kidus Alemu', 'username': 'kidusown', 'password': 'kidus1', 'password2': 'kidus1'})
        await pg.select_option('form.signform [name=grade]', 'Grade 10')
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        u = await pg.evaluate("STEM.state.user && {role: STEM.state.user.role, ind: STEM.state.user.independent}")
        check(u and u['role'] == 'student' and u['ind'] is True, 'an independent student account is created')
        check('my/labs' in pg.url, 'the independent student lands in Studio')
        m = await pg.evaluate("STEM.store.myMemberships ? STEM.store.myMemberships().then(l => l.length) : 0")
        check(m == 0, 'an independent student belongs to no school')
        await pg.evaluate(f"STEM.store.joinClass('{code}')"); await pg.wait_for_timeout(300)
        n = await pg.evaluate("STEM.store.listClasses().then(l => l.filter(c => c.name === 'Meron Physics').length)")
        check(n == 1, 'the independent student joins the teacher\'s class by code')
        await logout()

        await pg.evaluate("STEM.store.signIn('meronedu', 'teach-2026')"); await pg.wait_for_timeout(800)
        names = await pg.evaluate("STEM.store.listProfiles().then(l => l.filter(p => p.role === 'student').map(p => p.username))")
        check(names == ['kidusown'], 'the teacher now sees exactly the student who joined')
        await logout()

        # A school asks to join
        await go('signup-school', 700)
        await fill({'sname': 'Bahir Dar Academy', 'city': 'Bahir Dar', 'region': 'Amhara', 'students': '600', 'full_name': 'Ato Tesfaye Alemu', 'role': 'Director',
                    'email': 'office@example.org', 'username': 'bdacademy', 'password': 'school-2026', 'password2': 'school-2026'})
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(2000)
        check(await pg.evaluate("STEM.state.user && STEM.state.user.role") == 'pending', 'a school request makes a waiting account')
        await go('dashboard', 1200)
        check('Bahir Dar Academy' in await pg.evaluate("document.querySelector('#dyn').textContent"), 'the school sees its request on its dashboard')
        await logout()

        await pg.evaluate("STEM.store.signIn('elizabeth', 'admin123')"); await pg.wait_for_timeout(800)
        await go('my/admin/schools', 1200)
        check('Bahir Dar Academy' in await pg.evaluate("document.querySelector('#dyn').textContent"), 'the admin sees the school request')
        sel = pg.locator('select.rqs').first
        if await sel.count():
            await sel.select_option('contacted'); await pg.wait_for_timeout(600)
            st = await pg.evaluate("STEM.store.listSchoolRequests().then(l => l[0].status)")
            check(st == 'contacted', 'the admin can mark the request as contacted')
        else: check(False, 'the admin can change the request status')

        check(not errs, f'no page errors {errs[:3]}')
        await br.close()
    print('Failed:' if fails else 'All account tests passed', *fails, sep='\n  ' if fails else '')
    sys.exit(1 if fails else 0)

asyncio.run(main())
