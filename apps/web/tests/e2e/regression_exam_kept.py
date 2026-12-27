"""Exam and quiz answers are not lost: a closed page, a lost connection at the last second, and never shown to the next person on the device."""
import asyncio, os
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
fails = []
def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok: fails.append(what)
async def login(pg, who):
    await pg.evaluate("Promise.resolve(STEM.state.user && STEM.store.signOut())"); await pg.goto(B + '#login'); await pg.reload(); await pg.wait_for_selector('form.login [name=u]')
    await pg.fill('form.login [name=u]', who); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter')
    await pg.wait_for_function('w => STEM.state.user && STEM.state.user.username === w', arg=who); await pg.wait_for_timeout(600)
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(viewport={'width': 390, 'height': 760}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.wait_for_function('() => window.STEM && STEM.store'); await login(pg, 'demo.bekele')
        # the sample school has no exam yet: its teacher publishes one, ten minutes, one attempt
        await pg.evaluate("() => STEM.store.saveExam({ id: null, title: 'Motion check', description: '', subject_id: 'physics', grade: '', time_limit: 10, pass_mark: 50, max_attempts: 1, published: true }, [1, 2, 3].map(n => ({ question: 'Question ' + n, options: ['One', 'Two', 'Three'], answer: 1, points: 2 })))")
        await login(pg, 'demo.liya'); await pg.goto(B + '#exams'); await pg.wait_for_selector('.examcard')
        ids = await pg.evaluate("async () => { const o = []; for (const e of (await STEM.store.listExams())) if (e.published && e.time_limit && (await STEM.store.myAttempts()).filter(a => a.exam_id === e.id).length < (e.max_attempts || 99)) o.push(e.id); return o; }")
        check(len(ids) > 0, f'a timed exam is open {ids[:1]}'); url = B + '#exam-' + ids[0]
        async def intro(): await pg.goto(url); await pg.reload(); await pg.wait_for_selector('.examintro .go'); return await pg.inner_text('.examintro')
        await intro(); await pg.click('.go'); await pg.locator('.paper li').nth(0).locator('.opt').nth(1).click(); await pg.locator('.paper li').nth(1).locator('.opt').nth(0).click()
        t = await intro(); check('still here' in t and 'Continue' in t, 'after the page was closed the exam says it can go on'); await pg.click('.go')
        check(await pg.locator('.paper input:checked').count() == 2, 'both answers are still ticked')
        await login(pg, 'demo.yared'); t = await intro(); check('Continue' not in t, 'another person starts with an empty paper')
        await login(pg, 'demo.liya'); await intro()
        # time runs out while there is no connection
        await pg.evaluate("() => { const s = STEM.store; s._real = s.submitExam; s.tries = 0; s.submitExam = () => { s.tries++; return Promise.reject(new TypeError('Failed to fetch')); }; }")
        await pg.click('.go'); await pg.click('.submit'); ask = pg.locator('.modal button:visible, dialog button:visible', has_text='Submit'); await pg.wait_for_timeout(300)
        if await ask.count(): await ask.last.click()
        await pg.wait_for_timeout(500); c1 = await pg.inner_text('.clock'); await pg.wait_for_timeout(2100); c2 = await pg.inner_text('.clock')
        check(c1 != c2 and await pg.locator('.submit').is_enabled(), f'a failed send does not stop the clock or the button ({c1} then {c2})'); check(await pg.locator('.paper input:checked').count() == 2, 'the answers are still ticked')
        await pg.evaluate("() => { const k = Object.keys(localStorage).find(k => k.includes('exam:')), d = JSON.parse(localStorage.getItem(k)); d.started = new Date(Date.now() - 864e5).toISOString(); localStorage.setItem(k, JSON.stringify(d)); }")
        t = await intro(); check('time is up' in t.lower() and 'Hand in my answers' in t, 'when the time has passed the kept answers can still be handed in')
        await pg.evaluate("() => { const s = STEM.store; s._real = s.submitExam; s.submitExam = () => Promise.reject(new TypeError('Failed to fetch')); }"); await pg.click('.go'); await pg.wait_for_timeout(600)
        check(await pg.locator('.paper input:enabled').count() == 0, 'after the time nothing can be changed'); check(await pg.locator('.submit').is_enabled(), 'but it can be sent again')
        await pg.evaluate("() => { STEM.store.submitExam = STEM.store._real; }"); await pg.click('.submit'); await pg.wait_for_timeout(300)
        if await ask.count(): await ask.last.click()
        await pg.wait_for_function("() => !document.querySelector('.paper input:enabled') && !document.querySelector('.submit')")
        check(await pg.evaluate("() => !Object.keys(localStorage).some(k => k.includes('exam:'))"), 'once marked, nothing is left on the device')
        n = await pg.evaluate("async id => (await STEM.store.myAttempts()).filter(a => a.exam_id === id).length", ids[0]); check(n == 1, f'it counts as one attempt ({n})')
        # the hand-in arrives but its reply is lost: sending again must not use a second attempt
        await login(pg, 'demo.yared'); await intro(); await pg.click('.go'); await pg.locator('.paper li').nth(0).locator('.opt').nth(1).click()
        await pg.evaluate("() => { const s = STEM.store, real = s.submitExam; s.submitExam = async (...a) => { await real(...a); throw new TypeError('Failed to fetch'); }; }")
        for _ in range(2):
            await pg.click('.submit'); await pg.wait_for_timeout(400)
            if await ask.count(): await ask.last.click()
            await pg.wait_for_timeout(700)
        n = await pg.evaluate("async id => (await STEM.store.myAttempts()).filter(a => a.exam_id === id).length", ids[0]); check(n == 1, f'a lost reply never costs a second attempt ({n})')
        check(await pg.evaluate('location.hash') == '#exams' and await pg.evaluate("() => !Object.keys(localStorage).some(k => k.includes('exam:'))"), 'and the student is back at the list, with nothing left behind')
        # the same, but the page was closed before the reply: next time the exam says the answers arrived
        await pg.evaluate("id => STEM.kept('exam:' + id).set({ started: new Date().toISOString(), answers: { x: 1 }, used: 0 })", ids[0])
        await pg.goto(url); await pg.reload(); await pg.wait_for_selector('#dyn [role=status], #dyn .examintro'); t = await pg.inner_text('#dyn')
        check('Your answers were received.' in t and 'still here' not in t, 'a page closed before the reply says next time that the answers were received')
        check(not errs, f'no errors {errs}'); await b.close()
    print('FAIL' if fails else 'all passed'); raise SystemExit(bool(fails))
asyncio.run(main())
