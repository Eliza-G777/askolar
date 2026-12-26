"""A refusal from the database is shown in the person's language: fetched only for Amharic and Afaan Oromoo, used by
STEM.ui.err, and left alone in English and for words the list does not know."""
import asyncio, os
from playwright.async_api import async_playwright

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
SAY = "([m]) => STEM.ui.err(new Error(m))"

async def main():
    bad = []
    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            bad.append(m)

    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 380, 'height': 800})
        fetched = []
        pg.on('request', lambda r: fetched.append(r.url) if 'refusals' in r.url else None)
        await pg.goto(B)
        await pg.wait_for_function('!!(window.STEM && STEM.ui && STEM.i18n)', timeout=40000)
        await pg.wait_for_timeout(800)
        word = 'No class has that code. Check it with your teacher.'
        check(await pg.evaluate(SAY, [word]) == word and not fetched, 'English is left alone and nothing extra is fetched')
        for lang, start in (('am', 'በዚህ ኮድ'), ('om', 'Koodii sanaan')):
            await pg.evaluate(f"STEM.i18n.set('{lang}')")
            await pg.wait_for_function('!!STEM.REFUSALS', timeout=20000)
            said = await pg.evaluate(SAY, [word])
            check(said.startswith(start), f'{lang}: {said}')
        check(await pg.evaluate(SAY, ['Something new']) == 'Something new', 'words the list does not know stay as they were')
        # the language is kept, so a fresh visit has the list before anything can be refused
        await pg.reload()
        await pg.wait_for_function('!!(window.STEM && STEM.REFUSALS)', timeout=40000)
        check((await pg.evaluate(SAY, ['Please log in'])) == 'Maaloo seeni', 'after a reload too')
        await br.close()
    print(f'{len(bad)} problem(s)')
    raise SystemExit(1 if bad else 0)

asyncio.run(main())
