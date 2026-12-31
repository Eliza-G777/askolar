"""Marks on their way up the school (demo store): set up a term, paste a column, hand in, remind, send back, approve, and the department's
report to the director; each person sees only their part, and the school's first page says what waits for them.
    python3 apps/web/tests/e2e/regression_school_reports.py
"""
import asyncio, os, sys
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
        br = await p.chromium.launch(); pg = await br.new_page(viewport={'width': 1280, 'height': 900}); await local_only(pg, B)
        errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, sel):
            await pg.goto(B + '#' + r); await pg.wait_for_timeout(200)
            await pg.wait_for_function("s => { const d = document.querySelector('#dyn'); return d && !d.querySelector('.skel') && d.querySelector(s); }", arg=sel, timeout=20000); await pg.wait_for_timeout(250)
        async def login(u):
            await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(400)
            await pg.goto(B + '#login'); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]')
            await pg.wait_for_function(f"!!STEM.state.user && STEM.state.user.username === '{u}'", timeout=15000); await pg.wait_for_timeout(600)
        async def shot(n):
            if OUT: await pg.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        text = lambda sel='#dyn': pg.evaluate("s => (document.querySelector(s) || {}).innerText || ''", sel)
        async def refused(js, arg, part):
            m = await pg.evaluate("async ([js, a]) => { try { await (0, eval)('(' + js + ')')(a); return 'allowed'; } catch (e) { return String(e.message); } }", [js, arg]); return part in m, m
        page = lambda: go('my/school/reports', '.rplist, .empty')
        said = lambda t: pg.wait_for_function("t => [...document.querySelectorAll('.toast')].some(x => x.textContent.includes(t))", arg=t, timeout=8000)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_function("!!(window.STEM && STEM.store && STEM.route)", timeout=20000)

        # the demo school gets a third teacher in Science, with two classes for the students of 11A, and Bekele heads Science
        await login('demo.almaz'); await go('my/school/staff', '.stl li')
        ids = await pg.evaluate("""async () => { const S = STEM.store, d = S._space.db(), sid = STEM.state.mySchool.id, b = d.users.find(u => u.username === 'demo.bekele');
          const dep = d.school_departments.find(x => x.school_id === sid && x.name === 'Science'), sec = d.school_sections.find(s => s.school_id === sid && s.name === '11A'), kids = d.section_members.filter(m => m.section_id === sec.id).map(m => m.user_id);
          const t = { ...b, id: 'rp-teacher', username: 'demo.third', full_name: 'Third Teacher' }; d.users.push(t); d.memberships.filter(m => m.user_id === b.id && m.school_id === sid).forEach(m => d.memberships.push({ ...m, id: 'rp-m', user_id: t.id }));
          d.school_staff.push({ school_id: sid, user_id: t.id, office: 'teacher', title: '', department_id: dep.id, status: 'active' }); dep.head_id = b.id; sec.homeroom_teacher = STEM.state.user.id;
          ['Physics X', 'Chemistry X'].forEach((name, n) => { const c = { ...d.classes.find(c => c.school_id === sid), id: 'rp-c' + n, name, owner_id: t.id, code: 'RPC' + n }; d.classes.push(c); kids.forEach(u => d.class_members.push({ class_id: c.id, user_id: u, role: 'student' })); });
          await S.saveTerm; localStorage.setItem('rp', '1'); const k = d.school_terms.find(x => x.school_id === sid && x.is_current); await S.saveSchoolStaff({ user_id: t.id, office: 'teacher', department_id: dep.id }); return { dep: dep.id, sec: sec.id, term: k.id, kids: kids.length, ends: k.ends_on }; }""")
        check(ids['kids'] >= 2, 'the demo is ready', ids)

        # ---------- the teacher: a term in one go, a pasted column, handing in ----------
        await login('demo.third'); await page(); t = await text(); check('Your classes' in t and 'Physics X' in t and 'Departments' not in t and 'Classes you check' not in t, 'a teacher sees only their own classes', t)
        check(await pg.locator('.rplist .act .btn').count() == 2, 'one button on each line', await text('.rplist')); await shot('reports_teacher_new')
        ok, m = await refused("a => STEM.store.handInMarks('rp-c0', a, '')", ids['term'], 'at least one'); check(ok, 'a class without any test cannot be handed in', m)
        await pg.click('.rplist li:has-text("Physics X") .setup'); await pg.wait_for_selector('.modal .rpset'); await shot('reports_setup'); await pg.check('.modal [name=also]'); await pg.click('.modal .btn.y'); await said('Created')
        n = await pg.evaluate("a => ['rp-c0', 'rp-c1'].map(c => STEM.store._space.db().assessments.filter(x => x.class_id === c && x.term_id === a).map(x => x.title + ' ' + x.weight))", ids['term'])
        check(len(n[0]) == 7 and n[0] == n[1] and 'Final exam 50' in n[0] and 'Test 2 15' in n[0], 'assignments, quizzes, tests and the final exam are made for both classes', n)
        await pg.click('.rplist li:has-text("Physics X") .nm'); await pg.wait_for_function("location.hash === '#my/academy/gradebook' && document.querySelector('.gbook .gin')", timeout=10000)
        await pg.evaluate("n => { const b = document.querySelector('.gbook .gin'), d = new DataTransfer(); d.setData('text', Array.from({ length: n }, (_, i) => (7 + i % 3) + '\\t' + (6 + i % 3)).join('\\r\\n') + '\\r\\n'); b.dispatchEvent(new ClipboardEvent('paste', { clipboardData: d, bubbles: true, cancelable: true })); }", ids['kids'])
        v = await pg.evaluate("[...document.querySelectorAll('.gbook tbody tr')].map(r => [...r.querySelectorAll('.gin')].slice(0, 3).map(i => i.value).join())"); check(v[0] == '7,6,' and v[1] == '8,7,', 'cells copied from a spreadsheet fill down and across', v)
        await pg.click('.hand'); await said('Save the marks first'); await pg.click('.gsave'); await said('Marks saved'); await pg.wait_for_selector('.gsave[disabled]'); await pg.wait_for_timeout(400)
        await pg.click('.hand'); await pg.wait_for_selector('.modal [name=note]', timeout=10000); t = await text('.modal'); check('marks are missing' in t, 'handing in says how many marks are missing', t); await shot('reports_handin')
        await pg.fill('.modal [name=note]', 'The final exam is on Friday'); await pg.click('.modal .btn.y'); await said('Handed in')
        ok, m = await refused("a => STEM.store.reviewMarks('rp-c0', a, true)", ids['term'], 'Only the head'); check(ok, 'nobody approves their own marks', m)

        # ---------- the homeroom teacher and director (Almaz) ----------
        await login('demo.almaz'); await page(); t = await pg.evaluate("[...document.querySelectorAll('#dyn .panel')].filter(x => x.querySelector('header').textContent.includes('Homeroom')).map(x => x.innerText).join()"); check('Physics X' in t and 'Handed in' in t and 'Friday' not in t, 'the homeroom teacher sees which marks of the section are in', t); await shot('reports_director')
        t = await text(); check('Departments' in t and 'Science' in t and 'Report not sent yet' in t, 'the director sees each department', t)
        await pg.locator('li:has-text("Chemistry X") .rem').first.click(); await said('Reminder sent'); await pg.wait_for_timeout(300); check('Reminded today' in await text(), 'one press reminds a teacher, once a day')
        ok, m = await refused("a => STEM.store.remindMarks('rp-c1', a)", ids['term'], 'already reminded'); check(ok, 'no second reminder on the same day', m)

        # ---------- the head of department ----------
        await login('demo.bekele'); await go('my/school', '.phead'); await pg.wait_for_function("document.querySelector('#dyn').innerText.includes('Waiting for you')", timeout=10000); t = await text(); check('1 class to check' in t, 'the first page says what waits', t); await shot('reports_waiting')
        await page(); t = await text(); check('Science' in t and 'Classes you check' not in t, 'the head sees the department', t)
        row = '.rplist li:has-text("Physics X")'
        await pg.click(row + ' .chk'); await pg.wait_for_selector('.modal [name=note]'); check('Friday' in await text('.modal') and 'Quizzes' in await text('.modal'), 'the check shows the note and the marks by kind', await text('.modal')); await shot('reports_check')
        await pg.click('.modal .btn.ghost'); await pg.wait_for_function("document.querySelector('.modal .formmsg').textContent.includes('Write what')", timeout=5000); check(True, 'sending back needs a reason')
        await pg.fill('.modal [name=note]', 'Add the final exam'); await pg.click('.modal .btn.ghost'); await said('Sent back')
        await login('demo.third'); await page(); t = await text(); check('Sent back' in t and 'Add the final exam' in t, 'the teacher reads why it came back', t); await shot('reports_returned')
        await pg.click(row + ' .hand'); await pg.wait_for_selector('.modal [name=note]'); await pg.click('.modal .btn.y'); await said('Handed in'); await pg.evaluate("a => STEM.store.handInMarks('rp-c1', a, '')", ids['term'])
        await login('demo.bekele'); await page(); await pg.click('.all'); await pg.click('.modal .yes'); await said('Approved'); await pg.wait_for_timeout(300)
        s = await pg.evaluate("a => STEM.store._space.db().mark_reports.filter(r => r.term_id === a && r.class_id.startsWith('rp-c')).map(r => r.status)", ids['term']); check(s == ['approved', 'approved'], 'all that was handed in is approved with one press', s)
        await pg.click('.send'); await pg.fill('.modal [name=note]', 'All in, one exam was late'); await pg.click('.modal .btn.y'); await said('Report sent'); await shot('reports_head')

        # ---------- the director reads it ----------
        await login('demo.almaz'); await go('my/school', '.phead'); await pg.wait_for_function("document.querySelector('#dyn').innerText.includes('1 report to read')", timeout=10000); check(True, 'the report waits for the director')
        await page(); await pg.click('.read'); await pg.wait_for_selector('.modal'); check('one exam was late' in await text('.modal'), 'the director reads the report'); await pg.click('.modal .x'); await pg.wait_for_timeout(300)
        check('Report read' in await text(), 'and it is marked as read'); await go('my/school/reports/' + ids['dep'], '.rplist'); check('Physics X' in await text() and 'Approved' in await text(), 'a department opens with its classes'); await shot('reports_department')
        told = await pg.evaluate("STEM.store._space.db().notifications.map(n => n.title)"); check(all(x in told for x in ('Marks to check', 'Your marks came back', 'Your marks are approved', 'Please hand in the marks', 'A department sent its report', "Your department's report was read")), 'every step tells the right person', told)
        await login('demo.liya'); ok, m = await refused("async a => { await STEM.schoolReportCode(); return STEM.officeStore().schoolReports(a); }", await pg.evaluate("STEM.state.mySchool.id"), 'Only the staff'); check(ok, 'a student sees none of it', m)

        # ---------- phone, dark, languages ----------
        await login('demo.almaz'); await pg.set_viewport_size({'width': 380, 'height': 800})
        for r, sel, name in (('my/school/reports', '.rplist', 'reports_phone'), ('my/school/reports/' + ids['dep'], '.rplist', 'reports_phone_department')):
            await go(r, sel); w = await pg.evaluate("document.documentElement.scrollWidth"); check(w <= 381, name + ' fits', w); await shot(name)
        h = await pg.evaluate("[...document.querySelectorAll('.rplist .act .btn')].filter(b => b.offsetHeight && b.offsetHeight < 44).length"); check(h == 0, 'buttons are large enough for a thumb', h)
        await pg.set_viewport_size({'width': 1280, 'height': 900})
        for lang in ('am', 'om', 'sw'):
            await pg.evaluate("l => STEM.i18n.set(l)", lang); await page(); await pg.wait_for_function("!document.querySelector('#dyn').innerText.includes('Marks and reports')", timeout=8000); await pg.wait_for_timeout(300); t = await text()
            left = [x for x in ('Handed in', 'handed in', 'approved', 'Approved', 'Departments', 'Report read', 'Read the report', 'Homeroom', 'Sections', 'Teachers hand in', 'Not handed in', 'Quizzes', 'Remind') if x in t]; check(not left, f'the page speaks {lang}', left)
        await pg.evaluate("STEM.i18n.set('en')"); check(not errs, 'no errors on the pages', errs)
        await br.close()
    print('\n' + (f'{len(fails)} FAILED' if fails else 'All school reports checks passed')); sys.exit(1 if fails else 0)

asyncio.run(main())
