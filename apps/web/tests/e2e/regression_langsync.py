# The language a person picks is saved with their account (so notifications arrive in it), but a device that already sent it does not
# send it again on every page load when the database does not send the saved language back (it has not been updated yet).
# Run through apps/web/tests/e2e/run_all.py (demo mode; the demo store's saving is a no-op that the test counts).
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
        ctx = await b.new_context(viewport={'width': 1280, 'height': 900}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
        await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
        await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        await pg.evaluate("""window.__calls = []; window.__fail = false; const real = STEM.store.setMyLanguage;
          STEM.store.setMyLanguage = l => { window.__calls.push(l); return window.__fail ? Promise.reject(new Error('no such function')) : real(l); }; void 0;""")   # (a function as the last value would be called by evaluate)
        calls = lambda: pg.evaluate("window.__calls.slice()")
        sync = lambda: pg.evaluate("(async () => { STEM.syncLanguage.forget(); await STEM.syncLanguage(); })()")   # forget = a new page load
        ok(await pg.evaluate("STEM.state.user.lang === undefined"), 'the demo account has no saved language back from the database (the old-database case)')
        await pg.evaluate("STEM.i18n.set('am')"); await pg.wait_for_timeout(300)
        ok(await calls() == ['am'], f'choosing Amharic saves it once ({await calls()})')
        key = await pg.evaluate("'askolar.lang.' + STEM.state.user.id")
        ok(await pg.evaluate(f"JSON.parse(localStorage.getItem('{key}')).ok === true"), 'the device remembers it worked')
        await sync(); await sync()
        ok(await calls() == ['am'], f'two more page loads in Amharic send nothing ({await calls()})')
        await pg.evaluate("STEM.i18n.set('om')"); await pg.wait_for_timeout(300)
        ok(await calls() == ['am', 'om'], f'a different language is saved ({await calls()})')
        await pg.evaluate("STEM.i18n.set('am')"); await pg.wait_for_timeout(300)
        ok(await calls() == ['am', 'om', 'am'], f'going back to the first language saves it again, because the last one sent was the other ({await calls()})')
        await sync()
        ok(await calls() == ['am', 'om', 'am'], f'and a new page load in it sends nothing ({await calls()})')
        # a failure is remembered for a day, then tried again
        await pg.evaluate(f"window.__fail = true; localStorage.removeItem('{key}')"); await pg.evaluate("STEM.i18n.set('om')"); await sync(); await pg.wait_for_timeout(200)
        n1 = len(await calls())
        ok(await pg.evaluate(f"JSON.parse(localStorage.getItem('{key}')).ok === false"), 'a failed save is noted as not done')
        await sync(); await sync()
        ok(len(await calls()) == n1, f'it is not tried again on the next page loads ({n1} -> {len(await calls())})')
        await pg.evaluate(f"(() => {{ const m = JSON.parse(localStorage.getItem('{key}')); m.t -= 2 * 864e5; localStorage.setItem('{key}', JSON.stringify(m)); }})()")
        await sync(); await pg.wait_for_timeout(200)
        ok(len(await calls()) == n1 + 1, f'after a day it is tried again ({len(await calls())})')
        # a database that does send the saved language back keeps its old behaviour
        await pg.evaluate(f"window.__fail = false; localStorage.removeItem('{key}'); STEM.state.user.lang = 'om'")
        await sync(); ok(len(await calls()) == n1 + 1, 'saved language equal to the device language: nothing is sent')
        await pg.evaluate("STEM.state.user.lang = 'en'"); await sync(); await pg.wait_for_timeout(200)
        ok(len(await calls()) == n1 + 2 and (await calls())[-1] == 'om', 'saved language different from the device language: the device language is sent')
        ok(not errs, f'no page errors {errs[:2]}')
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All language sync checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
