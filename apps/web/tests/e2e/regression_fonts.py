"""An English reader does not download the Amharic font (about 190 KB): the letters used as ornament take the device's own.
Choosing Amharic still fetches it."""
import asyncio, os
from playwright.async_api import async_playwright

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

async def main():
    bad = []
    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            bad.append(m)

    async with async_playwright() as p:
        br = await p.chromium.launch()
        for width in (380, 1280):
            pg = await br.new_page(viewport={'width': width, 'height': 900})
            fonts = []
            pg.on('request', lambda r: fonts.append(r.url.rsplit('/', 1)[-1]) if 'noto-ethiopic' in r.url else None)
            for route in ('', '#tutors', '#pendulum-energy', '#explore'):
                await pg.goto(B + route)
                await pg.wait_for_function('!!(window.STEM && STEM.current)', timeout=60000)
                await pg.wait_for_timeout(1500)
            check(not fonts, f'{width} px, English: no Amharic font for the front page, tutors, a lab or explore {sorted(set(fonts))}')
            await pg.evaluate("STEM.i18n.set('am')")
            await pg.wait_for_timeout(2500)
            check(bool(fonts), f'{width} px: choosing Amharic fetches it')
            await pg.close()
        await br.close()
    print(f'{len(bad)} problem(s)')
    raise SystemExit(1 if bad else 0)

asyncio.run(main())
