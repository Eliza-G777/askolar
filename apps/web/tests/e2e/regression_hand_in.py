# Photos of paper work: a student adds photos, takes one away, hands in, and the teacher sees them while marking.
# Demo mode. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, base64
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
PNG = base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR4nGNQaDiAFTEMLQkAOsZYAYJCUNYAAAAASUVORK5CYII=')

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        pg = await b.new_page(viewport={'width': 380, 'height': 800}, service_workers='block')
        pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.wait_for_timeout(1500)
        await pg.evaluate("STEM.store.signIn('demo.liya', 'demo1234')"); await pg.wait_for_timeout(800)
        aid = await pg.evaluate("""async () => { const mine = await STEM.store.mySubmissions();
          for (const c of (await STEM.store.listCourses()).filter(c => c.published)) { const d = await STEM.store.getCourse(c.id);
            const a = d.assignments.find(a => a.published !== false && !mine.some(s => s.assignment_id === a.id)); if (a) return a.id; } }""")
        ok(bool(aid), 'there is an assignment still to hand in')
        await pg.goto(B + '#assignment-' + aid); await pg.wait_for_selector('input.shots')
        photo = lambda n: {'name': n, 'mimeType': 'image/png', 'buffer': PNG}
        await pg.set_input_files('input.shots', [photo('one.png'), photo('two.png')]); await pg.wait_for_timeout(600)
        ok(await pg.locator('.newshots .shot').count() == 2, 'two photos are shown before sending')
        await pg.locator('.newshots .rm').first.click()
        ok(await pg.locator('.newshots .shot').count() == 1, 'one can be taken away')
        await pg.click('form button.y'); await pg.wait_for_timeout(1200)
        saved = await pg.evaluate("async a => (await STEM.store.mySubmissions()).find(s => s.assignment_id === a)", aid)
        ok(saved and len(saved['files']) == 1 and saved['answer'] == '', f'a photo alone can be handed in ({saved and len(saved.get("files") or [])})')
        await pg.wait_for_timeout(500)
        ok(await pg.locator('.photorow img[data-path]').count() == 1 and await pg.locator('.photorow .rm').count() == 1, 'the sent photo is shown, and can still be removed before marking')
        ok(await pg.evaluate("document.querySelector('img[data-path]').naturalWidth > 0"), 'and it loads')
        await pg.set_input_files('input.shots', [photo(f'{n}.png') for n in range(5)]); await pg.wait_for_timeout(900)
        ok(await pg.locator('.newshots .shot').count() == 3, 'four photos is the most')
        ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth"), 'nothing runs off a narrow phone')

        await pg.evaluate("async () => { await STEM.store.signOut(); await STEM.store.signIn('demo.bekele', 'demo1234'); }"); await pg.wait_for_timeout(1000)
        await pg.goto(B + '#books'); await pg.wait_for_timeout(400)
        await pg.goto(B + '#assignment-' + aid); await pg.wait_for_selector('.subcard')
        card = pg.locator('.subcard').filter(has=pg.locator('img[data-path]'))
        ok(await card.count() == 1 and await card.locator('.rm').count() == 0, 'the teacher sees the photo, with no way to remove it')
        await card.locator('img[data-path]').click()
        ok(await pg.locator('.modal img.shotfull').count() == 1, 'and can open it large')
        await b.close()
    print('ERRORS', errs)
    if fails or errs: raise SystemExit(1)

asyncio.run(main())
