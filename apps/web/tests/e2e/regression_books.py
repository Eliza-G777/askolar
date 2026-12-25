# The book library (#books): Ethiopian textbooks, national exam information and free guides; links only. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(); errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, ms=1200):
            await pg.evaluate("r => { location.hash = r }", '#' + r); await pg.wait_for_timeout(ms)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(2000)
        await go('books')
        n = await pg.locator('.bkrow').count()
        ok(n >= 20 and 'Books and exams' in await pg.inner_text('#dyn'), f'visitors open the library without an account ({n} entries for Ethiopia)')
        ok(await pg.evaluate("[...document.querySelectorAll('.bkrow a')].every(a => a.href.startsWith('https://') && a.target === '_blank' && a.rel.includes('noopener'))"), 'every book is an https link that opens in a new tab safely')
        ok('does not host' in await pg.inner_text('#dyn'), 'the page says Askolar does not host the books')
        await pg.select_option('select[name=s]', 'physics'); await pg.select_option('select[name=g]', '11'); await pg.wait_for_timeout(300)
        t = await pg.inner_text('.bkall')
        ok('Physics, Grade 11' in t and 'Chemistry, Grade 11' not in t, 'filtering by subject and grade finds Grade 11 physics')
        await pg.select_option('select[name=s]', ''); await pg.select_option('select[name=g]', ''); await pg.select_option('select[name=k]', 'exam'); await pg.wait_for_timeout(300)
        ok('Grade 12 national exam' in await pg.inner_text('.bkall'), 'the national exam information is listed')
        await pg.select_option('select[name=k]', ''); await pg.wait_for_timeout(300)
        ok(await pg.locator('.bkshelf').count() >= 3 and await pg.locator('.bkrail button').count() >= 3, 'the books are on shelves: textbooks, teacher guides, exams, guides')
        ok(await pg.locator('#shelf-textbook .bksub').count() >= 5, 'textbooks are grouped by subject')
        await pg.click('.bkrail button[data-go=exam]')
        # the scroll is smooth, and slow on a busy computer: wait for it to arrive rather than a fixed time
        try: await pg.wait_for_function("document.querySelector('#shelf-exam').getBoundingClientRect().top < 400", timeout=6000); arrived = True
        except Exception: arrived = False
        ok(arrived, 'a shelf button scrolls to its shelf')
        def lum(c):
            f = lambda v: v / 12.92 if v <= .03928 else ((v + .055) / 1.055) ** 2.4
            return .2126 * f(c[0] / 255) + .7152 * f(c[1] / 255) + .0722 * f(c[2] / 255)
        for theme in ('light', 'dark'):
            await pg.evaluate("t => { document.documentElement.dataset.theme = t }", theme); await pg.wait_for_timeout(200)
            cs = await pg.evaluate("() => { const r = document.querySelector('.bkrow'); const bg = getComputedStyle(r).backgroundColor, a = getComputedStyle(r.querySelector('.bkmain b')).color, b = getComputedStyle(r.querySelector('.bkmain small')).color; return [bg, a, b]; }")
            rgb = lambda x: [int(v) for v in __import__('re').findall(r'\d+', x)[:3]]
            for name, c in (('title', cs[1]), ('source line', cs[2])):
                hi, lo = sorted([lum(rgb(c)), lum(rgb(cs[0]))], reverse=True); ok((hi + .05) / (lo + .05) >= 4.5, f'{theme}: the book {name} is easy to read ({(hi + .05) / (lo + .05):.1f})')
        await pg.set_viewport_size({'width': 380, 'height': 800}); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), 'the shelves fit a 380 px phone in the dark theme')
        await pg.set_viewport_size({'width': 1280, 'height': 860}); await pg.evaluate("() => { document.documentElement.dataset.theme = 'light' }")
        await pg.select_option('select[name=k]', ''); await pg.fill('input[name=q]', 'zzzznothing'); await pg.wait_for_timeout(300)
        ok(await pg.locator('.bkrow').count() == 0 and 'Nothing matches' in await pg.inner_text('.bkall'), 'a search with no match says so')
        await pg.fill('input[name=q]', 'khan'); await pg.select_option('select[name=c]', ''); await pg.wait_for_timeout(300)
        ok(await pg.locator('.bkrow').count() >= 1, 'free guides from other publishers are found too')
        # the Learn menu lists it
        ok(await pg.evaluate("STEM.nav.groups('academy', null).flatMap(g => g.items).some(x => x.label === 'Books and exams')"), 'visitors find it in the Learn menu')
        await pg.set_viewport_size({'width': 380, 'height': 800}); await go('books', 800)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), 'it fits a 380 px phone without sideways scrolling')
        # a student
        await pg.set_viewport_size({'width': 1280, 'height': 860})
        await go('login', 800); await pg.fill('input[name=u]', 'abebe'); await pg.fill('input[name=p]', 'student123'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        await go('books', 1200)
        ok(await pg.locator('.bkrow').count() >= 20, 'a signed-in student sees it too')
        m = await pg.evaluate("STEM.nav.groups('academy').flatMap(g => g.items)")
        ok(0 < len(m) <= 8 and len({x['icon'] for x in m}) == len(m), f'the Learn menu keeps at most eight links with their own icons ({len(m)})')
        ok(await pg.evaluate("STEM.products.of('books') === 'academy'"), 'the library belongs to Learn')
        ok(await pg.evaluate("STEM.BOOKS.length") >= 40 and await pg.evaluate("STEM.store.listBooks().then(l => l.length)") == await pg.evaluate("STEM.BOOKS.length"), 'the data layer returns the same list as the built-in one in demo mode')
        # a student cannot share
        ok(await pg.locator('.bkopen').count() == 0, 'a student has no "Share a book" button')
        ok('Only teachers' in (await pg.evaluate("STEM.store.shareBook({ title: 'Mine', kind: 'guide', subject: 'physics', grade: '9', url: 'https://example.org/a' }, true).then(() => 'allowed', e => e.message)")), 'and the data layer refuses a student')
        # a teacher shares a link and a PDF; nothing shows to others until the admin approves
        await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500)
        await go('login', 800); await pg.fill('input[name=u]', 'teacher'); await pg.fill('input[name=p]', 'teacher123'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        await go('books', 1200)
        ok(await pg.locator('.bkopen').count() == 1, 'a teacher sees "Share a book"')
        await pg.click('.bkopen'); await pg.wait_for_timeout(300)
        await pg.fill('.bkshare [name=title]', 'Grade 10 physics worked examples'); await pg.select_option('.bkshare [name=subject]', 'physics'); await pg.select_option('.bkshare [name=grade]', '10')
        await pg.click('.bkshare button.y'); await pg.wait_for_timeout(300)
        ok('Confirm that you may share' in await pg.inner_text('.bkshare .formmsg'), 'sharing without confirming the rights is refused')
        await pg.check('.bkshare [name=rights]'); await pg.click('.bkshare button.y'); await pg.wait_for_timeout(300)
        ok('either a link or a PDF' in await pg.inner_text('.bkshare .formmsg'), 'a share with no link and no file is refused')
        await pg.fill('.bkshare [name=url]', 'http://insecure.example/a'); await pg.click('.bkshare button.y'); await pg.wait_for_timeout(300)
        ok('https' in await pg.inner_text('.bkshare .formmsg'), 'an http link is refused')
        await pg.fill('.bkshare [name=url]', 'https://example.org/physics-examples'); await pg.click('.bkshare button.y'); await pg.wait_for_timeout(1200)
        ok('Your shared books' in await pg.inner_text('.bkpanels') and 'Waiting for review' in await pg.inner_text('.bkpanels'), 'the link is saved and waits for review')
        ok('worked examples' not in await pg.inner_text('.bkall'), 'and it is not in the public list yet')
        await pg.click('.bkopen'); await pg.wait_for_timeout(300)
        await pg.fill('.bkshare [name=title]', 'Chemistry lab safety (PDF)'); await pg.select_option('.bkshare [name=subject]', 'chemistry'); await pg.check('.bkshare [name=rights]')
        await pg.set_input_files('.bkshare [name=file]', files=[{'name': 'safety.txt', 'mimeType': 'text/plain', 'buffer': b'hello'}]); await pg.click('.bkshare button.y'); await pg.wait_for_timeout(300)
        ok('PDF' in await pg.inner_text('.bkshare .formmsg'), 'a file that is not a PDF is refused')
        await pg.set_input_files('.bkshare [name=file]', files=[{'name': 'safety.pdf', 'mimeType': 'application/pdf', 'buffer': b'%PDF-1.4 test'}]); await pg.click('.bkshare button.y'); await pg.wait_for_timeout(1200)
        ok(await pg.locator('.bkpanels .bkrow').count() == 2 and await pg.locator('.bkpanels .bkfile').count() == 1, 'the PDF is saved too, with its own open button')
        # the admin approves one and turns down the other
        await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500)
        await go('login', 800); await pg.fill('input[name=u]', 'elizabeth'); await pg.fill('input[name=p]', 'admin123'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        await go('books', 1200)
        ok('Waiting for your review (2)' in await pg.inner_text('.bkpanels'), 'the admin sees both waiting books')
        await pg.locator('.bkpanels .bkrow', has_text='worked examples').locator('.bkok').click(); await pg.wait_for_timeout(900)
        pg.once('dialog', lambda d: asyncio.ensure_future(d.accept('Please link the official copy')))
        await pg.locator('.bkpanels .bkrow', has_text='Chemistry lab safety').locator('.bkno').click(); await pg.wait_for_timeout(900)
        ok('worked examples' in await pg.inner_text('.bkall'), 'the approved book is in the public list')
        await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500); await go('books', 1200)
        ok('worked examples' in await pg.inner_text('.bkall') and 'Chemistry lab safety' not in await pg.inner_text('#dyn'), 'a visitor sees the approved book and not the one turned down')
        ok('Shared by a teacher' in await pg.inner_text('.bkall'), 'it says it was shared by a teacher')
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All book library checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
