# How a lab opens on a phone: no mission is ticked before the student does something, the circuit fits the drawing,
# a finger lands on the dot under it at any drawing size, and small buttons are big enough to tap.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

async def main():
    fails, errs = [], []
    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch()
        cx = await b.new_context(viewport={'width': 390, 'height': 760}, has_touch=True, is_mobile=True, service_workers='block')
        pg = await cx.new_page(); pg.set_default_timeout(30000); pg.on('pageerror', lambda e: errs.append(str(e)))
        await cx.route(lambda u: not u.startswith(B) and u.startswith('http'), lambda r: r.abort())
        async def go(lab):
            await pg.goto('about:blank'); await pg.goto(B + '#' + lab); await pg.wait_for_selector(f'#{lab} .kmis li', state='attached')
            await pg.locator(f'#{lab} .fig canvas').first.scroll_into_view_if_needed(); await pg.wait_for_timeout(1500)   # time for the lab to run: a wrong tick would come now
        done = "l => [...document.querySelectorAll('#' + l + ' .kmis li.done b')].map(x => x.textContent)"
        for lab in ('math-studio', 'circuit-studio'):
            await go(lab); got = await pg.evaluate(done, lab); check(got == [], f'{lab}: opening it completes no mission {got}')

        a = pg.locator('#circuit-studio'); cv = a.locator('.fig canvas')
        async def open_circuit(k):
            before = await a.locator('.o-i').inner_text()
            b = a.locator(f'.tpl [data-k={k}]'); await b.evaluate('n => STEM.kit.reveal(n)'); await b.click()
            if k != 'series': await pg.wait_for_function("b => document.querySelector('#circuit-studio .o-i').textContent !== b", arg=before)
            await pg.wait_for_function("() => +document.querySelector('#circuit-studio .fig canvas').dataset.zoom > 0")
            await pg.evaluate("() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)))")
            await cv.scroll_into_view_if_needed(); return await cv.bounding_box(), float(await cv.get_attribute('data-zoom'))
        for k, right, low in (('parallel', 10, 8), ('led', 11, 6), ('divider', 12, 8), ('series', 10, 6)):
            r, z = await open_circuit(k)
            check((right + 1) * 40 * z <= r['width'] + 1 and (low + .5) * 40 * z <= r['height'], f'{k}: the whole circuit is inside the drawing (scale {z})')
        check(await pg.evaluate(done, 'circuit-studio') == [], 'a ready-made circuit completes no mission')
        dot = lambda x, y: (r['x'] + x * 40 * z, r['y'] + y * 40 * z)
        await pg.mouse.move(*dot(6, 2)); await pg.mouse.down(); await pg.mouse.move(*dot(8, 3)); await pg.mouse.move(*dot(10, 2)); await pg.mouse.up()
        # the wire goes across the first bulb only if it landed on its two dots: one 20 ohm bulb is left on 6 V
        await pg.wait_for_function("() => Math.abs(parseFloat(document.querySelector('#circuit-studio .o-i').textContent) - .3) < .01")
        check(True, 'a wire drawn by hand lands on the dots under the finger')
        await pg.wait_for_function("() => document.querySelectorAll('#circuit-studio .kmis li.done').length === 1")
        check(True, 'and now the lit bulb counts')

        h = await pg.evaluate("() => { const x = document.createElement('button'); x.className = 'btn sm'; x.textContent = 'Go'; document.body.append(x); const v = x.getBoundingClientRect().height; x.remove(); return v; }")
        check(h >= 44, f'a small button is {h}px high on a touch screen')
        check(not errs, 'no page errors: ' + '; '.join(errs[:3])); await b.close()
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
