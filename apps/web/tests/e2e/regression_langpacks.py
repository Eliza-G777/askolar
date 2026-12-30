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
        await pg.evaluate("STEM.i18n.set('om')")
        try: await pg.wait_for_function("(document.querySelector('#nav .ddbtn') || { textContent: 'Labs' }).textContent.trim() !== 'Labs'", timeout=10000)
        except Exception: pass   # the check below says so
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

        # Swahili: its own words, and the less common ones that follow by themselves
        ctx, pg, asked = await visit('sw')
        ok(packs(asked) == (['lang-sw'] if built else []), f'a Swahili visit fetches only the Swahili words ({packs(asked)})')
        try: await pg.wait_for_function("Object.keys(STEM.i18n.dicts.sw).length > 1800", timeout=8000)
        except Exception: pass   # the check below says so
        n = await pg.evaluate("Object.keys(STEM.i18n.dicts.sw).length"); ok(n > 1800, f'the less common Swahili words follow ({n})')
        ok(await pg.evaluate("document.documentElement.lang") == 'sw' and 'Maabara' in await pg.inner_text('main'), 'the first page is in Swahili')
        await ctx.close()

        # the names on a lab's own controls come with the first lab that opens, and follow a change of language
        ctx, pg, asked = await visit('am')
        ok(not any(x.startswith('lab-words') for x in asked), 'no lab is open: the lab words are not fetched')
        await pg.evaluate("location.hash = 'pendulum-energy'"); panel = pg.locator('#pendulum-energy')
        for lang, word in (('am', 'የመልቀቂያ ማዕዘን'), ('om', 'Kofa gadhiisuu'), ('sw', 'Pembe ya kuachilia'), ('en', 'Release angle')):
            if lang != 'am': await pg.evaluate('l=>STEM.i18n.set(l)', lang)
            try: await panel.get_by_text(word, exact=True).first.wait_for(state='attached', timeout=20000); there = True
            except Exception: there = False
            ok(there, f'{lang}: the release angle of the pendulum is called {word}')
            if lang != 'en': ok(any(x.startswith(f'lab-words-{lang}.') for x in asked), f'{lang}: only now its lab words were fetched')
        await ctx.close()

        # behind the login too: the pages of a teacher, a school's admin and a student hold no English headings, buttons or notes
        for lang, other in (('am', 'om'), ('om', 'am')):
            ctx, pg, asked = await visit(lang)
            for who, pages in (('demo.almaz', ('my/labs', 'my/labs/teach', 'my/school/settings', 'my/challenges/organize/start')), ('demo.liya', ('my/labs/labs', 'my/challenges', 'my/tutors/safety', 'my/labs/templates'))):
                if not await pg.evaluate("w=>STEM.store.signIn(w,'demo1234').then(()=>!!STEM.state.user)", who): break
                for r in pages:
                    await pg.evaluate('r=>{location.hash=r}', r); await pg.wait_for_timeout(800)
                    left = await pg.evaluate("()=>[...document.querySelectorAll('.view.on h1,.view.on h2,.view.on h3,.view.on .btn,.view.on .note')].filter(e=>e.getClientRects().length&&!e.closest('.lab,.sim,.rowlist,.tplcard,[data-noi18n]')&&/^[\\x20-\\x7E’–—…]{4,}$/.test(e.textContent.trim())).map(e=>[e.tagName,e.textContent.trim()]).filter(([t,x])=>STEM.i18n.t(x)===x&&/ /.test(x)&&!/Demo|PhET/.test(x)).map(x=>x[1]).slice(0,6)") if lang == 'am' else await pg.evaluate("()=>['Labs for teachers','Use this template','School settings','What kind of competition?','For families','Acid–base titration','Submit exam','Check yourself','Inside the heart','Send report','Install Supademy'].filter(x=>STEM.i18n.t(x)===x)")
                    ok(not left, f'{lang}: #{r} is translated for {who} {left}')
            if built: ok(any(x.startswith(f'site-words.{lang}.') for x in asked) and not any(x.startswith((f'site-words.{other}.', 'site-words.js')) for x in asked), f'{lang}: only its own everyday words were fetched')
            await ctx.close()

        ok(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await b.close()
    print('ALL LANGUAGE CHECKS PASSED' if not fails else f'{len(fails)} LANGUAGE CHECK(S) FAILED')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
