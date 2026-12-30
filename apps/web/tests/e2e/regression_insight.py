# Early warnings and "Download my data", in demo mode (the same rules as the database, see backend/tests/sql):
# who is listed and why for a teacher and for a school admin, who may not ask, the three languages, a small phone,
# and a downloaded file with the person's own data only. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, json
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

SEED = """() => {
  const sp = STEM.store._space, d = sp.db(), S1 = STEM.DEMO_SCHOOL.id, u = n => d.users.find(x => x.username === n);
  const day = n => new Date(Date.now() - n * 864e5).toISOString().slice(0, 10), old = new Date(Date.now() - 200 * 864e5).toISOString();
  ['school_sections', 'section_members', 'attendance', 'assessments', 'assessment_scores', 'memberships'].forEach(k => { d[k] = d[k] || []; });
  ['abebe', 'hana', 'dawit', 'meron'].forEach(n => { u(n).created_at = old; });
  d.school_sections.push({ id: 'ew-sec', school_id: S1, grade: 'Grade 10', name: '10T', homeroom_teacher: null, archived: false });
  ['abebe', 'hana', 'dawit', 'meron'].forEach(n => d.section_members.push({ section_id: 'ew-sec', user_id: u(n).id }));
  const mark = (n, list) => list.forEach((status, i) => d.attendance.push({ section_id: 'ew-sec', user_id: u(n).id, day: day(i + 1), status, note: n + ' note' }));
  mark('abebe', ['present', 'present', 'present', 'absent', 'absent']);                                                   // 60%
  mark('hana', ['present', 'present', 'present', 'present', 'present', 'present', 'present', 'late', 'absent', 'excused']);  // 80%: not low
  mark('meron', ['present', 'present', 'present', 'excused', 'excused']);                                                // an excused day is missed: 60%
  const c1 = d.courses.find(c => c.title === 'Electricity basics');
  ['Old one', 'Old two'].forEach((title, i) => d.assignments.push({ id: 'ew-a' + i, course_id: c1.id, title, instructions: '', due_date: day(3 + i), points: 10, published: true, position: 5 + i }));
  d.submissions.push({ id: 'ew-s-h', assignment_id: 'ew-a0', user_id: u('hana').id, answer: 'Hana private answer', submitted_at: new Date().toISOString(), grade: null, feedback: '' });
  d.attempts = d.attempts.filter(a => a.user_id !== u('dawit').id);   // the sample exam is a fresh 100%, which would be a rise
  const cls = d.classes.find(c => c.name === 'Grade 10 Science');
  [90, 90, 90, 60, 60, 60].forEach((score, i) => { const id = 'ew-q' + i;
    d.assessments.push({ id, class_id: cls.id, title: 'Quiz ' + i, kind: 'quiz', max_points: 100, weight: 1, due_on: day(60 - i * 8), published: true });
    d.assessment_scores.push({ assessment_id: id, user_id: u('dawit').id, score, comment: '', updated_at: new Date().toISOString() }); });
  sp.save();
}"""

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        ctx = await b.new_context(viewport={'width': 380, 'height': 800}, accept_downloads=True); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(h, t=1500):
            await pg.evaluate("h => { if (location.hash === h) STEM.route(); else location.hash = h; }", h); await pg.wait_for_timeout(t)
        async def login(u, pw):
            await pg.evaluate("async ([u, p]) => { await STEM.store.signOut(); await STEM.store.signIn(u, p); }", [u, pw]); await pg.wait_for_timeout(800)
        async def narrow(): return await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1")
        async def ask(school=None):
            return await pg.evaluate("async s => { try { return { ok: await STEM.store.earlyWarnings(s) }; } catch (e) { return { no: String(e.message || e) }; } }", school)
        async def panel():
            loc = pg.locator('.ewslot')
            try: await loc.locator('h3').first.wait_for(timeout=8000)
            except Exception: return ''
            return await loc.inner_text()
        async def names(): return await pg.evaluate("[...document.querySelectorAll('.ewslot .ewrow')].filter(x => x.offsetHeight).map(x => x.querySelector('b').textContent)")
        async def download():
            await go('#my/home/settings')
            btn = pg.locator('.pddata'); await btn.wait_for(timeout=8000)
            async with pg.expect_download() as d: await btn.click()
            got = await d.value
            text = open(await got.path(), encoding='utf-8').read()
            return got.suggested_filename, text, json.loads(text)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload()
        await pg.wait_for_function("window.STEM && STEM.store && STEM.pages.length && STEM.state.labs.length", timeout=30000)
        await pg.evaluate(SEED); s1 = await pg.evaluate("STEM.DEMO_SCHOOL.id")

        # who may not ask
        for who, pw in (('abebe', 'student123'), ('demo.tigist', 'demo1234')):
            await login(who, pw)
            ok('no' in await ask() and 'no' in await ask(s1), who + ' cannot ask for early warnings')
        await login('demo.almaz', 'demo1234')
        ok('no' in await ask(s1), 'another school\'s admin cannot ask')

        # a teacher: only their own class, with the reasons in words
        await login('teacher', 'teacher123')
        ok('no' in await ask(s1), 'a teacher who is not an admin cannot ask for the school')
        r = (await ask()).get('ok') or {}
        ok(r.get('checked') == 3 and sorted(x['full_name'] for x in r.get('students', [])) == ['Abebe Kebede', 'Dawit Alemu'], 'a teacher sees their own students who need attention, not Hana (80%%) or Meron (not theirs): %s' % r.get('checked'))
        await go('#dashboard', 2500)
        text = await panel()
        ok('Early warnings' in text and '2 of 3 students' in text, 'the teacher\'s home shows the panel')
        ok('Attendance 60% in the last 30 days: 3 of 5 days' in text and '2 assignments past their date and not handed in' in text and 'Old one' in text, 'it says why: attendance and missing work')
        ok('Marks falling: the last 3 average 60%, earlier ones 90%' in text, 'and falling marks')
        ok(await narrow(), 'no sideways scrolling on a small phone (teacher home)')
        for lang, title, word in (('am', 'ቅድመ ማስጠንቀቂያዎች', 'ተገኝነት'), ('om', 'Akeekkachiisa dursaa', 'Argama guyyoota')):
            await pg.evaluate("l => STEM.i18n.set(l)", lang); await pg.wait_for_timeout(1800)
            t = await panel()
            ok(title in t and word in t and 'assignments past' not in t and 'Marks falling' not in t and 'Listed for' not in t, 'the panel is in %s' % lang)
        await pg.evaluate("STEM.i18n.set('en')"); await pg.wait_for_timeout(500)

        # a school admin: the whole school, and more than a screenful behind "Show all"
        await pg.evaluate("""() => { const sp = STEM.store._space, d = sp.db(), S1 = STEM.DEMO_SCHOOL.id, t = d.users.find(x => x.username === 'teacher');
          d.memberships.push({ user_id: t.id, school_id: S1, role: 'school_admin', status: 'active' });
          for (let i = 1; i <= 5; i++) d.users.push({ id: 'ew-x' + i, username: 'extra' + i, password: 'x', full_name: 'Extra ' + i, role: 'student', grade: 'Grade 10', created_at: new Date(Date.now() - 100 * 864e5).toISOString() });
          sp.save(); }""")
        await login('abebe', 'student123'); await login('teacher', 'teacher123')
        await go('#my/school', 3000)
        text = await panel()
        ok('8 of 9 students' in text, 'the school overview lists the school\'s students: ' + text[:60].replace('\n', ' '))
        first = await names()
        ok(len(first) == 6 and first[0] in ('Abebe Kebede', 'Dawit Alemu', 'Meron Tesfaye'), 'six first, the most worrying on top')
        await pg.locator('.ewall').click(); await pg.wait_for_timeout(300)
        every = await names()
        ok(len(every) == 8 and 'Meron Tesfaye' in every and 'Hana Mekonnen' not in every, 'Show all shows the rest, with Meron (excused days count) and without Hana')
        ok(await narrow(), 'no sideways scrolling on a small phone (school overview)')

        # download my data: a student
        await login('abebe', 'student123')
        name, text, doc = await download()
        ok(name.startswith('supademy-my-data-') and name.endswith('.json'), 'a JSON file is downloaded: ' + name)
        ok(doc['profile']['username'] == 'abebe' and doc['attendance'] and doc['exam_results'] and doc['school_and_classes']['classes'][0]['class'] == 'Grade 10 Science', 'with their own profile, classes, attendance and results')
        ok(not any(x in text for x in ('Hana', 'hana', 'Dawit', 'dawit', 'Meron', 'student123', 'password', 'Demo Teacher')), 'and nobody else\'s name, words or any password')
        for lang, label in (('am', 'መረጃዬን አውርድ'), ('om', 'Odeeffannoo koo buufadhu')):
            await pg.evaluate("l => STEM.i18n.set(l)", lang); await go('#my/home/settings', 1800)
            ok(label in await pg.inner_text('.pddata'), 'the button is in %s' % lang)
        await pg.evaluate("STEM.i18n.set('en')"); await pg.wait_for_timeout(500)
        ok(await narrow(), 'no sideways scrolling on a small phone (settings)')
        await go('#privacy')
        ok('Download what Supademy keeps about you' in await pg.inner_text('#dyn'), 'the privacy page says so')

        # a parent: their own data and the link to the child, not the child's records
        await pg.evaluate("""() => { const sp = STEM.store._space, d = sp.db(), liya = d.users.find(x => x.username === 'demo.liya');
          d.submissions.push({ id: 'ew-liya', assignment_id: 'ew-a0', user_id: liya.id, answer: 'Liya private answer', submitted_at: new Date().toISOString(), grade: null, feedback: '' });
          d.attendance.push({ section_id: 'ew-sec', user_id: liya.id, day: new Date().toISOString().slice(0, 10), status: 'absent', note: 'Liya private note' }); sp.save(); }""")
        await login('demo.tigist', 'demo1234')
        name, text, doc = await download()
        ok([c['name'] for c in doc['family']['your_children']] == ['Liya Demo-Girma'], 'the parent sees the link to their child')
        ok('Liya private' not in text and not doc['attendance'] and not doc['hand_ins_and_marks']['assignments'] and 'demo.liya' not in text, 'but none of the child\'s records')

        # a page inside the phone app cannot save a file: the same data is shown to copy instead
        app = await b.new_context(viewport={'width': 380, 'height': 800}, user_agent='Mozilla/5.0 (Linux; Android 14; Pixel 7 Build/UQ1A; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/124.0 Mobile Safari/537.36')
        pg = await app.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.wait_for_function("window.STEM && STEM.store && STEM.pages.length && STEM.state.labs.length", timeout=30000)
        await login('abebe', 'student123'); await go('#my/home/settings')
        await pg.locator('.pddata').click(); await pg.locator('.pdtext').wait_for(timeout=8000)
        ok(json.loads(await pg.input_value('.pdtext'))['profile']['username'] == 'abebe' and await narrow(), 'inside the app the data is shown to copy')

        ok(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await b.close()
    print('FAILED: %d' % len(fails) if fails else 'all insight checks passed')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
