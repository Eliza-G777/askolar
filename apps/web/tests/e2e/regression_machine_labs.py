# The electricity, machine and geometry labs: the numbers they show against sums done here, and that every mission can be completed.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, math, random
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

async def main():
    fails, errs = [], []
    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch()
        cx = await b.new_context(viewport={'width': 1280, 'height': 900}, service_workers='block')
        pg = await cx.new_page(); pg.set_default_timeout(30000); pg.on('pageerror', lambda e: errs.append(str(e)))
        await cx.route(lambda u: not u.startswith(B) and u.startswith('http'), lambda r: r.abort())

        async def go(lab):
            await pg.goto('about:blank'); await pg.goto(B + '#' + lab); await pg.wait_for_selector(f'#{lab} .fig canvas'); await pg.wait_for_selector(f'#{lab} .kmis li, #{lab} .kmis .mis, #{lab} .kmis b')
            return pg.locator('#' + lab)
        async def put(a, **sliders):
            for k, v in sliders.items():
                await a.locator('.' + k).evaluate("(e, v) => { e.value = v; e.dispatchEvent(new Event('input', { bubbles: true })) }", v)
        async def outs(a):
            await pg.evaluate("() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)))")
            return [await a.locator(f'.o{i}').inner_text() for i in (1, 2, 3)]
        async def done(a, n, what):   # the lab ticks a mission off while it is running
            try: await pg.wait_for_function("([l, n]) => +document.querySelector('#' + l + ' .kmis').textContent.match(/(\\d) of/)[1] >= n", arg=[await a.get_attribute('id'), n], timeout=20000); ok = True
            except Exception: ok = False
            check(ok, 'mission: ' + what)
        num = lambda s: float(s.replace(',', '').split(' ')[0].rstrip('%°'))

        a = await go('machines-lab'); tab = a.locator('.kviews button')
        await put(a, lm=300, ld=.3, lf=290); o = await outs(a)
        check(abs(num(o[0]) - 300 * 9.8 * .3 / 3.7) < 1, f'lever: the push needed is weight × arm ÷ arm ({o[0]})'); await done(a, 1, '300 kg lifted with less than 300 N')
        await tab.nth(1).click(); await put(a, wm=100, wn=5, wl=11); o = await outs(a)
        check(abs(num(o[0]) - 980 / sum(.95 ** i for i in range(1, 6))) < 1 and o[1] == '2.2 m', f'pulleys: five ropes share the weight, and 11 m of rope lifts it 2.2 m ({o})'); await done(a, 2, 'the sack is up')
        await tab.nth(2).click(); await put(a, ga=36, gb=12); o = await outs(a)
        check(num(o[0]) == 3 and o[2] == 'The other way', f'gears: two wheels turn opposite ways ({o})')
        await a.locator('.idle').check(); await put(a, gt=90); o = await outs(a); check(num(o[0]) == 3 and o[2] == 'The same way', 'a wheel in between turns it round and leaves the speed alone'); await done(a, 3, 'three times as fast, the same way')
        await tab.nth(3).click(); await put(a, er=10, ec=380); o = await outs(a)
        check(abs(num(o[1]) - 100 * (1 - 10 ** -.4)) < .06, f'engine: ideal efficiency ({o[1]})'); await done(a, 4, '60% without knocking')
        await put(a, er=13); await outs(a); check(await a.locator('.kwarn').is_visible(), 'squeezed too hard, the engine knocks')

        a = await go('electricity-maker'); tab = a.locator('.kviews button')
        await put(a, mn=1000, mb=1, ms=200); await a.locator('.pass').click(); await done(a, 1, 'the bulb is lit')
        await put(a, mx=0); await done(a, 2, 'a magnet at rest makes nothing'); o = await outs(a); check(abs(num(o[0].replace('−', '-'))) < .01, f'and the meter shows it ({o[0]})')
        await tab.nth(1).click(); await put(a, gq=3.5, gh=10, gn=165, gl=20); o = await outs(a)
        P, R, k = 1000 * 9.8 * .0035 * 10 * .6, 4840 / 20, 165 * .3 * .02; w = math.sqrt(2 * R * P) / k
        check(abs(num(o[0]) - k * w / math.sqrt(2)) < 1 and abs(num(o[1]) - w / 2 / math.pi) < .1, f'dam: the voltage and the frequency follow from the water ({o})'); await done(a, 3, '220 V at 50 Hz')
        await tab.nth(2).click(); await put(a, lv=66); one = num((await outs(a))[1]); await put(a, lv=132); two = num((await outs(a))[1])
        check(abs(one / two - 4) < .05, f'line: twice the voltage loses a quarter ({one} and {two} MW)'); await put(a, lv=400); await done(a, 4, 'under 2% lost')

        a = await go('geometry-hands'); tab = a.locator('.kviews button')
        await a.locator('.tear').click(); await pg.wait_for_function("document.querySelector('#geometry-hands .msg').textContent.includes('side by side')"); await put(a, tx=7, ty=3); await done(a, 1, 'two triangles torn')
        await a.locator('.extra').select_option('per'); await put(a, tb=10, tx=5, ty=5); check('Right-angled' in (await outs(a))[2], 'a right angle is named'); await done(a, 2, 'the centre on a side')
        await tab.nth(1).click(); await put(a, sa=3, sb=4); check((await outs(a))[2] == '5', '3, 4, 5'); await done(a, 3, 'three whole numbers')
        await tab.nth(2).click(); random.seed(4); wrong = []; tried = 0
        for th in ('centre', 'semi', 'same', 'cyclic', 'tangent'):
            await a.locator('.th').select_option(th)
            for i in range(20):
                ps = [random.randrange(360) for _ in range(4)]
                if i == 0: ps[3] = ps[2]                                  # two points in one place: it must not claim a rule
                await put(a, **dict(zip(('ca', 'cb', 'cp', 'cq'), ps))); o = await outs(a)
                if o[2] == '–': continue
                x, y = [float(v.rstrip('°')) if v.endswith('°') else 0 for v in o[:2]]; tried += 1
                right = {'centre': abs(y - 2 * x) < .25, 'semi': abs(x - 90) < .1, 'same': abs(x - y) < .15 if o[2] == 'equal' else abs(x + y - 180) < .15, 'cyclic': abs(x - 180) < .15 and abs(y - 180) < .15, 'tangent': x == 90}[th]
                if not right: wrong.append((th, ps, o))
        check(not wrong and tried > 60, f'the circle rules hold for {tried} random sets of points {wrong[:2]}')
        await tab.nth(3).click(); await put(a, hd=30, ha=32.9)
        await a.locator('.ans').fill('19.4'); await a.locator('.guess button').click(); await outs(a); check('from your eye' in await a.locator('.msg').inner_text(), 'forgetting your own height is explained')
        await a.locator('.ans').fill('21'); await a.locator('.guess button').click(); await done(a, 4, 'the stele is measured')
        check(not errs, 'no page errors: ' + '; '.join(errs[:3])); await b.close()
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
