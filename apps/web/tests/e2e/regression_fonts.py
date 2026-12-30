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
            fonts, named = [], set()
            pg.on('request', lambda r: fonts.append(r.url.rsplit('/', 1)[-1]) if 'noto-ethiopic' in r.url else None)
            for route in ('', '#tutors', '#pendulum-energy', '#explore'):
                await pg.goto(B + route)
                await pg.wait_for_function('!!(window.STEM && STEM.current)', timeout=60000)
                await pg.wait_for_timeout(1500)
                # a computer with its own Amharic font would hide the mistake, so look at the names too: a visible Amharic letter must not ask for ours
                named |= set(await pg.evaluate("() => { const out = [], w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT); let n; while ((n = w.nextNode())) { const e = n.parentElement; if (/[\\u1200-\\u137f]/.test(n.nodeValue) && !e.closest('script,style') && e.getClientRects().length && getComputedStyle(e).fontFamily.includes('Noto Sans Ethiopic')) out.push(e.tagName + ' ' + n.nodeValue.trim().slice(0, 12)); } return out }"))
            check(not fonts, f'{width} px, English: no Amharic font for the front page, tutors, a lab or explore {sorted(set(fonts))}')
            check(not named, f'{width} px, English: no Amharic letter on show names our font {sorted(named)}')
            await pg.evaluate("STEM.i18n.set('am')")
            await pg.wait_for_timeout(2500)
            check(bool(fonts), f'{width} px: choosing Amharic fetches it')
            await pg.close()
        await br.close()
    print(f'{len(bad)} problem(s)')
    raise SystemExit(1 if bad else 0)

asyncio.run(main())
