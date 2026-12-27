"""An assignment from answer to mark: an unsent answer survives a closed page, only its writer sees it, and the teacher's mark comes back."""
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
    await pg.wait_for_function('w => STEM.state.user && STEM.state.user.username === w', arg=who); await pg.wait_for_timeout(700)
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(viewport={'width': 390, 'height': 760}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.wait_for_function('() => window.STEM && STEM.store'); await login(pg, 'demo.liya')
        href = await pg.locator('a[href^="#assignment-"]').first.get_attribute('href'); area = '#dyn textarea[name=ans]'
        await pg.goto(B + href); await pg.wait_for_selector(area); before = await pg.input_value(area); text = 'Speed 5 m/s, velocity 0 <b>because</b> it ends where it began.'
        await pg.fill(area, text); await pg.reload(); await pg.wait_for_selector(area)
        check(await pg.input_value(area) == text, 'an unsent answer is still there after the page was closed'); check(await pg.locator('.keptnote').count() == 1, 'and the page says it was not sent')
        await login(pg, 'demo.yared'); await pg.goto(B + href); await pg.wait_for_timeout(900)
        check(text not in await pg.evaluate("() => [...document.querySelectorAll('#dyn textarea')].map(t => t.value).join('|')"), 'another person on the same device does not see it')
        await login(pg, 'demo.liya'); await pg.goto(B + href); await pg.wait_for_selector(area)
        await pg.evaluate("() => { const s = STEM.store; s._keep = s.submitAssignment; s.submitAssignment = () => Promise.reject(new Error('Failed to fetch')); }")
        send = pg.locator('#dyn form:has(textarea[name=ans]) button.y'); await send.click(); await pg.wait_for_timeout(500)
        check(await pg.input_value(area) == text and await send.is_enabled(), 'a failed send keeps the answer and can be tried again')
        await pg.evaluate("() => { STEM.store.submitAssignment = STEM.store._keep; }"); await send.click(); await pg.wait_for_function("() => /Update answer/.test(document.querySelector('#dyn').textContent)")
        check(await pg.evaluate("() => !Object.keys(localStorage).some(k => k.startsWith('askolarAnswer:'))"), 'once handed in, nothing is left behind on the device'); check(await pg.locator('.keptnote').count() == 0, 'and the note is gone')
        await login(pg, 'demo.bekele'); await pg.goto(B + href); await pg.wait_for_selector('.subcard'); badge = "() => Number((document.querySelector('#tabbar .tbadge') || {}).textContent || 0)"
        await pg.wait_for_function("() => document.querySelector('#tabbar .tbadge')"); n = await pg.evaluate(badge)
        card = pg.locator('.subcard', has_text='Speed 5 m/s'); check(await card.locator('.answerbox b').count() == 0, 'what a student types is shown as text, never as page code')
        await card.locator('.gv').fill('17'); await card.locator('.fbk').fill('Clear reasoning.'); await card.locator('.sg').click(); await pg.wait_for_timeout(900)
        check(await pg.evaluate(badge) == n - 1, f'the number on Marking goes down at once (from {n})')
        await login(pg, 'demo.liya'); await pg.goto(B + href); await pg.wait_for_selector('.okbox'); t = await pg.inner_text('#dyn')
        check('17 / ' in t and 'Clear reasoning.' in t, 'the student sees the mark and the feedback'); check(await pg.locator(area).is_disabled(), 'marked work can no longer be changed')
        check(not errs, f'no errors {errs}'); await b.close()
    print('FAIL' if fails else 'all passed'); raise SystemExit(bool(fails))
asyncio.run(main())
