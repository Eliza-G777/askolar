# The library desk (#books/desk): a Supademy admin gives many books their PDFs at once, by link or by file, and tests the links.
# Demo mode has no server to test a link with, so the answers of the link test are played here. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, pathlib
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
PDF = (pathlib.Path(__file__).resolve().parent / 'fixtures' / 'reader-forces.pdf').read_bytes()
pdf = lambda name, body: {'name': name, 'mimeType': 'application/pdf', 'buffer': body}
CHECK = """STEM.store.testBookLink = async u => { window.now = (window.now || 0) + 1; window.most = Math.max(window.most || 0, window.now); await new Promise(r => setTimeout(r, 120)); window.now--;
  if (/page|gone/.test(u)) return { ok: false, error: 'The link opens a web page, not a PDF. Use the address of the PDF file itself.' }; return { ok: true, size: 13e6, whole: /slow/.test(u) }; }"""

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        ctx = await b.new_context(viewport={'width': 1280, 'height': 900}, service_workers='block', reduced_motion='reduce'); pg = await ctx.new_page()
        pg.set_default_timeout(20000); pg.on('pageerror', lambda e: errs.append(str(e)))
        await ctx.route(lambda u: not u.startswith(B) and u.startswith('http'), lambda r: r.abort())
        async def sign(name, word):
            await pg.evaluate("([n, w]) => STEM.store.signOut().catch(() => {}).then(() => STEM.store.signIn(n, w))", [name, word]); await pg.wait_for_timeout(700)
        async def go(r, wait):
            await pg.evaluate("location.hash = 'home'"); await pg.wait_for_timeout(200); await pg.evaluate("r => { location.hash = r }", r); await pg.wait_for_selector(wait)
        cell = lambda name: pg.locator(f'.ldc[aria-label^="{name}"]')
        row = lambda name: pg.locator('.ldrow').filter(has=pg.locator(f'b[title="{name}"]'))
        async def status(name, words):
            try: await pg.wait_for_function("([n, w]) => [...document.querySelectorAll('.ldrow')].some(r => r.querySelector('b').title === n && r.querySelector('.ldst').textContent.includes(w))", arg=[name, words]); return True
            except Exception: print('     ', name, '→', await row(name).locator('.ldst').inner_text()); return False

        # only the Supademy team
        await pg.goto(B + '#books'); await pg.wait_for_selector('.bkrow'); await pg.evaluate("localStorage.clear()"); await pg.reload(); await pg.wait_for_selector('.bkrow')
        ok(await pg.locator('a[href="#books/desk"]').count() == 0, 'a visitor is not shown the desk')
        await sign('teacher', 'teacher123'); await go('books/desk', '#dyn .btn')
        ok('for the Supademy team' in await pg.inner_text('#dyn') and await pg.locator('.ldgrid').count() == 0, 'a teacher who opens its address is turned away')
        await sign('elizabeth', 'admin123'); await go('books', '.bkrow'); await pg.click('a[href="#books/desk"]'); await pg.wait_for_selector('.ldgrid'); await pg.evaluate(CHECK)
        ok(await pg.evaluate("STEM.products.of('books/desk')") == 'academy', 'the admin opens it from the library, and it belongs to Learn')
        ok(await cell('English, Grade 9: ready').count() == 1 and await cell('Physics, Grade 9: add').count() == 1 and '1 of ' in await pg.inner_text('.ldn'), 'the table shows which textbooks open in the reader')

        # many at once
        await pg.click('.ldfind'); ok(await pg.locator('.ldrow').count() == 0, 'nothing pasted, nothing listed')
        await pg.fill('.ldadd textarea', 'Physics grade 10: https://books.example/p10.pdf\nhttps://books.example/15. Chemistry Grade 9 Final_June 30.pdf\nBiology grade 9 https://books.example/page\nMaths grade 9\thttps://books.example/slow.pdf\nhttps://books.example/file77.pdf\nPhysics grade 10 again https://books.example/p10b.pdf')
        await pg.click('.ldfind'); await pg.set_input_files('.lddrop input', files=[pdf('Physics Grade 9.pdf', PDF), pdf('Biology Grade 10.pdf', b'hello'), pdf('Chemistry Grade 11.pdf', b'%PDF-1.4 broken')])
        ok(await pg.locator('.ldrow').count() == 9, 'every link and file has its own row')
        ok(await status('15. Chemistry Grade 9 Final_June 30', 'Opens, 12 MB') and await row('15. Chemistry Grade 9 Final_June 30').locator('select').input_value() == 'et-chemistry-g9-student', 'the book is found from an address with spaces in it, and the link is tested')
        ok(await status('Biology grade 9', 'not a PDF'), 'a link to a web page is refused, and says why')
        ok(await status('Maths grade 9', 'only the whole file'), 'a slow website is said to be slow')
        ok(await status('Physics Grade 9.pdf', '4 pages'), 'a file is opened and its pages are counted')
        ok(await status('Biology Grade 10.pdf', 'not a PDF') and await status('Chemistry Grade 11.pdf', 'damaged'), 'a file that is not a PDF, or is broken, is refused')
        ok('Choose the book' in await row('file77').locator('p').inner_text() and await row('file77').locator('select').input_value() == '', 'a name that says nothing is not guessed')
        ok('Two rows' in await row('Physics grade 10').locator('p').inner_text() and await pg.inner_text('.ldsave .y') == 'Save 3 books', 'two rows for one book both wait')
        ok(await pg.evaluate("window.most") <= 4, f'links are tested a few at a time ({await pg.evaluate("window.most")})')
        await row('Physics grade 10 again').locator('.ldx').click(); await row('file77').locator('select').select_option('et-biology-g12-student')
        try: await pg.wait_for_function("document.querySelector('.ldsave .y').textContent.trim() === 'Save 5 books'")   # the last links may still be under test
        except Exception: print('     ', await pg.inner_text('.ldsave .y'))
        ok(await pg.inner_text('.ldsave .y') == 'Save 5 books', 'removing one row and choosing a book makes five ready')
        await pg.click('.ldsave .y'); ok('Confirm' in await pg.inner_text('.ldsave .formmsg') and await pg.evaluate("STEM.store.listBooks().then(l => l.filter(b => b.read_url || b.file_path).length)") == 0, 'nothing is saved before the permission is confirmed')
        await pg.check('.ldsave input'); await pg.click('.ldsave .y'); await pg.wait_for_function("document.querySelector('.ldsave .formmsg').textContent.includes('5 saved')")
        got = await pg.evaluate("STEM.store.listBooks().then(l => Object.fromEntries(l.filter(b => b.read_url || b.file_path).map(b => [b.id, b.read_url || 'file'])))")
        ok(got == {'et-physics-g10-student': 'https://books.example/p10.pdf', 'et-chemistry-g9-student': 'https://books.example/15.%20Chemistry%20Grade%209%20Final_June%2030.pdf', 'et-mathematics-g9-student': 'https://books.example/slow.pdf', 'et-biology-g12-student': 'https://books.example/file77.pdf', 'et-physics-g9-student': 'file'}, 'each PDF is on its own book, and the refused ones are on none')
        ok('6 of ' in await pg.inner_text('.ldn') and await cell('Physics, Grade 9: ready').count() == 1, 'the table counts them at once')
        ok(not await pg.is_checked('.ldsave input'), 'the next batch needs its own confirmation')

        # an uploaded book opens in the reader, for a visitor too
        await sign('abebe', 'student123'); await pg.evaluate("location.hash = 'read/et-physics-g9-student'"); await pg.wait_for_selector('.rdscene h2')
        ok('Physics, Grade 9' in await pg.inner_text('.rdname'), 'a student reads the uploaded book in the reader')
        await pg.click('.rdtop .x'); await pg.wait_for_selector('.bkgo')

        # one book, and every link
        await sign('elizabeth', 'admin123'); await go('books/desk', '.ldgrid'); await pg.evaluate(CHECK)
        await cell('Physics, Grade 9').click(); await pg.fill('.bkpdf [name=url]', 'https://books.example/page'); await pg.check('.bkpdf [name=rights]'); await pg.click('.bkpdf button.y'); await pg.wait_for_function("document.querySelector('.bkpdf .formmsg').textContent.includes('web page')")
        ok(await pg.evaluate("STEM.store.listBooks().then(l => l.find(b => b.id === 'et-physics-g9-student').file_path)") != '', 'a link that fails its test does not replace a good file')
        await pg.click('.bkpdf .off'); await pg.wait_for_selector('.bkpdf', state='detached'); await cell('Physics, Grade 9: add').wait_for()
        ok('5 of ' in await pg.inner_text('.ldn'), 'the PDF of a book can be taken away')
        await pg.evaluate("STEM.store.setBookPdf('et-ict-g9-student', { url: 'https://books.example/gone.pdf' }, true)"); await go('books/desk', '.ldgrid'); await pg.evaluate(CHECK)
        await pg.click('.ldtest'); await pg.wait_for_function("document.querySelector('.ldsum').textContent.includes('did not open')")
        ok('1 of 7' in await pg.inner_text('.ldsum') and 'web page' in await pg.locator('.ldlist li[data-id="et-ict-g9-student"]').inner_text(), 'testing every link finds the one that broke')
        await pg.select_option('.ldbar select', 'off'); l = await pg.locator('.ldlist li').evaluate_all("l => l.map(x => x.dataset.id)")
        ok('et-physics-g9-student' in l and 'et-kh-physics-g9' not in l and 'et-physics-g10-student' not in l, 'the books without a PDF are listed once each')

        # phone, and the dark theme
        await pg.set_viewport_size({'width': 380, 'height': 800}); await pg.evaluate("document.documentElement.dataset.theme = 'dark'"); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1") and await pg.evaluate("[...document.querySelectorAll('.ldc')].every(c => c.offsetHeight >= 44)"), 'it fits a 380 px phone, with cells large enough to press')
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All library desk checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
