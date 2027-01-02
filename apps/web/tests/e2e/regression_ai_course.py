"""The AI course maker: topic, plan, lessons, every part ticked, published, and a student sees who checked it."""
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
    await pg.wait_for_function('w => STEM.state.user && STEM.state.user.username === w', arg=who); await pg.wait_for_timeout(300)
async def narrow(pg, where):
    for w in (360, 1280):
        await pg.set_viewport_size({'width': w, 'height': 800}); await pg.wait_for_timeout(120); o = await pg.evaluate("() => document.documentElement.scrollWidth - innerWidth"); check(o <= 1, f'{where} fits at {w} px ({o})')
        if os.environ.get('PICS'): await pg.screenshot(path=f"{os.environ['PICS']}/aicourse-{where}-{w}.png", full_page=True)
    small = await pg.evaluate("() => [...document.querySelectorAll('#dyn .aic *')].filter(e => [...e.childNodes].some(n => n.nodeType === 3 && n.nodeValue.trim()) && e.getClientRects().length && parseFloat(getComputedStyle(e).fontSize) < 13).length"); check(small == 0, f'{where} has no text under 13 px')
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(viewport={'width': 1280, 'height': 800}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.wait_for_function('() => window.STEM && STEM.store'); await login(pg, 'demo.bekele')
        await pg.goto(B + '#ai-course'); await pg.click('.aic a[href="#ai-course-new"]'); await pg.wait_for_selector('.aic .tp'); msg = lambda: pg.inner_text('.aic .msg')
        await pg.fill('.aic .src', 'Speed is distance divided by time.'); await pg.click('.aic .next'); check('may use' in await msg(), 'own material needs the tick'); await pg.check('.aic .may input')
        await pg.fill('.aic .tp', 'Speed'); await pg.select_option('.aic .sb', 'physics'); await pg.select_option('.aic .ln', '4'); await narrow(pg, 'start'); await pg.click('.aic .next'); await pg.wait_for_selector('.aic .lt')
        check(await pg.locator('.aic .lt').count() == 4, 'the plan has the lessons that were asked for'); await pg.locator('.aic .rm').nth(3).click(); await pg.locator('.aic .rm').nth(2).click(); await pg.locator('.aic .lt').nth(0).fill('What speed is'); await pg.locator('.aic .dn').nth(0).click()
        check(await pg.locator('.aic .lt').nth(1).input_value() == 'What speed is', 'lessons can be renamed, moved and removed'); await narrow(pg, 'plan'); await pg.wait_for_function("() => document.querySelector('.aic .saved').textContent === 'Saved'")
        # another day
        h = await pg.evaluate('location.hash'); check(h.startswith('#ai-course-') and 'new' not in h, 'the draft has an address of its own'); await pg.reload(); await pg.wait_for_selector('.aic .lt'); check(await pg.locator('.aic .lt').nth(1).input_value() == 'What speed is', 'a closed page goes on at the same step')
        # a broken answer is said, and nothing is lost
        await pg.click('.aic .next'); await pg.wait_for_selector('.aic .all'); await pg.evaluate("() => { const s = STEM.store; s._ai = s.ai; s.ai = async () => { throw new Error('The AI answer was not complete. Please try again.'); }; }"); await pg.click('.aic .all'); await pg.wait_for_timeout(300); check('not complete' in await msg(), 'a broken answer is said'); await pg.evaluate("() => { STEM.store.ai = STEM.store._ai; }")
        await pg.click('.aic .all'); await pg.wait_for_function("() => document.querySelector('.aic .next') && !document.querySelector('.aic .all')"); await narrow(pg, 'lessons'); await pg.click('.aic .next'); await pg.wait_for_selector('.aic .part')
        check(await pg.locator('.aic .part').count() == 6 and await pg.locator('.aic .unsure').count() >= 1, 'every part is shown, and what the AI is unsure about'); real = await pg.evaluate("() => STEM.SIMS.some(s => s.id === document.querySelector('.aic .lab').value)"); check(real, 'the lab is one of ours')
        await pg.click('.aic .pub'); await pg.wait_for_timeout(400); check('Check every part' in await msg(), 'nothing is published without the ticks'); await narrow(pg, 'check')
        t = pg.locator('.part[data-k=text]'); was = await t.locator('textarea').input_value(); await t.locator('.okb').check(); await t.locator('[data-how=easier]').click(); await pg.wait_for_function("() => document.querySelector('.part[data-k=text] textarea').value.startsWith('In easy words')"); check(not await t.locator('.okb').is_checked(), 'a part that was written again loses its tick')
        await t.locator('.back').click(); check(await t.locator('textarea').input_value() == was, 'and can be taken back'); await t.locator('.okb').check(); await t.locator('textarea').fill(was + ' More.'); check(not await t.locator('.okb').is_checked(), 'a change by hand asks for a new look')
        for n in range(2):
            await pg.select_option('.aic .pick', str(n)); await pg.wait_for_timeout(80)
            for k in ['goal', 'text', 'example', 'lab', 'questions', 'task']: await pg.locator(f'.part[data-k={k}] .okb').check()
        check('12 of 12' in await pg.inner_text('.aic .count'), 'twelve ticks for two lessons'); await pg.click('.aic .pub'); await pg.wait_for_function("() => /^#course-/.test(location.hash)"); await pg.wait_for_selector('.aiby'); check('checked by' in await pg.inner_text('.aiby'), 'the course says who checked it'); cid = (await pg.evaluate('location.hash'))[8:]
        await login(pg, 'demo.liya'); lid = await pg.evaluate("async c => { const d = await STEM.store.getCourse(c); return d.course.published && d.lessons[1].id; }", cid); check(bool(lid), 'students see the course'); await pg.goto(f'{B}#lesson-{cid}-{lid}'); await pg.wait_for_selector('.lqbox .q1'); tx = await pg.inner_text('#dyn'); check('More.' in tx or 'saved example' in tx, 'with its text'); check(await pg.locator('.lqbox .q1').count() == 5, 'and five questions')
        await pg.goto(B + '#ai-course'); await pg.wait_for_timeout(500); check(await pg.locator('.aic').count() == 0, 'a student cannot open the course maker')
        check(not errs, f'no errors {errs}'); await b.close()
    print('FAIL' if fails else 'all passed'); raise SystemExit(bool(fails))
asyncio.run(main())
