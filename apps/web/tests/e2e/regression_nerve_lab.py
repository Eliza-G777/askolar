# Nerve signals and muscles: the reflex by hand, the weakest touch, the speed of a signal, the gap, twitches that join, and the fit on a phone. Demo mode.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
L = '#nerve-muscle '
AT = "n => { const c = [...document.querySelectorAll('#nerve-muscle canvas')].find(c => c.__hand); c.scrollIntoView({ block: 'center', behavior: 'instant' }); const r = c.getBoundingClientRect(), h = c.__hand[n]; return h ? [r.x + h.x, r.y + h.y, r.width, r.height] : null }"
PUT = "([k, v]) => STEM.kit.put(document.querySelector('#nerve-muscle'), k, v)"


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            fails.append(m)

    async with async_playwright() as p:
        br = await p.chromium.launch()
        errs = []

        async def start(w, phone=False):
            pg = await (await br.new_context(viewport={'width': w, 'height': 860}, has_touch=phone, is_mobile=phone)).new_page()
            await local_only(pg, B)
            pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B + '#nerve-muscle')
            await pg.wait_for_function("() => [...document.querySelectorAll('#nerve-muscle canvas')].some(c => c.__hand && c.__hand.hand)", timeout=40000)
            await pg.wait_for_timeout(500)
            return pg

        async def soon(pg, what, arg=None, secs=20):
            try:
                await pg.wait_for_function(what, arg=arg, timeout=secs * 1000)
                return True
            except Exception:
                return False
        done = "t => [...document.querySelectorAll('#nerve-muscle .kmis li.done')].some(l => l.innerText.includes(t))"
        above = "([k, v]) => parseFloat(document.querySelector('#nerve-muscle .' + k).textContent) > v"   # the numbers change on the next frame
        num = lambda pg, k: pg.evaluate("k => parseFloat(document.querySelector('#nerve-muscle .' + k).textContent)", k)

        pg = await start(1280)
        check(await num(pg, 'n-v') == 60 and 60 <= await num(pg, 'n-t') <= 110, 'a healthy nerve: 60 m/s, a reflex of about a tenth of a second')
        x, y, w, h = await pg.evaluate(AT, 'hand')
        await pg.mouse.move(x, y)
        await pg.mouse.down()
        for k in range(1, 9):
            await pg.mouse.move(x + w * .05 * k, y + h * .06 * k)
            await pg.wait_for_timeout(25)
        await pg.mouse.up()
        check(await soon(pg, done, 'reflex save'), 'carrying the hand to the pot sets off the reflex, and the hand comes away')
        await pg.select_option(L + '.body', 'numb')
        check(await soon(pg, "() => document.querySelector('#nerve-muscle .n-t').textContent === 'no reflex'", None, 5), 'a numbed nerve has no reflex')
        await pg.select_option(L + '.body', 'ok')

        await pg.click(L + '[data-v="1"]')
        for st in (39, 40):
            await pg.evaluate(PUT, ['st', st])
            await pg.click(L + '.go')
            await soon(pg, "w => document.querySelector('#nerve-muscle .say').innerText.includes(w)", 'Too weak' if st == 39 else 'All or nothing', 5)
        check(await soon(pg, done, 'weakest touch', 5), 'one touch is too weak, a slightly stronger one fires')
        await pg.click(L + '.rec')
        first = await num(pg, 'n-a')
        x, y, w, h = await pg.evaluate(AT, 'probe')
        await pg.mouse.move(x, y)
        await pg.mouse.down()
        await pg.mouse.move(x + w * .38, y, steps=6)
        await pg.mouse.up()
        check(await soon(pg, above, ['n-a', first * 1.5], 5), 'the signal reaches a marker further along later')
        await pg.click(L + '.rec')
        check(await soon(pg, done, 'Measure the speed', 5), 'two recorded places give the speed')
        await pg.evaluate(PUT, ['ins', 10])
        check(await soon(pg, above, ['n-t', 250], 5) and await soon(pg, done, 'slower than', 5), 'without its insulation the nerve is slow')
        await pg.evaluate(PUT, ['ins', 100])

        await pg.click(L + '[data-v="3"]')
        await pg.evaluate(PUT, ['hz', 45])
        check(await soon(pg, done, 'smooth pull'), 'fast signals join into one smooth pull')
        await pg.select_option(L + '.body', 'block')
        check(await soon(pg, "() => document.querySelector('#nerve-muscle .n-f').textContent === '0 N'") and await soon(pg, done, 'stays still', 5), 'with its receivers covered the muscle stays still while the nerve fires')

        pg = await start(380, True)
        for v in range(4):
            await pg.click(L + f'[data-v="{v}"]')
            await pg.wait_for_timeout(250)
            over = await pg.evaluate('document.documentElement.scrollWidth - innerWidth')
            check(over <= 0, f'view {v} fits a phone ({over}px over)')
        small = await pg.evaluate("() => [...document.querySelectorAll('#nerve-muscle .klab button')].filter(b => b.offsetParent && b.getBoundingClientRect().height < 40).map(b => b.innerText)")
        check(not small, f'every button is big enough for a finger ({small})')
        check(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await br.close()
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
