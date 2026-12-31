"""The school office (demo store): the school's admin gives offices and departments and pauses an account; the leaders see the whole
school; a head sees one department; a section has its own page; results open with a code from a slip, without an account.
    python3 apps/web/tests/e2e/regression_school_office.py
"""
import asyncio, os, re, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
OUT = os.environ.get('BRANA_SHOTS', '')
fails = []
def check(ok, label, seen=''):
    print(('ok   ' if ok else 'FAIL ') + label + ('' if ok else f' | saw: {str(seen)[:300]}'))
    if not ok: fails.append(label)

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 1280, 'height': 900})
        await local_only(pg, B)
        errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        # the page opens when its own heading (or an empty note) is there, not after a fixed time
        async def go(r, sel='#dyn h2, #dyn .empty', t=250):
            await pg.goto(B + '#' + r); await pg.wait_for_timeout(200)
            await pg.wait_for_function("s => { const d = document.querySelector('#dyn'); return d && !d.querySelector('.skel') && d.querySelector(s.replace(/#dyn /g, '')); }", arg=sel, timeout=20000); await pg.wait_for_timeout(t)
        async def login(u):
            await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(400)
            await pg.goto(B + '#login'); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]')
            await pg.wait_for_function(f"!!STEM.state.user && STEM.state.user.username === '{u}'", timeout=15000); await pg.wait_for_timeout(700)
        async def shot(name):
            if OUT: await pg.screenshot(path=os.path.join(OUT, name + '.png'), full_page=True)
        text = lambda sel='#dyn': pg.evaluate("s => (document.querySelector(s) || {}).innerText || ''", sel)
        async def refused(js, part): 
            m = await pg.evaluate("async js => { try { await (0, eval)('(' + js + ')')(); return 'allowed'; } catch (e) { return String(e.message); } }", js); return part in m, m
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_function("!!(window.STEM && STEM.store && STEM.route)", timeout=20000)
        check(await pg.evaluate("!STEM.officeStore"), 'a first visit does not load the school office')

        # ---------- The admin: offices, departments, a pause ----------
        await login('demo.almaz'); await go('my/school/staff', '#dyn .stl li')
        t = await text(); check('Principal' in t and 'Science' in t and 'Everyone on the staff' in t, 'staff, offices and departments are listed', t)
        await shot('staff')
        await pg.click('.addd'); await pg.fill('.modal [name=name]', 'Languages'); await pg.click('.modal button.y'); await pg.wait_for_selector('.seccard:has-text("Languages")', timeout=8000)
        await pg.click('.addd'); await pg.fill('.modal [name=name]', 'languages'); await pg.click('.modal button.y'); await pg.wait_for_timeout(500)
        check('Another department has that name' in await text('.modal'), 'two departments cannot share a name', await text('.modal')); await pg.click('.modal .c')
        li = '.stl li:has(.pau)'
        await pg.click(f'{li} .off'); await pg.select_option('.modal [name=office]', 'vice_principal'); await pg.fill('.modal [name=title]', 'Vice principal for teaching'); await pg.click('.modal button.y')
        await pg.wait_for_selector('.offlead:has-text("Vice principal for teaching")', timeout=8000); check(True, 'an office with its own title shows among the leaders')
        await pg.click(f'{li} .pau'); await pg.click('.modal .yes'); await pg.wait_for_selector('.stl .res', timeout=8000)
        role = await pg.evaluate("STEM.store._space.db().users.find(u => u.username === 'demo.bekele').role"); check(role == 'pending', 'a paused teacher has no staff rights', role)
        await shot('staff_paused')
        await pg.click('.stl .res'); await pg.wait_for_selector(li, timeout=8000)
        check(await pg.evaluate("STEM.store._space.db().users.find(u => u.username === 'demo.bekele').role") == 'teacher', 'Restore opens the account again')
        ok, m = await refused("() => STEM.store.pauseSchoolStaff(STEM.state.user.id, true)", 'cannot pause your own'); check(ok, 'nobody pauses their own account', m)

        # ---------- The whole school ----------
        await go('my/school/office', '#dyn table'); t = await text()
        check(all(w in t for w in ('Whole school', 'Sections', 'Teachers', 'Classes', '9A', '11A')), 'the leaders see sections, teachers and classes on one page', t); await shot('office')

        # ---------- A section, and codes ----------
        sid = await pg.evaluate("STEM.store._space.db().school_sections.find(s => s.name === '11A' && s.school_id === STEM.state.mySchool.id).id")
        await go('my/school/section/' + sid, '#dyn .secmarks'); t = await text()
        check('Overall' in t and 'Results with a code' in t, 'a section shows its students in every class', t); await shot('section')
        term = await pg.evaluate("document.querySelector('.pt').value")
        await pg.evaluate("([t, s]) => STEM.store.publishReportCards(t, s, false)", [term, sid])
        await pg.click('.mk'); await pg.wait_for_selector('.modal .codelist li', timeout=8000); await shot('codes')
        rows = await pg.evaluate("[...document.querySelectorAll('.codelist li')].map(l => [l.querySelector('span').textContent, l.querySelector('code').textContent])")
        check(len(rows) > 0 and all(re.fullmatch(r'[A-HJ-NP-Z2-9]{4}(-[A-HJ-NP-Z2-9]{4}){2}', c) for _, c in rows), 'every student gets a code', rows)
        await pg.evaluate("void (window.print = () => { window.__sheet = document.querySelector('.printsheet').innerText; })"); await pg.click('.modal .pr'); await pg.wait_for_function("!!window.__sheet", timeout=5000)
        sheet = await pg.evaluate("window.__sheet"); check(rows[0][1] in sheet and '#results' in sheet and '?' not in sheet, 'the slips carry the code and the address, and the code is never in an address', sheet)
        await pg.wait_for_timeout(1700); await pg.click('.modal .cl')
        name, code = rows[0]

        # ---------- Results with a code, without an account ----------
        async def ask(c): await go('results', '#dyn form.rescode'); await pg.fill('.rescode [name=c]', c); await pg.click('.rescode button'); await pg.wait_for_function("(document.querySelector('.resout').innerText || (document.querySelector('.rescode .formmsg').innerText || '').replace('Looking…', '')).length > 5", timeout=8000); return await text()
        await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500)
        t = await ask(code); check('not published yet' in t, 'unpublished results stay closed', t)
        await login('demo.almaz'); await pg.evaluate("async ([t, s]) => { await STEM.store.publishReportCards(t, s, true); }", [term, sid]); await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500)
        t = await ask('AAAA-BBBB-CCCC'); check('not right' in t, 'a wrong code opens nothing', t)
        t = await ask(code.lower().replace('-', ' ')); parts = name.split()
        check(parts[0] in t and 'Overall' in t and (len(parts) < 2 or parts[1] not in t), 'the code opens the results, with the first name and an initial only', t); await shot('results')
        await pg.set_viewport_size({'width': 380, 'height': 800}); await pg.wait_for_timeout(300); await shot('results_phone')
        wide = await pg.evaluate("document.documentElement.scrollWidth"); check(wide <= 381, 'the results fit a phone', wide)

        # ---------- A teacher who heads a department, and a student ----------
        await login('demo.bekele'); await go('my/school/office', '#dyn table'); check('Whole school' in await text(), 'a vice principal who is not an admin sees the whole school', await text())
        await login('demo.almaz'); await go('my/school/staff', '#dyn .stl li')
        await pg.evaluate("async () => { const d = STEM.store._space.db(), b = d.users.find(u => u.username === 'demo.bekele'); await STEM.store.saveSchoolStaff({ user_id: b.id, office: 'teacher', department_id: d.school_departments.find(x => x.name === 'Science' && x.head_id === b.id).id }); }")
        for r, sel, n in (('staff', '#dyn .stl li', 'staff_phone'), ('office', '#dyn table', 'office_phone'), ('section/' + sid, '#dyn .secmarks', 'section_phone')):
            await go('my/school/' + r, sel); await shot(n); wide = await pg.evaluate("document.documentElement.scrollWidth"); check(wide <= 381, f'{r.split("/")[0]} fits a phone', wide)
        await pg.set_viewport_size({'width': 1280, 'height': 900})
        await login('demo.bekele'); await go('my/school/office', '#dyn table'); t = await text()
        check('Science' in t and 'Homeroom teacher' not in t, 'a head of department sees that department only', t); await shot('department')
        ok, m = await refused("() => STEM.store.schoolOffice(STEM.state.mySchool.id)", 'leaders'); check(ok, 'and not the whole school', m)
        ok, m = await refused("() => STEM.store.saveDepartment({ school_id: STEM.state.mySchool.id, name: 'Mine' })", 'admins'); check(ok, 'and changes no department', m)
        await go('my/school/staff', '#dyn .stl li'); check(await pg.locator('.stl .off, .stl .pau, .addd').count() == 0, 'a teacher sees the staff without buttons to change it')
        await go('my/school/section', '#dyn .secmarks'); gb = pg.locator('.secmarks .gb').first
        if await gb.count(): cls = await gb.inner_text(); await gb.click(); await pg.wait_for_function("location.hash === '#my/academy/gradebook' && document.querySelector('.gc')", timeout=10000); check(cls.strip() in await pg.evaluate("document.querySelector('.gc').selectedOptions[0].textContent"), 'a class name opens that gradebook', cls)
        await login('demo.liya'); await go('my/school/section', '#dyn dl.kv'); t = await text()
        check('11A' in t and 'My results so far' in t and 'natnael' not in t.lower(), 'a student sees their own section and results, and no classmates', t); await shot('student')
        ok, m = await refused("() => STEM.officeStore().makeResultCodes('x', 'y')", 'homeroom'); check(ok, 'a student makes no codes', m)
        for lang in ('am', 'om', 'sw'):
            await pg.evaluate("l => STEM.i18n.set(l)", lang); await pg.wait_for_function("!document.querySelector('#dyn').innerText.includes('My results so far')", timeout=6000); t = await text(); check('Marks entered' not in t and 'My results so far' not in t and 'Homeroom teacher' not in t, f'the section page speaks {lang}', t)
        await pg.evaluate("STEM.i18n.set('en')")
        check(not errs, 'no errors on the pages', errs)
        await br.close()
    print('\n' + (f'{len(fails)} FAILED' if fails else 'All school office checks passed')); sys.exit(1 if fails else 0)

asyncio.run(main())
