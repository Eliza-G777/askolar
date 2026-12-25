# Tutoring sessions on the website (demo store): a tutor's Schedule, the requests page and the family's own place.
# The database rules behind them are checked by backend/tests/sql/tutor_sessions_test.sql and session_payments_test.sql.
#     python3 apps/web/tests/e2e/regression_sessions.py
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
fails = []


def ok(c, m):
    print(('ok   ' if c else 'FAIL ') + m)
    if not c: fails.append(m)


async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch(); errs = []

        async def login(user, w=1280, h=900, lang='en'):
            ctx = await br.new_context(viewport={'width': w, 'height': h}); await local_only(ctx, B)
            pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
            await pg.goto(B + '#login'); await pg.wait_for_timeout(900)
            await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
            if lang != 'en':
                await pg.evaluate(f"localStorage.setItem('dscLang', '{lang}')"); await pg.reload(); await pg.wait_for_timeout(1800)
            return ctx, pg

        async def go(pg, route, t=1400):
            await pg.evaluate(f"location.hash = '{route}'"); await pg.wait_for_timeout(t)

        text = lambda pg, sel='#dyn': pg.evaluate(f"((document.querySelector('{sel}')||{{}}).innerText||'').replace(/\\s+/g,' ')")
        toast = lambda pg: pg.evaluate("[...document.querySelectorAll('.toast')].map(t => t.textContent).join(' | ')")

        # ---------- The tutor's Schedule: what needs sorting out, then what is coming ----------
        ctx, pg = await login('demo.tutor'); await go(pg, '#lectures', 2200)
        t = await text(pg, '.sessbox')
        ok('Tutoring sessions' in t and 'Payments to sort out' in t and 'They say they paid you' in t, 'the tutor sees the fee a family says it paid, first: ' + t[:90])
        ok(await pg.locator('.sessbox .sesscard').count() == 3, 'all three sample sessions are there')
        ok(await pg.locator('.sessbox [data-a=received]').count() == 1 and await pg.locator('.sessbox [data-a=missing]').count() == 1, 'with "I received it" and "Not received"')
        ok(await pg.locator('.sesslecs').count() == 1 and await pg.locator('.ttgrid').count() == 1, 'the lectures follow underneath')
        ok(await pg.locator('.sessbox [data-a=done]').count() == 0, 'a session still to come cannot be marked as done')

        await pg.click('.sessbox [data-a=received]'); await pg.wait_for_timeout(1500)
        t = await text(pg, '.sessbox')
        ok('Payments to sort out' not in t and 'Marked as received.' in await toast(pg), 'after "I received it" nothing is left to sort out')

        # a session that has started and is still to be marked
        await pg.evaluate("""(() => { const d = STEM.store._space.db(), s = d.tutor_sessions[0];
          d.tutor_sessions.push({ ...s, id: 'past-open', starts_at: new Date(Date.now() - 3 * 36e5).toISOString(), fee_minor: 0, status: 'scheduled', note: '' }); STEM.route(); })()""")
        await pg.wait_for_timeout(1500)
        ok('Did these happen?' in await text(pg, '.sessbox') and await pg.locator('.sessbox [data-id=past-open] [data-a=done]').count() == 1, 'a started session asks whether it happened')
        await pg.click('.sessbox [data-id=past-open] [data-a=done]'); await pg.wait_for_timeout(1500)
        ok('Did these happen?' not in await text(pg, '.sessbox'), '"It happened" moves it to the earlier ones')

        # ---------- Setting one: filled in like the last, the same time twice is refused ----------
        await pg.click('.sessbox [data-a=add]'); await pg.wait_for_timeout(500)
        v = await pg.evaluate("(() => { const f = document.querySelector('.sessform').elements; return [f.time.value, f.fee.value, f.minutes.value, f.day.value]; })()")
        ok(v[0] == '16:00' and v[1] in ('', '200') and v[2] == '60' and len(v[3]) == 10, f'the form starts from the last session: {v}')
        await pg.fill('.sessform [name=fee]', 'two hundred'); await pg.click('.sessform .go'); await pg.wait_for_timeout(400)
        ok('Write the fee as a number' in await text(pg, '.sessform'), 'a fee in words is refused before anything is sent')
        await pg.fill('.sessform [name=fee]', '250,50'); await pg.click('.sessform .go'); await pg.wait_for_timeout(1500)
        ok('The session is set and the family is told.' in await toast(pg), 'a session is set')
        ok('250.5' in await text(pg, '.sessbox') and await pg.locator('.modal').count() == 0, 'it is listed with its fee, and the form closes')
        await pg.click('.sessbox [data-a=add]'); await pg.wait_for_timeout(500)
        await pg.click('.sessform .go'); await pg.wait_for_timeout(900)
        ok('You already have a session at that time' in await text(pg, '.sessform'), 'two sessions cannot be at the same time')
        await pg.click('.sessform .c')

        # ---------- The requests page offers it on an accepted request ----------
        await go(pg, '#my/tutors/requests'); await pg.click('.tabs button[data-t=active]'); await pg.wait_for_timeout(300)
        ok(await pg.locator('.treq .ss').count() == 1 and 'Next session' in await text(pg, '.treq'), 'the accepted request says when the next one is, with "Set a session"')
        await pg.click('.treq .ss'); await pg.wait_for_timeout(400)
        ok(await pg.locator('.sessform').count() == 1, 'and opens the same form')
        await pg.click('.sessform .c')
        await ctx.close()

        # ---------- The tutor's home points at what is waiting ----------
        ctx, pg = await login('demo.tutor'); await go(pg, '#my/tutors', 2000)
        t = await text(pg)
        ok('Payments to sort out' in t and 'Next session' in t and await pg.locator('.sessnext[href="#lectures"]').count() == 2, 'the tutor home shows the fee to sort out and the next session')
        await ctx.close()

        # ---------- The tutor's Earnings: session fees and course fees in one place ----------
        ctx, pg = await login('demo.tutor'); await go(pg, '#my/tutors/payments', 2200)
        got = lambda: pg.evaluate("(document.querySelector('#dyn .stats .sval')||{}).textContent")
        ok(await pg.evaluate('location.hash') == '#my/tutors/payments' and 'Birr received' in await text(pg), 'Earnings opens for a tutor (the menu item used to send them home)')
        ok(await got() == '200' and await pg.locator('.earndone .sesscard').count() == 1, f'the one paid session is counted: {await got()}')
        ok(await pg.locator('.earnopen [data-a=received]').count() == 1, 'the fee a family says it paid is answered from here')
        await pg.click('.earnopen [data-a=received]'); await pg.wait_for_timeout(1600)
        ok(await got() == '400' and await pg.locator('.earnopen').count() == 0 and await pg.locator('.earndone .sesscard').count() == 2, 'once received it moves down and is counted')

        # a course fee a family says it paid is answered here too
        await pg.evaluate("""(() => { const s = STEM.store._space, d = s.db(), me = s.me().id, u = d.users.find(u => u.username === 'demo.liya'), now = new Date().toISOString();
          // the demo tutor's sign-up has no course of its own, so give them one
          const c = { ...d.courses.find(c => c.tutor_id), id: 'my-test-course', tutor_id: me, title: 'Algebra for Grade 10', created_at: now }; d.courses.push(c);
          d.payments.push({ id: 'course-claim', course_id: c.id, course_title: c.title, tutor_id: me, user_id: u.id, payer_id: u.id, amount_minor: 60000, currency: 'ETB', provider: 'manual', status: 'pending', claimed_at: now, created_at: now, updated_at: now, tx_ref: 'x-1' }); STEM.route(); })()""")
        await pg.wait_for_timeout(1600)
        ok(await pg.locator('.payrows .payok').count() == 1 and 'Says they paid' in await text(pg), 'a course fee waits with the same two answers')
        await pg.click('.payrows .payok'); await pg.wait_for_timeout(1600)
        ok(await got() == '1,000' and await pg.locator('.payrows .payok').count() == 0, f'received, and added to the total: {await got()}')
        await ctx.close()
        ctx, pg = await login('demo.hiwot'); await go(pg, '#my/tutors/payments', 2200)
        t = await text(pg)
        ok('tutor courses and sessions' in t and 'Tutoring: Physics' in t, 'the parent sees session fees in the same history: ' + t[:80])
        await ctx.close()

        # ---------- The family: the next session, "I paid", cancelling ----------
        ctx, pg = await login('demo.hiwot'); await go(pg, '#my/tutors', 2000)
        ok(await pg.locator('.sessnext[href="#my/tutors/mine"]').count() == 1, 'Find a tutor shows the family their next session')
        await go(pg, '#my/tutors/mine', 2000)
        t = await text(pg, '.sessbox')
        ok('Waiting for the tutor to confirm' in t and 'You pay the tutor yourself' in t and 'They say they paid you' not in t, 'the family sees it from its own side')
        ok(await pg.locator('.sessbox [data-a=received]').count() == 0 and await pg.locator('.sessbox [data-a=add]').count() == 0 and await pg.locator('.sessbox [data-a=done]').count() == 0,
           'only the tutor says a session happened or a fee arrived')
        await pg.click('.sessbox [data-a=paid]'); await pg.wait_for_timeout(400)
        ok('Did you pay 200 birr to' in await text(pg, '.modal'), '"I paid" asks first, naming the sum')
        await pg.click('.modal .yes'); await pg.wait_for_timeout(1500)
        ok('The tutor has been told.' in await toast(pg) and await pg.locator('.sessbox [data-a=paid]').count() == 0, 'the tutor is told once')
        await pg.click('.sessbox [data-a=cancel]'); await pg.wait_for_timeout(400)
        await pg.click('.modal .yes'); await pg.wait_for_timeout(1500)
        t = await text(pg, '.sessbox')
        ok('The session is cancelled.' in await toast(pg) and 'Payments to sort out' in t, 'a cancelled session with a fee on the way stays in sight')
        ok(await pg.locator('.sessbox [data-a=cancel]').count() == 0, 'nothing is left to cancel')

        # ---------- A database without sessions yet: the pages are as they were ----------
        await pg.evaluate("STEM.store.mySessions = () => Promise.resolve(null)"); await go(pg, '#my/tutors'); await go(pg, '#my/tutors/mine')
        ok(await pg.locator('.sess').count() == 0 and await pg.locator('.treq').count() >= 1, 'without sessions in the database the requests still show')
        await ctx.close()

        # ---------- A phone, and Amharic ----------
        for user, route in (('demo.tutor', '#lectures'), ('demo.hiwot', '#my/tutors/mine')):
            ctx, pg = await login(user, 380, 800); await go(pg, route, 2000)
            ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), f'{route} at 380 px: nothing scrolls sideways')
            small = await pg.evaluate("[...document.querySelectorAll('.sess button, .sess summary')].filter(b => b.offsetParent && b.getBoundingClientRect().height < 44).map(b => b.textContent.trim())")
            ok(not small, f'{route} at 380 px: every button is at least 44 px tall {small}')
            await ctx.close()
        ctx, pg = await login('demo.tutor', lang='am'); await go(pg, '#lectures', 2400)
        t = await text(pg, '.sessbox')
        ok('የአስጠኚ ክፍለ ጊዜዎች' in t and 'Tutoring sessions' not in t and 'Payments to sort out' not in t, 'the sessions read in Amharic')
        await ctx.close()

        ok(not errs, f'no page errors {errs[:3]}')
        await br.close()
    print('Failed:' if fails else 'All session tests passed', *fails, sep='\n  ' if fails else '')
    sys.exit(1 if fails else 0)


asyncio.run(main())
