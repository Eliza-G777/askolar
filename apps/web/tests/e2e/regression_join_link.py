"""A new teacher's first class, on a phone: the subject and grade follow the name, the code can be read and shared as a link,
and the link takes a new student, a student with an account, and a parent each to the right place."""
import asyncio, os, sys
from playwright.async_api import async_playwright
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

# the contrast of an element's words with the nearest solid colour behind them
CONTRAST = """s => { const e = document.querySelector(s), rgb = c => { const x = document.createElement('canvas').getContext('2d'); x.fillStyle = c; x.fillRect(0, 0, 1, 1); const d = x.getImageData(0, 0, 1, 1).data; return [d[0], d[1], d[2], d[3] / 255]; };
  const L = c => c.slice(0, 3).map(v => (v /= 255) <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4).reduce((a, v, i) => a + v * [.2126, .7152, .0722][i], 0);
  let bg = [255, 255, 255, 1], chain = []; for (let n = e; n; n = n.parentElement) chain.unshift(rgb(getComputedStyle(n).backgroundColor));
  chain.forEach(c => { bg = bg.map((v, i) => i < 3 ? c[i] * c[3] + v * (1 - c[3]) : 1); });
  const a = L(rgb(getComputedStyle(e).color)), b = L(bg); return (Math.max(a, b) + .05) / (Math.min(a, b) + .05); }"""

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        c = await b.new_context(viewport={'width': 390, 'height': 844}); pg = await c.new_page(); await local_only(pg, B)
        pg.on('pageerror', lambda e: errs.append(str(e)))
        out = lambda: pg.evaluate("STEM.store.signOut()")
        async def shot(n):
            if len(sys.argv) > 1: await pg.wait_for_timeout(500); await pg.screenshot(path=f'{sys.argv[1]}/j{n}.png')
        async def fill(d):
            for k, v in d.items(): await pg.fill(f'.signform [name={k}]', v)
        await pg.goto(B + '#signup-educator'); await pg.wait_for_selector('.signform')
        await fill({'full_name': 'Sara Bekele', 'username': 'sara.first', 'password': 'sara12345', 'password2': 'sara12345', 'subject': 'Biology'})
        await pg.click('.signform button.y'); await pg.wait_for_function('() => STEM.state.user'); await pg.wait_for_timeout(600)
        await pg.evaluate("location.hash = 'classes'"); await pg.wait_for_selector('.firstclass'); await shot(0)
        check('Create your first class' in await pg.inner_text('.firstclass'), 'with no class the page says what to do first')
        await pg.click('.newc'); await pg.wait_for_selector('.modal [name=name]')
        pick = "() => ['subject_id', 'grade'].map(n => document.querySelector('.modal [name=' + n + ']').value)"
        check((await pg.evaluate(pick))[0] == 'biology', 'the form starts with the subject this teacher teaches')
        await pg.fill('.modal [name=name]', 'Grade 11 Physics'); got = await pg.evaluate(pick); await shot(1)
        check(got == ['physics', 'Grade 11'], f'and follows the name of the class {got}')
        await pg.select_option('.modal [name=subject_id]', 'chemistry'); await pg.fill('.modal [name=name]', 'Grade 11 Physics A'); got = await pg.evaluate(pick)
        check(got[0] == 'chemistry', 'until the teacher picks another subject')
        await pg.click('.modal button.y'); await pg.wait_for_selector('.classhead .ccode'); await shot(2)
        code = (await pg.inner_text('.ccode')).strip(); k = [round(await pg.evaluate(CONTRAST, s), 1) for s in ('.classhead .ccode', '.classhead h2')]
        check(len(code) >= 4 and min(k) >= 3, f'the class code and the name can be read on the colour of the class {k}')
        await pg.evaluate("navigator.share = async d => { window.shared = d; }"); await pg.click('.shr'); d = await pg.evaluate('window.shared')
        check(d and d['url'].endswith('#join-' + code) and code in d['text'], f'Share hands out a link and the code {d}')
        await out(); link = B + '#join-' + code.lower()

        await pg.goto(link); await pg.wait_for_selector('.joincard'); await shot(3)
        check(await pg.inner_text('.joincode') == code, 'a visitor sees the class code'); await pg.click('.joincard .su'); await pg.wait_for_selector('.signform')
        check(await pg.input_value('.signform [name=code]') == code, 'and signs up with the code filled in')
        await fill({'full_name': 'Lidya Alemu', 'username': 'lidya.first', 'password': 'lidya12', 'password2': 'lidya12'}); await pg.select_option('.signform [name=grade]', index=2)
        await pg.click('.signform button.y'); await pg.wait_for_function('() => STEM.state.user'); await pg.wait_for_timeout(500)
        check(await pg.evaluate("STEM.store.listClasses().then(l => l.map(c => c.name).join())") == 'Grade 11 Physics A', 'the new student is in the class'); await out()

        await pg.goto(link); await pg.wait_for_selector('.joincard .li'); await pg.click('.joincard .li'); await pg.wait_for_selector('form.login [name=u]')
        await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter'); await pg.wait_for_selector('.joincard .jn')
        await pg.click('.joincard .jn'); await pg.wait_for_selector('.classhead h2')
        check('Grade 11 Physics A' in await pg.inner_text('.classhead h2'), 'a student with an account logs in, comes back and joins'); await out()

        await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]'); await pg.fill('form.login [name=u]', 'demo.hiwot'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter')
        await pg.wait_for_function('() => STEM.state.user'); await pg.wait_for_timeout(500); await pg.goto(link); await pg.wait_for_selector('.joincard')
        check(await pg.locator('.joincard .jn').count() == 0 and 'students and teachers' in await pg.inner_text('.joincard'), 'a parent is told who the code is for')
        check(not errs, f'no errors {errs}'); await b.close()
    print('\n' + ('FAILED: ' + str(len(FAILS)) if FAILS else 'All checks passed.'))
    raise SystemExit(1 if FAILS else 0)

asyncio.run(main())
