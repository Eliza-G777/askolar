# The book library (#books): Ethiopian textbooks, national exam information and free guides; links only. Run through tests/e2e/run_all.py.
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
        t = await pg.inner_text('.bklist')
        ok('Physics, Grade 11' in t and 'Chemistry, Grade 11' not in t, 'filtering by subject and grade finds Grade 11 physics')
        await pg.select_option('select[name=s]', ''); await pg.select_option('select[name=g]', ''); await pg.select_option('select[name=k]', 'exam'); await pg.wait_for_timeout(300)
        ok('Grade 12 national exam' in await pg.inner_text('.bklist'), 'the national exam information is listed')
        await pg.select_option('select[name=k]', ''); await pg.fill('input[name=q]', 'zzzznothing'); await pg.wait_for_timeout(300)
        ok(await pg.locator('.bkrow').count() == 0 and 'Nothing matches' in await pg.inner_text('.bklist'), 'a search with no match says so')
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
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All book library checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
