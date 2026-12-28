"""How a tutor is paid (Telebirr, a bank, cash), a family paying a course and a session with a payment number, and the earnings page
(demo store, which copies the database rules; those are in backend/tests/sql/pay_ways_test.sql).
    python3 apps/web/tests/e2e/regression_pay_ways.py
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
        pg = await br.new_page(viewport={'width': 390, 'height': 844}, accept_downloads=True)   # a phone, where most families are
        await local_only(pg, B)
        errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=1100): await pg.goto(B + '#home'); await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        async def as_(u, pw='pass12345'): await pg.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)"); await pg.wait_for_timeout(600)
        call = lambda js: pg.evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined || r === null ? 'done' : r, e => 'ERR ' + e.message)")
        async def fits(n): check(await pg.evaluate('document.documentElement.scrollWidth <= innerWidth + 1'), n + ' fits a phone')
        async def shot(n):
            if OUT: await pg.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        ids = await pg.evaluate("""(() => { const d = JSON.parse(localStorage.dscDemoDB_v8), at = new Date().toISOString(), a = d.users.find(u => u.username === 'abebe'), m = d.users.find(u => u.username === 'mekdes'); a.age_band = '13_17';
          d.users.push({ id: 'u-mum', username: 'mumx', password: 'pass12345', full_name: 'Tsehay Worku', role: 'parent', independent: true, school_id: null, created_at: at });
          (d.guardianships = d.guardianships || []).push({ id: 'g1', guardian_id: 'u-mum', student_id: a.id, status: 'active' });
          const c = d.courses.find(x => x.tutor_id === m.id && x.published) || d.courses[0]; Object.assign(c, { tutor_id: m.id, published: true });
          d.course_prices = [{ course_id: c.id, amount_minor: 45000, currency: 'ETB', how_to_pay: '', updated_at: at }]; d.payments = [];
          d.course_members = (d.course_members || []).filter(x => !(x.course_id === c.id && x.user_id === a.id)); d.course_members.push({ course_id: c.id, user_id: a.id, status: 'active', created_at: at });
          (d.tutor_requests = d.tutor_requests || []).push({ id: 'r1', requester_id: a.id, tutor_id: m.id, subject: 'Maths', mode: 'online', status: 'accepted', needs_parent: true, parent_ok: true, learner_name: 'Abebe', learner_grade: '9', created_at: at, updated_at: at });
          d.tutor_sessions = [{ id: 's1', request_id: 'r1', starts_at: new Date(Date.now() - 864e5).toISOString(), minutes: 60, fee_minor: 20000, currency: 'ETB', status: 'done', note: '', created_at: at }];
          localStorage.dscDemoDB_v8 = JSON.stringify(d); return { c: c.id, a: a.id }; })()""")
        cid = ids['c']; await pg.reload(); await pg.wait_for_timeout(1200)

        # ---------- The tutor says once how families pay ----------
        await as_('mekdes', 'tutor123'); await go('my/tutors/payments', 1500); t = await text(); await shot('pw_empty')
        check('How families pay you' in t and await pg.locator('.wadd').count() == 1, 'the earnings page asks how families pay')
        async def add(way, no='', name='Mekdes Alemu', bank=''):
            await pg.locator('.wadd').first.click(); await pg.wait_for_selector('.wayform'); await pg.select_option('.wayform [name=way]', way)
            if way != 'cash': await pg.fill('.wayform [name=account_name]', name); await pg.fill('.wayform [name=account_no]', no)
            if bank: await pg.fill('.wayform [name=bank]', bank)
            await pg.click('.wayform .btn.y'); await pg.wait_for_timeout(900)
        await add('telebirr', '12345'); check('Check the phone number' in await text('.wayform'), 'a wrong phone number is refused, and the form stays'); await shot('pw_form')
        await pg.fill('.wayform [name=account_no]', '+251 911 22 33 44'); await pg.click('.wayform .btn.y'); await pg.wait_for_timeout(1000)
        check('0911223344' in await text() and 'Telebirr' in await text(), 'Telebirr is saved, tidied to 09…')
        await add('cbe', '1000 1234 56789'); await add('cash'); check(await pg.locator('.payways li').count() == 3, 'a bank and cash too')
        check(await call("STEM.store.savePayWay({ way: 'telebirr', account_name: 'Me Too', account_no: '0911223344' })") == 'ERR You already added this one', 'the same number is not saved twice')
        await pg.locator('.payways li').nth(1).locator('.wedit').click(); await pg.fill('.wayform [name=account_no]', '1000999988887'); await pg.click('.wayform .btn.y'); await pg.wait_for_timeout(900)
        check('1000999988887' in await text() and await pg.locator('.payways li').count() == 3, 'a number is changed in its place')
        await go('my/tutors/courses/' + cid, 1500); check('Families see:' in await text('.feeform') and 'Telebirr' in await text('.feeform'), 'the fee form says what families see')
        await go('my/tutors/make', 1800)
        if await pg.locator('.cmhow').count(): check(not await pg.locator('.cmhow').is_visible(), 'making a course does not ask it again')

        # ---------- The student sees it for the course; for a session only the parent does ----------
        await as_('abebe', 'student123'); await go('tutor-course/' + cid, 1500); t = await text('.paycard'); await shot('pw_course')
        check('Telebirr' in t and '0911223344' not in t and await pg.locator('.payways').count() == 1, 'the course page names the ways and has one button')
        check(await call("STEM.store.payWays({ session: 's1' }).then(l => l.length)") == 0, 'a child does not get the number for a session')
        await pg.click('.payways'); await pg.wait_for_selector('.payform'); t = await text('.payform'); await shot('pw_pay')
        check('0911223344' in t and 'Mekdes Alemu' in t and 'never asks for your PIN' in t, 'paying shows the number, the name and a warning'); await fits('Paying')
        await pg.locator('.payform [data-w=cash]').check(); check(not await pg.locator('.payref').is_visible(), 'cash needs no payment number')
        await pg.locator('.payform [data-w=telebirr]').check(); await pg.fill('.payform [name=ref]', '<b>!'); await pg.click('.payform .btn.y'); await pg.wait_for_timeout(500)
        check('letters and digits' in await text('.payform'), 'a wrong payment number is refused')
        await pg.fill('.payform [name=ref]', 'ckr8 a1b2c3'); await pg.click('.payform .btn.y'); await pg.wait_for_timeout(1200)
        check('Waiting for the tutor to confirm' in await text('.paycard') and await pg.locator('.payways').count() == 0, 'then it waits for the tutor')
        check(str(await call(f"STEM.store.sayPaid({{ course: '{cid}' }})")).startswith('ERR You already told'), 'and cannot be said twice')

        # ---------- The parent pays the session with the same number ----------
        await as_('mumx'); await go('my/tutors/mine', 1500); await pg.click('.sessbox [data-a=paid]'); await pg.wait_for_selector('.payform'); await shot('pw_session')
        check('200' in await text('.modal') and '1000999988887' in await text('.payform'), 'a session is paid the same way')
        await pg.locator('.payform [data-w=cbe]').check(); await pg.fill('.payform [name=ref]', 'CKR8A1B2C3'); await pg.click('.payform .btn.y'); await pg.wait_for_timeout(1200)
        check(await pg.locator('.sessbox [data-a=paid]').count() == 0, 'the session waits too')
        await go('my/tutors/payments'); t = await text(); check('CKR8A1B2C3' in t and 'Telebirr' in t, 'the family\'s list keeps the payment number')

        # ---------- The tutor confirms, and sees the earnings ----------
        await as_('mekdes', 'tutor123'); await go('my/tutors/payments', 1600); t = await text(); await shot('pw_waiting')
        check(await pg.locator('.earnopen li').count() == 2 and 'CKR8A1B2C3' in t and '650' in t, 'both wait, with the way and the number')
        check(t.count('sent with another payment too') == 2, 'a number used twice is marked')
        await pg.locator('.earnopen .payok').first.click(); await pg.wait_for_timeout(1100); await pg.locator('.earnopen .payok').first.click(); await pg.wait_for_timeout(1300); t = await text()
        check(await pg.locator('.earnopen').count() == 0 and await pg.locator('.earndone li').count() == 2 and '650' in t, 'received, and counted')
        check(await pg.locator('.earnmonths li').count() == 6, 'six months are shown'); await shot('pw_earned'); await fits('Earnings')
        async with pg.expect_download() as dl: await pg.click('.earncsv')
        csv = open(await (await dl.value).path(), encoding='utf-8-sig').read(); check(csv.count('\n') == 2 and 'CKR8A1B2C3' in csv and 'Telebirr' in csv, 'the list downloads as a spreadsheet')
        await as_('abebe', 'student123'); check(await call(f"STEM.store.payWays({{ course: '{cid}' }}).then(l => l.length)") == 0, 'once paid, the number is no longer shown')
        await go('tutor-course/' + cid, 1300); check('The fee is paid and the course is open' in await text('.paycard'), 'and the course is open')

        # ---------- Before the database has this part, the older pages still work ----------
        await as_('mekdes', 'tutor123'); await pg.evaluate("STEM.store.myEarnings = async () => null"); await go('my/tutors/payments', 1500); t = await text()
        check('Birr received' in t and '650' in t and await pg.locator('.earnmonths').count() == 0, 'the older earnings page is still there')

        # ---------- In Amharic ----------
        await pg.evaluate("localStorage.setItem('stemLang', 'am')"); await pg.evaluate("STEM.i18n.set && STEM.i18n.set('am')"); await pg.reload(); await pg.wait_for_timeout(1500); await go('my/tutors/payments', 1800)
        if await pg.evaluate("STEM.i18n.lang") == 'am': check('ቴሌብር' in await text() and 'How families pay you' not in await text(), 'the page is in Amharic too'); await shot('pw_am')
        check(not errs, f'no script errors {errs[:2]}')
        await br.close()
    print('\n' + (f'{len(fails)} failed' if fails else 'all passed')); sys.exit(1 if fails else 0)

asyncio.run(main())
