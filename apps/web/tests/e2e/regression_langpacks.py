# The built site fetches a language's words only when that language is used; from the source they are on the page.
# Either way the pages come out translated. Run through apps/web/tests/e2e/run_all.py (CI serves the built site).
import os, asyncio, re
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
ETHIOPIC = re.compile('[ሀ-፿]')

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []

        async def visit(lang=None):
            ctx = await b.new_context(service_workers='block', viewport={'width': 380, 'height': 800}); pg = await ctx.new_page()
            pg.on('pageerror', lambda e: errs.append(str(e)))
            asked = []
            pg.on('request', lambda r: asked.append(r.url.rsplit('/', 1)[-1]))
            if lang:
                await pg.add_init_script(f"try {{ if (!sessionStorage.getItem('s')) {{ localStorage.setItem('dscLang', '{lang}'); sessionStorage.setItem('s', '1'); }} }} catch (e) {{}}")
            await pg.goto(B); await pg.wait_for_timeout(1800)
            return ctx, pg, asked

        packs = lambda asked: sorted({x.split('.')[0] for x in asked if x.startswith('lang-')})
        ctx, pg, asked = await visit()
        built = await pg.evaluate("!!window.STEM_PACKS")
        print('     the site under test is', 'built' if built else 'the source')
        ok(packs(asked) == [], f'an English visit fetches no language pack ({packs(asked)})')
        await pg.evaluate("STEM.i18n.set('om')"); await pg.wait_for_timeout(700)
        menu = lambda: pg.text_content('#nav .ddbtn')   # the first product in the menu, even while a phone keeps the menu folded away
        first = (await menu()).strip()
        ok(first != 'Labs' and first == await pg.evaluate("STEM.i18n.t('Labs')"), f'switching to Afaan Oromoo translates the menu ({first})')
        ok(packs(asked) == (['lang-om'] if built else []), f'only the Afaan Oromoo words were fetched ({packs(asked)})')
        await pg.evaluate("STEM.i18n.set('en')"); await pg.wait_for_timeout(300)
        ok((await menu()).strip() == 'Labs', 'switching back to English restores the menu')
        await ctx.close()

        ctx, pg, asked = await visit('am')
        ok(packs(asked) == (['lang-am'] if built else []), f'an Amharic visit fetches only the Amharic words ({packs(asked)})')
        main_text = await pg.inner_text('main')
        ok(bool(ETHIOPIC.search(main_text)), f'the first page is in Amharic ({" ".join(main_text.split())[:60]})')
        ok(await pg.evaluate("Object.keys(STEM.i18n.dicts.am).length") > 1000 and await pg.evaluate("STEM.i18n.t('Home')") != 'Home', 'the whole Amharic list is there')
        fonts = [x for x in asked if x.endswith('.woff2')]
        ok(any('noto-ethiopic' in x for x in fonts) and any('inter-latin' in x for x in fonts), f'the fonts are served by the site itself ({fonts[:4]})')
        ok(not any('fonts.googleapis' in x or 'fonts.gstatic' in x for x in asked), 'nothing is asked of Google Fonts')
        await ctx.close()

        ok(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await b.close()
    print('ALL LANGUAGE CHECKS PASSED' if not fails else f'{len(fails)} LANGUAGE CHECK(S) FAILED')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
