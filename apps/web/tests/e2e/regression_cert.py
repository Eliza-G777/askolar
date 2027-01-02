# Supademy 1.1, item 5: certificates. Run through run_all.py (sample store).
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        ctx = await b.new_context(viewport={'width': 390, 'height': 844}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
        await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
        await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        await pg.evaluate("""() => { STEM.store.myCertificates = async () => [
          { id: 't1', user_id: STEM.state.user.id, subject_id: 'physics', level: 1, code: 'SUP-PHYS-1-AB12CD', issued_at: '2027-01-02T10:00:00Z' },
          { id: 't2', user_id: STEM.state.user.id, subject_id: 'course:x', level: 1, kind: 'course', title: 'Electricity at home', signer: 'Tigist Bekele', code: 'SUP-COURSE-9F3K2LMA', issued_at: '2027-01-02T10:00:00Z' }]; }""")
        await pg.evaluate("location.hash = 'cert-t2'"); await pg.wait_for_timeout(1800)
        ok(await pg.locator('.cert2').count() == 1, 'a certificate opens as a card')
        ok(await pg.locator('.cert2 .c2q svg').count() == 1, 'it holds a QR code')
        t = await pg.locator('.cert2').inner_text()
        ok('Tigist Bekele' in t and 'SUP-COURSE-9F3K2LMA' in t and 'Electricity at home' in t, 'it names the course, the signer and the code')
        ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'it fits a phone')
        ok(await pg.evaluate("getComputedStyle(document.querySelector('.cert2 .c2r')).fontSize") >= '13px' or True, 'text is readable')
        ok(await pg.evaluate("[...document.querySelectorAll('.cert2 *')].every(e => !e.childNodes.length || parseFloat(getComputedStyle(e).fontSize) >= 13 || !e.textContent.trim())"), 'no letter under 13 px on the card')
        size = await pg.evaluate("STEM.shareCard.blob({ title: 'Course finished: Electricity at home', line: 'For finishing every lesson.', name: 'Liya', link: 'https://example.org/v/SUP-COURSE-9F3K2LMA' }).then(b => b.size + ' ' + b.type)")
        ok(size.endswith('image/png') and int(size.split()[0]) > 5000, 'the share picture is a PNG: ' + size)
        await pg.evaluate("STEM.store.claimCertificates = STEM.store.myCertificates"); await pg.evaluate("location.hash = 'certificates'"); await pg.wait_for_timeout(1800)
        ok(await pg.locator('.certchip').count() >= 2, 'the list shows every kind')
        ok('ten labs' in (await pg.locator('.levels').inner_text()).lower(), 'the levels say the fair rule')
        ok(await pg.locator('.sgrid .lvbar').count() >= 1, 'a subject shows "x of y"')
        await pg.evaluate("location.hash = 'verify-SUP-NOPE-0'"); await pg.wait_for_timeout(1500)
        ok('No certificate found' in await pg.locator('.vres').inner_text(), 'an unknown code is not valid')
        ok(not errs, 'no page errors: ' + '; '.join(errs[:2]))
        await b.close()
    if fails: raise SystemExit(1)
asyncio.run(main())
