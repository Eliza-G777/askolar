"""Teachers never lose what they typed in the exam and course editors, and the right answer stays the right answer."""
import asyncio, os
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
fails = []
def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok: fails.append(what)
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(viewport={'width': 1280, 'height': 850}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]'); await pg.fill('form.login [name=u]', 'demo.bekele'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter')
        await pg.wait_for_function('() => STEM.state.user'); await pg.wait_for_timeout(700); bar = '#dyn .keptbar'
        async def open_(h, wait): await pg.goto(B + h); await pg.reload(); await pg.wait_for_selector(wait); await pg.wait_for_timeout(300)
        # an exam that is new
        await open_('#edit-new', '.qitem'); check(await pg.locator(bar).count() == 0, 'a new exam begins empty')
        await pg.fill('#dyn .editor [name=title]', 'Forces quiz'); await pg.fill('.qq', 'Unit of force?')
        for i, t in enumerate(['Joule', '', 'Newton', 'Watt']): await pg.locator('.oo').nth(i).fill(t)
        await pg.locator('.qitem input[type=radio]').nth(2).check(); await pg.click('.addq'); await pg.locator('.qq').nth(1).fill('Unit of energy?'); await pg.wait_for_timeout(500)
        await open_('#edit-new', '.qitem'); check(await pg.input_value('#dyn .editor [name=title]') == 'Forces quiz' and await pg.locator('.qitem').count() == 2, 'a closed page brings back the title and both questions')
        check('unsaved changes are back' in await pg.inner_text(bar), 'and says so'); await pg.locator('.qitem .rm').nth(1).click(); await pg.click('#dyn .save'); await pg.wait_for_function("() => /^#edit-(?!new)/.test(location.hash)")
        h = await pg.evaluate('location.hash'); q = await pg.evaluate("async id => (await STEM.store.getExamForEdit(id)).questions[0]", h[6:])
        check(q['options'] == ['Joule', 'Newton', 'Watt'] and q['options'][q['answer']] == 'Newton', f'an empty option left out does not move the right answer {q["options"], q["answer"]}')
        await open_('#edit-new', '.qitem'); check(await pg.input_value('#dyn .editor [name=title]') == '', 'after saving, the next new exam is empty')
        await open_(h, '.qitem'); await pg.locator('.oo').nth(1).fill(''); await pg.click('#dyn .save'); await pg.wait_for_timeout(500)
        check('correct answer' in await pg.evaluate("() => [...document.querySelectorAll('.toast')].map(x => x.textContent).join()"), 'an exam whose right answer was emptied is not saved')
        await pg.wait_for_timeout(400); await open_(h, '.qitem'); check(await pg.locator('.oo').nth(1).input_value() == '', 'the change is kept on the device'); await pg.click(bar + ' button'); await pg.wait_for_timeout(700)
        check(await pg.locator('.oo').nth(1).input_value() == 'Newton' and await pg.locator(bar).count() == 0, 'discarding goes back to the saved exam')
        # somebody saves the exam in between
        await pg.fill('#dyn .editor [name=title]', 'My wording'); await pg.wait_for_timeout(500)
        await pg.evaluate("async id => { const d = await STEM.store.getExamForEdit(id); await STEM.store.saveExam({ ...d.exam, title: 'A colleague wrote this' }, d.questions); }", h[6:])
        await open_(h, '.qitem'); check(await pg.input_value('#dyn .editor [name=title]') == 'A colleague wrote this', "a colleague's later version is shown, not overwritten"); await pg.click(bar + ' button')
        check(await pg.input_value('#dyn .editor [name=title]') == 'My wording', 'and my own wording can still be fetched')
        # a course that exists
        c = await pg.evaluate("async () => { for (const x of await STEM.store.listCourses()) { const d = await STEM.store.getCourse(x.id); if (d.lessons.length > 1 && x.instructor_id === STEM.state.user.id) return x.id; } return (await STEM.store.listCourses())[0].id; }")
        e = f'#course-edit-{c}'; await open_(e, '.lhlec'); await pg.wait_for_timeout(500); check(await pg.locator(bar).count() == 0, 'opening a course to edit changes nothing'); n = await pg.locator('.lhlec').count()
        await pg.locator('.lhtog').first.click(); await pg.locator('.lb').first.fill('New notes for the first lecture.'); await pg.click('#dyn .addl'); await pg.locator('.lt').last.fill('One more lecture'); await pg.wait_for_timeout(500)
        await open_(e, '.lhlec'); check(await pg.locator('.lb').first.input_value() == 'New notes for the first lecture.' and await pg.locator('.lhlec').count() == n + 1, 'a closed page brings back the notes and the new lecture')
        await pg.click('#dyn .save'); await pg.wait_for_function("() => location.hash.startsWith('#course-') && !location.hash.includes('edit')"); await open_(e, '.lhlec')
        check(await pg.locator(bar).count() == 0 and await pg.locator('.lhlec').count() == n + 1, 'saved once, and nothing left behind'); check(not errs, f'no errors {errs}'); await b.close()
    print('FAIL' if fails else 'all passed'); raise SystemExit(bool(fails))
asyncio.run(main())
