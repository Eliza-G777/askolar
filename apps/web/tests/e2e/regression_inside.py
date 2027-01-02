# The part of the site for signed-in people comes later (STEM.inside in core.js, INSIDE in tools/build-web.mjs): a visitor does not download it,
# a route it holds fetches it, logging in brings it along, and the pages keep their order. From the source there is no second part.
# Run through apps/web/tests/e2e/run_all.py.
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
        async def visit(route=''):
            ctx = await b.new_context(service_workers='block', viewport={'width': 380, 'height': 800}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(route + ': ' + str(e))); asked = []; pg.on('request', lambda r: asked.append(r.url))
            await pg.goto(B + route); await pg.wait_for_function("() => window.STEM && STEM.current && STEM.authReady.done", timeout=20000); await pg.wait_for_timeout(500); return ctx, pg, asked
        part = lambda asked: [u for u in asked if '/b/inside' in u]
        ctx, pg, asked = await visit(); built = await pg.evaluate("!!window.STEM_INSIDE")
        if not built: print('ok   from the source: every file is on the page'); await b.close(); return
        for r in ('home', 'labs', 'ohms-law', 'learn', 'tutors', 'competitions', 'schools', 'books', 'about', 'help', 'privacy'):
            await pg.evaluate("r => STEM.at.hash = r", r); await pg.wait_for_timeout(450)
            ok(not part(asked) and await pg.evaluate("document.querySelector('.view.on').innerText.trim().length > 60"), f'a visitor opens {r} without the second part')
        await pg.evaluate("STEM.at.hash = 'login'"); await pg.wait_for_timeout(700); ok(len(part(asked)) == 2, 'the log-in page fetches it')
        await pg.fill('input[name=u]', 'demo.liya'); await pg.fill('input[name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_function("() => STEM.inside.done && STEM.state.user && /^#(my|dashboard)/.test(STEM.at.hash)", timeout=10000)
        ok(await pg.evaluate("STEM.pages.every((p, i, a) => !i || a[i - 1].no <= p.no)"), 'the pages of both parts are in the order of the source')
        ok(len(part(asked)) == 2, 'and it is fetched once'); await ctx.close()
        for r, want in (('#signup', ''), ('#join/ABC123', ''), ('#no-such-page-here', '')):
            ctx, pg, asked = await visit(r); ok(len(part(asked)) == 2 and want in await pg.inner_text('#dyn') and len(await pg.inner_text('#dyn')) > 40, f'a visitor who opens {r} gets the page'); await ctx.close()
        ctx, pg, asked = await visit('#s/demo-tana-secondary'); ok(not part(asked) and 'Tana' in await pg.inner_text('#dyn'), 'the page of a school needs no second part'); await ctx.close()
        # without it there is a way out, not an empty page
        ctx, pg, asked = await visit(); await ctx.route('**/b/inside*', lambda r: r.abort()); await pg.evaluate("STEM.at.hash = 'signup'"); await pg.wait_for_timeout(700); ok('could not be loaded' in await pg.inner_text('#dyn'), 'when it cannot be fetched the page says so'); await ctx.unroute('**/b/inside*')
        await pg.click('#dyn button'); await pg.wait_for_function("() => STEM.inside.done", timeout=8000); await pg.wait_for_timeout(500); ok('could not be loaded' not in await pg.inner_text('#dyn'), 'and "Try again" works'); await ctx.close()
        await b.close()
    print('ERRORS', errs)
    if fails or errs: raise SystemExit(1)
asyncio.run(main())
