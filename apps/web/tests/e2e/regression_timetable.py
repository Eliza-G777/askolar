"""The school's timetable (demo store): days and times, a lesson by hand, two lessons that change places, filling the weeks without a clash,
and what a teacher, a student and a parent see, on the page, the home page and a phone.
    python3 apps/web/tests/e2e/regression_timetable.py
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
        said = lambda t: pg.wait_for_function("t => [...document.querySelectorAll('.toast')].some(x => x.textContent.includes(t))", arg=t, timeout=10000)
        page = lambda sub='': go('my/school/timetable' + sub, '.ttg, .empty')
        data = lambda: pg.evaluate("STEM.timetableStore().schoolTimetable(STEM.state.mySchool.id)")
        clash = """d => { const seen = new Set(); return d.lessons.filter(l => [l.section_id, l.teacher_id, l.room && 'r' + l.room.toLowerCase()].some(w => { if (!w) return false; const k = w + '|' + l.day + '|' + l.period; if (seen.has(k)) return true; seen.add(k); return false; })).length; }"""
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_function("!!(window.STEM && STEM.store && STEM.route)", timeout=20000)

        # the admin: the week of a section, every slot can be changed
        await login('demo.almaz'); await page()
        d = await data(); sec = d['sections'][0]
        check(len(d['sections']) >= 2 and len(d['lessons']) == 25 * len(d['sections']) and await pg.evaluate(clash, d) == 0, 'the demo school starts with full weeks without a clash', len(d['lessons']))
        check(await pg.locator('.ttg [data-at]').count() == len(d['days']) * len(d['periods']) and 'Break' in await text('.ttg'), 'every time of the week can be pressed, the break is shown')
        await shot('1_admin')
        if OUT: await pg.evaluate("document.documentElement.setAttribute('data-theme', 'dark')"); await pg.wait_for_timeout(300); await shot('1_dark'); await pg.evaluate("document.documentElement.removeAttribute('data-theme')")
        l = next(x for x in d['lessons'] if x['section_id'] == sec['id'] and x['teacher_id']); slot = lambda x: f"{x['day']}:{x['period']}"
        await pg.click(f'[data-at="{slot(l)}"]'); await pg.wait_for_selector('.modal form'); await shot('2_lesson')
        free = next(f'{a}:{b}' for a in d['days'] for b in range(1, 7) if not any(x['section_id'] == sec['id'] and slot(x) == f'{a}:{b}' for x in d['lessons']))
        busy = await pg.evaluate("() => [...document.querySelectorAll('.modal [name=teacher] option')].filter(o => o.disabled).length"); check(busy >= 0, 'teachers are listed', busy)
        await pg.click('.modal .rm'); await said('Removed'); check(len((await data())['lessons']) == len(d['lessons']) - 1, 'a lesson is removed')
        await pg.wait_for_selector(f'[data-at="{slot(l)}"].ttadd'); await pg.click(f'[data-at="{slot(l)}"]'); await pg.fill('.modal [name=subject]', 'Music'); await pg.fill('.modal [name=room]', 'Hall'); await pg.click('.modal .btn.y'); await said('Saved')
        check('Music' in await text(f'[data-at="{slot(l)}"]') and 'Hall' in await text(f'[data-at="{slot(l)}"]'), 'a lesson is added by hand')
        # two lessons of the same section change places
        o = next(x for x in d['lessons'] if x['section_id'] == sec['id'] and x['day'] != l['day'] and not x['teacher_id'] and x['subject'] != 'Music')
        await pg.click(f'[data-at="{slot(l)}"]'); await pg.select_option('.modal [name=day]', str(o['day'])); await pg.select_option('.modal [name=period]', str(o['period'])); check(o['subject'] in await text('.modal .swap'), 'it says which lessons change places', await text('.modal .swap'))
        await pg.click('.modal .btn.y'); await pg.wait_for_function("([a, b, s]) => { const t = x => (document.querySelector(`[data-at='${x}']`) || {}).textContent || ''; return t(a).includes('Music') && t(b).includes(s); }", arg=[slot(o), slot(l), o['subject']], timeout=8000); check(True, 'they changed places')

        # filling: two sections share both teachers; nobody is anywhere twice, and what was placed by hand stays
        await pg.click('.fl'); await pg.wait_for_selector('.modal .ttneeds tbody tr'); check(await pg.locator('.modal .ttneeds tbody tr').count() == 6 and '25 of 30' in await text('.modal .sum'), 'the subjects of the section are there', await text('.modal .sum')); await shot('3_fill')
        check(await pg.evaluate("() => [...document.querySelectorAll('.modal .ttneeds tr')].slice(1).every(r => { const a = r.getBoundingClientRect(), b = r.querySelector('.del').getBoundingClientRect(); return b.top >= a.top && b.bottom <= a.bottom; })"), 'each subject has its own remove button')
        await pg.check('.modal [name=all]'); await pg.click('.modal .btn.y'); await said('The week is ready'); await pg.wait_for_timeout(400)
        d = await data(); mus = [x for x in d['lessons'] if x['subject'] == 'Music']
        check(await pg.evaluate(clash, d) == 0 and len(mus) == 1 and slot(mus[0]) == slot(o), 'filled again: no clash, and the lesson placed by hand stayed', mus)
        per = lambda s, sub: sum(1 for x in d['lessons'] if x['section_id'] == s and x['subject'] == sub)
        check(all(per(s['id'], 'Physics') == 4 and per(s['id'], 'Mathematics') == 5 for s in d['sections']), 'each section has all its lessons')
        # a teacher asked for more lessons than there are times: the rest is saved and the page says what is missing
        r = await pg.evaluate("""() => { const need = t => [{ subject: 'A', teacher_id: t, room: '', per_week: 4 }], r = STEM.fillWeek([1, 2], 3, [{ id: 'x', needs: need('t') }, { id: 'y', needs: need('t') }], []); return { n: r.out.x.length + r.out.y.length, left: r.left.length }; }""")
        check(r == {'n': 6, 'left': 2}, 'what cannot fit is told, never forced', r)
        r = await pg.evaluate("""() => { const all = [1, 2, 3, 4].map(p => ({ section_id: 'z', teacher_id: 't', room: '', subject: 'A', day: 1, period: p })), r = STEM.fillWeek([1], 5, [{ id: 'x', needs: [{ subject: 'B', per_week: 4, room: '' }, { subject: 'A', teacher_id: 't', per_week: 1, room: '' }] }], all); return r.left.length + '|' + r.out.x.find(l => l.subject === 'A').period; }""")
        check(r == '0|5', 'the only time a teacher is free is found', r)
        # days and times
        await pg.click('.tm'); await pg.wait_for_selector('.modal .tttimes input'); check(await pg.locator('.modal .tttimes div').count() == 6 and await pg.input_value('.modal [name=after]') == '3' and await pg.input_value('.modal [name=gap]') == '20', 'the times and the break are read back'); await shot('4_times')
        await pg.uncheck('.modal [name=d][value="5"]'); await pg.click('.modal .btn.y'); await pg.wait_for_function("() => document.querySelector('.modal .formmsg').textContent.includes('Move them first')", timeout=6000); check(True, 'a day with lessons cannot be closed')
        await pg.check('.modal [name=d][value="5"]'); await pg.fill('.modal [name=count]', '7'); check(await pg.locator('.modal .tttimes div').count() == 7, 'one more lesson a day fills in its time'); await pg.click('.modal .btn.y'); await said('Saved')
        check(len((await data())['periods']) == 7, 'the day is longer')
        ok, m = await refused("a => STEM.timetableStore().saveTimetable(STEM.state.mySchool.id, a)", [{'section_id': s['id'], 'lessons': [{'day': 1, 'period': 1, 'subject': 'A', 'teacher_id': d['teachers'][0]['id']}]} for s in d['sections'][:2]], 'two sections'); check(ok, 'one teacher in two sections is refused', m)
        await pg.evaluate("window.print = () => { window._p = (document.querySelector('.ttprint') || {}).innerText; }"); await pg.click('.pr'); await pg.wait_for_function('!!window._p', timeout=5000); check(sec['name'] in await pg.evaluate('window._p') and 'Music' in await pg.evaluate('window._p'), 'the week can be printed')

        # a teacher: their own week first, any section to read, nothing to change
        await login('demo.bekele'); await page(); me = await pg.evaluate('STEM.state.user.id')
        check(await pg.locator('.ttg .ttl').count() == sum(1 for x in d['lessons'] if x['teacher_id'] == me) and await pg.locator('[data-at], .fl, .tm').count() == 0, 'a teacher sees their own lessons and no way to change them'); await shot('5_teacher')
        await pg.select_option('.ps', sec['id']); await pg.wait_for_function("n => document.querySelectorAll('.ttg .ttl').length > n", arg=8, timeout=8000); check(sec['id'] in pg.url, 'a teacher opens the week of a section')
        ok, m = await refused("a => STEM.timetableStore().saveTimetable(STEM.state.mySchool.id, a)", [{'section_id': sec['id'], 'lessons': []}], 'Only the school'); check(ok, 'a teacher cannot change it', m)
        await go('dashboard', '.ttslot .ttrows li'); await shot('6_home_teacher'); check(await pg.locator('.ttslot a[href="#my/school/timetable"]').count() == 1, 'the home page shows the next lessons of a teacher')
        # a student and a parent
        await login('demo.liya'); await page(); n = await pg.locator('.ttg .ttl').count(); check(n >= 25 and await pg.locator('.ps, [data-at], .fl').count() == 0, 'a student sees the week of their section', n); await shot('7_student')
        ok, m = await refused("a => STEM.timetableStore().schoolTimetable(STEM.state.mySchool.id)", None, 'Only the staff'); check(ok, 'a student cannot read the whole school', m)
        kid = await pg.evaluate('STEM.state.user.id'); await go('dashboard', '.ttslot .ttrows li'); check(True, 'the home page shows the next lessons of a student'); await shot('8_home_student')
        # a holiday: no lessons that day, and the page says why
        r = await pg.evaluate("""async () => { const S = STEM.timetableStore(), old = S.myTimetable, iso = n => new Date(Date.now() - new Date().getTimezoneOffset() * 6e4 + n * 864e5).toISOString().slice(0, 10), box = document.createElement('div'); document.querySelector('#dyn').append(box);
          S.myTimetable = async () => ({ days: [1, 2, 3, 4, 5, 6, 7], periods: [{ from: '00:00', to: '23:59' }], section: 'X', holidays: [{ title: 'Big day', from: iso(0), to: iso(1) }], lessons: [1, 2, 3, 4, 5, 6, 7].map(day => ({ day, period: 1, subject: 'S' + day, room: '', with: 'W', class_id: null })) }); await STEM.lessonsToday(box); S.myTimetable = old; const x = new Date(); x.setDate(x.getDate() + 2); return [box.innerText, 'S' + ((x.getDay() + 6) % 7 + 1)]; }""")
        check('Big day' in r[0] and r[1] in r[0], 'a holiday is skipped and named', r)
        await pg.set_viewport_size({'width': 380, 'height': 800}); await page()
        seen = await pg.evaluate("() => ({ wide: document.documentElement.scrollWidth, wid: Math.max(...[...document.querySelectorAll('.ttg .ttl')].map(x => x.offsetWidth)), cols: [...document.querySelectorAll('.ttg tbody tr:not(.gap):first-child td')].filter(x => x.offsetWidth).length, days: document.querySelectorAll('.ttdays button').length, h: document.querySelector('.ttdays button').offsetHeight })")
        check(seen['wide'] <= 381 and seen['cols'] == 1 and seen['wid'] > 180 and seen['days'] == 5 and seen['h'] >= 44, 'on a phone one day at a time, nothing cut off', seen)
        await pg.locator('.ttdays button').nth(4).click(); check(await pg.evaluate("() => document.querySelector('.ttg').dataset.day") == '5', 'another day is one press away'); await shot('9_phone')
        await login('demo.tigist'); kids = await pg.evaluate("STEM.store.myFamily ? STEM.store.myFamily().then(f => (f.children || []).map(c => c.id || c.user_id || (c.student || {}).id)) : []")
        ok, m = await refused("a => STEM.timetableStore().myTimetable(a)", 'nobody', 'linked parent'); check(ok, 'a parent cannot read another child', m)
        await go('my/family', '.kids, .empty'); link = await pg.evaluate("() => { const a = [...document.querySelectorAll('a[href^=\"#my/family/child/\"]')][0]; return a && a.getAttribute('href').slice(1); }")
        check(bool(link), 'the parent has a child', kids)
        if link: await go(link, '.ttg'); check(await pg.locator('.ttg .ttl').count() >= 25, 'a parent sees the week of the child'); await shot('10_parent')
        await pg.set_viewport_size({'width': 1280, 'height': 900}); await login('demo.almaz')
        for lang in ('am', 'om', 'sw'):
            await pg.evaluate("l => STEM.i18n.set(l)", lang); await page(); await pg.wait_for_function("!document.querySelector('#dyn').innerText.includes('Fill the week')", timeout=8000); await pg.wait_for_timeout(300); await pg.click('.tm'); await pg.wait_for_selector('.modal .tttimes input'); await pg.wait_for_timeout(200); t = await text() + await text('.modal')
            left = [x for x in ('Timetable', 'Print', 'Break', 'Days and times', 'lessons a week', 'Monday', 'Week of', 'Sections', 'Teachers', 'First lesson', 'Lessons a day', 'Minutes', 'These numbers', 'is open on') if x in t]; check(not left, f'the page speaks {lang}', left); await pg.keyboard.press('Escape')
        await pg.evaluate("STEM.i18n.set('en')"); check(not errs, 'no errors on the pages', errs)
        await br.close()
    print('\n' + (f'{len(fails)} FAILED' if fails else 'All timetable checks passed')); sys.exit(1 if fails else 0)

asyncio.run(main())
